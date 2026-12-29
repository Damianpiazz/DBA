// =====================================================================
// EJERCICIO 3: Consultas avanzadas sobre arrays ($all y $elemMatch)
//              + plan de ejecución con explain("executionStats")
//
// NOTA: en el enunciado, el Ejercicio 3 no tiene el punto 1 (empieza en
// el 2) y los puntos 2 a 4 tratan sobre explain e índices; además no
// aparecen los ejercicios 4 y 5. Se interpretó así:
//   PARTE A -> lo que indica el título: $all y $elemMatch
//   PARTE B -> puntos 2, 3 y 4: consulta por cliente ordenada,
//              explain("executionStats"), índice y comparación con COLLSCAN
// Ejecutar: mongosh ecommerce_db 03_ej03.js
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }
function skus(cursor) { return cursor.toArray().map(d => d.sku); }
function ordenes(cursor) { return cursor.toArray().map(d => d.order_number); }

// =====================================================================
// PARTE A: $all y $elemMatch
// =====================================================================

// ---------------------------------------------------------------------
// A1. $all: el array debe contener TODOS los valores indicados,
//     en cualquier orden y sin importar qué otros valores tenga.
// ---------------------------------------------------------------------
titulo("A1 - $all: productos con tags 'peripherals' Y 'office'");
// Esperado: [ "ELEC-004" ] (el mouse es el único con los dos tags)
printjson(skus(db.products.find({ tags: { $all: ["peripherals", "office"] } })));

// Comparación con $in: alcanza con que tenga ALGUNO de los valores
titulo("A1 - $in (comparación): tags 'peripherals' O 'office'");
// Esperado: [ "ELEC-002", "ELEC-003", "ELEC-004" ]
printjson(skus(db.products.find({ tags: { $in: ["peripherals", "office"] } })));

// Comparación con igualdad exacta del array: exige el array idéntico
// (mismos elementos, misma cantidad, mismo orden)
titulo("A1 - Igualdad exacta del array (comparación)");
// Esperado: [] (ningún producto tiene exactamente ["peripherals", "office"])
printjson(skus(db.products.find({ tags: ["peripherals", "office"] })));
// Esperado: [ "ELEC-004" ] (este sí es el array exacto del mouse)
printjson(skus(db.products.find({ tags: ["ergonomics", "peripherals", "office"] })));

// ---------------------------------------------------------------------
// A2. $elemMatch: TODAS las condiciones tienen que cumplirse en el
//     MISMO elemento del array.
//     Sin $elemMatch, con notación de punto, cada condición se evalúa
//     por separado y puede cumplirla un elemento distinto.
// ---------------------------------------------------------------------
titulo("A2 - Notación de punto: reviews.user = dev_user Y reviews.rating = 4");
// Esperado: [ "ELEC-001", "ELEC-005" ]
// ELEC-001 es un FALSO POSITIVO: dev_user le puso 5, y el 4 se lo puso
// otro usuario (audiophile99). Cada condición la cumplió una review distinta.
printjson(skus(db.products.find({ "reviews.user": "dev_user", "reviews.rating": 4 })));

titulo("A2 - $elemMatch: una MISMA review de dev_user con rating 4");
// Esperado: [ "ELEC-005" ] (la única review de dev_user con rating 4)
printjson(skus(db.products.find({ reviews: { $elemMatch: { user: "dev_user", rating: 4 } } })));

// Mismo análisis sobre los ítems de las órdenes
titulo("A2 - Notación de punto: items.sku = ELEC-001 Y items.quantity = 2");
// Esperado: [ "ORD-2026-001" ] -> falso positivo: ELEC-001 tiene quantity 1;
// el quantity 2 es del otro ítem (ELEC-005)
printjson(ordenes(db.orders.find({ "items.sku": "ELEC-001", "items.quantity": 2 })));

titulo("A2 - $elemMatch: un MISMO ítem ELEC-001 con quantity 2");
// Esperado: [] (no hay ninguna orden con 2 unidades de ELEC-001)
printjson(ordenes(db.orders.find({ items: { $elemMatch: { sku: "ELEC-001", quantity: 2 } } })));

// $elemMatch con rango sobre un mismo elemento
titulo("A2 - $elemMatch con rango: reviews con rating entre 4 y 5 de dev_user");
// Esperado: [ "ELEC-001", "ELEC-005" ] (dev_user puso 5 y 4 respectivamente)
printjson(skus(db.products.find({
  reviews: { $elemMatch: { user: "dev_user", rating: { $gte: 4, $lte: 5 } } }
})));

// $all combinado con $elemMatch: dos condiciones sobre elementos distintos
titulo("A3 - $all + $elemMatch: una review de 5 Y otra de 4 en el mismo producto");
// Esperado: [ "ELEC-001" ] (tiene una review de 5 y otra de 4)
printjson(skus(db.products.find({
  reviews: { $all: [ { $elemMatch: { rating: 5 } }, { $elemMatch: { rating: 4 } } ] }
})));


// =====================================================================
// PARTE B: consulta por cliente ordenada + explain("executionStats")
// =====================================================================

// Función auxiliar: resume las métricas pedidas de un explain.
// Recorre el árbol del plan ganador (inputStage / inputStages) y junta
// los nombres de las etapas. Soporta los dos formatos de explain
// (motor clásico y SBE, que anida el plan en winningPlan.queryPlan).
function etapas(nodo) {
  if (!nodo) return [];
  let lista = [nodo.stage];
  if (nodo.inputStage) lista = lista.concat(etapas(nodo.inputStage));
  if (nodo.inputStages) nodo.inputStages.forEach(n => { lista = lista.concat(etapas(n)); });
  return lista;
}
function resumenExplain(exp) {
  const wp = exp.queryPlanner.winningPlan.queryPlan || exp.queryPlanner.winningPlan;
  const lista = etapas(wp);
  const es = exp.executionStats;
  return {
    "a) winningPlan.stage": wp.stage,
    "   etapas del plan (de arriba hacia abajo)": lista,
    "   indice usado": wp.inputStage && wp.inputStage.indexName
                        ? wp.inputStage.indexName
                        : (lista.includes("IXSCAN") ? "(ver IXSCAN en el plan)" : "ninguno"),
    "b) totalDocsExamined": es.totalDocsExamined,
    "   totalKeysExamined": es.totalKeysExamined,
    "   nReturned": es.nReturned,
    "c) ordenamiento en memoria (etapa SORT)": lista.includes("SORT"),
    "   executionTimeMillis": es.executionTimeMillis
  };
}

const filtro = { "customer.customer_id": "CUST-101" };
const orden = { created_at: -1 };

// Se borran índices previos (por si se corre el script más de una vez)
db.orders.dropIndexes();

// ---------------------------------------------------------------------
// B2. Consulta: órdenes de CUST-101, de la más nueva a la más vieja
// ---------------------------------------------------------------------
titulo("B2 - Órdenes de CUST-101 ordenadas por created_at descendente");
// Esperado: 2 órdenes en este orden:
//   ORD-2026-003 (2026-02-15)  ->  ORD-2026-001 (2026-02-01)
printjson(
  db.orders.find(filtro, { _id: 0, order_number: 1, created_at: 1, total: 1 })
    .sort(orden).toArray()
);

// ---------------------------------------------------------------------
// B3. explain("executionStats") SIN índice
// Esperado:
//   a) winningPlan.stage = SORT, con COLLSCAN debajo
//   b) totalDocsExamined = 4 (recorre TODA la colección), nReturned = 2
//   c) ordenamiento en memoria: true (hay una etapa SORT)
// ---------------------------------------------------------------------
titulo("B3 - explain SIN índice: resumen de métricas");
const expSinIndice = db.orders.find(filtro).sort(orden).explain("executionStats");
printjson(resumenExplain(expSinIndice));

titulo("B3 - explain SIN índice: plan ganador completo (para la captura)");
printjson(expSinIndice.queryPlanner.winningPlan);

// ---------------------------------------------------------------------
// Índice compuesto: primero el campo de IGUALDAD (customer_id) y después
// el de ORDENAMIENTO (created_at, descendente). Regla ESR:
// Equality -> Sort -> Range.
// ---------------------------------------------------------------------
titulo("Creación del índice compuesto { customer.customer_id: 1, created_at: -1 }");
print(db.orders.createIndex(
  { "customer.customer_id": 1, created_at: -1 },
  { name: "idx_cliente_fecha" }
));

// ---------------------------------------------------------------------
// B3. explain("executionStats") CON índice
// Esperado:
//   a) winningPlan.stage = FETCH, con IXSCAN (idx_cliente_fecha) debajo
//   b) totalKeysExamined = 2, totalDocsExamined = 2, nReturned = 2
//      -> examina solo lo que devuelve (relación 1:1, ideal)
//   c) ordenamiento en memoria: false (NO hay etapa SORT: el índice ya
//      entrega las órdenes de CUST-101 ordenadas por fecha descendente)
// ---------------------------------------------------------------------
titulo("B3 - explain CON índice: resumen de métricas");
const expConIndice = db.orders.find(filtro).sort(orden).explain("executionStats");
printjson(resumenExplain(expConIndice));

titulo("B3 - explain CON índice: plan ganador completo (para la captura)");
printjson(expConIndice.queryPlanner.winningPlan);

// ---------------------------------------------------------------------
// B4. Contraste práctico con un escaneo secuencial completo (COLLSCAN)
// hint({ $natural: 1 }) obliga a MongoDB a ignorar los índices y
// recorrer la colección completa, aunque exista el índice.
// Esperado: COLLSCAN + SORT, totalDocsExamined = 4, nReturned = 2,
// ordenamiento en memoria: true (igual que sin índice)
// ---------------------------------------------------------------------
titulo("B4 - Forzando COLLSCAN con hint({ $natural: 1 })");
const expCollscan = db.orders.find(filtro).sort(orden).hint({ $natural: 1 }).explain("executionStats");
printjson(resumenExplain(expCollscan));

// Tabla comparativa
titulo("B4 - Comparación IXSCAN vs COLLSCAN");
// Esperado:
//   con_indice:   docsExamined 2, keysExamined 2, nReturned 2, SORT false
//   collscan:     docsExamined 4, keysExamined 0, nReturned 2, SORT true
function fila(exp) {
  const r = resumenExplain(exp);
  return { stage: r["a) winningPlan.stage"], docsExamined: r["b) totalDocsExamined"],
           keysExamined: r["   totalKeysExamined"], nReturned: r["   nReturned"],
           sortEnMemoria: r["c) ordenamiento en memoria (etapa SORT)"] };
}
printjson({ con_indice: fila(expConIndice), collscan_forzado: fila(expCollscan) });
// Con 4 documentos los tiempos son ~0 ms en ambos casos. La diferencia
// está en las métricas: con COLLSCAN el trabajo crece con el tamaño de
// la colección (lee todos los documentos y ordena en memoria); con
// IXSCAN crece solo con la cantidad de órdenes de ese cliente.

// El índice queda creado (se usa también en el informe).
titulo("Índices de orders");
printjson(db.orders.getIndexes());
