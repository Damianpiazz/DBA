# Solución Red de Logística y Envíos "AndesExpress"


## Contexto y supuestos de trabajo

* **Nodos físicos:** Centro (Córdoba), Litoral (Rosario), Cuyo (Mendoza) y Casa Central (La Plata).
* **Autonomía:** cada región opera localmente ante cortes de red; solo Casa Central administra finanzas, auditoría y reportes globales.
* **Esquema lógico global:** `Sucursal`, `Cliente`, `Envio`, `Tarifa`, `MovimientoStockInsumos`.
* **Coordinador de transacciones globales:** se asume un coordinador ubicado en Casa Central (La Plata) para el protocolo 2PC.

---

## 1. Diseño de la fragmentación y asignación

### 1.1 Fragmentación horizontal de `Envio` (por región)

Los envíos se particionan según `region_origen`, que determina el nodo responsable del despacho.

En álgebra relacional:

```
ENVIO_CORDOBA   = σ region_origen = 'CENTRO'   (ENVIO)
ENVIO_ROSARIO   = σ region_origen = 'LITORAL'  (ENVIO)
ENVIO_MENDOZA   = σ region_origen = 'CUYO'     (ENVIO)
```

### 1.2 Fragmentación vertical de `Cliente` (privacidad y rendimiento)

Se separa la información operativa (necesaria en sucursales para despachar) de la información sensible y contable (solo en Casa Central).

```
CLIENTE_OPERATIVO   = Π id_cliente, nombre, categoria (CLIENTE)
CLIENTE_CONTABLE    = Π id_cliente, dni_cuit, saldo_cta_cte, datos_facturacion (CLIENTE)
```

`id_cliente` es la clave común que permite reconstruir la tupla completa mediante join.

### 1.3 Fragmentación mixta de `Envio` (historial archivado)

Los envíos entregados con más de 1 año de antigüedad rara vez se consultan en sucursales y se archivan para auditoría en Casa Central.

```
ENVIO_ACTIVO        = σ estado <> 'ENTREGADO' (ENVIO)
ENVIO_ARCHIVADO     = σ estado = 'ENTREGADO' AND fecha_entrega <= DATE_SUB(CURRENT_DATE, INTERVAL 1 YEAR) (ENVIO)
```

`ENVIO_ACTIVO` se fragmenta horizontalmente por región (ver 1.1). `ENVIO_ARCHIVADO` se replica/almacena en Casa Central.

### 1.4 Replicación de tablas de catálogo

| Tabla        | Tipo de replicación                   | Nodos con réplica                   | Justificación                                                                                                                          |
| ------------ | -------------------------------------- | ------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------- |
| `Tarifa`   | Completa, síncrona desde Casa Central | Córdoba, Rosario, Mendoza, La Plata | Se consulta en todas las regiones para cotizar y enrutar; se actualiza pocas veces al año; requiere consistencia inmediata al cotizar. |
| `Sucursal` | Completa, síncrona desde Casa Central | Córdoba, Rosario, Mendoza, La Plata | Catálogo de enrutamiento; baja frecuencia de actualización; se necesita en cada nodo para validar sucursales origen/destino.          |

> **Síncrona:** dado que las actualizaciones son anuales o semestrales, el costo de espera por confirmación es despreciable y se garantiza que ningún nodo cobre una tarifa desactualizada.

### 1.5 Asignación de fragmentos a nodos físicos

| Nodo                              | Fragmentos locales                                                                                                              | Réplicas                |
| --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- | ------------------------ |
| **Córdoba (Centro)**       | `ENVIO_CORDOBA` (activos), `CLIENTE_OPERATIVO` (clientes de la región)                                                     | `Tarifa`, `Sucursal` |
| **Rosario (Litoral)**       | `ENVIO_ROSARIO` (activos), `CLIENTE_OPERATIVO` (clientes de la región)                                                     | `Tarifa`, `Sucursal` |
| **Mendoza (Cuyo)**          | `ENVIO_MENDOZA` (activos), `CLIENTE_OPERATIVO` (clientes de la región)                                                     | `Tarifa`, `Sucursal` |
| **La Plata (Casa Central)** | `CLIENTE_CONTABLE` (todos los clientes), `ENVIO_ARCHIVADO` (auditoría), `MovimientoStockInsumos` (global o centralizado) | `Tarifa`, `Sucursal` |

> `MovimientoStockInsumos` puede mantenerse centralizado en La Plata para control de inventario global, o fragmentarse horizontalmente por `id_sucursal` si se prefiere autonomía regional en el manejo de insumos.

### 1.6 Verificación de las tres reglas de corrección de fragmentación

#### Regla 1: Completitud

Cada tupla de la relación global debe aparecer en al menos un fragmento.

* **Horizontal `Envio`:** `region_origen` solo puede tomar los valores `CENTRO`, `LITORAL` o `CUYO`, y cada uno mapea a exactamente un fragmento. Cualquier envío pertenece a uno y solo uno de los tres fragmentos regionales.
* **Vertical `Cliente`:** todo cliente tiene una tupla en `CLIENTE_OPERATIVO` y otra en `CLIENTE_CONTABLE`, ambas ligadas por `id_cliente`.
* **Mista `Envio`:** `ENVIO_ACTIVO` ∪ `ENVIO_ARCHIVADO` = `ENVIO` porque las condiciones `estado <> 'ENTREGADO'` y `estado = 'ENTREGADO' AND fecha_entrega <= hace 1 año` cubren progresivamente; el resto (entregados con menos de 1 año) quedan en `ENVIO_ACTIVO` de su región.

#### Regla 2: Reconstrucción

Se debe poder reconstruir la relación original a partir de los fragmentos.

* **Horizontal:** `ENVIO = ENVIO_CORDOBA ∪ ENVIO_ROSARIO ∪ ENVIO_MENDOZA` (operación `UNION` en álgebra relacional).
* **Vertical:** `CLIENTE = CLIENTE_OPERATIVO ⋈ CLIENTE_CONTABLE` sobre `id_cliente` (operación `JOIN` natural).
* **Mista:** `ENVIO = (ENVIO_CORDOBA ∪ ENVIO_ROSARIO ∪ ENVIO_MENDOZA) ∪ ENVIO_ARCHIVADO`.

#### Regla 3: Disyunción

Los fragmentos de una misma partición no deben superponerse.

* **Horizontal `Envio`:** las condiciones `region_origen = 'CENTRO'`, `= 'LITORAL'` y `= 'CUYO'` son mutuamente excluyentes. No existe un envío que pertenezca a dos fragmentos regionales simultáneamente.
* **Vertical `Cliente`:** las columnas son disjuntas entre sí (ninguna columna se repite en ambos fragmentos excepto la clave `id_cliente`, que es el nexo de reconstrucción, no un dato duplicado semánticamente).
* **Mista `Envio`:** `ENVIO_ACTIVO` y `ENVIO_ARCHIVADO` son disjuntos por la condición de antigüedad y estado.

---

## 2. Transparencia

### 2.1 Consulta SQL global (vista del usuario/aplicación)

**Reporte diario: cantidad de envíos en tránsito por región**

```sql
SELECT region_origen AS region, COUNT(*) AS envios_en_transito
FROM Envio
WHERE estado = 'EN_TRANSITO'
GROUP BY region_origen;
```

**Top 5 de clientes con mayor gasto mensual**

```sql
SELECT c.id_cliente, c.nombre, SUM(e.peso_kg * t.precio_por_kg) AS gasto_mensual
FROM Cliente c
JOIN Envio e ON c.id_cliente = e.id_cliente
JOIN Tarifa t ON e.tipo_servicio = t.tipo_servicio
WHERE e.fecha_creacion >= DATE_SUB(CURRENT_DATE, INTERVAL 1 MONTH)
GROUP BY c.id_cliente, c.nombre
ORDER BY gasto_mensual DESC
LIMIT 5;
```

> Nota: estas consultas se escriben **sin saber** en qué nodo residen físicamente los datos ni si `Cliente` está fragmentado verticalmente.

### 2.2 Reescritura del SGBDD (transparencia de localización y fragmentación)

El SGBDD recibe la consulta global, consulta el **Diccionario de Datos (DD)** y la reescribe en subconsultas sobre los fragmentos físicos.

#### Paso 1: Consulta de envíos en tránsito por región

Consulta original del usuario:

```sql
SELECT region_origen, COUNT(*) FROM Envio WHERE estado = 'EN_TRANSITO' GROUP BY region_origen;
```

Rewriting del SGBDD:

```sql
-- Subconsulta en nodo Córdoba
SELECT region_origen, COUNT(*) FROM ENVIO_CORDOBA WHERE estado = 'EN_TRANSITO' GROUP BY region_origen
UNION ALL
-- Subconsulta en nodo Rosario
SELECT region_origen, COUNT(*) FROM ENVIO_ROSARIO WHERE estado = 'EN_TRANSITO' GROUP BY region_origen
UNION ALL
-- Subconsulta en nodo Mendoza
SELECT region_origen, COUNT(*) FROM ENVIO_MENDOZA WHERE estado = 'EN_TRANSITO' GROUP BY region_origen;
```

El SGBDD envía cada subconsulta a su nodo correspondiente, recibe los parciales y los combina con `UNION ALL` en el nodo coordinador (Casa Central o el nodo que inició la consulta).

**Transparencia de fragmentación:** el usuario no sabe que `Envio` está particionado en tres fragmentos.
**Transparencia de localización:** el usuario no sabe que los fragmentos residen en Córdoba, Rosario y Mendoza.

#### Paso 2: Top 5 de clientes con mayor gasto mensual

Esta consulta requiere datos de `CLIENTE_CONTABLE` (La Plata) y de `ENVIO` (regionales) más `TARIFA` (réplica local).

Rewriting simplificado del SGBDD:

1. Traer de cada nodo regional los envíos del último mes con su `id_cliente` y `tipo_servicio`.
2. Traer de La Plata los datos de `CLIENTE_CONTABLE` necesarios (`id_cliente`, `nombre`).
3. Usar `TARIFA` desde la réplica local del nodo coordinador para calcular `peso_kg * precio_por_kg`.
4. Hacer `JOIN`, `GROUP BY`, `ORDER BY` y `LIMIT 5` en el coordinador.

El usuario sigue viendo una sola consulta SQL; el SGBDD oculta que los datos viajan desde tres nodos regionales más Casa Central.

---

## 3. Protocolo Two-Phase Commit (2PC)

### Escenario: Caso B — Envío interregional con cuenta corriente

*Cliente corporativo registrado en Córdoba despacha un paquete desde Mendoza pagando con su cuenta corriente.*

* **Nodo A (participante):** Mendoza — registra el `Envio` con origen Mendoza y destino cualquiera.
* **Nodo B (participante):** Casa Central (La Plata) — descuenta el `saldo_cta_cte` del cliente.
* **Coordinador:** Casa Central (La Plata).

### 3.1 Ejecución paso a paso (caso exitoso)

| Fase                    | Paso | Actor                  | Acción                                                                                                                                                                  |
| ----------------------- | ---- | ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Preparación**  | 1    | Coordinador (La Plata) | Inicia transacción global `TG-1001`. Envía `VOTE_REQUEST` a Mendoza y a La Plata (como participante de débito).                                                   |
|                         | 2    | Mendoza                | Recibe `VOTE_REQUEST`. Inserta el `Envio` en `ENVIO_MENDOZA` con estado `PENDIENTE`. Bloquea filas afectadas. Responde `VOTE = SÍ` (preparado para commit).   |
|                         | 3    | La Plata               | Recibe `VOTE_REQUEST`. Verifica `saldo_cta_cte` del cliente en `CLIENTE_CONTABLE`. Si hay saldo, reserva el monto (estado `BLOQUEADO`). Responde `VOTE = SÍ`. |
| **Confirmación** | 4    | Coordinador            | Recopila votos: ambos `SÍ`. Decide `COMMIT`. Envía mensaje `COMMIT` a Mendoza y a La Plata.                                                                      |
|                         | 5    | Mendoza                | Recibe `COMMIT`. Confirma el `Envio` (estado `EN_TRANSITO`). Libera bloqueos. Responde `ACK`.                                                                    |
|                         | 6    | La Plata               | Recibe `COMMIT`. Confirma el débito de `saldo_cta_cte`. Libera bloqueos. Responde `ACK`.                                                                          |
|                         | 7    | Coordinador            | Recibe `ACK` de todos. Marca `TG-1001` como `COMMITTED`.                                                                                                           |

### 3.2 Fallo: La Plata vota `NO` (saldo insuficiente)

| Paso | Actor       | Acción                                                                                                                                  |
| ---- | ----------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| 1    | Coordinador | Envía `VOTE_REQUEST` a Mendoza y La Plata.                                                                                            |
| 2    | Mendoza     | Prepara el envío, responde `VOTE = SÍ`. Queda bloqueado esperando decisión del coordinador.                                         |
| 3    | La Plata    | Verifica saldo: insuficiente. No realiza el débito. Responde `VOTE = NO` (abort).                                                     |
| 4    | Coordinador | Recibe `SÍ` de Mendoza y `NO` de La Plata. Decide `ABORT`. Envía `ABORT` a Mendoza y a La Plata.                               |
| 5    | Mendoza     | Recibe `ABORT`. Hace `ROLLBACK` de la inserción del `Envio`. Libera bloqueos.                                                     |
| 6    | La Plata    | Recibe `ABORT`. No hay cambios que deshacer (el débito no se hizo), pero libera cualquier bloqueo de lectura sobre `saldo_cta_cte`. |
| 7    | Coordinador | Marca `TG-1001` como `ABORTED`.                                                                                                      |

**Resultado:** el envío no se registra en Mendoza y el cliente no queda con saldo reservado. El sistema queda consistente.

### 3.3 Fallo: caída de conexión después de que Mendoza votó `SÍ` pero antes de recibir el `COMMIT`

Este es el escenario más crítico (estado **incierto** / *in-doubt*).

| Paso | Actor       | Acción                                                                                                                                           |
| ---- | ----------- | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1    | Coordinador | Envía `VOTE_REQUEST` a Mendoza y La Plata.                                                                                                     |
| 2    | Mendoza     | Prepara el envío, responde `VOTE = SÍ`. **Queda bloqueado** con la transacción preparada pero sin decisión final.                     |
| 3    | La Plata    | Prepara el débito, responde `VOTE = SÍ`.                                                                                                      |
| 4    | Coordinador | Decide `COMMIT`. Intenta enviar `COMMIT` a Mendoza, pero **la red cae** antes de que Mendoza lo reciba.                                 |
| 5    | Mendoza     | No recibe ni `COMMIT` ni `ABORT`. Su transacción permanece en estado **preparada (incierta)** con bloqueos activos sobre el `Envio`. |
| 6    | Coordinador | Detecta timeout al no recibir `ACK` de Mendoza. Marca la transacción como `IN_DOUBT`. Intenta reenviar `COMMIT` periódicamente.           |

**Recuperación al restablecerse la red:**

* Si el coordinador recupera la decisión original (`COMMIT`): reenvía `COMMIT` a Mendoza → Mendoza confirma y libera bloqueos.
* Si el coordinador no recuerda la decisión (falló también el log del coordinador): se activa un protocolo de **resolución de transacciones inciertas** (p. ej., consulta a los participantes o aborto por política de seguridad).

**Impacto operativo:** mientras Mendoza no reciba la decisión, el `Envio` queda en `PENDIENTE` y las filas involucradas quedan bloqueadas. Otras transacciones que intenten tocar ese envío quedarán en espera.

---

## 4. Partición de red: Cuyo (Mendoza) aislado

Supongamos que se corta el enlace entre Mendoza y el resto de los nodos (Córdoba, Rosario y La Plata).

### 4.1 Operaciones locales que SÍ pueden seguir funcionando en Mendoza

| Operación                                                                    | Por qué puede continuar                                                                              |
| ----------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| Consultar envíos propios (`ENVIO_MENDOZA`)                                 | Los datos residen localmente.                                                                         |
| Crear un envío con origen y destino dentro de Cuyo                           | `ENVIO_MENDOZA` local, `TARIFA` replicada localmente, `SUCURSAL` replicada localmente.          |
| Consultar estado de envíos regionales propios                                | Fragmento local completo.                                                                             |
| Consultar catálogo de `Tarifa` y `Sucursal`                              | Réplicas locales síncronas; no requieren red.                                                       |
| Gestionar `MovimientoStockInsumos` de sucursales de Cuyo                    | Si los datos de stock residen localmente o se permite operación local con reconciliación posterior. |
| Cambiar estado de un envío de `EN_TRANSITO` a `ENTREGADO` dentro de Cuyo | Datos locales, sin depender de otros nodos.                                                           |

### 4.2 Operaciones que deben BLOQUEARSE o ENCOLARSE

| Operación                                                              | Por qué debe bloquearse/encolarse                                                                   |
| ----------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| Envío interregional desde Mendoza hacia Córdoba/Rosario               | Requiere validar `Sucursal` destino (remoto) y eventualmente registrar en otro fragmento regional. |
| Envío con cliente corporativo y descuento en cuenta corriente (Caso B) | El débito de `saldo_cta_cte` está en La Plata; sin conexión no se puede ejecutar 2PC.           |
| Transferencia de insumos entre Mendoza y otra región (Caso A)          | Requiere actualizar `MovimientoStockInsumos` en dos nodos simultáneamente.                        |
| Consulta global de gerencia que incluya Mendoza                         | El SGBDD no puede llegar al fragmento `ENVIO_MENDOZA`; el reporte estaría incompleto o fallaría. |
| Alta/modificación de `Tarifa` o `Sucursal`                         | Son tablas replicadas con maestro en La Plata; sin conexión no se puede propagar síncronamente.    |
| Consulta de `CLIENTE_CONTABLE` (datos sensibles/contables)            | Reside exclusivamente en La Plata; Mendoza no tiene réplica por diseño de privacidad.              |

### Estrategia recomendada durante la partición

1. **Cola de operaciones pendientes:** Mendoza registra localmente las operaciones que requieren otros nodos en una tabla `OPERACIONES_PENDIENTES` (con tipo, datos y timestamp). Al restablecerse la red, un proceso de reconciliación las ejecuta en orden.
2. **Baja prioridad para escrituras locales críticas:** se permite operar normalmente dentro de Cuyo, pero se advierte al operador que cualquier envío interregional quedará encolado.
3. **No permitir commits globales incompletos:** si una transacción distribuida se inició justo antes del corte, Mendoza debe dejarla en estado `IN_DOUBT` y no liberar recursos hasta conocer la decisión del coordinador.

---

## Conclusión

El diseño propuesto cumple con los requisitos del enunciado:

* **Autonomía regional:** cada sucursal consulta y actualiza sus propios envíos sin depender de la red.
* **Privacidad:** datos contables y sensibles de `Cliente` residen solo en La Plata mediante fragmentación vertical.
* **Rendimiento en cotización:** `Tarifa` y `Sucursal` están replicadas en todos los nodos.
* **Consistencia global:** las transacciones interregionales (Caso A y Caso B) se rigen por 2PC con coordinador en Casa Central.
* **Recuperación ante fallos:** se contemplan votos negativos, caídas de red en estado incierto y particiones con operaciones encoladas para reconciliación posterior.
