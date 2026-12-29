// =====================================================================
// EJERCICIO 11: Agregación IV - Procesamiento multifacético ($facet)
// Ejecutar: mongosh ecommerce_db 11_ej11.js
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

// ---------------------------------------------------------------------
// $facet recibe UNA SOLA VEZ los documentos de products y los procesa
// en varios sub-pipelines independientes. Devuelve UN documento con un
// campo (array) por cada faceta. Así se calculan dos reportes distintos
// leyendo la colección una sola vez.
//   a) by_category: cantidad de productos y precio promedio por
//      categoría, ordenado por cantidad descendente (y por nombre de
//      categoría para desempatar).
//   b) stock_status: cantidad de productos y stock total por estado.
// ---------------------------------------------------------------------
const pipeline = [
  { $facet: {
      by_category: [
        { $group: {
            _id: "$category",
            cantidad_productos: { $sum: 1 },
            precio_promedio: { $avg: "$price" }
        } },
        { $project: {
            _id: 0,
            category: "$_id",
            cantidad_productos: 1,
            precio_promedio: { $round: ["$precio_promedio", 2] }
        } },
        { $sort: { cantidad_productos: -1, category: 1 } }
      ],
      stock_status: [
        { $group: {
            _id: "$status",
            cantidad_productos: { $sum: 1 },
            stock_total: { $sum: "$stock" }
        } },
        { $project: { _id: 0, status: "$_id", cantidad_productos: 1, stock_total: 1 } },
        { $sort: { cantidad_productos: -1, status: 1 } }
      ]
  } }
];

titulo("Ej 11 - $facet: by_category y stock_status en una sola pasada");
// Esperado: UN documento con dos arrays:
//   by_category:
//     peripherals  2 productos, precio promedio 124.7  ((189.5 + 59.9) / 2)
//     accessories  1 producto,  45
//     audio        1 producto,  149.99
//     displays     1 producto,  399
//   stock_status:
//     active        4 productos, stock total 125 (45 + 12 + 8 + 60)
//     out_of_stock  1 producto,  stock total 0   (el mouse)
printjson(db.products.aggregate(pipeline).toArray());

// ---------------------------------------------------------------------
// PRUEBAS
// ---------------------------------------------------------------------

// P1. $facet devuelve un solo documento
// Esperado: 1 documento, con los campos [ "by_category", "stock_status" ]
titulo("P1 - Cantidad de documentos y campos devueltos por $facet");
const res = db.products.aggregate(pipeline).toArray();
printjson({ documentos: res.length, campos: Object.keys(res[0]) });

// P2. Las facetas son independientes: cada una se puede correr sola
// Esperado: los mismos resultados que dentro del $facet
titulo("P2 - Faceta by_category ejecutada por separado");
printjson(db.products.aggregate(pipeline[0].$facet.by_category).toArray());
titulo("P2 - Faceta stock_status ejecutada por separado");
printjson(db.products.aggregate(pipeline[0].$facet.stock_status).toArray());

// P3. Control de totales: las dos facetas cubren los 5 productos
// Esperado: 5 y 5, y stock total 125
titulo("P3 - Control: suma de productos en cada faceta");
printjson({
  productos_en_by_category: res[0].by_category.reduce((a, c) => a + c.cantidad_productos, 0),
  productos_en_stock_status: res[0].stock_status.reduce((a, c) => a + c.cantidad_productos, 0),
  stock_total_general: res[0].stock_status.reduce((a, c) => a + c.stock_total, 0),
  total_productos_coleccion: db.products.countDocuments()
});

// P4. Un $match antes del $facet filtra la entrada de TODAS las facetas
// Esperado: queda afuera el mouse (stock 0). by_category: peripherals
// pasa a 1 producto (solo el teclado, 189.5) y stock_status muestra solo
// "active" (4 productos, 125 unidades)
titulo("P4 - $match previo (solo productos con stock): afecta a todas las facetas");
printjson(db.products.aggregate([{ $match: { stock: { $gt: 0 } } }, ...pipeline]).toArray());
