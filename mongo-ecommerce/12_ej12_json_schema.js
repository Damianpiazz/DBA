// =====================================================================
// EJERCICIO 12: Gobernanza e integridad con $jsonSchema
// Ejecutar: mongosh ecommerce_db 12_ej12.js
// (conviene correrlo al final: deja activo el validador sobre products)
// =====================================================================

function titulo(t) { print("\n" + "=".repeat(70) + "\n" + t + "\n" + "=".repeat(70)); }

// ---------------------------------------------------------------------
// 12.1 y 12.2 Regla de validación con collMod + $jsonSchema
//   required          -> campos obligatorios
//   bsonType          -> tipo BSON exigido
//   pattern           -> expresión regular que debe cumplir el string
//   minimum + exclusiveMinimum: true -> estrictamente mayor que el mínimo
//   enum              -> lista cerrada de valores permitidos
//   validationLevel "strict" -> se valida en TODAS las inserciones y
//                       actualizaciones (no solo en documentos que ya
//                       eran válidos, que es lo que hace "moderate")
//   validationAction "error" -> se RECHAZA la operación (con "warn"
//                       solo se registraría una advertencia en el log)
// ---------------------------------------------------------------------
const esquema = {
  $jsonSchema: {
    bsonType: "object",
    title: "Validación del catálogo de productos",
    required: ["sku", "name", "price", "stock", "status"],
    properties: {
      sku: {
        bsonType: "string",
        pattern: "^[A-Z]{4}-[0-9]{3}$",
        description: "string obligatorio: 4 letras mayúsculas, guion y 3 números (ej: ELEC-001)"
      },
      name: {
        bsonType: "string",
        description: "string obligatorio"
      },
      price: {
        bsonType: ["double", "decimal"],
        minimum: 0,
        exclusiveMinimum: true,
        description: "número double o decimal obligatorio, estrictamente mayor a 0"
      },
      stock: {
        bsonType: "int",
        minimum: 0,
        description: "entero (int) obligatorio, mayor o igual a 0"
      },
      status: {
        enum: ["active", "out_of_stock", "discontinued"],
        description: "obligatorio: active, out_of_stock o discontinued"
      }
    }
  }
};

titulo("12.1 - Aplicación del validador con collMod");
// Esperado: { ok: 1 }
printjson(db.runCommand({
  collMod: "products",
  validator: esquema,
  validationLevel: "strict",
  validationAction: "error"
}));

// Verificación: la regla quedó guardada en las opciones de la colección
// Esperado: validator con el $jsonSchema, validationLevel "strict" y
// validationAction "error"
titulo("12.2 - Opciones de la colección products");
const info = db.getCollectionInfos({ name: "products" })[0].options;
printjson({ validationLevel: info.validationLevel, validationAction: info.validationAction,
            campos_obligatorios: info.validator.$jsonSchema.required });

// ---------------------------------------------------------------------
// 12.3 Inserción deliberadamente errónea
// El documento viola a propósito:
//   sku    "elec-6"  -> no cumple el regex (minúsculas y 1 solo número)
//   name   12345     -> es un número, no un string
//   price  -10.5     -> no es mayor a 0
//   stock  3.5       -> es double, no int
//   status "deleted" -> no está en el enum
// Esperado: error "Document failed validation" (código 121) con
// errInfo.details.schemaRulesNotSatisfied detallando cada regla violada:
// una entrada "properties" con propertiesNotSatisfied para sku
// (pattern), name (bsonType), price (minimum), stock (bsonType) y
// status (enum).
// ---------------------------------------------------------------------
titulo("12.3 - Inserción errónea: mensaje de error completo (para la captura)");
try {
  db.products.insertOne({
    sku: "elec-6",
    name: 12345,
    price: -10.5,
    stock: 3.5,
    status: "deleted",
    category: "test"
  });
  print("FALLO: el documento se insertó");
} catch (e) {
  print("Código: " + e.code + " | Mensaje: " + e.message);
  printjson(e.errInfo);
}

// ---------------------------------------------------------------------
// PRUEBAS ADICIONALES
// ---------------------------------------------------------------------
function probar(descripcion, doc) {
  try {
    db.products.insertOne(doc);
    print("ACEPTADO  | " + descripcion);
  } catch (e) {
    const det = e.errInfo && e.errInfo.details ? e.errInfo.details.schemaRulesNotSatisfied : null;
    print("RECHAZADO | " + descripcion + " | regla: " +
          (det ? JSON.stringify(det.map(r => r.operatorName +
             (r.propertiesNotSatisfied ? ":" + r.propertiesNotSatisfied.map(p => p.propertyName).join(",") : "") +
             (r.missingProperties ? ":" + r.missingProperties.join(",") : ""))) : e.message));
  }
}

titulo("P1 - Casos individuales (una sola regla violada por caso)");
// Esperado: los casos 1 a 8 RECHAZADOS (cada uno indica la regla violada)
// y los casos 9 y 10 ACEPTADOS.
probar("1. falta el campo price (required)",
  { sku: "TEST-001", name: "Sin precio", stock: 1, status: "active" });
probar("2. sku con 3 letras (pattern)",
  { sku: "TES-001", name: "Sku corto", price: 10.5, stock: 1, status: "active" });
probar("3. sku en minúsculas (pattern)",
  { sku: "test-001", name: "Sku minúsculas", price: 10.5, stock: 1, status: "active" });
// (se usa NumberDecimal("0"): en mongosh un 0 o 0.0 "suelto" se guarda
// como int y fallaría por el tipo, no por el mínimo)
probar("4. price = 0 (exclusiveMinimum: debe ser > 0)",
  { sku: "TEST-002", name: "Precio cero", price: NumberDecimal("0"), stock: 1, status: "active" });
probar("5. price como texto (bsonType)",
  { sku: "TEST-003", name: "Precio texto", price: "10.5", stock: 1, status: "active" });
probar("6. stock negativo (minimum 0)",
  { sku: "TEST-004", name: "Stock negativo", price: 10.5, stock: -1, status: "active" });
probar("7. status fuera del enum",
  { sku: "TEST-005", name: "Estado inválido", price: 10.5, stock: 1, status: "sold" });
probar("8. price entero 100 (en mongosh 100 se guarda como int, no double)",
  { sku: "TEST-006", name: "Precio entero", price: 100, stock: 1, status: "active" });
probar("9. price 100 como Decimal128 (válido)",
  { sku: "TEST-007", name: "Precio decimal", price: NumberDecimal("100.00"), stock: 1, status: "active" });
probar("10. documento correcto, stock 0 y status discontinued (válido)",
  { sku: "TEST-008", name: "Producto válido", price: 19.99, stock: 0, status: "discontinued" });

// P2. La validación también se aplica a las actualizaciones (strict)
// Esperado: RECHAZADO (stock pasaría a -5)
titulo("P2 - Actualización que viola el esquema");
try {
  db.products.updateOne({ sku: "ELEC-001" }, { $set: { stock: -5 } });
  print("FALLO: la actualización se aplicó");
} catch (e) {
  print("RECHAZADO | " + e.message);
}
// Esperado: stock de ELEC-001 sigue en 45
printjson(db.products.findOne({ sku: "ELEC-001" }, { _id: 0, sku: 1, stock: 1 }));

// Limpieza: se borran los productos de prueba que se aceptaron
// Esperado: deletedCount 2 (TEST-007 y TEST-008)
titulo("Limpieza de los productos de prueba");
printjson(db.products.deleteMany({ sku: /^TEST-/ }));
// Esperado: 5 (el catálogo original)
print("Productos en el catálogo: " + db.products.countDocuments());
