// =====================================================================
// EJERCICIO 10: Agregación III - Cruce entre colecciones ($lookup)
// 10.4 es un análisis crítico (va en el informe).
// Ejecutar: mongosh ecommerce_db 10_ej10.js
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

// Índice único sobre products.sku: el $lookup busca en products por sku
// una vez por cada ítem. Sin índice, cada búsqueda recorre toda la
// colección products (COLLSCAN); con índice, va directo al producto.
// Además garantiza que no haya dos productos con el mismo sku.
titulo("Índice único sobre products.sku (para el $lookup)");
print(db.products.createIndex({ sku: 1 }, { unique: true, name: "idx_sku_unico" }));

// ---------------------------------------------------------------------
// Pipeline
//   1) $unwind con includeArrayIndex: un documento por ítem, guardando
//      la posición original del ítem para después reconstruir el array
//      en el mismo orden.
//   2) $lookup: para cada ítem busca en products el documento cuyo sku
//      coincide. En el $lookup, desde orders:
//        localField   = "items.sku"  (el campo de la colección actual)
//        foreignField = "sku"        (el campo de la colección products)
//      El resultado se guarda como ARRAY en "producto" (aunque haya uno solo).
//   3) $set: copia category y specs del producto DENTRO del ítem.
//      $first toma el primer (y único) elemento del array "producto".
//   4) $unset: elimina el array auxiliar.
//   5) $sort por orden y posición del ítem, para asegurar el orden.
//   6) $group por _id de la orden: guarda la orden completa ($$ROOT) y
//      vuelve a juntar los ítems enriquecidos en un array ($push).
//   7) $replaceRoot + $mergeObjects: la orden original con su array
//      items reemplazado por el enriquecido -> estructura original.
//   8) $unset de la posición auxiliar y $sort por order_number.
// ---------------------------------------------------------------------
const pipeline = [
  { $unwind: { path: "$items", includeArrayIndex: "posicion_item" } },
  { $lookup: {
      from: "products",
      localField: "items.sku",
      foreignField: "sku",
      as: "producto"
  } },
  { $set: {
      "items.category": { $first: "$producto.category" },
      "items.specs": { $first: "$producto.specs" }
  } },
  { $unset: "producto" },
  { $sort: { _id: 1, posicion_item: 1 } },
  { $group: {
      _id: "$_id",
      orden: { $first: "$$ROOT" },
      items: { $push: "$items" }
  } },
  { $replaceRoot: { newRoot: { $mergeObjects: ["$orden", { items: "$items" }] } } },
  { $unset: "posicion_item" },
  { $sort: { order_number: 1 } }
];

titulo("Ej 10 - Órdenes con cada ítem enriquecido con category y specs");
// Esperado: las 4 órdenes con su estructura original (customer,
// shipping_address, payment, total, status, created_at) y en cada ítem
// dos campos nuevos: category y specs. Por ejemplo, ORD-2026-001:
//   items[0] ELEC-001 -> category "audio",
//                        specs { battery_hours: 30, bluetooth_version: "5.3", anc: true, weight_grams: 250 }
//   items[1] ELEC-005 -> category "accessories",
//                        specs { power_delivery: 100, ports_count: 8, hdmi_support: "4k@60hz" }
printjson(db.orders.aggregate(pipeline).toArray());

// ---------------------------------------------------------------------
// PRUEBAS
// ---------------------------------------------------------------------

// P1. Resumen: categoría de cada ítem por orden
// Esperado:
//   ORD-2026-001 -> [ ELEC-001 audio, ELEC-005 accessories ]
//   ORD-2026-002 -> [ ELEC-002 peripherals ]
//   ORD-2026-003 -> [ ELEC-003 displays ]
//   ORD-2026-004 -> [ ELEC-005 accessories ]
titulo("P1 - Resumen: sku y category de cada ítem");
db.orders.aggregate(pipeline).forEach(o => printjson({
  order_number: o.order_number,
  items: o.items.map(i => i.sku + " -> " + i.category + " | specs: " + Object.keys(i.specs || {}).join(", "))
}));

// P2. La estructura original se conserva
// Esperado: para cada orden, los mismos campos que el documento original
// y la misma cantidad de ítems (2, 1, 1, 1).
titulo("P2 - Campos y cantidad de ítems: original vs enriquecida");
const originales = {};
db.orders.find().forEach(o => { originales[o.order_number] = o; });
db.orders.aggregate(pipeline).forEach(o => {
  const orig = originales[o.order_number];
  printjson({
    order_number: o.order_number,
    mismos_campos: JSON.stringify(Object.keys(orig).sort()) === JSON.stringify(Object.keys(o).sort()),
    items_original: orig.items.length,
    items_enriquecida: o.items.length,
    mismo_orden_de_items: JSON.stringify(orig.items.map(i => i.sku)) === JSON.stringify(o.items.map(i => i.sku))
  });
});

// P3. El pipeline NO modifica la colección: aggregate solo lee
// Esperado: el ítem de la orden guardada sigue sin category ni specs
titulo("P3 - La colección orders no se modificó");
printjson(db.orders.findOne({ order_number: "ORD-2026-001" }, { _id: 0, items: 1 }));

// P4. Variante más eficiente: $lookup sobre el array completo, sin
// $unwind ni $group. Cuando localField es un array, $lookup trae todos
// los productos que coinciden con alguno de sus sku. Después $map
// recorre los ítems y les agrega los datos del producto correspondiente.
// Esperado: el mismo contenido que el Ej 10 (P1 de esta variante igual)
titulo("P4 - Variante sin $unwind/$group ($lookup + $map)");
const variante = [
  { $lookup: { from: "products", localField: "items.sku", foreignField: "sku", as: "productos" } },
  { $set: {
      items: { $map: {
        input: "$items",
        as: "it",
        in: { $let: {
          vars: { p: { $first: { $filter: { input: "$productos", cond: { $eq: ["$$this.sku", "$$it.sku"] } } } } },
          in: { $mergeObjects: ["$$it", { category: "$$p.category", specs: "$$p.specs" }] }
        } }
      } }
  } },
  { $unset: "productos" },
  { $sort: { order_number: 1 } }
];
db.orders.aggregate(variante).forEach(o => printjson({
  order_number: o.order_number,
  items: o.items.map(i => i.sku + " -> " + i.category)
}));

// P5. Costo del $lookup: plan de ejecución del pipeline
// En la etapa $lookup se ve cuántas búsquedas hizo en products y si usó
// el índice idx_sku_unico (indexesUsed). Esperado: indexesUsed con
// idx_sku_unico y totalDocsExamined = 5 (una búsqueda por cada ítem).
titulo("P5 - explain del $lookup (etapa $lookup)");
const exp = db.orders.explain("executionStats").aggregate(pipeline);
const etapaLookup = (exp.stages || []).find(s => s.$lookup);
if (etapaLookup) {
  printjson({
    totalDocsExamined: etapaLookup.totalDocsExamined,
    totalKeysExamined: etapaLookup.totalKeysExamined,
    collectionScans: etapaLookup.collectionScans,
    indexesUsed: etapaLookup.indexesUsed,
    nReturned: etapaLookup.nReturned,
    executionTimeMillisEstimate: etapaLookup.executionTimeMillisEstimate
  });
} else {
  // Si el motor usó SBE, el $lookup queda dentro del plan principal
  print("El $lookup se ejecutó con el motor SBE; plan completo:");
  printjson(exp.queryPlanner ? exp.queryPlanner.winningPlan : exp);
}
