# Bases de Datos NoSQL Documentales - Ecommerce

MongoDB: consultas sobre subdocumentos y arrays (`$all`, `$elemMatch`), proyecciones, índices (compuesto, texto, multikey, TTL), plan de ejecución con `explain("executionStats")`, agregación (`$match`, `$group`, `$sort`, `$unwind`, `$lookup`, `$facet`) y validación de esquemas con `$jsonSchema`.

El trabajo tiene **doce ejercicios** (numerados 1, 2, 3, 6, 7, 8, 9, 10, 11, 12; no hay ejercicios 4 y 5 en el enunciado) sobre la base `ecommerce_db` en MongoDB.

## Dataset

Dos colecciones en formato JSON Array, suministradas por la cátedra:

| Archivo | Documentos | Contenido |
|---|---|---|
| `products.json` | 5 | Catálogo de productos (SKU, nombre, categoría, marca, precio, stock, tags, specs, reviews, status) |
| `orders.json` | 4 | Órdenes de compra (número, cliente, ítems, dirección de envío, pago, total, estado, fecha) |

Ejemplo de documento `products` (ELEC-001):

```json
{
  "sku": "ELEC-001",
  "name": "Auriculares Inalámbricos Pro",
  "category": "audio",
  "brand": "SoundWave",
  "price": 149.99,
  "stock": 45,
  "tags": ["bluetooth", "anc", "audio", "premium"],
  "specs": { "battery_hours": 30, "bluetooth_version": "5.3", "anc": true, "weight_grams": 250 },
  "reviews": [
    { "user": "dev_user", "rating": 5, "comment": "Cancelación de ruido impecable", "date": { "$date": "2026-01-10T10:00:00Z" } },
    { "user": "audiophile99", "rating": 4, "comment": "Buenos graves", "date": { "$date": "2026-02-14T15:30:00Z" } }
  ],
  "status": "active"
}
```

Ejemplo de documento `orders` (ORD-2026-001):

```json
{
  "order_number": "ORD-2026-001",
  "customer": { "customer_id": "CUST-101", "name": "Esteban Morales", "email": "esteban@example.com", "tier": "gold" },
  "items": [
    { "sku": "ELEC-001", "name": "Auriculares Inalámbricos Pro", "unit_price": 149.99, "quantity": 1, "subtotal": 149.99 },
    { "sku": "ELEC-005", "name": "Hub USB-C 8 en 1", "unit_price": 45.00, "quantity": 2, "subtotal": 90.00 }
  ],
  "shipping_address": { "street": "Calle 50 450", "city": "La Plata", "province": "Buenos Aires", "postal_code": "1900" },
  "payment": { "method": "credit_card", "status": "completed", "installments": 3 },
  "total": 239.99,
  "status": "shipped",
  "created_at": { "$date": "2026-02-01T14:32:00Z" }
}
```

## Cómo ejecutar

### Paso 0: carga inicial de datos

Ejecutar en una terminal (cmd o PowerShell), **NO dentro de mongosh**, ubicados en la carpeta donde están `products.json` y `orders.json`:

```bash
mongoimport --db ecommerce_db --collection products --file products.json --jsonArray --drop
mongoimport --db ecommerce_db --collection orders --file orders.json --jsonArray --drop
```

Esperado:

```
5 document(s) imported successfully. 0 document(s) failed to import.
4 document(s) imported successfully. 0 document(s) failed to import.
```

`--drop` borra la colección antes de importar (junto con sus índices y su validador). Así los scripts se pueden volver a correr desde cero repitiendo esta carga.

Después verificar la carga:

```bash
mongosh ecommerce_db 00_verificacion.js
```

### Orden de ejecución

Correr cada script con su propio comando `mongosh ecommerce_db archivo.js` (no usar `load()` uno tras otro en la misma sesión, porque varios scripts definen variables con el mismo nombre y el segundo da error "has already been declared"):

```bash
mongosh ecommerce_db 00_verificacion.js
mongosh ecommerce_db 01_ej01.js
mongosh ecommerce_db 02_ej02.js
mongosh ecommerce_db 03_ej03.js
mongosh ecommerce_db 06_ej06.js
mongosh ecommerce_db 07_ej07.js
mongosh ecommerce_db 08_ej08.js
mongosh ecommerce_db 09_ej09.js
mongosh ecommerce_db 10_ej10.js
mongosh ecommerce_db 11_ej11.js
mongosh ecommerce_db 12_ej12.js
```

> El enunciado no tiene ejercicios 4 y 5. El 12 conviene dejarlo para el final porque activa el validador.

## Estructura de archivos

| Archivo | Propósito |
|---|---|
| `products.json` | Dataset de productos (JSON Array) |
| `orders.json` | Dataset de órdenes (JSON Array) |
| `00_carga_datos.txt` | Instrucciones de carga con `mongoimport` y orden de ejecución |
| `00_verificacion.js` | Verifica que la carga fuera correcta |
| `01_ej01_filtro_subdocumentos.js` | Ej. 1: filtro sobre subdocumentos (notación de punto) |
| `02_ej02_proyeccion.js` | Ej. 2: proyección |
| `03_ej03_arrays_explain.js` | Ej. 3: consultas avanzadas sobre arrays (`$all`, `$elemMatch`) + `explain("executionStats")` |
| `06_ej06_texto_fulltext.js` | Ej. 6: índices de texto y búsqueda full-text |
| `07_ej07_multikey_ttl.js` | Ej. 7: índices multikey y colecciones TTL |
| `08_ej08_agregacion_ventas.js` | Ej. 8: agregación I (métricas de ventas por cliente) |
| `09_ej09_unwind_ranking.js` | Ej. 9: agregación II (`$unwind` y ranking de ventas) |
| `10_ej10_lookup.js` | Ej. 10: agregación III (cruce entre colecciones con `$lookup`) |
| `11_ej11_facet.js` | Ej. 11: agregación IV (`$facet`) |
| `12_ej12_json_schema.js` | Ej. 12: integridad con `$jsonSchema` |
| `integrantes.txt` | Integrantes del grupo |

## Ejercicio 1: Filtro sobre subdocumentos (notación de punto)

Listar todas las órdenes de la colección `orders` cuyo destino de entrega (`shipping_address`) se encuentre en la provincia de `"Buenos Aires"`, cuyo método de pago sea `"credit_card"` y se hayan financiado en más de 1 cuota (`installments`).

- `"shipping_address.province"` y `"payment.method"` usan **notación de punto** para entrar a un campo de un subdocumento embebido.
- Varias condiciones en el mismo filtro = AND implícito.
- `$gt: 1` = "mayor que 1" (más de una cuota).

**Resultado esperado:** 2 órdenes
- ORD-2026-001 (La Plata, credit_card, 3 cuotas)
- ORD-2026-003 (La Plata, credit_card, 6 cuotas)

Quedan afuera:
- ORD-2026-002 -> Buenos Aires pero pagó con transfer
- ORD-2026-004 -> Córdoba, y además 1 sola cuota

Consulta:

```js
db.orders.find({
  "shipping_address.province": "Buenos Aires",
  "payment.method": "credit_card",
  "payment.installments": { $gt: 1 }
}).toArray()
```

**Error frecuente:** comparar el subdocumento COMPLETO `{ shipping_address: { province: "Buenos Aires" } }` exige que el subdocumento sea exactamente `{ province: "Buenos Aires" }` (mismos campos y mismo orden). Como las direcciones tienen street, city, etc., no coincide ninguna.

## Ejercicio 2: Proyección

Mostrar solo `order_number`, `customer.name` y el objeto completo `shipping_address`.

- El primer parámetro `{}` = sin filtro (todas las órdenes).
- El segundo parámetro es la **proyección**: `1` = incluir.
- `_id` se incluye siempre por defecto: se excluye con `_id: 0`.
- `"customer.name"` incluye solo ese campo del subdocumento `customer`; `shipping_address: 1` incluye el subdocumento entero.
- No se pueden mezclar inclusiones y exclusiones (salvo `_id`).

Consulta:

```js
db.orders.find(
  {},
  { _id: 0, order_number: 1, "customer.name": 1, shipping_address: 1 }
).toArray()
```

**Resultado esperado:** 4 documentos, cada uno solo con:
```json
{ "order_number": "...", "customer": { "name": "..." }, "shipping_address": { "street": "...", "city": "...", "province": "...", "postal_code": "..." } }
```
Sin `_id`, sin items, sin payment, sin total, etc.

## Ejercicio 3: Consultas avanzadas sobre arrays (`$all` y `$elemMatch`)

Analizar las diferencias entre operadores de evaluación de arreglos y la correspondencia exacta de elementos:

**Parte A: `$all` y `$elemMatch`**

A1. **`$all`**: el array debe contener TODOS los valores indicados, en cualquier orden y sin importar qué otros valores tenga.
- Productos con tags `peripherals` Y `office` → `[ "ELEC-004" ]`

A2. **`$elemMatch`**: TODAS las condiciones tienen que cumplirse en el MISMO elemento del array. Sin `$elemMatch`, con notación de punto, cada condición se evalúa por separado y puede cumplirla un elemento distinto (falso positivo).
- Notación de punto: `reviews.user = dev_user` Y `reviews.rating = 4` → `[ "ELEC-001", "ELEC-005" ]` (ELEC-001 es falso positivo: dev_user le puso 5, y el 4 se lo puso otro usuario)
- `$elemMatch`: una MISMA review de `dev_user` con `rating 4` → `[ "ELEC-005" ]`

A3. **`$all` + `$elemMatch`**: dos condiciones sobre elementos distintos (una review de 5 Y otra de 4 en el mismo producto) → `[ "ELEC-001" ]`

**Parte B: consulta por cliente ordenada + `explain("executionStats")`**

2. Ejecutar una consulta filtrando por `customer.customer_id: "CUST-101"` y ordenando cronológicamente de forma descendente por `created_at`.
- Resultado: 2 órdenes en este orden: ORD-2026-003 (2026-02-15) → ORD-2026-001 (2026-02-01)

3. Adjuntar el plan de ejecución obtenido mediante `.explain("executionStats")` e identificar:
   - a) Stage del plan ganador (`winningPlan.stage`).
   - b) Documentos examinados (`docsExamined`) frente a documentos retornados (`nReturned`).
   - c) Si existió o no ordenamiento en memoria (`sortStage` / in Memory Sort).

   Sin índice: `COLLSCAN`, `totalDocsExamined = 4`, ordenamiento en memoria = true.
   Con índice compuesto `{ "customer.customer_id": 1, created_at: -1 }`: `IXSCAN` + `FETCH`, `totalKeysExamined = 2`, `totalDocsExamined = 2`, ordenamiento en memoria = false.

4. Contrastar teórica y prácticamente el comportamiento de este plan frente a un escaneo secuencial completo (`COLLSCAN`).

Índice creado (regla ESR: Equality -> Sort -> Range):

```js
db.orders.createIndex(
  { "customer.customer_id": 1, created_at: -1 },
  { name: "idx_cliente_fecha" }
);
```

## Ejercicio 6: Índices de Texto y Búsqueda Full-Text

Implementar capacidades de búsqueda textual sobre catálogos no estructurados:

1. Crear un índice de tipo `text` sobre los campos `name` y `tags` de la colección `products`.
2. Ejecutar una búsqueda de texto buscando el término `"wireless"`.
3. Proyectar el puntaje de relevancia calculado por el motor (`$meta: "textScore"`) y ordenar el conjunto de resultados de forma descendente según dicho score.

## Ejercicio 7: Índices Multikey y Colecciones Transitorias TTL

Comprender el costo de indexación en estructuras multivaluadas y la expiración automática de documentos:

1. Responder conceptualmente: ¿Qué es un índice Multikey en MongoDB, qué estructura genera internamente en disco al indexar un array como `tags` y qué restricciones aplican respecto a índices compuestos con múltiples arrays?
2. Escribir la instrucción DDL necesaria para crear una colección transitoria denominada `cart_sessions` junto a un índice TTL sobre el campo `updated_at`, configurado para expirar y eliminar automáticamente los documentos transcurridos 1800 segundos (30 minutos) desde su última modificación.

## Ejercicio 8: Agregación Analítica I: Métricas de Ventas y Agrupamiento (`$match`, `$group`, `$sort`)

Construir pipelines de agregación para el procesamiento y resumen analítico de órdenes de compra:

1. Diseñar un pipeline de agregación sobre `orders` que filtre únicamente las transacciones completadas (estados `"shipped"` o `"delivered"`).
2. Agrupar los resultados por cliente (`customer.customer_id`) calculando:
   - a) Nombre del cliente.
   - b) Cantidad total de órdenes de compra realizadas.
   - c) Facturación total acumulada (`total`).
   - d) Ticket promedio de compra.
3. Ordenar los resultados descendentemente según la facturación total acumulada.

## Ejercicio 9: Agregación Analítica II: Desanidado de Arrays y Ranking de Ventas (`$unwind`, `$project`)

Transformar arrays de subdocumentos en secuencias de documentos independientes para métricas a nivel de ítem:

1. A partir de la colección `orders`, implementar un pipeline de agregación que desanide el array `items` mediante el operador `$unwind`.
2. Excluir las órdenes con estado `"cancelled"` o `"pending_payment"`.
3. Agrupar por SKU del producto para determinar la cantidad total de unidades vendidas (`quantity`).
4. Proyectar una salida limpia con las claves `sku`, `product_name` y `total_units_sold`, ordenando el resultado de mayor a menor según las unidades comercializadas.

## Ejercicio 10: Agregación Analítica III: Cruce No Relacional y Denormalización (`$lookup`)

Explorar las capacidades de cruce entre colecciones y su costo computacional en entornos de alta concurrencia:

1. Construir un pipeline sobre la colección `orders` que cruce cada ítem de la orden con la colección `products` mediante el operador `$lookup` (utilizando `items.sku` como clave foránea y `products.sku` como clave local).
2. Incorporar dentro de cada ítem de la orden la categoría y las especificaciones técnicas (`specs`) provenientes del catálogo de productos.
3. Reagrupar la orden para restituir su estructura original enriquecida.
4. Analizar críticamente en el informe: ¿Qué impacto de latencia, CPU y memoria produce el uso sistemático de `$lookup` en sistemas de alta concurrencia frente a un modelado puramente denormalizado/embebido?

## Ejercicio 11: Agregación Analítica IV: Segmentación y Procesamiento Multifacético (`$facet`)

Ejecutar múltiples pipelines de análisis en paralelo sobre un mismo flujo de entrada documental:

1. Diseñar un pipeline de agregación sobre la colección `products` utilizando la etapa `$facet` para procesar en una única pasada las siguientes dos métricas independientes:
   - a) Faceta `by_category`: agrupar por `category` contabilizando la cantidad de productos y el precio promedio por categoría, ordenado por cantidad descendente.
   - b) Faceta `stock_status`: agrupar por `status` mostrando la cantidad de productos en cada estado y el stock total físico acumulado.

## Ejercicio 12: Gobernanza e Integridad de Datos mediante Esquemas Declarativos (`$jsonSchema`)

Garantizar la calidad y consistencia del catálogo mediante validaciones estrictas a nivel de motor documental:

1. Aplicar una regla de validación de esquema sobre la colección `products` utilizando el comando `collMod` y el operador `$jsonSchema`.
2. La regla debe establecer:
   - a) Campos obligatorios: `sku`, `name`, `price`, `stock` y `status`.
   - b) `sku`: String con formato regex estricto de 4 letras mayúsculas, guion y 3 números (ej: `^[A-Z]{4}-[0-9]{3}$`).
   - c) `name`: String.
   - d) `price`: Número (`double` o `decimal`) estrictamente mayor a 0.
   - e) `stock`: Entero (`int`) mayor o igual a 0.
   - f) `status`: Tipo enum restringido únicamente a los valores: `"active"`, `"out_of_stock"`, `"discontinued"`.
   - g) Configurar el nivel de validación en `strict` y la acción en `error`.
3. Ejecutar una inserción deliberadamente errónea (violando tipos, patrones regex y rangos numéricos) y capturar en el informe la estructura JSON detallada del mensaje de error (`schemaRulesNotSatisfied`) retornado por MongoDB Server.

## Resumen de conceptos usados

| Concepto | Dónde se usa |
|---|---|
| Notación de punto en subdocumentos | Ej. 1 |
| Proyección con `_id: 0` | Ej. 2 |
| `$all`, `$elemMatch` | Ej. 3 |
| `explain("executionStats")` | Ej. 3 |
| Índice compuesto (ESR) | Ej. 3 |
| Índice `text` + `$meta: "textScore"` | Ej. 6 |
| Índice Multikey | Ej. 7 |
| Índice TTL + colección transitoria | Ej. 7 |
| `$match`, `$group`, `$sort` | Ej. 8 |
| `$unwind` | Ej. 9 |
| `$lookup` (cruce de colecciones) | Ej. 10 |
| `$facet` | Ej. 11 |
| `collMod` + `$jsonSchema` (validación) | Ej. 12 |

---

## Resultados reales (verificados)

Todos los scripts se ejecutaron sobre MongoDB 7 en Docker y produjeron los resultados esperados.

### Paso 0 — Carga de datos

```
5 document(s) imported successfully. 0 document(s) failed to import.
4 document(s) imported successfully. 0 document(s) failed to import.
```

### Ejercicio 1 — Filtro sobre subdocumentos

Resultado: **2 órdenes** (ORD-2026-001 y ORD-2026-003), ambas de La Plata con `credit_card` y más de 1 cuota.
- `P2` ($and explícito): 2
- `P3` (subdocumento completo): 0 (error frecuente, no coincide)
- `P4`: Buenos Aires 3 | credit_card 3 | más de 1 cuota 2

### Ejercicio 2 — Proyección

Resultado: **4 documentos**, cada uno solo con `order_number`, `customer.name`, `shipping_address`.
- `P1`: todos tienen campos `[order_number, customer, shipping_address]`, customer solo tiene `[name]`.
- `P2` (`$project` aplanado): `cliente` como campo de primer nivel.
- `P3`: error esperado al mezclar inclusión y exclusión.

### Ejercicio 3 — Arrays (`$all`, `$elemMatch`) + explain

- **A1:** `$all` [peripherals, office] → `ELEC-004`; `$in` → 3 productos; igualdad exacta → `[]`.
- **A2:** notación de punto da falsos positivos (ELEC-001), `$elemMatch` da el correcto (ELEC-005).
- **A3:** `$all` + `$elemMatch` → `ELEC-001`.
- **B2:** 2 órdenes de CUST-101 ordenadas descendente (003 → 001).
- **B3 SIN índice:** `COLLSCAN` + `SORT`, `totalDocsExamined = 4`.
- **B3 CON índice:** `IXSCAN` + `FETCH`, `totalKeysExamined = 2`, `totalDocsExamined = 2`, sin SORT.
- **B4:** COLLSCAN examina 4 docs, IXSCAN examina 2.

### Ejercicio 6 — Índice de texto

- Búsqueda `"wireless"` en name+tags → `[]` (no está en esos campos).
- Búsqueda `"office peripherals"` → 3 productos: ELEC-004 (score 2), ELEC-003 (score 1), ELEC-002 (score 1).
- Stemming: `"monitors"` encuentra el tag `"monitor"`.
- Índice wildcard `$**`: `"wireless"` sí aparece (ELEC-002 en `specs.connection`).
- `explain`: stage `TEXT_MATCH` con `IXSCAN` sobre el índice de texto.

### Ejercicio 7 — Multikey y TTL

- Índice sobre `tags`: `isMultiKey: true`, 18 claves para 5 documentos (4+4+4+3+3).
- Índice compuesto con dos arrays → error: `cannot index parallel arrays [reviews] [tags]`.
- Colección `cart_sessions` + índice TTL (`expireAfterSeconds: 1800`).
- TTL borró S3 (31 min) automáticamente en ~50s; S4 (updated_at como texto) nunca expira.

### Ejercicio 8 — Agregación I (ventas por cliente)

- Órdenes completadas (shipped/delivered): Esteban Morales 1 orden, $239.99; Mariana Costa 1 orden, $189.50.
- Sin filtro: Esteban Morales 2 órdenes, $1037.99 (incluye processing).
- Facturación total completada: $429.49.

### Ejercicio 9 — Agregación II ($unwind + ranking)

- Excluyendo cancelled/pending_payment: ELEC-003 (2 unidades), ELEC-005 (2), ELEC-001 (1), ELEC-002 (1).
- Sin excluir: ELEC-005 sube a 3 unidades (incluye pending_payment).
- Total de unidades vendidas: 6.

### Ejercicio 10 — Agregación III ($lookup)

- 4 órdenes con ítems enriquecidos: cada ítem incluye `category` y `specs` de `products`.
- Estructura original restituida (mismos campos, mismo orden, misma cantidad de ítems).
- Colección `orders` no se modificó.
- `$lookup` usa el índice `idx_sku_unico` (0 collection scans).

### Ejercicio 11 — Agregación IV ($facet)

- `by_category`: peripherals (2, $124.70), accessories (1, $45), audio (1, $149.99), displays (1, $399).
- `stock_status`: active (4 productos, 125 stock), out_of_stock (1, 0).
- Suma de productos en ambas facetas: 5 = 5 (coincide con la colección).
- Con `$match` previo (solo stock > 0): se excluye ELEC-004 de ambas facetas.

### Ejercicio 12 — Validación con `$jsonSchema`

- `collMod` → `{ ok: 1 }`, `validationLevel: "strict"`, `validationAction: "error"`.
- Inserción errónea → código 121, `schemaRulesNotSatisfied` detalla las 5 reglas violadas (sku pattern, name bsonType, price minimum, stock bsonType, status enum).
- 8 casos rechazados, 2 aceptados (precio como Decimal128, documento válido con stock 0 y discontinued).
- Actualización que viola el esquema → rechazada.
- Limpieza: 2 productos de prueba borrados, catálogo vuelve a 5.

---

## Informe del Grupo 8 (Ecommerce - MongoDB)

# Ecommerce: Bases de Datos NoSQL Documentales (MongoDB)

**Administración de Bases de Datos, Ingeniería en Sistemas de Información, UTN FRLP**  
**Integrantes:** Meza Lucía, Chanquia Manuela, Piazza Damián, Mugetti Emmanuel, Mugetti Leandro  
**Grupo 8**

En el presente informe se desarrollan los ejercicios del problema ecommerce propuestos por la cátedra, que resolvimos y verificamos sobre la base de datos `ecommerce_db`. Cada ejercicio cuenta con un script propio que incluye sus pruebas, con el resultado esperado indicado en comentarios. Los scripts fueron ejecutados desde PowerShell sobre una instalación local de MongoDB Community Server 9.0.8, utilizando `mongosh` 2.14.3 y `mongoimport` 100.20.1, y a lo largo del informe se muestran las capturas de cada ejecución.

Los scripts deben ejecutarse en orden (`00`, `01`, `02`, `03`, `06`, `07`, `08`, `09`, `10`, `11` y `12`), desde la carpeta del problema y con el comando `mongosh ecommerce_db <archivo>.js`. Los ejercicios 4 y 5 no figuran en el enunciado, como se aclara en el Ejercicio 3.

---

## Carga inicial de datos

Como primer paso para el desarrollo del trabajo realizamos una carga inicial de datos. Con la herramienta `mongoimport` cargamos, sin errores, los 5 productos y las 4 órdenes del enunciado en las colecciones `products` y `orders`. Los comandos utilizados fueron los siguientes:

```powershell
mongoimport --db ecommerce_db --collection products --file products.json --jsonArray --drop
mongoimport --db ecommerce_db --collection orders --file orders.json --jsonArray --drop
```

La opción `--drop` borra la colección antes de importarla, junto con sus índices y su validador. De esta forma, si la carga se repite no quedan documentos duplicados y el trabajo completo puede volver a ejecutarse desde cero.

```text
PS C:\Users\carlu> mongoimport --version
mongoimport version: 100.20.1
git version: 99fd6bc7140e31e0287a9b4ef7e03194d834c7f0
Go version: go1.27.3
   os: windows
   arch: amd64
   compiler: gc
PS C:\Users\carlu> cd "C:\Users\carlu\Downloads\TP4_scripts"
PS C:\Users\carlu\Downloads\TP4_scripts> mongoimport --db ecommerce_db --collection products --file products.json --jsonArray --drop
2026-11-28T18:57:06.562-0300    connected to: mongodb://localhost/
2026-11-28T18:57:06.578-0300    dropping: `ecommerce_db.products`
2026-11-28T18:57:06.604-0300    5 document(s) imported successfully. 0 document(s) failed to import.
PS C:\Users\carlu\Downloads\TP4_scripts> mongoimport --db ecommerce_db --collection orders --file orders.json --jsonArray --drop
2026-11-28T18:57:24.356-0300    connected to: mongodb://localhost/
2026-11-28T18:57:24.360-0300    dropping: `ecommerce_db.orders`
2026-11-28T18:57:24.385-0300    4 document(s) imported successfully. 0 document(s) failed to import.
```
*Figura 1: Importación con mongoimport.*

Luego ejecutamos el script `00_verificacion.js` para comprobar que la carga fuera correcta. El script cuenta los documentos de cada colección y revisa con qué tipo de dato quedó guardado cada campo. Este control era necesario porque dos de los ejercicios posteriores solo funcionan si los datos tienen el tipo adecuado:

- **Ej. 7 (TTL):** el índice TTL borra documentos según una fecha, por lo que el campo tiene que estar guardado como fecha (tipo `Date`) y no como texto. Comprobamos que `mongoimport` convirtió correctamente las fechas del archivo JSON: las 5 fechas de las reviews y las 4 de `created_at` quedaron como `Date`.
- **Ej. 12 (`$jsonSchema`):** la regla de validación exige que el precio sea un número decimal (`double`) y el stock un número entero (`int`). Verificamos que los 5 precios quedaron como `double` y los 5 stocks como `int`, de modo que los productos cargados cumplen la regla.

```text
PS C:\Users\carlu\Downloads\TP4_scripts> mongosh ecommerce_db 00_verificacion.js
======================================================================
Base de datos actual
======================================================================
ecommerce_db

======================================================================
Colecciones
======================================================================
[
  'orders',
  'products'
]

======================================================================
Cantidad de documentos
======================================================================
{
  products: 5,
  orders: 4
}

======================================================================
Tipos de datos importados
======================================================================
{
  precios_double: 5,
  stock_int: 5,
  reviews_con_fecha_date: 5,
  ordenes_created_at_date: 4
}

======================================================================
Un documento de cada colección
======================================================================
{
  _id: ObjectId('6b0b4e32ad05f8831fa7c365'),
  sku: 'ELEC-001',
  name: 'Auriculares Inalámbricos Pro',
  category: 'audio',
  brand: 'SoundWave',
  price: 149.99,
  stock: 45,
  tags: [
    'bluetooth',
```
*Figura 2: Verificación de la carga.*

---

## Ejercicio 1: Filtro sobre subdocumentos

Realizamos el script necesario para resolver el Ejercicio 1, que busca las órdenes enviadas a la provincia de Buenos Aires, pagadas con tarjeta de crédito y en más de una cuota. Obtuvimos que dos órdenes cumplen las tres condiciones: `ORD-2026-001` (3 cuotas) y `ORD-2026-003` (6 cuotas). Las dos son de Esteban Morales, con envío a La Plata. La parte del script que se ejecutó para filtrar por estas condiciones fue la siguiente:

```javascript
db.orders.find({
  "shipping_address.province": "Buenos Aires",
  "payment.method": "credit_card",
  "payment.installments": { $gt: 1 }
})
```

La consulta se escribió de esta forma por tres razones. Primero, la notación de punto (`"shipping_address.province"`) permite acceder a un campo que está dentro de un subdocumento embebido; como en el modelo documental la dirección y el pago forman parte de la propia orden, no hace falta ningún `JOIN`. Segundo, cuando un filtro tiene varias condiciones, MongoDB exige que se cumplan todas (`AND` implícito), por lo que no es necesario escribir `$and`; lo comprobamos con la prueba P2, que con `$and` explícito devuelve las mismas 2 órdenes. Por último, el operador `$gt: 1` expresa la condición de "más de una cuota".

Al contar cuántas órdenes cumplen cada condición por separado se entiende por qué solo quedan dos: 3 órdenes tienen envío a la provincia de Buenos Aires, 3 se pagaron con tarjeta de crédito y 2 tienen más de una cuota, pero solo 2 cumplen las tres condiciones a la vez. Quedan afuera `ORD-002`, que está en Buenos Aires pero se pagó con transferencia, y `ORD-004`, que es de Córdoba y tiene 1 cuota.

Uno de los errores que pueden surgir al resolver este ejercicio, y que comprobamos con la prueba P3, es comparar el subdocumento completo. Por ejemplo, la consulta `{ shipping_address: { province: "Buenos Aires" } }` devuelve `0`. Esa forma compara el subdocumento entero y exige que sea exactamente `{ province: "Buenos Aires" }`, con los mismos campos y en el mismo orden. Como cada dirección tiene además calle, ciudad y código postal, ninguna coincide.

```text
======================================================================
P1 - Resumen de las órdenes encontradas
======================================================================
[
  {
    order_number: 'ORD-2026-001',
    shipping_address: {
      city: 'La Plata'
    },
    payment: {
      method: 'credit_card',
      installments: 3
    }
  },
  {
    order_number: 'ORD-2026-003',
    shipping_address: {
      city: 'La Plata'
    },
    payment: {
      method: 'credit_card',
      installments: 6
    }
  }
]

======================================================================
P2 - Con $and explícito (mismo resultado)
======================================================================
2

======================================================================
P3 - Igualdad de subdocumento completo (error frecuente)
======================================================================
0

======================================================================
P4 - Cantidad de órdenes que cumple cada condición por separado
======================================================================
{
  provincia_buenos_aires: 3,
  pago_credit_card: 3,
  mas_de_una_cuota: 2
}
```
*Figura 3: Resumen de resultados y pruebas P2 a P4.*

---

## Ejercicio 2: Proyección

En el Ejercicio 2 realizamos una consulta que devuelve todas las órdenes mostrando solo algunos de sus campos. Obtuvimos las 4 órdenes, cada una únicamente con el número de orden (`order_number`), el nombre del cliente (`customer.name`) y la dirección de envío completa (`shipping_address`). La consulta ejecutada fue la siguiente:

```javascript
db.orders.find(
  {},
  { _id: 0, order_number: 1, "customer.name": 1, shipping_address: 1 }
)
```

La consulta se armó de esta manera por los siguientes motivos. El método `find()` recibe dos parámetros: el primero, `{}`, no aplica ningún filtro, y el segundo es la proyección, donde el valor `1` indica qué campos incluir. El campo `_id` aparece siempre, salvo que se lo excluya explícitamente, y por eso se agregó `_id: 0`. Además, `"customer.name"` proyecta un solo campo del subdocumento del cliente, mientras que `shipping_address: 1` trae la dirección completa. La prueba P1 confirmó que cada documento tiene exactamente `order_number`, `customer` y `shipping_address`, y que dentro de `customer` solo quedó `name`.

También probamos una variante con `$project` (P2). Con `find` el nombre del cliente sale anidado dentro de `customer`, mientras que en un pipeline de agregación se puede aplanar con `cliente: "$customer.name"`, donde el signo `$` indica que se toma el valor del campo. Además, comprobamos una regla de las proyecciones (P3): no se pueden mezclar inclusiones y exclusiones, salvo en el caso de `_id`. La proyección `{ order_number: 1, items: 0 }` devolvió el error `Cannot do exclusion on field items in inclusion projection`.

Un `find()` sin `.sort()` no garantiza ningún orden: en nuestra ejecución las órdenes salieron como `001`, `003`, `004` y `002`. Para obtener un orden fijo hay que indicarlo con `.sort()`.

```text
======================================================================
Ej 2 - Proyección de order_number, customer.name y shipping_address
======================================================================
[
  {
    order_number: 'ORD-2026-001',
    customer: {
      name: 'Esteban Morales'
    },
    shipping_address: {
      street: 'Calle 50 450',
      city: 'La Plata',
      province: 'Buenos Aires',
      postal_code: '1900'
    }
  },
  {
    order_number: 'ORD-2026-003',
    customer: {
      name: 'Esteban Morales'
    },
    shipping_address: {
      street: 'Calle 50 450',
      city: 'La Plata',
      province: 'Buenos Aires',
      postal_code: '1900'
    }
  },
  {
    order_number: 'ORD-2026-004',
    customer: {
      name: 'Lucía Bianchi'
    },
    shipping_address: {
      street: 'Bv. Chacabuco 780',
      city: 'Córdoba',
      province: 'Córdoba',
      postal_code: '5000'
    }
  },
  {
    order_number: 'ORD-2026-002',
    customer: {
      name: 'Mariana Costa'
    },
    shipping_address: {
      street: 'Av. Corrientes 1200',
      city: 'CABA',
      province: 'Buenos Aires',
      postal_code: '1043'
    }
  }
]

======================================================================
P1 - Campos de primer nivel de cada documento proyectado
======================================================================
[
  {
    order_number: 'ORD-2026-001',
    campos: [
      'order_number',
      'customer',
      'shipping_address'
    ],
    campos_de_customer: [
      'name'
    ]
  },
  {
    order_number: 'ORD-2026-003',
    campos: [
      'order_number',
      'customer',
      'shipping_address'
    ],
    campos_de_customer: [
      'name'
    ]
  },
  {
    order_number: 'ORD-2026-004',
    campos: [
      'order_number',
      'customer',
      'shipping_address'
    ],
    campos_de_customer: [
      'name'
    ]
  },
  {
    order_number: 'ORD-2026-002',
    campos: [
      'order_number',
      'customer',
      'shipping_address'
    ],
    campos_de_customer: [
      'name'
    ]
  }
]
```
*Figura 4: Proyección y campos de cada documento (P1).*

```text
======================================================================
P2 - Variante con $project: nombre del cliente aplanado
======================================================================
[
  {
    order_number: 'ORD-2026-001',
    shipping_address: {
      street: 'Calle 50 450',
      city: 'La Plata',
      province: 'Buenos Aires',
      postal_code: '1900'
    },
    cliente: 'Esteban Morales'
  },
  {
    order_number: 'ORD-2026-003',
    shipping_address: {
      street: 'Calle 50 450',
      city: 'La Plata',
      province: 'Buenos Aires',
      postal_code: '1900'
    },
    cliente: 'Esteban Morales'
  },
  {
    order_number: 'ORD-2026-004',
    shipping_address: {
      street: 'Bv. Chacabuco 780',
      city: 'Córdoba',
      province: 'Córdoba',
      postal_code: '5000'
    },
    cliente: 'Lucía Bianchi'
  },
  {
    order_number: 'ORD-2026-002',
    shipping_address: {
      street: 'Av. Corrientes 1200',
      city: 'CABA',
      province: 'Buenos Aires',
      postal_code: '1043'
    },
    cliente: 'Mariana Costa'
  }
]

======================================================================
P3 - Error al mezclar inclusión y exclusión (esperado)
======================================================================
OK, error esperado: Cannot do exclusion on field items in inclusion projection
```
*Figura 5: Variante con `$project` (P2) y error de proyección mixta (P3).*

---

## Ejercicio 3: Arrays (`$all`, `$elemMatch`) y plan de ejecución

En el Ejercicio 3 trabajamos con consultas sobre arrays y con el plan de ejecución de MongoDB. En la primera parte comprobamos que, si no se usa `$elemMatch`, la consulta devuelve documentos que en realidad no cumplen la condición (falsos positivos). En la segunda parte, al crear un índice compuesto, la cantidad de documentos que MongoDB tuvo que revisar bajó de 4 a 2 y ya no fue necesario ordenar los resultados en memoria.

> **Nota sobre el enunciado:** el Ejercicio 3 arranca directamente en el punto 2, y sus puntos 2 a 4 se refieren a `explain()` e índices. Tampoco aparecen los ejercicios 4 y 5. Por eso lo dividimos en dos partes: la A, con lo que indica el título (`$all` y `$elemMatch`), y la B, con los puntos 2 a 4.

### Parte A: `$all` y `$elemMatch`

Para el operador `$all` buscamos los productos que tienen las etiquetas `"peripherals"` y `"office"`. Con `tags: { $all: ["peripherals", "office"] }` se obtuvo solo `ELEC-004`, porque `$all` exige que el array contenga todos los valores indicados, sin importar el orden. Para comparar, ejecutamos la misma búsqueda con `$in`, que devolvió `ELEC-002`, `ELEC-003` y `ELEC-004`, ya que alcanza con que el array tenga alguno de los valores. También probamos la igualdad directa `tags: ["peripherals", "office"]`, que no devolvió ningún producto, porque en ese caso MongoDB exige que el array sea idéntico, con los mismos elementos y en el mismo orden.

Para `$elemMatch` buscamos los productos que tienen una review del usuario `dev_user` con puntaje `4`. Escrita con notación de punto (`"reviews.user": "dev_user", "reviews.rating": 4`), la consulta devolvió `ELEC-001` y `ELEC-005`, pero `ELEC-001` es un falso positivo. Con `reviews: { $elemMatch: { user: "dev_user", rating: 4 } }` se obtuvo únicamente `ELEC-005`, porque las dos condiciones se tienen que cumplir en la misma review. Lo mismo ocurrió con las órdenes: al buscar el ítem `ELEC-001` con cantidad `2`, la notación de punto devolvió `ORD-2026-001`, aunque la cantidad `2` corresponde a otro ítem de esa orden, y con `$elemMatch` no se obtuvo ninguna orden.

Por último, combinamos ambos operadores con `reviews: { $all: [ { $elemMatch: { rating: 5 } }, { $elemMatch: { rating: 4 } } ] }` para buscar los productos que tienen una review de `5` y otra de `4`. El resultado fue `ELEC-001`.

**Por qué aparece el falso positivo:** con notación de punto, MongoDB evalúa cada condición por separado contra todos los elementos del array. En `ELEC-001`, `dev_user` puso `5` y fue `audiophile99` quien puso `4`, así que cada condición la cumple una review distinta. `$elemMatch` exige que un mismo elemento cumpla todas.

```text
PS C:\Users\carlu\Downloads\TP4_scripts> mongosh ecommerce_db 03_ej03.js
======================================================================
A1 - $all: productos con tags 'peripherals' Y 'office'
======================================================================
[
  'ELEC-004'
]

======================================================================
A1 - $in (comparación): tags 'peripherals' O 'office'
======================================================================
[
  'ELEC-002',
  'ELEC-003',
  'ELEC-004'
]

======================================================================
A1 - Igualdad exacta del array (comparación)
======================================================================
[]
[
  'ELEC-004'
]

======================================================================
A2 - Notación de punto: reviews.user = dev_user Y reviews.rating = 4
======================================================================
[
  'ELEC-001',
  'ELEC-005'
]

======================================================================
A2 - $elemMatch: una MISMA review de dev_user con rating 4
======================================================================
[
  'ELEC-005'
]

======================================================================
A2 - Notación de punto: items.sku = ELEC-001 Y items.quantity = 2
======================================================================
[
  'ORD-2026-001'
]

======================================================================
A2 - $elemMatch: un MISMO ítem ELEC-001 con quantity 2
======================================================================
[]

======================================================================
A2 - $elemMatch con rango: reviews con rating entre 4 y 5 de dev_user
======================================================================
[
  'ELEC-001',
  'ELEC-005'
]
```
*Figura 6: Consultas de la Parte A con `$all`, `$in`, igualdad exacta y `$elemMatch`.*

### Parte B: `explain("executionStats")`

Para esta parte ejecutamos una consulta que busca las órdenes del cliente `CUST-101` ordenadas de la más reciente a la más antigua, y obtuvimos primero `ORD-2026-003` (15/02) y luego `ORD-2026-001` (01/02). La consulta, junto con el pedido del plan de ejecución, fue la siguiente:

```javascript
db.orders.find({ "customer.customer_id": "CUST-101" }).sort({ created_at: -1 }).explain("executionStats")
```

Se creó el índice compuesto `{ "customer.customer_id": 1, created_at: -1 }` (`idx_cliente_fecha`). Sigue la regla ESR (*Equality, Sort, Range*): primero el campo de igualdad y después el de ordenamiento.

| Métrica | Sin índice | Con índice | COLLSCAN forzado |
| :--- | :--- | :--- | :--- |
| a) `winningPlan.stage` | `SORT` ← `COLLSCAN` | `FETCH` ← `IXSCAN` | `SORT` ← `COLLSCAN` |
| b) `totalDocsExamined` | 4 | 2 | 4 |
| b) `totalKeysExamined` | 0 | 2 | 0 |
| b) `nReturned` | 2 | 2 | 2 |
| c) Ordenamiento en memoria (etapa `SORT`) | sí | no | sí |
| `executionTimeMillis` | 1 | 10 | 0 |

**Análisis (punto 4):**

- `COLLSCAN` recorre todos los documentos de la colección, descarta los que no cumplen el filtro y después ordena en memoria (etapa `SORT`, con un límite `memLimit` de 100 MB). Su costo crece con el tamaño total de la colección.
- `IXSCAN` va directo a las claves de `CUST-101`: `indexBounds` muestra `["CUST-101", "CUST-101"]`. Recorre `created_at` como `[MaxKey, MinKey]`, de mayor a menor, que es el orden pedido, así que no necesita ordenar. Examina exactamente lo que devuelve (2 claves, 2 documentos y 2 devueltos), y su costo crece solo con las órdenes de ese cliente.
- `hint({ $natural: 1 })` obliga a MongoDB a ignorar el índice. Así pudimos comprobar que, aunque el índice exista, el escaneo completo vuelve a examinar los 4 documentos y a ordenar en memoria.
- **El tiempo:** llama la atención que con índice la consulta tardara 10 ms y sin índice 1 ms. Con solo 4 documentos, el costo fijo de evaluar el plan y de leer primero el índice y después el documento es mayor que el de recorrer la colección entera. Por eso la mejora hay que medirla en `docsExamined` y en la ausencia de `SORT`, que son los valores que crecen con el volumen.

```text
======================================================================
A3 - $all + $elemMatch: una review de 5 Y otra de 4 en el mismo producto
======================================================================
[
  'ELEC-001'
]

======================================================================
B2 - Órdenes de CUST-101 ordenadas por created_at descendente
======================================================================
[
  {
    order_number: 'ORD-2026-003',
    total: 798,
    created_at: ISODate('2026-02-15T09:40:00.000Z')
  },
  {
    order_number: 'ORD-2026-001',
    total: 239.99,
    created_at: ISODate('2026-02-01T14:32:00.000Z')
  }
]

======================================================================
B3 - explain SIN índice: resumen de métricas
======================================================================
{
  'a) winningPlan.stage': 'SORT',
  '   etapas del plan (de arriba hacia abajo)': [
    'SORT',
    'COLLSCAN'
  ],
  '   indice usado': 'ninguno',
  'b) totalDocsExamined': 4,
  '   totalKeysExamined': 0,
  '   nReturned': 2,
  'c) ordenamiento en memoria (etapa SORT)': true,
  '   executionTimeMillis': 1
}

======================================================================
B3 - explain SIN índice: plan ganador completo (para la captura)
======================================================================
{
  isCached: false,
  stage: 'SORT',
  sortPattern: {
    created_at: -1
  },
  memLimit: 104857600,
  type: 'simple',
  inputStage: {
    stage: 'COLLSCAN',
    filter: {
      'customer.customer_id': {
        '$eq': 'CUST-101'
      }
    },
    nss: 'ecommerce_db.orders',
    direction: 'forward'
  }
}
```
*Figura 7: Parte A (`$all` + `$elemMatch`), consulta ordenada y explain sin índice.*

```text
======================================================================
Creación del índice compuesto { customer.customer_id: 1, created_at: -1 }
======================================================================
idx_cliente_fecha

======================================================================
B3 - explain CON índice: resumen de métricas
======================================================================
{
  'a) winningPlan.stage': 'FETCH',
  '   etapas del plan (de arriba hacia abajo)': [
    'FETCH',
    'IXSCAN'
  ],
  '   indice usado': 'idx_cliente_fecha',
  'b) totalDocsExamined': 2,
  '   totalKeysExamined': 2,
  '   nReturned': 2,
  'c) ordenamiento en memoria (etapa SORT)': false,
  '   executionTimeMillis': 10
}

======================================================================
B3 - explain CON índice: plan ganador completo (para la captura)
======================================================================
{
  isCached: false,
  stage: 'FETCH',
  nss: 'ecommerce_db.orders',
  inputStage: {
    stage: 'IXSCAN',
    nss: 'ecommerce_db.orders',
    keyPattern: {
      'customer.customer_id': 1,
      created_at: -1
    },
    indexName: 'idx_cliente_fecha',
    isMultiKey: false,
    multiKeyPaths: {
      'customer.customer_id': [],
      created_at: []
    },
    isUnique: false,
    isSparse: false,
    isPartial: false,
    indexVersion: 2,
    direction: 'forward',
    indexBounds: {
      'customer.customer_id': [
        '["CUST-101", "CUST-101"]'
      ],
      created_at: [
        '[MaxKey, MinKey]'
      ]
    }
  }
}
```
*Figura 8: Creación del índice y explain con índice (`IXSCAN`, `indexBounds`).*

```text
======================================================================
B4 - Forzando COLLSCAN con hint({ $natural: 1 })
======================================================================
{
  'a) winningPlan.stage': 'SORT',
  '   etapas del plan (de arriba hacia abajo)': [
    'SORT',
    'COLLSCAN'
  ],
  '   indice usado': 'ninguno',
  'b) totalDocsExamined': 4,
  '   totalKeysExamined': 0,
  '   nReturned': 2,
  'c) ordenamiento en memoria (etapa SORT)': true,
  '   executionTimeMillis': 0
}

======================================================================
B4 - Comparación IXSCAN vs COLLSCAN
======================================================================
{
  con_indice: {
    stage: 'FETCH',
    docsExamined: 2,
    keysExamined: 2,
    nReturned: 2,
    sortEnMemoria: false
  },
  collscan_forzado: {
    stage: 'SORT',
    docsExamined: 4,
    keysExamined: 0,
    nReturned: 2,
    sortEnMemoria: true
  }
}

======================================================================
Índices de orders
======================================================================
[
  {
    v: 2,
    key: {
      _id: 1
    },
    name: '_id_'
  },
  {
    v: 2,
    key: {
      'customer.customer_id': 1,
      created_at: -1
    },
    name: 'idx_cliente_fecha'
  }
]
```
*Figura 9: COLLSCAN forzado y comparación final.*

---

## Ejercicio 6: Índice de texto y búsqueda full-text

En el Ejercicio 6 creamos un índice de texto sobre los campos `name` y `tags` de los productos y realizamos una búsqueda por palabra clave. La búsqueda de `"wireless"` devuelve 0 resultados con el índice pedido. Es el resultado esperado, ya que esa palabra no aparece ni en el nombre ni en las etiquetas de ningún producto. El script ejecutado para crear el índice y realizar la búsqueda fue el siguiente:

```javascript
db.products.createIndex({ name: "text", tags: "text" }, { name: "idx_texto_productos" })
db.products.find(
  { $text: { $search: "wireless" } },
  { _id: 0, sku: 1, name: 1, tags: 1, score: { $meta: "textScore" } }
).sort({ score: { $meta: "textScore" } })
```

**Cómo funciona:** un índice `text` separa cada cadena en palabras, descarta las palabras vacías (*stop words*) y guarda la raíz de cada una (*stemming*), según el idioma del índice (`default_language: english`). En los arrays de strings, como `tags`, indexa cada elemento. Una colección admite un solo índice de texto.

**Por qué `"wireless"` no aparece:** esa palabra solo está en `specs`, un campo que el índice no cubre. Concretamente, aparece en `ELEC-002` (`specs.connection: ["usb-c", "wireless"]`) y en `ELEC-004` (`specs.wireless: true`). Además, el nombre de los auriculares está en castellano: `"Inalámbricos"`.

Además de la búsqueda pedida, hicimos otras pruebas para entender cómo funciona el índice. Al buscar `"office peripherals"`, los términos se combinan con `OR`: se obtuvieron `ELEC-004` (score 2), `ELEC-002` (1) y `ELEC-003` (1), y aparece primero `ELEC-004` porque contiene los dos términos. La búsqueda de `"monitors"` devolvió `ELEC-003` (score 1.725), lo que muestra el efecto del *stemming*: el plural encuentra la etiqueta `"monitor"`. Con la frase exacta `"4K IPS"`, escrita entre comillas, se obtuvo `ELEC-003` (score 3.35), ya que las comillas exigen que aparezca la frase completa. Como última prueba, con un índice comodín `{ "$**": "text" }`, que indexa todos los campos de texto, la búsqueda de `"wireless"` sí encontró a `ELEC-002` (score 1.1). `ELEC-004` no aparece porque su campo `specs.wireless` es booleano y no texto.

El `explain` de la búsqueda usa la etapa `TEXT_MATCH` sobre `idx_texto_productos`, no un `COLLSCAN`. Su `parsedTextQuery` muestra los términos ya reducidos a su raíz: `offic` y `peripher`. El índice figura como `isMultiKey: true` porque guarda una entrada por cada palabra. Al terminar el script se restauró el índice pedido (`name` + `tags`).

```text
======================================================================
6.2/6.3 - Búsqueda de 'wireless' ordenada por relevancia
======================================================================
[]
```
*Figura 10: Búsqueda de "wireless": sin resultados.*

```text
======================================================================
P1 - Búsqueda 'office peripherals' ordenada por score
======================================================================
[
  {
    sku: 'ELEC-004',
    name: 'Mouse Ergonómico Vertical',
    tags: [
      'ergonomics',
      'peripherals',
      'office'
    ],
    score: 2
  },
  {
    sku: 'ELEC-002',
    name: 'Teclado Mecánico Custom',
    tags: [
      'gaming',
      'peripherals',
      'hot-swap',
      'rgb'
    ],
    score: 1
  },
  {
    sku: 'ELEC-003',
    name: "Monitor 27'' 4K IPS",
    tags: [
      'monitor',
      '4k',
      'ips',
      'office'
    ],
    score: 1
  }
]
```
*Figura 11: Búsqueda "office peripherals" ordenada por `textScore`.*

```text
======================================================================
P4 - explain de la búsqueda 'office peripherals'
======================================================================
{
  winningPlan: {
    isCached: false,
    stage: 'TEXT_MATCH',
    nss: 'ecommerce_db.products',
    indexPrefix: {},
    indexName: 'idx_texto_productos',
    parsedTextQuery: {
      terms: [
        'offic',
        'peripher'
      ],
      negatedTerms: [],
      phrases: [],
      negatedPhrases: []
    },
    textIndexVersion: 3,
    inputStage: {
      stage: 'FETCH',
      nss: 'ecommerce_db.products',
      inputStage: {
        stage: 'OR',
        inputStages: [
          {
            stage: 'IXSCAN',
            nss: 'ecommerce_db.products',
            keyPattern: {
              _fts: 'text',
              _ftsx: 1
            },
            indexName: 'idx_texto_productos',
            isMultiKey: true,
            isUnique: false,
            isSparse: false,
            isPartial: false,
            indexVersion: 2,
            direction: 'backward',
            indexBounds: {}
          },
          {
            stage: 'IXSCAN',
            nss: 'ecommerce_db.products',
            keyPattern: {
              _fts: 'text',
              _ftsx: 1
            },
            indexName: 'idx_texto_productos',
            isMultiKey: true,
            isUnique: false,
            isSparse: false,
            isPartial: false,
            indexVersion: 2,
            direction: 'backward',
            indexBounds: {}
          }
        ]
      }
    }
  },
  nReturned: 3,
  totalDocsExamined: 3
}
```
*Figura 12: explain de la búsqueda de texto (`TEXT_MATCH` y términos con stemming).*

```text
======================================================================
P5 - Índice de texto comodín ($**): ahora 'wireless' sí aparece
======================================================================
[
  {
    sku: 'ELEC-002',
    name: 'Teclado Mecánico Custom',
    specs: {
      connection: [
        'usb-c',
        'wireless'
      ]
    },
    score: 1.1
  }
]
```
*Figura 13: Índice de texto comodín: "wireless" encontrado en `specs.connection`.*

---

## Ejercicio 7: Índices multikey y colecciones TTL

En el Ejercicio 7 trabajamos con dos tipos de índices especiales: los multikey, que indexan campos de tipo array, y los TTL, que borran documentos automáticamente después de un tiempo. Al crear el índice sobre `tags`, este generó 18 claves para 5 documentos, y el índice TTL borró únicamente la sesión vencida en menos de un minuto.

### 7.1 Respuesta conceptual: índices multikey

- **Qué es.** Un índice multikey es el que MongoDB crea automáticamente cuando el campo indexado es un array. No hace falta declararlo: alcanza con `createIndex({ tags: 1 })`, y si algún documento tiene un array en ese campo, el índice se marca como multikey. Permite buscar documentos por cualquiera de los valores del array, por ejemplo `find({ tags: "office" })`.
- **Qué estructura genera.** El índice es un árbol B ordenado, igual que uno común, pero guarda una entrada por cada elemento del array, y todas apuntan al mismo documento. Un producto con 4 tags genera 4 claves. Por eso el tamaño del índice crece con la cantidad total de elementos, no de documentos, y cada vez que se inserta o se modifica un array hay que actualizar varias entradas. Ahí está el costo de indexar estructuras multivaluadas.
- **Restricción en índices compuestos.** Un índice compuesto puede incluir como máximo un campo que sea array en un mismo documento. Si dos campos del índice son arrays (*parallel arrays*), habría que indexar el producto cartesiano de ambos: `ELEC-001`, con 4 tags y 2 reviews, necesitaría $4 \times 2 = 8$ claves. MongoDB lo rechaza al crear el índice y, una vez creado, también rechaza cualquier inserción que lo provoque. Un compuesto con un array y un escalar, como `{ tags: 1, price: 1 }`, sí se permite.

Esto también se pudo comprobar con cuatro pruebas. El `explain` de `find({ tags: "office" })` mostró `isMultiKey: true` y `multiKeyPaths: { tags: ["tags"] }`, con 2 claves examinadas y 2 documentos devueltos. Con `validate()` contamos las claves de cada índice: `_id_` tiene 5, una por documento, mientras que `idx_tags` tiene 18, que corresponden a la suma de las etiquetas de los 5 productos ($4 + 4 + 4 + 3 + 3$). El índice de texto del Ejercicio 6 tiene 33 claves, porque también es multikey por la misma razón. Después intentamos crear el índice compuesto `{ tags: 1, "reviews.rating": 1 }`, que MongoDB rechazó con el error `cannot index parallel arrays [reviews] [tags]` porque los dos campos son arrays. En cambio, `{ tags: 1, price: 1 }` se creó sin problemas, ya que combina un array con un valor simple.

```text
======================================================================
7.1-b explain de find({ tags: 'office' })
======================================================================
{
  indexName: 'idx_tags',
  isMultiKey: true,
  multiKeyPaths: {
    tags: [
      'tags'
    ]
  },
  totalKeysExamined: 2,
  nReturned: 2
}
```
*Figura 14: explain del índice multikey sobre `tags`.*

```text
======================================================================
7.1-c Claves por índice (validate)
======================================================================
{
  _id_: 5,
  idx_tags: 18,
  idx_texto_productos: 33
}
Total de tags en la colección: 18
```
*Figura 15: Claves por índice: 18 entradas para 5 documentos.*

### 7.2 Colección transitoria con índice TTL

Para la segunda parte creamos la colección `cart_sessions` con un índice TTL sobre el campo `updated_at`, de manera que cada sesión de carrito se borre automáticamente una vez pasados 30 minutos (1800 segundos) desde su última modificación, en la siguiente revisión del TTL monitor. Los comandos ejecutados fueron los siguientes:

```javascript
db.createCollection("cart_sessions")
db.cart_sessions.createIndex(
  { updated_at: 1 },
  { expireAfterSeconds: 1800, name: "ttl_updated_at" }
)
```

Un proceso en segundo plano, el TTL monitor, corre cada 60 segundos y borra los documentos con `updated_at + 1800 s` anterior al momento actual. El campo debe ser de tipo `Date`. Para que la expiración cuente desde la última modificación, cada actualización del carrito tiene que renovar `updated_at`, por ejemplo con `$currentDate: { updated_at: true }`.

Para probar el índice insertamos cuatro sesiones. `S1`, recién creada, siguió en la colección. `S2` tenía 10 minutos de antigüedad y se modificó con `$currentDate`, así que su conteo volvió a empezar y tampoco se borró. `S3` llevaba 31 minutos sin cambios y el TTL la borró a los 50 segundos aproximadamente. `S4` también tenía 31 minutos, pero su fecha estaba guardada como texto, y siguió en la colección porque el TTL ignora los valores que no son de tipo `Date`.

En las capturas, las horas aparecen en UTC (la `Z` de `ISODate`): MongoDB guarda las fechas en UTC, y La Plata está en UTC−03.

```text
======================================================================
P6 - Esperando al TTL monitor (hasta 2 minutos)...
======================================================================
   0 s -> sesiones: ["S1","S2","S3","S4"]
  10 s -> sesiones: ["S1","S2","S3","S4"]
  20 s -> sesiones: ["S1","S2","S3","S4"]
  30 s -> sesiones: ["S1","S2","S3","S4"]
  40 s -> sesiones: ["S1","S2","S3","S4"]
  50 s -> sesiones: ["S1","S2","S4"]
OK: el TTL borró la sesión S3 automáticamente
```
*Figura 16: Espera al TTL monitor: S3 desaparece a los 50 segundos.*

---

## Ejercicio 8: Agregación I (métricas de ventas por cliente)

En el Ejercicio 8 realizamos un pipeline de agregación que calcula, para cada cliente, la cantidad de órdenes completadas (enviadas o entregadas), la facturación total y el ticket promedio. Obtuvimos que dos clientes tienen ventas completadas: Esteban Morales facturó `239.99` y Mariana Costa `189.5`, con una orden cada uno. El pipeline ejecutado fue el siguiente:

```javascript
db.orders.aggregate([
  { $match: { status: { $in: ["shipped", "delivered"] } } },
  { $group: {
      _id: "$customer.customer_id",
      nombre_cliente:    { $first: "$customer.name" },
      cantidad_ordenes:  { $sum: 1 },
      facturacion_total: { $sum: "$total" },
      ticket_promedio:   { $avg: "$total" } } },
  { $project: { _id: 0, customer_id: "$_id", nombre_cliente: 1, cantidad_ordenes: 1,
      facturacion_total: { $round: ["$facturacion_total", 2] },
      ticket_promedio:   { $round: ["$ticket_promedio", 2] } } },
  { $sort: { facturacion_total: -1 } }
])
```

Cada etapa del pipeline cumple una función. El `$match` va al comienzo porque reduce la cantidad de documentos que procesan las etapas siguientes y, al estar al inicio, puede aprovechar un índice sobre `status`. En el `$group` el campo `_id` define la clave de agrupamiento, que es el cliente: `$sum: 1` cuenta las órdenes, `$sum: "$total"` suma la facturación y `$avg` calcula el ticket promedio. El nombre del cliente se toma con `$first`, porque se repite igual en todas sus órdenes (está guardado dentro de cada una). Finalmente, `$project` redondea los importes a 2 decimales y `$sort` ordena a los clientes de mayor a menor facturación.

Para ver el efecto del filtro, ejecutamos también el pipeline sin el `$match` (P3). Con el filtro, Esteban Morales (`CUST-101`) aparece con 1 orden por `239.99`, Mariana Costa (`CUST-102`) con 1 orden por `189.5`, y Lucía (`CUST-103`) no aparece. Sin el filtro, Esteban pasa a tener 2 órdenes por `1037.99`, con un ticket promedio de `519`, Mariana sigue igual y Lucía aparece con 1 orden de `45`.

La comparación muestra el efecto del filtro: la orden `ORD-2026-003` de Esteban (`798`) está en `processing`, y la única de Lucía está en `pending_payment`, así que ninguna cuenta como venta completada. Las dos ventas que sí cuentan suman `429.49`.

```text
======================================================================
Ej 8 - Facturación por cliente (órdenes shipped o delivered)
======================================================================
[
  {
    nombre_cliente: 'Esteban Morales',
    cantidad_ordenes: 1,
    customer_id: 'CUST-101',
    facturacion_total: 239.99,
    ticket_promedio: 239.99
  },
  {
    nombre_cliente: 'Mariana Costa',
    cantidad_ordenes: 1,
    customer_id: 'CUST-102',
    facturacion_total: 189.5,
    ticket_promedio: 189.5
  }
]

======================================================================
P1 - Resultado de la etapa $match sola
======================================================================
[
  {
    order_number: 'ORD-2026-001',
    customer: {
      customer_id: 'CUST-101'
    },
    total: 239.99,
    status: 'shipped'
  },
  {
    order_number: 'ORD-2026-002',
    customer: {
      customer_id: 'CUST-102'
    },
    total: 189.5,
    status: 'delivered'
  }
]

======================================================================
P2 - Cantidad de órdenes por estado
======================================================================
[
  {
    _id: 'delivered',
    cantidad: 1
  },
  {
    _id: 'pending_payment',
    cantidad: 1
  },
  {
    _id: 'processing',
    cantidad: 1
  },
  {
    _id: 'shipped',
    cantidad: 1
  }
]
```
*Figura 17: Reporte por cliente, etapa `$match` y órdenes por estado.*

```text
======================================================================
P3 - Mismo agrupamiento SIN filtrar por estado (comparación)
======================================================================
[
  {
    nombre_cliente: 'Esteban Morales',
    cantidad_ordenes: 2,
    customer_id: 'CUST-101',
    facturacion_total: 1037.99,
    ticket_promedio: 519
  },
  {
    nombre_cliente: 'Mariana Costa',
    cantidad_ordenes: 1,
    customer_id: 'CUST-102',
    facturacion_total: 189.5,
    ticket_promedio: 189.5
  },
  {
    nombre_cliente: 'Lucía Bianchi',
    cantidad_ordenes: 1,
    customer_id: 'CUST-103',
    facturacion_total: 45,
    ticket_promedio: 45
  }
]

======================================================================
P4 - Facturación total de las órdenes completadas
======================================================================
[
  {
    total: 429.49
  }
]
```
*Figura 18: Comparación sin filtro y facturación total.*

---

## Ejercicio 9: Agregación II (`$unwind` y ranking de ventas)

En el Ejercicio 9 armamos un ranking de los productos más vendidos. Para eso separamos los ítems de cada orden con `$unwind` y luego sumamos las unidades vendidas de cada producto. Obtuvimos que se vendieron 6 unidades de 4 productos. El monitor y el hub lideran con 2 unidades cada uno, y el mouse (`ELEC-004`) no tuvo ventas. El pipeline ejecutado fue el siguiente:

```javascript
db.orders.aggregate([
  { $match: { status: { $nin: ["cancelled", "pending_payment"] } } },
  { $unwind: "$items" },
  { $group: { _id: "$items.sku",
              product_name:     { $first: "$items.name" },
              total_units_sold: { $sum: "$items.quantity" } } },
  { $project: { _id: 0, sku: "$_id", product_name: 1, total_units_sold: 1 } },
  { $sort: { total_units_sold: -1, sku: 1 } }
])
```

El ranking quedó encabezado por `ELEC-003` (Monitor 27'' 4K IPS) y `ELEC-005` (Hub USB-C 8 en 1), con 2 unidades cada uno, seguidos por `ELEC-001` (Auriculares Inalámbricos Pro) y `ELEC-002` (Teclado Mecánico Custom), con 1 unidad cada uno. Los productos empatados se ordenan por `sku`.

Para resolverlo tuvimos en cuenta lo siguiente. La etapa `$unwind` desarma el array `items` y genera un documento por cada ítem (P1): como `ORD-2026-001` tiene 2 ítems, aparece 2 veces, y de 3 órdenes se obtienen 4 documentos. En cada uno, `items` pasa a ser un solo objeto que se puede agrupar por `items.sku`. En cuanto al orden de las etapas, la consigna menciona primero `$unwind` y después la exclusión de estados, pero ubicamos el `$match` antes, porque el estado pertenece a la orden y no al ítem. Filtrar primero evita desanidar ítems que después se descartan y permite usar un índice. Con la prueba P3 verificamos que, con el `$match` después del `$unwind`, el resultado es idéntico.

El filtro de estados también influye en el resultado (P2): sin excluirlos, el hub sube a 3 unidades y pasa al primer lugar, porque se suma la unidad de `ORD-2026-004`, que está en `pending_payment`.

```text
======================================================================
Ej 9 - Ranking de unidades vendidas por producto
======================================================================
[
  {
    product_name: "Monitor 27'' 4K IPS",
    total_units_sold: 2,
    sku: 'ELEC-003'
  },
  {
    product_name: 'Hub USB-C 8 en 1',
    total_units_sold: 2,
    sku: 'ELEC-005'
  },
  {
    product_name: 'Auriculares Inalámbricos Pro',
    total_units_sold: 1,
    sku: 'ELEC-001'
  },
  {
    product_name: 'Teclado Mecánico Custom',
    total_units_sold: 1,
    sku: 'ELEC-002'
  }
]
```
*Figura 19: Ranking de unidades vendidas.*

```text
======================================================================
P1 - Documentos después de $match + $unwind
======================================================================
[
  {
    order_number: 'ORD-2026-001',
    items: {
      sku: 'ELEC-001',
      quantity: 1
    },
    status: 'shipped'
  },
  {
    order_number: 'ORD-2026-001',
    items: {
      sku: 'ELEC-005',
      quantity: 2
    },
    status: 'shipped'
  },
  {
    order_number: 'ORD-2026-003',
    items: {
      sku: 'ELEC-003',
      quantity: 2
    },
    status: 'processing'
  },
  {
    order_number: 'ORD-2026-002',
    items: {
      sku: 'ELEC-002',
      quantity: 1
    },
    status: 'delivered'
  }
]
```
*Figura 20: Documentos después de `$unwind` (P1).*

```text
======================================================================
P2 - Ranking SIN excluir estados (comparación)
======================================================================
[
  {
    product_name: 'Hub USB-C 8 en 1',
    total_units_sold: 3,
    sku: 'ELEC-005'
  },
  {
    product_name: "Monitor 27'' 4K IPS",
    total_units_sold: 2,
    sku: 'ELEC-003'
  },
  {
    product_name: 'Auriculares Inalámbricos Pro',
    total_units_sold: 1,
    sku: 'ELEC-001'
  },
  {
    product_name: 'Teclado Mecánico Custom',
    total_units_sold: 1,
    sku: 'ELEC-002'
  }
]
```
*Figura 21: Ranking sin excluir estados (P2).*

---

## Ejercicio 10: Agregación III (cruce entre colecciones con `$lookup`)

En el Ejercicio 10 cruzamos las colecciones `orders` y `products` con `$lookup`, para agregar a cada ítem de una orden la categoría (`category`) y las especificaciones (`specs`) del producto correspondiente. Obtuvimos las 4 órdenes con su estructura original y con cada ítem enriquecido con esos datos del catálogo. Para que el cruce fuera eficiente creamos antes un índice único sobre el `sku` de los productos: el `$lookup` lo utilizó y realizó una búsqueda por ítem (5 en total), sin recorrer la colección completa. El script ejecutado fue el siguiente:

```javascript
db.products.createIndex({ sku: 1 }, { unique: true, name: "idx_sku_unico" })
db.orders.aggregate([
  { $unwind: { path: "$items", includeArrayIndex: "posicion_item" } },
  { $lookup: { from: "products", localField: "items.sku", foreignField: "sku", as: "producto" } },
  { $set: { "items.category": { $first: "$producto.category" },
            "items.specs":    { $first: "$producto.specs" } } },
  { $unset: "producto" },
  { $sort: { _id: 1, posicion_item: 1 } },
  { $group: { _id: "$_id", orden: { $first: "$$ROOT" }, items: { $push: "$items" } } },
  { $replaceRoot: { newRoot: { $mergeObjects: ["$orden", { items: "$items" }] } } },
  { $unset: "posicion_item" },
  { $sort: { order_number: 1 } }
])
```

El pipeline sigue cuatro pasos. Primero, `$unwind` genera un documento por ítem, y la opción `includeArrayIndex` guarda la posición original de cada uno para después rearmar el array en el mismo orden. Luego, `$lookup` busca en `products` el producto de cada ítem, usando `items.sku` como campo local y `sku` como campo de la otra colección; el resultado llega como un array en el campo `producto`. A continuación, `$set` copia `category` y `specs` dentro del ítem, tomando con `$first` el único producto encontrado. Finalmente, `$group` y `$replaceRoot` vuelven a juntar los ítems de cada orden con `$push` y restituyen la orden completa (`$$ROOT`) con el array `items` ya enriquecido.

El resultado mostró que cada ítem recibió la categoría correspondiente: en `ORD-001` quedaron `audio` y `accessories`, en `ORD-002` `peripherals`, en `ORD-003` `displays` y en `ORD-004` `accessories`. La prueba P2 confirmó que las 4 órdenes conservan su estructura original, con los mismos campos, la misma cantidad de ítems y en el mismo orden. Con la P3 comprobamos que la colección `orders` no se modificó, ya que `aggregate` solo lee y el enriquecimiento existe únicamente en el resultado. La P4 obtuvo el mismo resultado con una variante sin `$unwind`, que usa un solo `$lookup` sobre el array y `$map`. A su vez, el `explain` del `$lookup` (P5) mostró que se usó el índice `idx_sku_unico`, sin escaneos completos de la colección, con 5 claves y 5 documentos examinados.

La variante P4 es más eficiente. Cuando `localField` es un array, `$lookup` trae de una vez todos los productos de la orden y `$map` los reparte entre los ítems. Así se evitan el `$unwind`, el `$sort` y el `$group`, que en volúmenes grandes ocupan memoria.

### Análisis crítico: `$lookup` frente al modelo embebido (punto 4 de la consigna)

Cuando se utiliza `$lookup`, la información de la otra colección se recupera en el momento de la consulta, por lo que cada lectura implica más trabajo para la base de datos. Con el modelo embebido, en cambio, los datos ya están dentro del documento y no hace falta ese cruce, aunque hay que mantener la información duplicada. En sistemas con muchas consultas simultáneas, esa diferencia se multiplica.

- **Latencia.** Como `products` tiene un índice sobre `sku`, cada documento que entra al `$lookup` genera una búsqueda en otra colección: en la P5 fueron 5 búsquedas para 4 órdenes. Con índice cada búsqueda es rápida, pero los tiempos se acumulan y la consulta no termina hasta resolver la última. Sin índice en `foreignField`, MongoDB tendría que leer la colección `products` completa, ya sea en cada búsqueda o una sola vez para armar una tabla en memoria (*hash join*), y el costo crecería con el tamaño de ambas colecciones. En un cluster con *sharding*, si las colecciones están en distintos nodos, se agrega latencia de red.
- **CPU.** El servidor ejecuta en cada consulta trabajo que con datos embebidos no existiría: recorrer el índice, traer los productos, armar los arrays de resultados y, en este pipeline, desanidar, ordenar y reagrupar. Con muchas consultas simultáneas ese trabajo compite por CPU con el resto de las operaciones.
- **Memoria.** Los arrays que genera `$lookup` y las etapas bloqueantes (`$sort`, `$group`) se arman en memoria y, cuando procesan muchos documentos, pueden consumir bastante. Etapas como `$sort` y `$group` tienen un límite de 100 MB; desde MongoDB 6.0, si lo superan, escriben archivos temporales en disco de forma predeterminada (`allowDiskUse`), lo que evita el error pero hace más lenta la consulta. Otros límites no se resuelven con el disco: el array que arma `$push`, por ejemplo, tiene su propio tope y, si se supera, la consulta falla. Por eso conviene reducir cuanto antes la cantidad de documentos que llegan a esas etapas. Además, cada lectura carga en caché páginas de dos colecciones en vez de una.
- **Modelo embebido o desnormalizado.** Si el ítem de la orden ya guarda lo que se necesita mostrar, como hoy guarda `name` y `unit_price`, la orden se lee con una sola búsqueda de un documento, sin cruces, y la lectura es atómica. El costo es duplicar datos y tener que propagar los cambios. Para una orden, ese duplicado es deseable, porque registra cómo era el producto al momento de la compra.
- **Criterio.** Conviene embeber los datos que se leen juntos y cambian poco, y reservar `$lookup` para reportes o cruces ocasionales, siempre con índice en `foreignField`. El diseño del esquema debe seguir los patrones de acceso de la aplicación, no la normalización relacional.

```text
======================================================================
Ej 10 - Órdenes con cada ítem enriquecido con category y specs
======================================================================
[
  {
    _id: ObjectId('6b0b4e4d18b3162796a18654'),
    order_number: 'ORD-2026-001',
    customer: {
      customer_id: 'CUST-101',
      name: 'Esteban Morales',
      email: 'esteban@example.com',
      tier: 'gold'
    },
    items: [
      {
        sku: 'ELEC-001',
        name: 'Auriculares Inalámbricos Pro',
        unit_price: 149.99,
        quantity: 1,
        subtotal: 149.99,
        category: 'audio',
        specs: {
          battery_hours: 30,
          bluetooth_version: '5.3',
          anc: true,
          weight_grams: 250
        }
      },
      {
        sku: 'ELEC-005',
        name: 'Hub USB-C 8 en 1',
        unit_price: 45,
        quantity: 2,
        subtotal: 90,
        category: 'accessories',
        specs: {
          power_delivery: 100,
          ports_count: 8,
          hdmi_support: '4k@60hz'
        }
      }
    ],
    shipping_address: {
      street: 'Calle 50 450',
      city: 'La Plata',
      province: 'Buenos Aires',
      postal_code: '1900'
    },
    payment: {
      method: 'credit_card',
      status: 'completed',
      installments: 3
    },
    total: 239.99,
    status: 'shipped',
    created_at: ISODate('2026-02-01T14:32:00.000Z')
  },
  {
    _id: ObjectId('6b0b4e4d18b3162796a18657'),
    order_number: 'ORD-2026-002',
    customer: {
      customer_id: 'CUST-102',
      name: 'Mariana Costa',
      email: 'mcosta@example.com',
      tier: 'regular'
    },
    items: [
      {
        sku: 'ELEC-002',
        name: 'Teclado Mecánico Custom',
        unit_price: 189.5,
        quantity: 1,
        subtotal: 189.5,
        category: 'peripherals',
        specs: {
          switches: 'Gateron Brown',
          hot_swappable: true,
          layout: '75%',
          connection: [
            'usb-c',
            'wireless'
          ]
        }
      }
    ],
    shipping_address: {
      street: 'Av. Corrientes 1200'
```
*Figura 22: Órdenes enriquecidas, parte 1.*

```text
      city: 'CABA',
      province: 'Buenos Aires',
      postal_code: '1043'
    },
    payment: {
      method: 'transfer',
      status: 'completed',
      installments: 1
    },
    total: 189.5,
    status: 'delivered',
    created_at: ISODate('2026-02-03T11:15:00.000Z')
  },
  {
    _id: ObjectId('6b0b4e4d18b3162796a18655'),
    order_number: 'ORD-2026-003',
    customer: {
      customer_id: 'CUST-101',
      name: 'Esteban Morales',
      email: 'esteban@example.com',
      tier: 'gold'
    },
    items: [
      {
        sku: 'ELEC-003',
        name: "Monitor 27'' 4K IPS",
        unit_price: 399,
        quantity: 2,
        subtotal: 798,
        category: 'displays',
        specs: {
          resolution: '3840x2160',
          refresh_rate: 60,
          panel: 'IPS',
          ports: [
            'hdmi',
            'displayport',
            'usb-c'
          ]
        }
      }
    ],
    shipping_address: {
      street: 'Calle 50 450',
      city: 'La Plata',
      province: 'Buenos Aires',
      postal_code: '1900'
    },
    payment: {
      method: 'credit_card',
      status: 'completed',
      installments: 6
    },
    total: 798,
    status: 'processing',
    created_at: ISODate('2026-02-15T09:40:00.000Z')
  },
  {
    _id: ObjectId('6b0b4e4d18b3162796a18656'),
    order_number: 'ORD-2026-004',
    customer: {
      customer_id: 'CUST-103',
      name: 'Lucía Bianchi',
      email: 'lbianchi@example.com',
      tier: 'regular'
    },
    items: [
      {
        sku: 'ELEC-005',
        name: 'Hub USB-C 8 en 1',
        unit_price: 45,
        quantity: 1,
        subtotal: 45,
        category: 'accessories',
        specs: {
          power_delivery: 100,
          ports_count: 8,
          hdmi_support: '4k@60hz'
        }
      }
    ],
    shipping_address: {
      street: 'Bv. Chacabuco 780',
```
*Figura 23: Órdenes enriquecidas, parte 2.*

```text
      city: 'Córdoba',
      province: 'Córdoba',
      postal_code: '5000'
    },
    payment: {
      method: 'credit_card',
      status: 'pending',
      installments: 1
    },
    total: 45,
    status: 'pending_payment',
    created_at: ISODate('2026-02-18T16:05:00.000Z')
  }
]
```
*Figura 24: Órdenes enriquecidas, parte 3.*

```text
======================================================================
P2 - Campos y cantidad de ítems: original vs enriquecida
======================================================================
{
  order_number: 'ORD-2026-001',
  mismos_campos: true,
  items_original: 2,
  items_enriquecida: 2,
  mismo_orden_de_items: true
}
{
  order_number: 'ORD-2026-002',
  mismos_campos: true,
  items_original: 1,
  items_enriquecida: 1,
  mismo_orden_de_items: true
}
{
  order_number: 'ORD-2026-003',
  mismos_campos: true,
  items_original: 1,
  items_enriquecida: 1,
  mismo_orden_de_items: true
}
{
  order_number: 'ORD-2026-004',
  mismos_campos: true,
  items_original: 1,
  items_enriquecida: 1,
  mismo_orden_de_items: true
}

======================================================================
P3 - La colección orders no se modificó
======================================================================
{
  items: [
    {
      sku: 'ELEC-001',
      name: 'Auriculares Inalámbricos Pro',
      unit_price: 149.99,
      quantity: 1,
      subtotal: 149.99
    },
    {
      sku: 'ELEC-005',
      name: 'Hub USB-C 8 en 1',
      unit_price: 45,
      quantity: 2,
      subtotal: 90
    }
  ]
}

======================================================================
P4 - Variante sin $unwind/$group ($lookup + $map)
======================================================================
{
  order_number: 'ORD-2026-001',
  items: [
    'ELEC-001 -> audio',
    'ELEC-005 -> accessories'
  ]
}
{
  order_number: 'ORD-2026-002',
  items: [
    'ELEC-002 -> peripherals'
  ]
}
{
  order_number: 'ORD-2026-003',
  items: [
    'ELEC-003 -> displays'
  ]
}
{
  order_number: 'ORD-2026-004',
  items: [
    'ELEC-005 -> accessories'
  ]
}
```
*Figura 25: Estructura conservada (P2), colección sin cambios (P3) y variante sin `$unwind` (P4).*

```text
======================================================================
P5 - explain del $lookup (etapa $lookup)
======================================================================
{
  totalDocsExamined: Long('5'),
  totalKeysExamined: Long('5'),
  collectionScans: Long('0'),
  indexesUsed: [
    'idx_sku_unico'
  ],
  nReturned: Long('5'),
  executionTimeMillisEstimate: Long('1')
}
```
*Figura 26: Explain de la etapa `$lookup` (P5).*

---

## Ejercicio 11: Agregación IV (procesamiento multifacético con `$facet`)

En el Ejercicio 11 utilizamos la etapa `$facet` para obtener dos reportes del catálogo en una misma consulta: uno por categoría y otro por estado de stock. Como resultado, `$facet` devolvió un solo documento con los dos reportes, calculados a partir de una única lectura de la colección `products`. El pipeline ejecutado fue el siguiente:

```javascript
db.products.aggregate([
  { $facet: {
      by_category: [
        { $group: { _id: "$category", cantidad_productos: { $sum: 1 }, precio_promedio: { $avg: "$price" } } },
        { $project: { _id: 0, category: "$_id", cantidad_productos: 1, precio_promedio: { $round: ["$precio_promedio", 2] } } },
        { $sort: { cantidad_productos: -1, category: 1 } } ],
      stock_status: [
        { $group: { _id: "$status", cantidad_productos: { $sum: 1 }, stock_total: { $sum: "$stock" } } },
        { $project: { _id: 0, status: "$_id", cantidad_productos: 1, stock_total: 1 } },
        { $sort: { cantidad_productos: -1, status: 1 } } ]
  } }
])
```

En la faceta `by_category`, `peripherals` tiene 2 productos con un precio promedio de `124.70`, mientras que `accessories`, `audio` y `displays` tienen 1 producto cada una, con precios de `45.00`, `149.99` y `399.00`. En la faceta `stock_status` hay 4 productos activos (`active`) con un stock total de `125` y 1 producto sin stock (`out_of_stock`).

Elegimos `$facet` porque recibe los documentos una sola vez y los pasa a varios sub-pipelines independientes; sin esta etapa harían falta dos consultas y dos lecturas de la colección. Comprobamos que las facetas son independientes: ejecutada por separado, cada una da el mismo resultado (P2), y entre las dos cubren los 5 productos (P3). También verificamos que un `$match` ubicado antes del `$facet` filtra la entrada de todas las facetas a la vez (P4): con `stock > 0` queda afuera el mouse, `peripherals` baja a 1 producto (`189.50`) y desaparece `out_of_stock`. Como control adicional, calculamos los valores a mano: el precio promedio de `peripherals` es $(189.50 + 59.90) / 2 = 124.70$, y el stock de los productos activos suma $45 + 12 + 8 + 60 = 125$.

```text
======================================================================
Ej 11 - $facet: by_category y stock_status en una sola pasada
======================================================================
[
  {
    by_category: [
      {
        cantidad_productos: 2,
        category: 'peripherals',
        precio_promedio: 124.7
      },
      {
        cantidad_productos: 1,
        category: 'accessories',
        precio_promedio: 45
      },
      {
        cantidad_productos: 1,
        category: 'audio',
        precio_promedio: 149.99
      },
      {
        cantidad_productos: 1,
        category: 'displays',
        precio_promedio: 399
      }
    ],
    stock_status: [
      {
        cantidad_productos: 4,
        stock_total: 125,
        status: 'active'
      },
      {
        cantidad_productos: 1,
        stock_total: 0,
        status: 'out_of_stock'
      }
    ]
  }
]
```
*Figura 27: Resultado de `$facet`.*

```text
======================================================================
P4 - $match previo (solo productos con stock): afecta a todas las facetas
======================================================================
[
  {
    by_category: [
      {
        cantidad_productos: 1,
        category: 'accessories',
        precio_promedio: 45
      },
      {
        cantidad_productos: 1,
        category: 'audio',
        precio_promedio: 149.99
      },
      {
        cantidad_productos: 1,
        category: 'displays',
        precio_promedio: 399
      },
      {
        cantidad_productos: 1,
        category: 'peripherals',
        precio_promedio: 189.5
      }
    ],
    stock_status: [
      {
        cantidad_productos: 4,
        stock_total: 125,
        status: 'active'
      }
    ]
  }
]
```
*Figura 28: `$match` previo aplicado a ambas facetas (P4).*

---

## Ejercicio 12: Integridad con `$jsonSchema`

En el Ejercicio 12 agregamos a la colección `products` un validador con `$jsonSchema`, que define qué campos son obligatorios y qué tipo y valores puede tener cada uno. El validador quedó activo en modo `strict` y con acción `error`, es decir, controla todas las inserciones y actualizaciones y rechaza las que no cumplen. Al probar una inserción con datos incorrectos, MongoDB la rechazó con el código `121` y detalló en `schemaRulesNotSatisfied` las 5 reglas que no se cumplían. El comando ejecutado para aplicar el validador fue el siguiente:

```javascript
db.runCommand({
  collMod: "products",
  validator: { $jsonSchema: {
    bsonType: "object",
    required: ["sku", "name", "price", "stock", "status"],
    properties: {
      sku:    { bsonType: "string", pattern: "^[A-Z]{4}-[0-9]{3}$" },
      name:   { bsonType: "string" },
      price:  { bsonType: ["double", "decimal"], minimum: 0, exclusiveMinimum: true },
      stock:  { bsonType: "int", minimum: 0 },
      status: { enum: ["active", "out_of_stock", "discontinued"] }
    } } },
  validationLevel: "strict",
  validationAction: "error"
})
```

*(En el script, cada propiedad tiene también un `description`, que MongoDB incluye en el mensaje de error.)*

Aplicamos el validador con esta configuración por varias razones. Por defecto MongoDB no exige ningún esquema, y `$jsonSchema` agrega un control de calidad en el propio motor: aunque una aplicación tenga un error, la base no acepta documentos inválidos. Con `validationLevel: "strict"` se validan todas las inserciones y actualizaciones; con `moderate`, en cambio, solo se validarían las actualizaciones de documentos que ya cumplían la regla. Con `validationAction: "error"` la operación inválida se rechaza, mientras que con `warn` solo quedaría registrada en el log. Además, `exclusiveMinimum: true` convierte el `minimum: 0` en "estrictamente mayor que 0". También verificamos que los 5 productos existentes cumplen la regla: la consulta con `$nor` del esquema devolvió `0`.

**Inserción errónea** (`sku: "elec-6"`, `name: 12345`, `price: -10.5`, `stock: 3.5`, `status: "deleted"`): MongoDB devolvió `Document failed validation` (código `121`) con esta estructura en `errInfo.details.schemaRulesNotSatisfied`:

| `propertyName` | `operatorName` | `reason` | `consideredValue` |
| :--- | :--- | :--- | :--- |
| `sku` | `pattern` | regular expression did not match | `"elec-6"` |
| `name` | `bsonType` | type did not match (llegó `int`) | `12345` |
| `price` | `minimum` + `exclusiveMinimum` | comparison failed | `-10.5` |
| `stock` | `bsonType` | type did not match (llegó `double`) | `3.5` |
| `status` | `enum` | value was not found in enum | `"deleted"` |

**Casos adicionales:** se probaron 8 casos con una sola violación cada uno, y todos fueron rechazados: falta `price`, `sku` de 3 letras, `sku` en minúsculas, precio `0`, precio como texto, stock negativo, `status` fuera del enum y precio entero `100`. Los dos documentos válidos se aceptaron. También se rechazó un `updateOne` que ponía `stock` en `-5`, lo que confirma que `strict` controla las actualizaciones; `ELEC-001` siguió con stock `45`. Al final se borraron los 2 productos de prueba y el catálogo volvió a tener 5.

**Observación sobre los tipos:** un precio de `100` escrito en `mongosh` sin decimales se guarda como `int`, y la regla lo rechaza aunque el valor sea válido. Se resuelve enviándolo como `NumberDecimal("100.00")` (o como `double`). Al validar por `bsonType`, la aplicación tiene que enviar el tipo exacto.

```text
======================================================================
12.1 - Aplicación del validador con collMod
======================================================================
{
  ok: 1
}

======================================================================
12.2 - Opciones de la colección products
======================================================================
{
  validationLevel: 'strict',
  validationAction: 'error',
  campos_obligatorios: [
    'sku',
    'name',
    'price',
    'stock',
    'status'
  ]
}

======================================================================
12.2 - Productos existentes que NO cumplen el esquema
======================================================================
0
```
*Figura 29: Aplicación del validador y opciones de la colección.*

```text
======================================================================
12.3 - Inserción errónea: mensaje de error completo (para la captura)
======================================================================
Código: 121 | Mensaje: Document failed validation
{
  failingDocumentId: ObjectId('6b0b53954e5865546ffbe291'),
  details: {
    operatorName: '$jsonSchema',
    title: 'Validación del catálogo de productos',
    schemaRulesNotSatisfied: [
      {
        operatorName: 'properties',
        propertiesNotSatisfied: [
          {
            propertyName: 'sku',
            description: 'string obligatorio: 4 letras mayúsculas, guion y 3 números (ej: ELEC-001)',
            details: [
              {
                operatorName: 'pattern',
                specifiedAs: {
                  pattern: '^[A-Z]{4}-[0-9]{3}$'
                },
                reason: 'regular expression did not match',
                consideredValue: 'elec-6'
              }
            ]
          },
          {
            propertyName: 'name',
            description: 'string obligatorio',
            details: [
              {
                operatorName: 'bsonType',
                specifiedAs: {
                  bsonType: 'string'
                },
                reason: 'type did not match',
                consideredValue: 12345,
                consideredType: 'int'
              }
            ]
          },
          {
            propertyName: 'price',
            description: 'número double o decimal obligatorio, estrictamente mayor a 0',
            details: [
              {
                operatorName: 'minimum',
                specifiedAs: {
                  minimum: 0,
                  exclusiveMinimum: true
                },
                reason: 'comparison failed',
                consideredValue: -10.5
              }
            ]
          },
          {
            propertyName: 'stock',
            description: 'entero (int) obligatorio, mayor o igual a 0',
            details: [
              {
                operatorName: 'bsonType',
                specifiedAs: {
                  bsonType: 'int'
                },
                reason: 'type did not match',
                consideredValue: 3.5,
                consideredType: 'double'
              }
            ]
          },
          {
            propertyName: 'status',
            description: 'obligatorio: active, out_of_stock o discontinued',
            details: [
              {
                operatorName: 'enum',
                specifiedAs: {
                  enum: [
                    'active',
                    'out_of_stock',
                    'discontinued'
                  ]
                },
                reason: 'value was not found in enum',
                consideredValue: 'deleted'
              }
            ]
          }
        ]
      }
    ]
  }
}
```
*Figura 30: Estructura JSON del error (`schemaRulesNotSatisfied`).*

```text
======================================================================
P1 - Casos individuales (una sola regla violada por caso)
======================================================================
RECHAZADO | 1. falta el campo price (required) | regla: ["required:price"]
RECHAZADO | 2. sku con 3 letras (pattern) | regla: ["properties:sku"]
RECHAZADO | 3. sku en minúsculas (pattern) | regla: ["properties:sku"]
RECHAZADO | 4. price = 0 (exclusiveMinimum: debe ser > 0) | regla: ["properties:price"]
RECHAZADO | 5. price como texto (bsonType) | regla: ["properties:price"]
RECHAZADO | 6. stock negativo (minimum 0) | regla: ["properties:stock"]
RECHAZADO | 7. status fuera del enum | regla: ["properties:status"]
RECHAZADO | 8. price entero 100 (en mongosh 100 se guarda como int, no double) | regla: ["properties:price"]
ACEPTADO  | 9. price 100 como Decimal128 (válido)
ACEPTADO  | 10. documento correcto, stock 0 y status discontinued (válido)

======================================================================
P2 - Actualización que viola el esquema
======================================================================
RECHAZADO | Plan executor error during update :: caused by :: Document failed validation
{
  sku: 'ELEC-001',
  stock: 45
}

======================================================================
Limpieza de los productos de prueba
======================================================================
{
  acknowledged: true,
  deletedCount: 2
}
Productos en el catálogo: 5
```
*Figura 31: Casos individuales, actualización rechazada y limpieza.*

---

## Conclusión

A lo largo del trabajo aplicamos los principales conceptos de MongoDB sobre la base `ecommerce_db`: consultas sobre subdocumentos y arrays, índices de distintos tipos, pipelines de agregación y validación de esquemas. Todos los resultados obtenidos coincidieron con los esperados.

Los ejercicios mostraron que la forma de escribir una consulta influye tanto en el resultado como en el rendimiento. Sin `$elemMatch`, la búsqueda sobre las reviews devolvió a `ELEC-001` como falso positivo, y comparar un subdocumento completo no devolvió ninguna orden. En el Ejercicio 3, el índice compuesto redujo de 4 a 2 los documentos examinados y evitó el ordenamiento en memoria, aunque con tan pocos datos el tiempo medido no reflejó esa mejora.

También vimos que el diseño del modelo documental depende de cómo se usan los datos. `$lookup` permite cruzar colecciones, pero agrega trabajo en cada lectura, mientras que guardar los datos dentro de la orden evita ese cruce a cambio de duplicar información. Por último, el validador con `$jsonSchema` rechazó con el código `121` los documentos que no cumplían las reglas, incluido un precio válido enviado como entero, lo que muestra la importancia de controlar el tipo de los datos que llegan a la base.

---

## Verificación del problema ecommerce

### Supuestos y decisiones

- **Ejercicio 3:** como el enunciado no tiene punto 1 ni ejercicios 4 y 5, se resolvió en dos partes, `$all` / `$elemMatch` y `explain`, como se explica en esa sección.
- **Ejercicio 6:** se mantuvo el índice pedido (`name` + `tags`) y se explicó por qué `"wireless"` no aparece. Como prueba adicional se mostró el índice comodín.
- **Ejercicio 9:** el `$match` se ubicó antes del `$unwind` por eficiencia; se verificó que el resultado es idéntico.
- **Ejercicio 10:** se creó un índice único sobre `products.sku` para que el `$lookup` no recorra toda la colección.

### Verificación realizada

| Ej. | Prueba | Esperado | Obtenido |
| :--- | :--- | :--- | :--- |
| Carga | `mongoimport` + tipos | 5 y 4 documentos; 5 `double`, 5 `int`, 9 fechas `Date` | ✓ coincide |
| 1 | Filtro con notación de punto | `ORD-001` y `ORD-003`; igualdad de subdocumento = `0` | ✓ coincide |
| 2 | Proyección | 4 docs con 3 campos; error al mezclar inclusión y exclusión | ✓ coincide |
| 3A | `$all` / `$elemMatch` | `ELEC-004`; falso positivo `ELEC-001` eliminado con `$elemMatch` | ✓ coincide |
| 3B | `explain` sin índice / con índice / `COLLSCAN` | 4→2 documentos examinados; `SORT` sí→no | ✓ coincide |
| 6 | Búsqueda de texto | `"wireless"` = `0`; `ELEC-004` con score máximo; comodín encuentra `ELEC-002` | ✓ coincide |
| 7 | Multikey y TTL | `isMultiKey` `true`; 18 claves; parallel arrays rechazado; `S3` borrada | ✓ coincide |
| 8 | Facturación por cliente | `239.99` y `189.5`; total `429.49` | ✓ coincide |
| 9 | Ranking con `$unwind` | `2, 2, 1, 1` (6 unidades) | ✓ coincide |
| 10 | `$lookup` | Estructura conservada; `idx_sku_unico` usado, 0 `COLLSCAN` | ✓ coincide |
| 11 | `$facet` | `peripherals` 2 (`124.70`); `active` 4 (`125`) | ✓ coincide |
| 12 | `$jsonSchema` | Código `121` con 5 violaciones; casos 1-8 rechazados, 9-10 aceptados | ✓ coincide |

### Problemas que encontramos

- **Instalación:** `mongosh` y las Database Tools se instalan por separado del servidor. La primera vez se descargaron en zip y la terminal no los encontraba; se resolvió con los instaladores msi.
- **PATH:** el instalador de las Database Tools no agrega `mongoimport` al `PATH`. Se agregó a mano `C:\Program Files\MongoDB\Tools\100\bin`.
- **Orden de salida y formato:** MongoDB 9 muestra los campos calculados al final (por ejemplo, `sku` en el Ej. 9) y los enteros de 64 bits como `Long('5')` en el `explain`. No afecta los resultados.
- **Tiempo con índice:** con 4 documentos la consulta indexada tardó más (`10 ms` contra `1 ms`). La explicación está en el Ejercicio 3.
