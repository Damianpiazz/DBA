// =====================================================================
// EJERCICIO 2: Proyección
// Mostrar solo order_number, customer.name y el objeto completo
// shipping_address.
// Ejecutar: mongosh ecommerce_db 02_ej02.js
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

// ---------------------------------------------------------------------
// Consulta
//   * El primer parámetro {} = sin filtro (todas las órdenes).
//   * El segundo parámetro es la PROYECCIÓN: 1 = incluir.
//   * _id se incluye siempre por defecto: se excluye con _id: 0.
//   * "customer.name" incluye solo ese campo del subdocumento customer;
//     shipping_address: 1 incluye el subdocumento entero.
//   * No se pueden mezclar inclusiones y exclusiones (salvo _id).
// ---------------------------------------------------------------------
titulo("Ej 2 - Proyección de order_number, customer.name y shipping_address");
// Esperado: 4 documentos, cada uno solo con:
//   { order_number, customer: { name }, shipping_address: { street, city, province, postal_code } }
// Sin _id, sin items, sin payment, sin total, etc.
printjson(
  db.orders.find(
    {},
    { _id: 0, order_number: 1, "customer.name": 1, shipping_address: 1 }
  ).toArray()
);

// ---------------------------------------------------------------------
// PRUEBAS
// ---------------------------------------------------------------------

// P1. Verificar qué campos quedaron en cada documento
// Esperado: 4 veces [ "order_number", "customer", "shipping_address" ]
// y dentro de customer solo [ "name" ]
titulo("P1 - Campos de primer nivel de cada documento proyectado");
db.orders.find({}, { _id: 0, order_number: 1, "customer.name": 1, shipping_address: 1 })
  .forEach(d => printjson({
    order_number: d.order_number,
    campos: Object.keys(d),
    campos_de_customer: Object.keys(d.customer)
  }));

// P2. Variante con aggregate: "aplanar" el nombre del cliente
// Con find, customer.name sale anidado ({ customer: { name: ... } }).
// Con $project en un pipeline se puede renombrar a un campo de primer
// nivel usando "$customer.name" (el $ indica "valor de ese campo").
// Esperado: 4 documentos { order_number, cliente, shipping_address }
titulo("P2 - Variante con $project: nombre del cliente aplanado");
printjson(
  db.orders.aggregate([
    { $project: { _id: 0, order_number: 1, cliente: "$customer.name", shipping_address: 1 } }
  ]).toArray()
);

// P3. Mezclar inclusión y exclusión da error
// Esperado: mensaje de error de MongoDB (Cannot do exclusion on field
// ... in inclusion projection)
titulo("P3 - Error al mezclar inclusión y exclusión (esperado)");
try {
  db.orders.find({}, { order_number: 1, items: 0 }).toArray();
  print("FALLO: no dio error");
} catch (e) {
  print("OK, error esperado: " + e.message);
}
