// =====================================================================
// Ecommerce - MongoDB
// 00_verificacion.js: comprueba que la carga con mongoimport fue correcta
// Ejecutar: mongosh ecommerce_db 00_verificacion.js
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

titulo("Base de datos actual");
// Esperado: ecommerce_db
print(db.getName());

titulo("Colecciones");
// Esperado: orders y products
printjson(db.getCollectionNames().sort());

titulo("Cantidad de documentos");
// Esperado: products 5, orders 4
printjson({
  products: db.products.countDocuments(),
  orders: db.orders.countDocuments()
});

titulo("Tipos de datos importados");
// mongoimport convierte {"$date": "..."} en un tipo Date real de BSON y
// los números con decimales (149.99, 45.0) en double; los enteros en int.
// Esto importa para el Ej. 12 ($jsonSchema) y para el TTL del Ej. 7.
// Esperado: 5 precios double, 5 stocks int, 5 reviews con fecha Date
// (son las 5 reviews de los 4 productos que tienen), 4 created_at Date.
printjson({
  precios_double: db.products.countDocuments({ price: { $type: "double" } }),
  stock_int: db.products.countDocuments({ stock: { $type: "int" } }),
  reviews_con_fecha_date: db.products.aggregate([
    { $unwind: "$reviews" },
    { $match: { "reviews.date": { $type: "date" } } },
    { $count: "n" }
  ]).toArray()[0].n,
  ordenes_created_at_date: db.orders.countDocuments({ created_at: { $type: "date" } })
});

titulo("Un documento de cada colección");
printjson(db.products.findOne({ sku: "ELEC-001" }));
printjson(db.orders.findOne({ order_number: "ORD-2026-001" }));
