// =====================================================================
// EJERCICIO 1: Filtro sobre subdocumentos (notación de punto)
// Órdenes con envío a la provincia de "Buenos Aires", pagadas con
// "credit_card" y financiadas en más de 1 cuota.
// Ejecutar: mongosh ecommerce_db 01_ej01.js
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

// ---------------------------------------------------------------------
// Consulta
//   * "shipping_address.province" y "payment.method" usan NOTACIÓN DE
//     PUNTO para entrar a un campo de un subdocumento embebido.
//   * Varias condiciones en el mismo filtro = AND implícito.
//   * $gt: 1 = "mayor que 1" (más de una cuota).
// ---------------------------------------------------------------------
titulo("Ej 1 - Órdenes Buenos Aires + credit_card + más de 1 cuota");
// Esperado: 2 órdenes
//   ORD-2026-001 (La Plata, credit_card, 3 cuotas)
//   ORD-2026-003 (La Plata, credit_card, 6 cuotas)
// Quedan afuera:
//   ORD-2026-002 -> Buenos Aires pero pagó con transfer
//   ORD-2026-004 -> Córdoba, y además 1 sola cuota
printjson(
  db.orders.find({
    "shipping_address.province": "Buenos Aires",
    "payment.method": "credit_card",
    "payment.installments": { $gt: 1 }
  }).toArray()
);

// ---------------------------------------------------------------------
// PRUEBAS
// ---------------------------------------------------------------------

// P1. Resumen para verificar más fácil
// Esperado: ORD-2026-001 (3 cuotas) y ORD-2026-003 (6 cuotas)
titulo("P1 - Resumen de las órdenes encontradas");
printjson(
  db.orders.find(
    { "shipping_address.province": "Buenos Aires",
      "payment.method": "credit_card",
      "payment.installments": { $gt: 1 } },
    { _id: 0, order_number: 1, "shipping_address.city": 1,
      "payment.method": 1, "payment.installments": 1 }
  ).toArray()
);

// P2. La misma consulta con $and explícito da el mismo resultado
// Esperado: 2
titulo("P2 - Con $and explícito (mismo resultado)");
print(db.orders.countDocuments({
  $and: [
    { "shipping_address.province": "Buenos Aires" },
    { "payment.method": "credit_card" },
    { "payment.installments": { $gt: 1 } }
  ]
}));

// P3. Error frecuente: comparar el subdocumento COMPLETO
// { shipping_address: { province: "Buenos Aires" } } exige que el
// subdocumento sea EXACTAMENTE { province: "Buenos Aires" } (mismos
// campos y mismo orden). Como las direcciones tienen street, city, etc.,
// no coincide ninguna. Por eso se usa notación de punto.
// Esperado: 0
titulo("P3 - Igualdad de subdocumento completo (error frecuente)");
print(db.orders.countDocuments({ shipping_address: { province: "Buenos Aires" } }));

// P4. Cada condición por separado, para entender el resultado
// Esperado: Buenos Aires 3 | credit_card 3 | más de 1 cuota 2
titulo("P4 - Cantidad de órdenes que cumple cada condición por separado");
printjson({
  provincia_buenos_aires: db.orders.countDocuments({ "shipping_address.province": "Buenos Aires" }),
  pago_credit_card: db.orders.countDocuments({ "payment.method": "credit_card" }),
  mas_de_una_cuota: db.orders.countDocuments({ "payment.installments": { $gt: 1 } })
});
