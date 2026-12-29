# AndesExpress — implementación ejecutable (DDBMS)

[![MySQL 8.0](https://img.shields.io/badge/MySQL-8.0-blue?logo=mysql)](https://www.mysql.com/)
[![Python 3](https://img.shields.io/badge/Python-3-blue?logo=python)](https://www.python.org/)
[![Docker Compose](https://img.shields.io/badge/Docker-Compose-blue?logo=docker)](https://docs.docker.com/compose/)
[![2PC / XA](https://img.shields.io/badge/Two--Phase--Commit-XA-green)](https://dev.mysql.com/doc/refman/8.0/en/xa.html)
[![Distributed DB](https://img.shields.io/badge/Bases de Datos-Distribuidas-purple)](https://en.wikipedia.org/wiki/Distributed_database)

Solución real del enunciado de [`Enunciado.md`](Enunciado.md), complementaria a la teoría de [`Solucion.md`](Solucion.md).
Usa **4 instancias MySQL independientes** y **MySQL XA** para Two-Phase Commit real, no simulado con flags.

## Arranque

Desde la raíz del repositorio:

```powershell
docker compose up -d mysql mysql-rosario mysql-mendoza mysql-laplata
docker compose ps
python -m pip install -r AndesExpress-DDBMS/requirements.txt
python AndesExpress-DDBMS/andesexpress.py demo
```

`demo` ejecuta **todos** los escenarios y termina con `DEMO COMPLETA: todas las verificaciones pasaron`.
Para correr cada consigna por separado, usar los comandos de abajo.

## Nodos y fragmentos

| Nodo | Servicio / contenedor | Puerto | Fragmentos locales | Réplicas |
|---|---|---|---|---|
| Córdoba (Centro) | `mysql` / `dba-mysql` | 3306 | `ENVIO_CORDOBA`, `CLIENTE_OPERATIVO` (CENTRO), `MOVIMIENTO_STOCK_INSUMOS` (sucursales 1 y 5), `OPERACIONES_PENDIENTES` | `Sucursal`, `Tarifa` |
| Rosario (Litoral) | `mysql-rosario` / `ae-rosario` | 3307 | `ENVIO_ROSARIO`, `CLIENTE_OPERATIVO` (LITORAL), `MOVIMIENTO_STOCK_INSUMOS` (sucursales 2 y 7), `OPERACIONES_PENDIENTES` | `Sucursal`, `Tarifa` |
| Mendoza (Cuyo) | `mysql-mendoza` / `ae-mendoza` | 3308 | `ENVIO_MENDOZA`, `CLIENTE_OPERATIVO` (CUYO), `MOVIMIENTO_STOCK_INSUMOS` (sucursales 3 y 6), `OPERACIONES_PENDIENTES` | `Sucursal`, `Tarifa` |
| La Plata (Casa Central) | `mysql-laplata` / `ae-laplata` | 3309 | `CLIENTE_CONTABLE`, `ENVIO_ARCHIVADO`, `COORDINATOR_LOG` | `Sucursal`, `Tarifa` |

Todos los nodos usan `root` / `root` (o `$MYSQL_ROOT_PASSWORD`) y la base `andesexpress`.

* **Horizontal:** `Envio` por `region_origen` (`CHECK` en cada fragmento).
* **Vertical:** `CLIENTE_OPERATIVO` (`id_cliente, nombre, categoria, region`) en regiones; `CLIENTE_CONTABLE` (`id_cliente, dni_cuit, saldo_cta_cte, datos_facturacion`) solo en La Plata. Se reconstruye con `JOIN` por `id_cliente`.
* **Mixta:** envíos `ENTREGADO` con `fecha_entrega <= '2025-12-29'` (un año antes de la fecha del entorno) viven en `ENVIO_ARCHIVADO` (La Plata); el resto en su fragmento regional. El corte es una constante modificable en `ARCHIVE_CUTOFF` y en los `CHECK` de `ddl_for()`.
* **Replicación sincrónica:** `Sucursal` y `Tarifa` se escriben desde La Plata y se propagan a los 4 nodos dentro de una única transacción XA (`replicate_catalog()`).
* **Extensiones mínimas al esquema lógico:** `Envio.tipo_servicio` para poder calcular el gasto contra `Tarifa`, e `id_xa` en los fragmentos de `Envio` y en `MOVIMIENTO_STOCK_INSUMOS` para que la recuperación y la reconciliación sean idempotentes. `MOVIMIENTO_STOCK_INSUMOS` se fragmenta por sucursal (ledger de movimientos; el stock vigente es `SUM(cantidad)`).

## Comandos

```powershell
# 0. Crear esquemas, replicar catálogos y cargar datos semilla (reinicia el entorno)
python AndesExpress-DDBMS/andesexpress.py init

# 1. Verificar completitud, reconstrucción y disyunción sobre los datos reales
python AndesExpress-DDBMS/andesexpress.py verify

# 2. Transparencia: muestra SQL global + reescritura por fragmento + resultado combinado
python AndesExpress-DDBMS/andesexpress.py transparency

# 3a. Caso A: 500 cajas de Mendoza (3) a Rosario (2) con XA 2PC
python AndesExpress-DDBMS/andesexpress.py case-a

# 3b. Caso B: envío desde Mendoza + débito en cuenta corriente (La Plata)
python AndesExpress-DDBMS/andesexpress.py case-b --cliente 101 --peso 10

# 4. Partición de Cuyo: operaciones locales OK, globales encoladas, reconciliación al reconectar
python AndesExpress-DDBMS/andesexpress.py partition

# 5. Resolver transacciones XA inciertas consultando COORDINATOR_LOG + XA RECOVER
python AndesExpress-DDBMS/andesexpress.py recover
```

## Cómo probar los fallos de 2PC

No hay flags en la CLI para los fallos; se invocan desde Python (o se ejecuta `demo`, que los cubre todos):

```powershell
python -c "import sys; sys.path.insert(0,'AndesExpress-DDBMS'); import andesexpress as a; a.init(); a.caso_a(fail_rosario=True); a.caso_b(id_cliente=102, fail_saldo=True); r=a.caso_b(drop_link_to='mendoza'); a.recover_in_doubt(); assert r['decision']=='COMMIT'"
```

| Escenario | Comportamiento observable |
|---|---|
| `caso_a()` | `XA PREPARE` en Mendoza y Rosario → `COMMIT` en ambos; stock 1000→500 y 50→550. |
| `caso_a(fail_rosario=True)` | Rosario vota `NO` → `ABORT` y `XA ROLLBACK` en Mendoza; el stock no cambia. |
| `caso_b(id_cliente=101)` | Mendoza prepara el envío y La Plata reserva el débito → `COMMIT`; saldo 50000→40500. |
| `caso_b(id_cliente=102, fail_saldo=True)` | La Plata vota `NO` (`saldo insuficiente`) → `ABORT`; el envío no queda registrado. |
| `caso_b(drop_link_to='mendoza')` | Ambos votan `SÍ`, el coordinador registra `COMMIT` en `COORDINATOR_LOG`, pero Mendoza queda `IN_DOUBT` con `XA PREPARE` activo; `recover()` lo resuelve con `XA RECOVER` + `XA COMMIT`. |

## Partición de red

`partition` aísla a Mendoza en la capa de comunicaciones del coordinador (`ISOLATED`), sin apagar el contenedor:

* **Siguen funcionando en Mendoza:** consulta de `ENVIO_MENDOZA`, catálogos replicados `Tarifa`/`Sucursal`, alta de envíos CUYO→CUYO y movimientos de stock locales.
* **Se bloquean y se encolan en `OPERACIONES_PENDIENTES`:** `CASO_B`, `CASO_A` y los reportes globales (estos últimos fallan explícitamente en vez de devolver un resultado incompleto).
* **Al reconectar:** `drain_queue()` ejecuta la cola en orden mediante 2PC/XA y marca cada fila `RECONCILIADO`.

## Consulta manual desde CloudBeaver u otro cliente

Cada nodo es un servidor MySQL independiente (`localhost:3306`, `:3307`, `:3308`, `:3309`). Para verificar la fragmentación vertical, en Córdoba no existe `saldo_cta_cte` ni `dni_cuit`, y en La Plata no existe `CLIENTE_OPERATIVO` ni `ENVIO_CORDOBA`.
