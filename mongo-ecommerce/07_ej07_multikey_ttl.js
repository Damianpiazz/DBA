// =====================================================================
// EJERCICIO 7: Índices Multikey y colecciones transitorias TTL
// 7.1 es conceptual (va en el informe). Acá se demuestra en la práctica.
// Ejecutar: mongosh ecommerce_db 07_ej07.js
// (el script tarda hasta ~2 minutos: espera a que actúe el TTL)
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

// =====================================================================
// 7.1 ÍNDICES MULTIKEY (demostración práctica)
// =====================================================================

// Se crea un índice común sobre tags. Como tags es un array, MongoDB lo
// convierte AUTOMÁTICAMENTE en multikey: guarda una entrada del índice
// por CADA elemento del array, todas apuntando al mismo documento.
titulo("7.1-a Creación de un índice sobre el array tags");
print(db.products.createIndex({ tags: 1 }, { name: "idx_tags" }));

// P1. El explain muestra que el índice es multikey
// Esperado: isMultiKey: true y multiKeyPaths: { tags: [ "tags" ] }
// La búsqueda de "office" devuelve 2 productos (ELEC-003 y ELEC-004)
// examinando solo 2 claves del índice.
titulo("7.1-b explain de find({ tags: 'office' })");
const exp = db.products.find({ tags: "office" }).explain("executionStats");
function buscarIxscan(n) {
  if (!n) return null;
  if (n.stage === "IXSCAN") return n;
  return buscarIxscan(n.inputStage) || (n.inputStages || []).map(buscarIxscan).find(x => x) || null;
}
const wp = exp.queryPlanner.winningPlan.queryPlan || exp.queryPlanner.winningPlan;
const ix = buscarIxscan(wp);
printjson({
  indexName: ix.indexName,
  isMultiKey: ix.isMultiKey,
  multiKeyPaths: ix.multiKeyPaths,
  totalKeysExamined: exp.executionStats.totalKeysExamined,
  nReturned: exp.executionStats.nReturned
});

// P2. Cantidad de entradas (claves) de cada índice
// validate() informa cuántas claves tiene cada índice.
// Esperado: _id_ = 5 (una por documento) e idx_tags = 18
// (4 + 4 + 4 + 3 + 3 tags). Es decir: con un índice multikey, el tamaño
// del índice crece con la cantidad total de ELEMENTOS, no de documentos.
// (Si ya se corrió el Ej. 6 también aparece idx_texto_productos, con
// una clave por cada palabra distinta de name y tags de cada producto:
// el índice de texto también es multikey.)
titulo("7.1-c Claves por índice (validate)");
const v = db.products.validate({ full: true });
printjson(v.keysPerIndex);
print("Total de tags en la colección: " +
  db.products.aggregate([{ $project: { n: { $size: "$tags" } } },
                         { $group: { _id: null, total: { $sum: "$n" } } }]).toArray()[0].total);

// P3. Restricción: un índice compuesto NO puede tener dos campos que
// sean arrays en el mismo documento ("parallel arrays"), porque habría
// que generar el producto cartesiano de ambos arrays.
// ELEC-001 tiene tags (4 elementos) y reviews (2 elementos): serían 8
// combinaciones solo para ese documento.
// Esperado: error "cannot index parallel arrays [reviews] [tags]"
// (o con el orden de los campos invertido)
titulo("7.1-d Índice compuesto con dos arrays (error esperado)");
try {
  db.products.createIndex({ tags: 1, "reviews.rating": 1 }, { name: "idx_paralelo" });
  print("FALLO: el índice se creó");
} catch (e) {
  print("OK, error esperado: " + e.message);
}

// En cambio, un compuesto con UN array y un campo escalar sí se permite
// Esperado: se crea "idx_tags_price"
titulo("7.1-e Índice compuesto con un array y un escalar (permitido)");
print(db.products.createIndex({ tags: 1, price: 1 }, { name: "idx_tags_price" }));

// Limpieza: se dejan solo los índices de los ejercicios
db.products.dropIndex("idx_tags");
db.products.dropIndex("idx_tags_price");


// =====================================================================
// 7.2 COLECCIÓN TRANSITORIA cart_sessions CON ÍNDICE TTL
// =====================================================================

// Se elimina por si se corre el script más de una vez
db.cart_sessions.drop();

// DDL: crear la colección y el índice TTL
// expireAfterSeconds: 1800 -> un documento se borra automáticamente
// cuando pasaron 1800 segundos (30 minutos) desde el valor de su campo
// updated_at. Ese campo TIENE que ser de tipo Date (o un array de
// Dates); si es otro tipo, el documento nunca expira.
titulo("7.2 - DDL: colección cart_sessions + índice TTL");
db.createCollection("cart_sessions");
print(db.cart_sessions.createIndex(
  { updated_at: 1 },
  { expireAfterSeconds: 1800, name: "ttl_updated_at" }
));
// Esperado: el índice ttl_updated_at con expireAfterSeconds: 1800
printjson(db.cart_sessions.getIndexes());

// ---------------------------------------------------------------------
// PRUEBAS DEL TTL
// ---------------------------------------------------------------------
const ahora = new Date();
const hace = (minutos) => new Date(ahora.getTime() - minutos * 60 * 1000);

// P4. Se insertan 4 sesiones de carrito
//   S1: modificada recién             -> NO expira
//   S2: modificada hace 10 minutos    -> NO expira (faltan 20)
//   S3: modificada hace 31 minutos    -> SÍ expira (pasaron más de 30)
//   S4: updated_at como texto         -> NUNCA expira (no es Date)
titulo("P4 - Inserción de 4 sesiones de carrito");
db.cart_sessions.insertMany([
  { session_id: "S1", customer_id: "CUST-101", items: [{ sku: "ELEC-001", quantity: 1 }], updated_at: ahora },
  { session_id: "S2", customer_id: "CUST-102", items: [{ sku: "ELEC-002", quantity: 1 }], updated_at: hace(10) },
  { session_id: "S3", customer_id: "CUST-103", items: [{ sku: "ELEC-005", quantity: 2 }], updated_at: hace(31) },
  { session_id: "S4", customer_id: "CUST-104", items: [], updated_at: hace(31).toISOString() }
]);
// Esperado: 4 sesiones
printjson(db.cart_sessions.find({}, { _id: 0, session_id: 1, updated_at: 1 }).toArray());

// P5. "Desde su última modificación": cada vez que se modifica el
// carrito se actualiza updated_at, y el conteo de 30 minutos vuelve a
// empezar. $currentDate pone la fecha actual del servidor.
// Se agrega un ítem a S2 y se renueva su updated_at.
titulo("P5 - Modificar S2 renueva su updated_at");
db.cart_sessions.updateOne(
  { session_id: "S2" },
  { $push: { items: { sku: "ELEC-005", quantity: 1 } }, $currentDate: { updated_at: true } }
);
// Esperado: updated_at de S2 = ahora (ya no "hace 10 minutos")
printjson(db.cart_sessions.findOne({ session_id: "S2" }, { _id: 0, session_id: 1, updated_at: 1, items: 1 }));

// P6. Espera a que actúe el TTL
// El proceso que borra los documentos vencidos (TTL monitor) corre en
// segundo plano cada 60 segundos, por eso el borrado no es instantáneo.
// Se consulta cada 10 segundos durante hasta 2 minutos.
// Esperado: en algún momento S3 desaparece y quedan S1, S2 y S4.
titulo("P6 - Esperando al TTL monitor (hasta 2 minutos)...");
let borrado = false;
for (let seg = 0; seg <= 120; seg += 10) {
  const quedan = db.cart_sessions.find({}, { _id: 0, session_id: 1 }).toArray().map(d => d.session_id);
  print("  " + seg + " s -> sesiones: " + JSON.stringify(quedan));
  if (!quedan.includes("S3")) { borrado = true; break; }
  sleep(10000);
}
print(borrado ? "OK: el TTL borró la sesión S3 automáticamente"
              : "Todavía no se borró: volver a consultar en un minuto con db.cart_sessions.find()");

// Esperado: S1, S2 y S4. S4 sigue porque su updated_at es un string,
// no un Date: el índice TTL lo ignora.
titulo("P7 - Estado final de cart_sessions");
printjson(db.cart_sessions.find({}, { _id: 0, session_id: 1, updated_at: 1 }).toArray());
