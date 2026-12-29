// =====================================================================
// EJERCICIO 8: Agregación I - Métricas de ventas ($match, $group, $sort)
// Ejecutar: mongosh ecommerce_db 08_ej08.js
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

// ---------------------------------------------------------------------
// Pipeline de agregación: una secuencia de etapas; cada una recibe los
// documentos que devuelve la anterior.
//   1) $match: deja solo las órdenes completadas (shipped o delivered).
//      Va PRIMERO para que las etapas siguientes procesen menos
//      documentos y para poder aprovechar un índice.
//   2) $group: agrupa por cliente. _id es la clave de agrupamiento y el
//      resto de los campos son acumuladores:
//        $first -> nombre del cliente (es el mismo en todas sus órdenes)
//        $sum: 1 -> cuenta las órdenes
//        $sum: "$total" -> suma la facturación
//        $avg: "$total" -> ticket promedio
//   3) $project: redondea y renombra para una salida prolija.
//   4) $sort: facturación total descendente.
// ---------------------------------------------------------------------
const pipeline = [
  { $match: { status: { $in: ["shipped", "delivered"] } } },
  { $group: {
      _id: "$customer.customer_id",
      nombre_cliente: { $first: "$customer.name" },
      cantidad_ordenes: { $sum: 1 },
      facturacion_total: { $sum: "$total" },
      ticket_promedio: { $avg: "$total" }
  } },
  { $project: {
      _id: 0,
      customer_id: "$_id",
      nombre_cliente: 1,
      cantidad_ordenes: 1,
      facturacion_total: { $round: ["$facturacion_total", 2] },
      ticket_promedio: { $round: ["$ticket_promedio", 2] }
  } },
  { $sort: { facturacion_total: -1 } }
];

titulo("Ej 8 - Facturación por cliente (órdenes shipped o delivered)");
// Esperado: 2 clientes
//   1° CUST-101 Esteban Morales: 1 orden, facturación 239.99, ticket 239.99
//   2° CUST-102 Mariana Costa:   1 orden, facturación 189.5,  ticket 189.5
// Esteban tiene otra orden (ORD-2026-003, 798) pero está "processing",
// y Lucía Bianchi (CUST-103) solo tiene una "pending_payment": las dos
// quedan afuera por el $match.
printjson(db.orders.aggregate(pipeline).toArray());

// ---------------------------------------------------------------------
// PRUEBAS
// ---------------------------------------------------------------------

// P1. Qué órdenes pasan el $match
// Esperado: ORD-2026-001 (shipped) y ORD-2026-002 (delivered)
titulo("P1 - Resultado de la etapa $match sola");
printjson(db.orders.aggregate([
  pipeline[0],
  { $project: { _id: 0, order_number: 1, status: 1, "customer.customer_id": 1, total: 1 } }
]).toArray());

// P2. Estados de todas las órdenes, para ver qué se excluye
// Esperado: shipped 1, delivered 1, processing 1, pending_payment 1
titulo("P2 - Cantidad de órdenes por estado");
printjson(db.orders.aggregate([
  { $group: { _id: "$status", cantidad: { $sum: 1 } } },
  { $sort: { _id: 1 } }
]).toArray());

// P3. Comparación: sin el $match, Esteban suma sus dos órdenes
// Esperado: CUST-101 2 órdenes, 1037.99 (239.99 + 798), ticket ≈ 519
// (518.995 redondeado a 2 decimales)
//           CUST-102 1 orden, 189.5 | CUST-103 1 orden, 45
titulo("P3 - Mismo agrupamiento SIN filtrar por estado (comparación)");
printjson(db.orders.aggregate(pipeline.slice(1)).toArray());

// P4. Verificación del total general de las órdenes completadas
// Esperado: 429.49 (239.99 + 189.5)
titulo("P4 - Facturación total de las órdenes completadas");
printjson(db.orders.aggregate([
  pipeline[0],
  { $group: { _id: null, total: { $sum: "$total" } } },
  { $project: { _id: 0, total: { $round: ["$total", 2] } } }
]).toArray());
