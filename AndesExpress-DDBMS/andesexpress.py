"""AndesExpress DDBMS: fragmentacion, transparencia, 2PC real (MySQL XA) y particion de red.

Requiere los 4 nodos MySQL del docker-compose.yml de la raiz del repo:
  cordoba (3306), rosario (3307), mendoza (3308), laplata (3309)
"""
import argparse
import json
import os
import sys
import uuid
from datetime import datetime

import pymysql

PASSWORD = os.environ.get("MYSQL_ROOT_PASSWORD", "root")
NODES = {"cordoba": 3306, "rosario": 3307, "mendoza": 3308, "laplata": 3309}
REGION_OF_NODE = {"cordoba": "CENTRO", "rosario": "LITORAL", "mendoza": "CUYO"}
ACTIVE_FRAGMENT = {
    "cordoba": "ENVIO_CORDOBA",
    "rosario": "ENVIO_ROSARIO",
    "mendoza": "ENVIO_MENDOZA",
}
# Entregados antes de esta fecha se archivan en La Plata (1 anio antes de la fecha del entorno).
ARCHIVE_CUTOFF = "2025-12-29"

# Diccionario de datos del SGBDD: define fragmentos, nodos y condiciones de pertenencia.
DICCIONARIO = {
    "Envio": [
        (name, node, f"region_origen='{REGION_OF_NODE[node]}' AND "
                      f"(estado<>'ENTREGADO' OR fecha_entrega>'{ARCHIVE_CUTOFF}')")
        for node, name in ACTIVE_FRAGMENT.items()
    ] + [("ENVIO_ARCHIVADO", "laplata",
          f"estado='ENTREGADO' AND fecha_entrega<='{ARCHIVE_CUTOFF}'")],
    "Cliente": {
        "operativo": {node: "CLIENTE_OPERATIVO" for node in ACTIVE_FRAGMENT},
        "contable": ("CLIENTE_CONTABLE", "laplata"),
    },
    "Tarifa": "replicada (sincrona, maestro en laplata) en los 4 nodos",
    "Sucursal": "replicada (sincrona, maestro en laplata) en los 4 nodos",
}

# Set de nodos aislados por particion de red simulada; las conexiones locales lo ignoran.
ISOLATED = set()


class NodeUnavailable(Exception):
    pass


def require_online(*nodes):
    for node in nodes:
        if node in ISOLATED:
            raise NodeUnavailable(f"enlace de red con {node} caido (particion)")


class SaldoInsuficiente(Exception):
    pass


def connect(node, database="andesexpress", autocommit=True, local=False):
    if node in ISOLATED and not local:
        raise NodeUnavailable(f"enlace de red con {node} caido (particion)")
    return pymysql.connect(
        host="127.0.0.1", port=NODES[node], user="root", password=PASSWORD,
        database=database, autocommit=autocommit, charset="utf8mb4",
        cursorclass=pymysql.cursors.DictCursor,
    )


def query(node, sql, params=None, local=False):
    with connect(node, local=local) as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params)
            return cur.fetchall()


def one(node, sql, params=None, local=False):
    rows = query(node, sql, params, local=local)
    return rows[0] if rows else None


def header(title):
    print(f"\n{'=' * 78}\n{title}\n{'=' * 78}")


# --------------------------------------------------------------------------- DDL / seed

CATALOG_DDL = """
CREATE TABLE Sucursal (
  id_sucursal INT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL,
  region VARCHAR(20) NOT NULL,
  direccion VARCHAR(200),
  activa BOOLEAN NOT NULL DEFAULT TRUE,
  CONSTRAINT chk_sucursal_region CHECK (region IN ('CENTRO','LITORAL','CUYO','CASA_CENTRAL'))
);
CREATE TABLE Tarifa (
  id_tarifa INT PRIMARY KEY,
  tipo_servicio VARCHAR(30) NOT NULL,
  precio_por_kg DECIMAL(10,2) NOT NULL,
  vigente_desde DATE NOT NULL,
  vigente_hasta DATE NOT NULL
);
"""

ENVIO_COLUMNS = """
  id_envio INT PRIMARY KEY,
  id_cliente INT NOT NULL,
  id_sucursal_origen INT NOT NULL,
  id_sucursal_destino INT NOT NULL,
  region_origen VARCHAR(20) NOT NULL,
  tipo_servicio VARCHAR(30) NOT NULL,
  peso_kg DECIMAL(8,2) NOT NULL,
  estado VARCHAR(20) NOT NULL,
  fecha_creacion DATE NOT NULL,
  fecha_entrega DATE NULL,
  id_xa VARCHAR(64) NULL
"""

STOCK_DDL = """
CREATE TABLE MOVIMIENTO_STOCK_INSUMOS (
  id_movimiento BIGINT AUTO_INCREMENT PRIMARY KEY,
  id_sucursal INT NOT NULL,
  tipo_insumo VARCHAR(30) NOT NULL,
  cantidad INT NOT NULL,
  fecha DATETIME NOT NULL,
  id_xa VARCHAR(64) NULL
);
"""

QUEUE_DDL = """
CREATE TABLE OPERACIONES_PENDIENTES (
  id_operacion BIGINT AUTO_INCREMENT PRIMARY KEY,
  tipo_operacion VARCHAR(40) NOT NULL,
  payload_json JSON NOT NULL,
  estado VARCHAR(20) NOT NULL DEFAULT 'PENDIENTE',
  fecha_creacion DATETIME NOT NULL,
  fecha_reconciliacion DATETIME NULL,
  error VARCHAR(500) NULL
);
"""


def ddl_for(node):
    stmts = [CATALOG_DDL]
    if node in ACTIVE_FRAGMENT:
        region = REGION_OF_NODE[node]
        stmts.append(f"""
CREATE TABLE {ACTIVE_FRAGMENT[node]} ({ENVIO_COLUMNS},
  CONSTRAINT chk_{node}_region CHECK (region_origen = '{region}'),
  CONSTRAINT chk_{node}_estado CHECK (estado IN ('PENDIENTE','EN_TRANSITO','ENTREGADO')),
  CONSTRAINT chk_{node}_no_archivado CHECK (estado <> 'ENTREGADO' OR fecha_entrega > '{ARCHIVE_CUTOFF}')
);
CREATE TABLE CLIENTE_OPERATIVO (
  id_cliente INT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL,
  categoria VARCHAR(30) NOT NULL,
  region VARCHAR(20) NOT NULL
);
""")
        stmts.append(STOCK_DDL)
        stmts.append(QUEUE_DDL)
    else:
        stmts.append(f"""
CREATE TABLE ENVIO_ARCHIVADO ({ENVIO_COLUMNS},
  CONSTRAINT chk_archivado_estado CHECK (estado = 'ENTREGADO'),
  CONSTRAINT chk_archivado_antiguedad CHECK (fecha_entrega <= '{ARCHIVE_CUTOFF}')
);
CREATE TABLE CLIENTE_CONTABLE (
  id_cliente INT PRIMARY KEY,
  dni_cuit VARCHAR(20) NOT NULL,
  saldo_cta_cte DECIMAL(12,2) NOT NULL,
  datos_facturacion VARCHAR(255)
);
CREATE TABLE COORDINATOR_LOG (
  xid VARCHAR(64) PRIMARY KEY,
  caso VARCHAR(40) NOT NULL,
  decision VARCHAR(20) NOT NULL,
  participantes JSON NOT NULL,
  fecha DATETIME NOT NULL
);
""")
    return stmts


SUCURSALES = [
    (1, "Cordoba Centro", "CENTRO", "Av. Colon 500"),
    (5, "Rio Cuarto", "CENTRO", "Sobremonte 90"),
    (2, "Rosario Norte", "LITORAL", "Corrientes 1200"),
    (7, "Santa Fe", "LITORAL", "San Martin 300"),
    (3, "Mendoza Centro", "CUYO", "Belgrano 800"),
    (6, "Godoy Cruz", "CUYO", "Mendoza 1500"),
    (4, "Casa Central La Plata", "CASA_CENTRAL", "Diagonal 75 Nro 10"),
]

TARIFAS = [
    (1, "ESTANDAR", 1200.00, "2025-01-01", "9999-12-31"),
    (2, "EXPRES", 1800.00, "2025-01-01", "9999-12-31"),
    (3, "CORPORATIVO", 950.00, "2025-01-01", "9999-12-31"),
]

CLIENTES_CONTABLES = [
    (101, "30-12345678-9", 50000.00, "Av. Colon 123, Cordoba"),
    (102, "30-87654321-0", 800.00, "San Martin 45, Mendoza"),
    (103, "30-11223344-5", 25000.00, "Corrientes 88, Rosario"),
    (104, "30-55667788-1", 12000.00, "La Plata"),
]

CLIENTES_OPERATIVOS = {
    "cordoba": [(101, "TechAndes S.A.", "CORPORATIVO", "CENTRO"),
                (104, "Ana Perez", "PARTICULAR", "CENTRO")],
    "rosario": [(103, "AgroLitoral S.R.L.", "CORPORATIVO", "LITORAL")],
    "mendoza": [(102, "Bodegas Cuyo S.A.", "CORPORATIVO", "CUYO")],
}

ENVIOS_INICIALES = {
    "cordoba": [
        (1001, 101, 1, 2, "CENTRO", "CORPORATIVO", 12.5, "EN_TRANSITO", "2026-12-20", None),
        (1002, 104, 1, 1, "CENTRO", "ESTANDAR", 3.0, "ENTREGADO", "2026-12-10", "2026-12-12"),
    ],
    "rosario": [
        (1003, 103, 2, 1, "LITORAL", "EXPRES", 8.0, "EN_TRANSITO", "2026-12-22", None),
    ],
    "mendoza": [
        (1004, 102, 3, 2, "CUYO", "ESTANDAR", 5.0, "EN_TRANSITO", "2026-12-25", None),
        (1005, 101, 3, 1, "CUYO", "EXPRES", 20.0, "EN_TRANSITO", "2026-12-27", None),
    ],
    "laplata": [
        (9001, 101, 3, 2, "CUYO", "CORPORATIVO", 15.0, "ENTREGADO", "2025-06-01", "2025-06-03"),
    ],
}

STOCK_INICIAL = {
    "mendoza": [(3, "cajas", 1000), (3, "precintos", 2000), (3, "etiquetas_termicas", 500)],
    "rosario": [(2, "cajas", 50), (2, "precintos", 1000), (2, "etiquetas_termicas", 800)],
    "cordoba": [(1, "cajas", 500), (1, "precintos", 1000)],
}


def init():
    header("INIT: creando esquemas fragmentados en los 4 nodos MySQL")
    for node in NODES:
        with connect(node, database=None, local=True) as conn:
            with conn.cursor() as cur:
                cur.execute("XA RECOVER")
                for prepared in cur.fetchall():
                    cur.execute(f"XA ROLLBACK '{prepared['data']}'")
                cur.execute("DROP DATABASE IF EXISTS andesexpress")
                cur.execute("CREATE DATABASE andesexpress CHARACTER SET utf8mb4")
        with connect(node, local=True) as conn:
            with conn.cursor() as cur:
                for stmt in ddl_for(node):
                    for single in stmt.split(";"):
                        if single.strip():
                            cur.execute(single)
        print(f"  [{node}] puerto {NODES[node]} -> OK")

    # Replicacion sincrona del catalogo desde La Plata (maestro) a los 4 nodos via XA.
    replicate_catalog([("INSERT INTO Sucursal VALUES (%s,%s,%s,%s,TRUE)", row)
                       for row in SUCURSALES] +
                      [("INSERT INTO Tarifa VALUES (%s,%s,%s,%s,%s)", row)
                       for row in TARIFAS], caso="INIT_CATALOGO")
    print("  catalogo Sucursal/Tarifa replicado sincronamente en los 4 nodos")

    for node in ACTIVE_FRAGMENT:
        with connect(node, local=True) as conn:
            with conn.cursor() as cur:
                cur.executemany("INSERT INTO CLIENTE_OPERATIVO VALUES (%s,%s,%s,%s)",
                                CLIENTES_OPERATIVOS[node])
                frag = ACTIVE_FRAGMENT[node]
                cols = ("id_envio,id_cliente,id_sucursal_origen,id_sucursal_destino,"
                        "region_origen,tipo_servicio,peso_kg,estado,fecha_creacion,fecha_entrega")
                cur.executemany(f"INSERT INTO {frag} ({cols}) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",
                                ENVIOS_INICIALES[node])
    with connect("laplata", local=True) as conn:
        with conn.cursor() as cur:
            cur.executemany("INSERT INTO CLIENTE_CONTABLE VALUES (%s,%s,%s,%s)", CLIENTES_CONTABLES)
            cols = ("id_envio,id_cliente,id_sucursal_origen,id_sucursal_destino,"
                    "region_origen,tipo_servicio,peso_kg,estado,fecha_creacion,fecha_entrega")
            cur.executemany(f"INSERT INTO ENVIO_ARCHIVADO ({cols}) "
                            "VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)",
                            ENVIOS_INICIALES["laplata"])

    for node, rows in STOCK_INICIAL.items():
        with connect(node, local=True) as conn:
            with conn.cursor() as cur:
                cur.executemany(
                    "INSERT INTO MOVIMIENTO_STOCK_INSUMOS (id_sucursal,tipo_insumo,cantidad,fecha) "
                    "VALUES (%s,%s,%s,NOW())", rows)
    print("  datos semilla cargados (fragmentos, vertical, archivado y stock)")
    verify_fragmentation()


# --------------------------------------------------------------------------- 2PC con MySQL XA

def new_xid(caso):
    return f"AE-{caso}-{uuid.uuid4().hex[:12]}"


def xa_cleanup(conn, xid):
    """Deshace un XA que voto NO (activo o preparado)."""
    with conn.cursor() as cur:
        for cmd in ("XA END", "XA ROLLBACK"):
            try:
                cur.execute(f"{cmd} '{xid}'")
            except pymysql.MySQLError:
                pass


def log_decision(xid, caso, decision, participants):
    with connect("laplata", local=True) as conn:
        with conn.cursor() as cur:
            cur.execute(
                "INSERT INTO COORDINATOR_LOG (xid,caso,decision,participantes,fecha) "
                "VALUES (%s,%s,%s,%s,NOW()) "
                "ON DUPLICATE KEY UPDATE decision=VALUES(decision)",
                (xid, caso, decision, json.dumps(participants)))


def xa_prepare(xid, phase1):
    """Fase 1: XA START / SQL / XA END / XA PREPARE en cada participante."""
    votes = {}
    for node, statements in phase1.items():
        conn = connect(node, autocommit=True)
        try:
            with conn.cursor() as cur:
                cur.execute(f"XA START '{xid}'")
                for sql, params in statements:
                    cur.execute(sql, params)
                cur.execute(f"XA END '{xid}'")
                cur.execute(f"XA PREPARE '{xid}'")
            votes[node] = "SI"
            print(f"  VOTE_REQUEST -> {node}: VOTE = SI (XA PREPARE ok)")
        except Exception as exc:
            votes[node] = f"NO ({exc})"
            print(f"  VOTE_REQUEST -> {node}: VOTE = NO ({exc})")
            xa_cleanup(conn, xid)
        finally:
            conn.close()
    return votes


def xa_finalize(xid, caso, votes, participants, drop_link_to=None):
    """Fase 2: registra la decision en el log del coordinador y la propaga."""
    decision = "COMMIT" if all(v == "SI" for v in votes.values()) else "ABORT"
    log_decision(xid, caso, decision, participants)
    print(f"  COORDINADOR (laplata): decision = {decision} (registrada en COORDINATOR_LOG)")
    xa_cmd = "ROLLBACK" if decision == "ABORT" else "COMMIT"
    acks = {}
    for node in participants:
        if decision == "ABORT" and votes.get(node) != "SI":
            acks[node] = "ABORT (ya deshecho en prepare)"
            continue
        if drop_link_to == node:
            acks[node] = "IN_DOUBT (enlace caido antes de recibir la decision)"
            print(f"  {node}: {acks[node]}")
            continue
        conn = connect(node, autocommit=True)
        try:
            with conn.cursor() as cur:
                cur.execute(f"XA {xa_cmd} '{xid}'")
            acks[node] = decision
            print(f"  {xa_cmd} -> {node}: ACK")
        finally:
            conn.close()
    return decision, acks


def recover_in_doubt():
    """Reenvia la decision persistida a los participantes con XA prepared."""
    header("RECUPERACION: resolucion de transacciones inciertas (XA RECOVER)")
    logs = query("laplata", "SELECT * FROM COORDINATOR_LOG ORDER BY fecha")
    pending = 0
    for entry in logs:
        xid = entry["xid"]
        decision = entry["decision"]
        participants = json.loads(entry["participantes"])
        for node in participants:
            with connect(node, autocommit=True) as conn:
                with conn.cursor() as cur:
                    cur.execute("XA RECOVER")
                    prepared = [r["data"] for r in cur.fetchall()]
            if xid in prepared:
                pending += 1
                print(f"  {node}: XA RECOVER encuentra {xid} -> reenviando {decision}")
                with connect(node, autocommit=True) as conn:
                    with conn.cursor() as cur:
                        cur.execute(f"XA {decision} '{xid}'")
                # Fase 2 de CASO_B: confirmar el estado del envio una vez resuelto el XA.
                if entry["caso"] == "CASO_B" and decision == "COMMIT":
                    with connect("mendoza") as conn:
                        with conn.cursor() as cur:
                            cur.execute("UPDATE ENVIO_MENDOZA SET estado='EN_TRANSITO' WHERE id_xa=%s",
                                        (xid,))
    print(f"  transacciones inciertas resueltas: {pending}")


def replicate_catalog(statements, caso="REPLICACION_CATALOGO"):
    """Replicacion sincrona: maestro en La Plata + commit XA en los 4 nodos."""
    xid = new_xid(caso)
    phase1 = {node: statements for node in NODES}
    votes = xa_prepare(xid, phase1)
    decision, _ = xa_finalize(xid, caso, votes, list(NODES))
    assert decision == "COMMIT", f"replicacion de catalogo abortada: {votes}"
    return xid


def stock_total(node, id_sucursal, tipo_insumo):
    row = one(node, "SELECT COALESCE(SUM(cantidad),0) AS total FROM MOVIMIENTO_STOCK_INSUMOS "
                    "WHERE id_sucursal=%s AND tipo_insumo=%s", (id_sucursal, tipo_insumo))
    return int(row["total"])


def caso_a(cantidad=500, fail_rosario=False, drop_link_to=None):
    require_online("mendoza", "rosario")
    header(f"CASO A - Transferencia de {cantidad} cajas: Mendoza (3) -> Rosario (2) [2PC / XA]")
    xid = new_xid("CASO_A")
    print(f"  xid = {xid} | participantes: mendoza, rosario | coordinador: laplata")
    before = (stock_total("mendoza", 3, "cajas"), stock_total("rosario", 2, "cajas"))
    print(f"  stock inicial de cajas: mendoza={before[0]}, rosario={before[1]}")

    def mendoza_phase(cur):
        if stock_total("mendoza", 3, "cajas") < cantidad:
            raise RuntimeError("stock insuficiente en Mendoza")
        cur.execute("INSERT INTO MOVIMIENTO_STOCK_INSUMOS "
                    "(id_sucursal,tipo_insumo,cantidad,fecha,id_xa) VALUES (3,'cajas',%s,NOW(),%s)",
                    (-cantidad, xid))

    def rosario_phase(cur):
        if fail_rosario:
            raise RuntimeError("nodo Rosario rechaza la transaccion (fallo simulado)")
        cur.execute("INSERT INTO MOVIMIENTO_STOCK_INSUMOS "
                    "(id_sucursal,tipo_insumo,cantidad,fecha,id_xa) VALUES (2,'cajas',%s,NOW(),%s)",
                    (cantidad, xid))

    phase1 = {}
    for node, fn in (("mendoza", mendoza_phase), ("rosario", rosario_phase)):
        conn = connect(node, autocommit=True)
        try:
            with conn.cursor() as cur:
                cur.execute(f"XA START '{xid}'")
                fn(cur)
                cur.execute(f"XA END '{xid}'")
                cur.execute(f"XA PREPARE '{xid}'")
            phase1[node] = "SI"
            print(f"  VOTE_REQUEST -> {node}: VOTE = SI (XA PREPARE ok)")
        except Exception as exc:
            phase1[node] = f"NO ({exc})"
            print(f"  VOTE_REQUEST -> {node}: VOTE = NO ({exc})")
            xa_cleanup(conn, xid)
        finally:
            conn.close()

    decision, _ = xa_finalize(xid, "CASO_A", phase1, ["mendoza", "rosario"],
                              drop_link_to=drop_link_to)
    after = (stock_total("mendoza", 3, "cajas"), stock_total("rosario", 2, "cajas"))
    print(f"  stock final:   mendoza={after[0]}, rosario={after[1]}")
    return {"xid": xid, "decision": decision, "before": before, "after": after}


def caso_b(id_cliente=101, peso_kg=10.0, tipo_servicio="CORPORATIVO",
           fail_saldo=False, drop_link_to=None):
    require_online("mendoza", "laplata")
    header("CASO B - Envio desde Mendoza + debito en cuenta corriente (La Plata) [2PC / XA]")
    xid = new_xid("CASO_B")
    tarifa = one("mendoza", "SELECT precio_por_kg FROM Tarifa WHERE tipo_servicio=%s "
                            "AND CURDATE() BETWEEN vigente_desde AND vigente_hasta",
                 (tipo_servicio,))
    monto = round(float(peso_kg) * float(tarifa["precio_por_kg"]), 2)
    saldo = float(one("laplata", "SELECT saldo_cta_cte FROM CLIENTE_CONTABLE WHERE id_cliente=%s",
                      (id_cliente,))["saldo_cta_cte"])
    next_id = one("mendoza", "SELECT COALESCE(MAX(id_envio),0)+1 AS n FROM ENVIO_MENDOZA")["n"]
    print(f"  xid = {xid} | participantes: mendoza, laplata | coordinador: laplata")
    print(f"  cliente {id_cliente} | peso {peso_kg} kg | tarifa {tipo_servicio} | monto ${monto} | saldo ${saldo}")

    # Fase 1: Mendoza prepara el envio; La Plata reserva el debito dentro de su XA.
    mendoza = connect("mendoza", autocommit=True)
    try:
        with mendoza.cursor() as cur:
            cur.execute(f"XA START '{xid}'")
            cur.execute(
                "INSERT INTO ENVIO_MENDOZA (id_envio,id_cliente,id_sucursal_origen,"
                "id_sucursal_destino,region_origen,tipo_servicio,peso_kg,estado,fecha_creacion,fecha_entrega,id_xa) "
                "VALUES (%s,%s,3,1,'CUYO',%s,%s,'PENDIENTE',CURDATE(),NULL,%s)",
                (next_id, id_cliente, tipo_servicio, peso_kg, xid))
            cur.execute(f"XA END '{xid}'")
            cur.execute(f"XA PREPARE '{xid}'")
        votes = {"mendoza": "SI"}
        print("  VOTE_REQUEST -> mendoza: VOTE = SI (XA PREPARE ok, envio PENDIENTE)")
    except Exception as exc:
        votes = {"mendoza": f"NO ({exc})"}
        xa_cleanup(mendoza, xid)
        print(f"  VOTE_REQUEST -> mendoza: VOTE = NO ({exc})")
    finally:
        mendoza.close()

    laplata = connect("laplata", autocommit=True)
    try:
        with laplata.cursor() as cur:
            cur.execute(f"XA START '{xid}'")
            cur.execute("SELECT saldo_cta_cte FROM CLIENTE_CONTABLE WHERE id_cliente=%s FOR UPDATE",
                        (id_cliente,))
            if fail_saldo or float(cur.fetchone()["saldo_cta_cte"]) < monto:
                raise SaldoInsuficiente(f"saldo insuficiente: se requieren ${monto}")
            cur.execute("UPDATE CLIENTE_CONTABLE SET saldo_cta_cte=saldo_cta_cte-%s WHERE id_cliente=%s",
                        (monto, id_cliente))
            cur.execute(f"XA END '{xid}'")
            cur.execute(f"XA PREPARE '{xid}'")
        votes["laplata"] = "SI"
        print("  VOTE_REQUEST -> laplata: VOTE = SI (XA PREPARE ok, debito reservado)")
    except Exception as exc:
        votes["laplata"] = f"NO ({exc})"
        xa_cleanup(laplata, xid)
        print(f"  VOTE_REQUEST -> laplata: VOTE = NO ({exc})")
    finally:
        laplata.close()

    decision, acks = xa_finalize(xid, "CASO_B", votes, ["mendoza", "laplata"],
                                 drop_link_to=drop_link_to)
    if decision == "COMMIT" and drop_link_to != "mendoza":
        with connect("mendoza") as conn:
            with conn.cursor() as cur:
                cur.execute("UPDATE ENVIO_MENDOZA SET estado='EN_TRANSITO' WHERE id_envio=%s",
                            (next_id,))
    envio = one("mendoza", "SELECT * FROM ENVIO_MENDOZA WHERE id_envio=%s", (next_id,))
    saldo_final = float(one("laplata", "SELECT saldo_cta_cte FROM CLIENTE_CONTABLE "
                                       "WHERE id_cliente=%s", (id_cliente,))["saldo_cta_cte"])
    assert decision == "ABORT" or not envio or envio["estado"] in ("EN_TRANSITO", "PENDIENTE")
    estado_envio = ("IN_DOUBT (XA prepared, invisible hasta COMMIT)" if drop_link_to == "mendoza"
                    else envio["estado"] if envio else "NO REGISTRADO")
    print(f"  envio {next_id}: {estado_envio} | "
          f"saldo final cliente {id_cliente}: ${saldo_final} | ACKs: {acks}")
    if drop_link_to == "mendoza":
        print("  ERROR: Mendoza quedo IN_DOUBT -> ejecutar 'python andesexpress.py recover' "
              "al restablecerse el enlace")
    return {"xid": xid, "decision": decision, "id_envio": next_id, "monto": monto, "acks": acks}


# --------------------------------------------------------------------------- Transparencia

def rewrite_envio_query(where):
    """Reescritura basada en el diccionario de datos: poda de fragmentos por predicado."""
    chosen = []
    for frag, node, condition in DICCIONARIO["Envio"]:
        if "estado='EN_TRANSITO'" in where and frag == "ENVIO_ARCHIVADO":
            continue  # poda semantica: EN_TRANSITO nunca esta en ENVIO_ARCHIVADO
        chosen.append((frag, node, condition))
    return chosen


def envios_en_transito_por_region():
    header("TRANSPARENCIA 1 - Reporte global: envios en transito por region")
    global_sql = ("SELECT region_origen AS region, COUNT(*) AS envios_en_transito "
                  "FROM Envio WHERE estado='EN_TRANSITO' GROUP BY region_origen")
    print(f"  SQL global del usuario:\n    {global_sql}")
    print("  Reescritura del SGBDD (diccionario de datos + poda de fragmentos):")
    totals = {}
    for frag, node, condition in rewrite_envio_query("estado='EN_TRANSITO'"):
        frag_sql = (f"SELECT region_origen, COUNT(*) AS n FROM {frag} "
                    f"WHERE estado='EN_TRANSITO' GROUP BY region_origen")
        print(f"    [{node}] {frag_sql}   -- particion: {condition}")
        for row in query(node, frag_sql):
            totals[row["region_origen"]] = totals.get(row["region_origen"], 0) + row["n"]
    print("  Resultado combinado (UNION ALL + agregacion en el coordinador):")
    for region, count in sorted(totals.items()):
        print(f"    {region}: {count}")
    return totals


def top5_clientes_gasto_mensual():
    header("TRANSPARENCIA 2 - Reporte global: top 5 clientes por gasto mensual")
    global_sql = (
        "SELECT c.id_cliente, c.nombre, SUM(e.peso_kg * t.precio_por_kg) AS gasto_mensual "
        "FROM Cliente c JOIN Envio e ON c.id_cliente=e.id_cliente "
        "JOIN Tarifa t ON e.tipo_servicio=t.tipo_servicio "
        "WHERE e.fecha_creacion >= DATE_SUB(CURDATE(), INTERVAL 1 MONTH) "
        "GROUP BY c.id_cliente, c.nombre ORDER BY gasto_mensual DESC LIMIT 5")
    print(f"  SQL global del usuario:\n    {global_sql}")
    print("  Reescritura del SGBDD:")
    # 1) Reconstruccion vertical de Cliente: fragmento operativo (regiones) + contable (La Plata).
    operativo = {}
    for node in ACTIVE_FRAGMENT:
        print(f"    [{node}] SELECT id_cliente,nombre,categoria FROM CLIENTE_OPERATIVO")
        for row in query(node, "SELECT id_cliente,nombre,categoria FROM CLIENTE_OPERATIVO"):
            operativo[row["id_cliente"]] = row["nombre"]
    contable = {}
    print("    [laplata] SELECT id_cliente,dni_cuit,saldo_cta_cte,datos_facturacion FROM CLIENTE_CONTABLE")
    for row in query("laplata", "SELECT id_cliente,dni_cuit,saldo_cta_cte,datos_facturacion FROM CLIENTE_CONTABLE"):
        contable[row["id_cliente"]] = row
    assert set(operativo) == set(contable), "CLIENTE_OPERATIVO y CLIENTE_CONTABLE no coinciden"

    # 2) Union de fragmentos de Envio con predecado horizontal,Tarifa desde la replica local.
    envios = []
    for frag, node, condition in DICCIONARIO["Envio"]:
        if frag == "ENVIO_ARCHIVADO":
            continue  # poda semantica: archivado implica entrega hace mas de 1 anio
        frag_sql = (f"SELECT id_cliente,tipo_servicio,peso_kg FROM {frag} "
                    f"WHERE fecha_creacion >= DATE_SUB(CURDATE(), INTERVAL 1 MONTH)")
        print(f"    [{node}] {frag_sql}   -- particion: {condition}")
        envios.extend(query(node, frag_sql))
    tarifas = {r["tipo_servicio"]: float(r["precio_por_kg"])
               for r in query("laplata", "SELECT tipo_servicio,precio_por_kg FROM Tarifa "
                                         "WHERE CURDATE() BETWEEN vigente_desde AND vigente_hasta")}
    gastos = {}
    for e in envios:
        gastos[e["id_cliente"]] = gastos.get(e["id_cliente"], 0.0) + \
            float(e["peso_kg"]) * tarifas[e["tipo_servicio"]]
    ranking = sorted(((cid, operativo[cid], round(total, 2)) for cid, total in gastos.items()),
                     key=lambda x: x[2], reverse=True)[:5]
    print("  Resultado (JOIN + GROUP BY + ORDER BY + LIMIT 5 en el coordinador):")
    for cid, nombre, total in ranking:
        print(f"    {cid} | {nombre:<22} | ${total}")
    return ranking


def verify_fragmentation():
    """Verifica completitud, reconstruccion y disyuncion sobre los datos cargados."""
    header("CORRECCION DE LA FRAGMENTACION - completitud, reconstruccion, disyuncion")
    ids = []
    for frag, node, condition in DICCIONARIO["Envio"]:
        rows = query(node, f"SELECT id_envio, id_cliente FROM {frag}")
        ids.extend((r["id_envio"], r["id_cliente"]) for r in rows)
    assert len(ids) == len({i for i, _ in ids}), "DISYUNCION violada: id_envio repetido"
    operativo = set()
    for node in ACTIVE_FRAGMENT:
        operativo |= {r["id_cliente"] for r in query(node, "SELECT id_cliente FROM CLIENTE_OPERATIVO")}
    contable = {r["id_cliente"] for r in query("laplata", "SELECT id_cliente FROM CLIENTE_CONTABLE")}
    assert operativo == contable, "COMPLETITUD violada: CLIENTE no reconstruible por id_cliente"
    assert all(cid in operativo and cid in contable for _, cid in ids), \
        "COMPLETITUD violada: envio con cliente inexistente"
    for node in ACTIVE_FRAGMENT:
        frag = ACTIVE_FRAGMENT[node]
        rows = query(node, f"SELECT id_envio FROM {frag} WHERE "
                           f"region_origen<>'{REGION_OF_NODE[node]}' OR "
                           f"(estado='ENTREGADO' AND fecha_entrega<='{ARCHIVE_CUTOFF}')")
        assert not rows, f"DISYUNCION violada en {frag}: {rows}"
    archived_bad = query("laplata", f"SELECT id_envio FROM ENVIO_ARCHIVADO "
                                    f"WHERE estado<>'ENTREGADO' OR fecha_entrega>'{ARCHIVE_CUTOFF}'")
    assert not archived_bad, f"DISYUNCION violada en ENVIO_ARCHIVADO: {archived_bad}"
    print(f"  OK: {len(ids)} envios sin solapamiento | "
          f"{len(contable)} clientes reconstruibles (operativo JOIN contable) | "
          f"restricciones de region y antiguedad verificadas")


# --------------------------------------------------------------------------- Particion de red

def enqueue(node, tipo, payload):
    with connect(node, local=True) as conn:
        with conn.cursor() as cur:
            cur.execute(
                "INSERT INTO OPERACIONES_PENDIENTES (tipo_operacion,payload_json,estado,fecha_creacion) "
                "VALUES (%s,%s,'PENDIENTE',NOW())", (tipo, json.dumps(payload)))
            return cur.lastrowid


def drain_queue():
    pending = query("mendoza", "SELECT * FROM OPERACIONES_PENDIENTES WHERE estado='PENDIENTE' "
                               "ORDER BY id_operacion", local=True)
    print(f"  reconciliando {len(pending)} operaciones encoladas en Mendoza...")
    for op in pending:
        payload = json.loads(op["payload_json"])
        try:
            if op["tipo_operacion"] == "CASO_B":
                res = caso_b(**payload)
            elif op["tipo_operacion"] == "CASO_A":
                res = caso_a(**payload)
            else:
                raise ValueError(f"tipo desconocido: {op['tipo_operacion']}")
            assert res["decision"] == "COMMIT"
            with connect("mendoza", local=True) as conn:
                with conn.cursor() as cur:
                    cur.execute("UPDATE OPERACIONES_PENDIENTES "
                                "SET estado='RECONCILIADO', fecha_reconciliacion=NOW() WHERE id_operacion=%s",
                                (op["id_operacion"],))
            print(f"  operacion {op['id_operacion']} ({op['tipo_operacion']}): RECONCILIADO")
        except Exception as exc:
            with connect("mendoza", local=True) as conn:
                with conn.cursor() as cur:
                    cur.execute("UPDATE OPERACIONES_PENDIENTES SET estado='ERROR', error=%s "
                                "WHERE id_operacion=%s", (str(exc)[:500], op["id_operacion"]))
            print(f"  operacion {op['id_operacion']}: ERROR ({exc})")


def run_partition():
    header("PARTICION DE RED - Cuyo (Mendoza) aislado del resto")
    ISOLATED.add("mendoza")
    print("  enlace Mendoza <-> {Cordoba, Rosario, La Plata}: CORTADO")

    print("\n  [LOCAL] Operaciones que SIGUEN funcionando en Mendoza:")
    rows = query("mendoza", "SELECT id_envio, region_origen, estado FROM ENVIO_MENDOZA", local=True)
    print(f"    consulta ENVIO_MENDOZA: {len(rows)} envios locales -> OK")
    tarifa = one("mendoza", "SELECT * FROM Tarifa WHERE tipo_servicio='ESTANDAR'", local=True)
    suc = one("mendoza", "SELECT * FROM Sucursal WHERE id_sucursal=3", local=True)
    print(f"    consulta replicas Tarifa/Sucursal: {tarifa['tipo_servicio']} ${tarifa['precio_por_kg']}, "
          f"{suc['nombre']} -> OK")
    local_id = one("mendoza", "SELECT COALESCE(MAX(id_envio),0)+1 AS n FROM ENVIO_MENDOZA",
                   local=True)["n"]
    with connect("mendoza", local=True) as conn:
        with conn.cursor() as cur:
            cur.execute(
                "INSERT INTO ENVIO_MENDOZA (id_envio,id_cliente,id_sucursal_origen,"
                "id_sucursal_destino,region_origen,tipo_servicio,peso_kg,estado,fecha_creacion,fecha_entrega) "
                "VALUES (%s,102,3,6,'CUYO','ESTANDAR',4.0,'EN_TRANSITO',CURDATE(),NULL)", (local_id,))
            cur.execute("INSERT INTO MOVIMIENTO_STOCK_INSUMOS "
                        "(id_sucursal,tipo_insumo,cantidad,fecha) VALUES (3,'precintos',10,NOW())")
    print(f"    envio local CUYO->CUYO (id {local_id}) + movimiento de stock -> OK (autonomia)")

    print("\n  [GLOBAL] Operaciones que se BLOQUEAN y ENCOLAN:")
    try:
        caso_b(id_cliente=101, peso_kg=10.0)
    except NodeUnavailable as exc:
        op1 = enqueue("mendoza", "CASO_B", {"id_cliente": 101, "peso_kg": 10.0})
        print(f"    CASO_B bloqueado ({exc}) -> encolado en OPERACIONES_PENDIENTES (id {op1})")
    try:
        caso_a(cantidad=100)
    except NodeUnavailable as exc:
        op2 = enqueue("mendoza", "CASO_A", {"cantidad": 100})
        print(f"    CASO_A bloqueado ({exc}) -> encolado en OPERACIONES_PENDIENTES (id {op2})")
    try:
        envios_en_transito_por_region()
    except NodeUnavailable as exc:
        print(f"    reporte global bloqueado ({exc}) -> no se devuelve un resultado incompleto")

    ISOLATED.clear()
    header("RECONEXION - reconciliacion de la cola de operaciones pendientes")
    drain_queue()
    remaining = one("mendoza", "SELECT COUNT(*) AS n FROM OPERACIONES_PENDIENTES "
                               "WHERE estado<>'RECONCILIADO'")["n"]
    assert remaining == 0, f" quedaron {remaining} operaciones sin reconciliar"
    print(f"  cola vacia: {remaining} operaciones pendientes")


def demo():
    init()
    envios_en_transito_por_region()
    top5_clientes_gasto_mensual()
    caso_a(cantidad=500)
    res = caso_a(cantidad=500, fail_rosario=True)
    assert res["decision"] == "ABORT" and res["after"] == res["before"]
    res = caso_b(id_cliente=101, peso_kg=10.0)
    assert res["decision"] == "COMMIT"
    res = caso_b(id_cliente=102, peso_kg=10.0, fail_saldo=True)
    assert res["decision"] == "ABORT"
    res = caso_b(id_cliente=101, peso_kg=10.0, drop_link_to="mendoza")
    assert res["decision"] == "COMMIT" and res["acks"]["mendoza"].startswith("IN_DOUBT")
    recover_in_doubt()
    run_partition()
    verify_fragmentation()
    header("DEMO COMPLETA: todas las verificaciones pasaron")


def main():
    parser = argparse.ArgumentParser(description="AndesExpress DDBMS (2PC real con MySQL XA)")
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("init", help="crea esquemas y carga datos semilla en los 4 nodos")
    sub.add_parser("verify", help="verifica completitud, reconstruccion y disyuncion")
    sub.add_parser("transparency", help="ejecuta los 2 reportes globales con reescritura")
    sub.add_parser("case-a", help="transferencia de 500 cajas Mendoza -> Rosario (2PC)")
    p_b = sub.add_parser("case-b", help="envio Mendoza + debito en La Plata (2PC)")
    p_b.add_argument("--cliente", type=int, default=101)
    p_b.add_argument("--peso", type=float, default=10.0)
    sub.add_parser("partition", help="simula particion de Mendoza, encola y reconcilia")
    sub.add_parser("recover", help="resuelve transacciones XA inciertas desde COORDINATOR_LOG")
    sub.add_parser("demo", help="ejecuta todos los escenarios con aserciones")
    args = parser.parse_args()

    actions = {
        "init": init,
        "verify": verify_fragmentation,
        "transparency": lambda: (envios_en_transito_por_region(), top5_clientes_gasto_mensual()),
        "case-a": caso_a,
        "case-b": lambda: caso_b(id_cliente=args.cliente, peso_kg=args.peso),
        "partition": run_partition,
        "recover": recover_in_doubt,
        "demo": demo,
    }
    try:
        actions[args.cmd]()
    except (pymysql.MySQLError, NodeUnavailable) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
