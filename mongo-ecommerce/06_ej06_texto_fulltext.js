// =====================================================================
// EJERCICIO 6: Índices de texto y búsqueda full-text
// Ejecutar: mongosh ecommerce_db 06_ej06.js
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

// Se borra el índice de texto previo (por si se corre más de una vez).
// Una colección puede tener UN SOLO índice de texto; no se toca _id_.
try { db.products.dropIndex("idx_texto_productos"); } catch (e) {}

// ---------------------------------------------------------------------
// 6.1 Índice de texto sobre name y tags
// Un índice "text" separa cada cadena en palabras (tokens), descarta las
// palabras vacías ("stop words") y guarda la raíz de cada palabra
// (stemming), según el idioma (por defecto inglés). En los arrays de
// strings (tags), indexa cada elemento.
// ---------------------------------------------------------------------
titulo("6.1 - Creación del índice de texto sobre name y tags");
print(db.products.createIndex(
  { name: "text", tags: "text" },
  { name: "idx_texto_productos" }
));

// Esperado: el índice idx_texto_productos con key { _fts: "text", _ftsx: 1 }
// y weights { name: 1, tags: 1 }
printjson(db.products.getIndexes().filter(i => i.name === "idx_texto_productos"));

// ---------------------------------------------------------------------
// 6.2 y 6.3 Búsqueda de "wireless" con puntaje de relevancia
//   * $text: { $search: "..." } usa el índice de texto.
//   * { score: { $meta: "textScore" } } proyecta el puntaje que calcula
//     el motor según cuántas veces aparece el término y en qué campos.
//   * .sort({ score: { $meta: "textScore" } }) ordena de mayor a menor.
// ---------------------------------------------------------------------
titulo("6.2/6.3 - Búsqueda de 'wireless' ordenada por relevancia");
// Esperado: [] (CERO resultados).
// "wireless" no aparece en name ni en tags de ningún producto: solo está
// dentro de specs (ELEC-002 en specs.connection y ELEC-004 como campo
// specs.wireless: true), y specs no forma parte del índice. Además, el
// nombre del auricular está en castellano ("Inalámbricos").
printjson(
  db.products.find(
    { $text: { $search: "wireless" } },
    { _id: 0, sku: 1, name: 1, tags: 1, score: { $meta: "textScore" } }
  ).sort({ score: { $meta: "textScore" } }).toArray()
);

// ---------------------------------------------------------------------
// PRUEBAS
// ---------------------------------------------------------------------

// P1. Búsqueda con varios términos para ver el ordenamiento por score
// Varios términos separados por espacio se combinan con OR.
// Esperado: 3 productos. ELEC-004 primero (el puntaje más alto, porque
// tiene los DOS términos: tags peripherals y office). Después ELEC-002
// (peripherals) y ELEC-003 (office), con un puntaje menor.
titulo("P1 - Búsqueda 'office peripherals' ordenada por score");
printjson(
  db.products.find(
    { $text: { $search: "office peripherals" } },
    { _id: 0, sku: 1, name: 1, tags: 1, score: { $meta: "textScore" } }
  ).sort({ score: { $meta: "textScore" } }).toArray()
);

// P2. Stemming: la búsqueda encuentra variantes de la misma raíz
// "monitors" (plural) encuentra el tag "monitor".
// Esperado: [ ELEC-003 ]
titulo("P2 - Stemming: 'monitors' encuentra el tag 'monitor'");
printjson(
  db.products.find(
    { $text: { $search: "monitors" } },
    { _id: 0, sku: 1, name: 1, score: { $meta: "textScore" } }
  ).sort({ score: { $meta: "textScore" } }).toArray()
);

// P3. Frase exacta entre comillas
// Esperado: [ ELEC-003 ] (el nombre "Monitor 27'' 4K IPS" contiene "4K IPS")
titulo("P3 - Frase exacta \"4K IPS\"");
printjson(
  db.products.find(
    { $text: { $search: "\"4K IPS\"" } },
    { _id: 0, sku: 1, name: 1, score: { $meta: "textScore" } }
  ).toArray()
);

// P4. El plan de ejecución usa el índice de texto (etapa TEXT_MATCH /
// TEXT_OR / IXSCAN sobre idx_texto_productos), no un COLLSCAN.
titulo("P4 - explain de la búsqueda 'office peripherals'");
const exp = db.products.find({ $text: { $search: "office peripherals" } }).explain("executionStats");
printjson({
  winningPlan: exp.queryPlanner.winningPlan,
  nReturned: exp.executionStats.nReturned,
  totalDocsExamined: exp.executionStats.totalDocsExamined
});

// P5. ¿Cómo encontrar "wireless"? Índice de texto comodín ($**)
// Indexa TODOS los campos de tipo string del documento, incluidos los
// de specs. Como solo puede haber un índice de texto, se reemplaza el
// anterior temporalmente.
// Esperado: [ ELEC-002 ] (specs.connection: ["usb-c", "wireless"]).
// ELEC-004 NO aparece: su specs.wireless es un booleano (true), no un
// texto, y el índice de texto solo indexa strings.
titulo("P5 - Índice de texto comodín ($**): ahora 'wireless' sí aparece");
db.products.dropIndex("idx_texto_productos");
db.products.createIndex({ "$**": "text" }, { name: "idx_texto_comodin" });
printjson(
  db.products.find(
    { $text: { $search: "wireless" } },
    { _id: 0, sku: 1, name: 1, "specs.connection": 1, score: { $meta: "textScore" } }
  ).sort({ score: { $meta: "textScore" } }).toArray()
);

// Se restaura el índice pedido por la consigna (name + tags)
db.products.dropIndex("idx_texto_comodin");
db.products.createIndex({ name: "text", tags: "text" }, { name: "idx_texto_productos" });

titulo("Índices finales de products");
// Esperado: _id_ e idx_texto_productos
printjson(db.products.getIndexes().map(i => i.name));
