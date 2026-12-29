# Enunciado: Red de Logística y Envíos "AndesExpress"

## Contexto del dominio

**AndesExpress** es una empresa de logística y paquetería que opera en tres regiones de Argentina: **Centro** (nodo en Córdoba), **Litoral** (nodo en Rosario) y **Cuyo** (nodo en Mendoza). Además, cuenta con una **Casa Central** ubicada en La Plata, donde se administran las finanzas, la auditoría y los reportes globales.

Cada región tiene su propia base de datos local con autonomía para operar de forma independiente ante cortes de red, pero todas forman parte de un **único esquema lógico global**.

## Esquema lógico global (simplificado)

* `Sucursal (id_sucursal, nombre, region, direccion, activa)`
* `Cliente (id_cliente, dni_cuit, nombre, email, categoria, saldo_cta_cte, datos_facturacion)`
* `Envio (id_envio, id_cliente, id_sucursal_origen, id_sucursal_destino, region_origen, peso_kg, estado, fecha_creacion, fecha_entrega)`
* `Tarifa (id_tarifa, tipo_servicio, precio_por_kg, vigente_desde, vigente_hasta)`
* `MovimientoStockInsumos (id_movimiento, id_sucursal, tipo_insumo, cantidad, fecha)` *(cajas, precintos, etiquetas térmicas)*

---

## Requerimientos de distribución y operación

### 1. Fragmentación horizontal (por región)
* Las sucursales de cada región consultan y actualizan mayoritariamente los `Envios` cuyo origen (`region_origen`) pertenece a su propia zona.
* Los envíos ya finalizados (`estado = 'ENTREGADO'`) con más de 1 año de antigüedad rara vez se consultan en las sucursales y se archivan para auditoría en Casa Central.

### 2. Fragmentación vertical (por privacidad y rendimiento)
* En las sucursales regionales, los operadores solo necesitan ver datos operativos del cliente (`id_cliente`, `nombre`, `categoria`) para despachar paquetes.
* La información sensible y contable (`dni_cuit`, `saldo_cta_cte`, `datos_facturacion`) solo debe residir y ser administrada en Casa Central (La Plata).

### 3. Replicación
* La tabla `Tarifa` y el catálogo de `Sucursal` se consultan en todas las regiones para cotizar y enrutar cada envío, pero se actualizan muy pocas veces al año (solo desde Casa Central).

### 4. Transacciones globales (Atomicidad / 2PC)
* **Caso A — Transferencia de insumos entre regiones:** Cuando a Rosario le faltan cajas y Mendoza le envía 500 unidades, se debe descontar el stock en el nodo de Mendoza e incrementar el stock en el nodo de Rosario dentro de una misma transacción global.
* **Caso B — Envío interregional con cuenta corriente:** Un cliente corporativo registrado en Córdoba despacha un paquete desde Mendoza pagando con su cuenta corriente. El sistema debe registrar el envío en el nodo de Mendoza y descontar el saldo en el nodo de La Plata (Casa Central).

### 5. Consultas distribuidas y optimización
* La gerencia en La Plata necesita un reporte diario con la **cantidad de envíos en tránsito por región** y el **top 5 de clientes con mayor gasto mensual**.

---

## Consignas propuestas para probar los conceptos

### 1. Diseño de la fragmentación y asignación
* Definí con álgebra relacional los fragmentos horizontales, verticales y/o mixtos de cada tabla.
* Justificá en qué nodo físico (`Córdoba`, `Rosario`, `Mendoza`, `La Plata`) ubicás cada fragmento y qué tablas decidís replicar (y con qué tipo de replicación: síncrona o asíncrona).
* Verificá las tres reglas de corrección de la fragmentación: **completitud, reconstrucción y disyunción**.

### 2. Transparencia
* Escribí una consulta SQL global (sin conocer en qué nodo están los datos) y explicá cómo el SGBDD la reescribe usando los fragmentos y el diccionario de datos (transparencia de localización y fragmentación).

### 3. Protocolo Two-Phase Commit (2PC)
* Trazá paso a paso la ejecución del **Caso B** (envío en Mendoza + débito en La Plata).
* Simulá qué ocurre si el nodo de **La Plata** vota `NO` (saldo insuficiente) o si se cae la conexión **después** de que Mendoza votó `SÍ` pero **antes** de recibir el `COMMIT`.

### 4. Partición de red
* Si se corta el enlace entre **Cuyo (Mendoza)** y el resto de las regiones, ¿qué operaciones locales pueden seguir funcionando en Mendoza y cuáles deben bloquearse o encolarse para evitar inconsistencias?