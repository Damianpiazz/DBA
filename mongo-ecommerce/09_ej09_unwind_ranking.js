// =====================================================================
// EJERCICIO 9: Agregación II - Desanidado de arrays y ranking de ventas
//              ($unwind, $group, $project, $sort)
// Ejecutar: mongosh ecommerce_db 09_ej09.js
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

// ---------------------------------------------------------------------
// Pipeline
//   1) $match: excluye las órdenes "cancelled" y "pending_payment" ($nin).
//      Se pone ANTES del $unwind (aunque la consigna lo enumere después)
//      porque el estado es de la orden, no del ítem: filtrar primero
//      evita desanidar ítems que después se van a descartar, y permite
//      usar un índice sobre status. El resultado es el mismo.
//   2) $unwind: "$items" genera UN documento por cada ítem del array:
//      una orden con 2 ítems se convierte en 2 documentos, cada uno con
//      un solo objeto en items.
//   3) $group por items.sku: suma las cantidades vendidas.
//   4) $project: salida limpia con sku, product_name, total_units_sold.
//   5) $sort: unidades de mayor a menor (y por sku para desempatar).
// ---------------------------------------------------------------------
const pipeline = [
  { $match: { status: { $nin: ["cancelled", "pending_payment"] } } },
  { $unwind: "$items" },
  { $group: {
      _id: "$items.sku",
      product_name: { $first: "$items.name" },
      total_units_sold: { $sum: "$items.quantity" }
  } },
  { $project: { _id: 0, sku: "$_id", product_name: 1, total_units_sold: 1 } },
  { $sort: { total_units_sold: -1, sku: 1 } }
];

titulo("Ej 9 - Ranking de unidades vendidas por producto");
// Esperado: 4 productos
//   ELEC-003 Monitor 27'' 4K IPS            2  (ORD-003)
//   ELEC-005 Hub USB-C 8 en 1               2  (ORD-001; la ORD-004 es pending_payment)
//   ELEC-001 Auriculares Inalámbricos Pro   1  (ORD-001)
//   ELEC-002 Teclado Mecánico Custom        1  (ORD-002)
// ELEC-004 (Mouse) no aparece porque nunca se vendió.
printjson(db.orders.aggregate(pipeline).toArray());

// ---------------------------------------------------------------------
// PRUEBAS
// ---------------------------------------------------------------------

// P1. Qué hace $unwind
// Esperado: 4 documentos a partir de 3 órdenes (ORD-001 tiene 2 ítems
// y aparece 2 veces; ORD-002 y ORD-003 aparecen una vez cada una).
// En cada documento, items ya no es un array sino un solo objeto.
titulo("P1 - Documentos después de $match + $unwind");
printjson(db.orders.aggregate([
  pipeline[0], pipeline[1],
  { $project: { _id: 0, order_number: 1, status: 1, "items.sku": 1, "items.quantity": 1 } }
]).toArray());

// P2. Comparación: sin excluir estados, ELEC-005 suma 3 unidades
// (2 de ORD-001 + 1 de ORD-004, que está pending_payment)
// Esperado: ELEC-005 3, ELEC-003 2, ELEC-001 1, ELEC-002 1
titulo("P2 - Ranking SIN excluir estados (comparación)");
printjson(db.orders.aggregate(pipeline.slice(1)).toArray());

// P3. El orden de las etapas no cambia el resultado (pero sí el costo)
// Mismo pipeline con $match DESPUÉS del $unwind, como lo enumera la consigna.
// Esperado: el mismo resultado que el Ej 9 (4 productos, mismos valores)
titulo("P3 - $unwind antes del $match: mismo resultado");
printjson(db.orders.aggregate([
  pipeline[1], pipeline[0], pipeline[2], pipeline[3], pipeline[4]
]).toArray());

// P4. Total de unidades vendidas (control)
// Esperado: 6 (2 + 2 + 1 + 1)
titulo("P4 - Total de unidades vendidas");
printjson(db.orders.aggregate([
  ...pipeline,
  { $group: { _id: null, unidades: { $sum: "$total_units_sold" } } },
  { $project: { _id: 0, unidades: 1 } }
]).toArray());
