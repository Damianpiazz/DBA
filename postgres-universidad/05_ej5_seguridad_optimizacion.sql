-- =====================================================================
-- EJERCICIO 5: Seguridad y Optimización
-- Ejecutar como superusuario:
--   psql -U postgres -d universidad -f 05_ej5_seguridad_optimizacion.sql
-- =====================================================================

-- =====================================================================
-- 5.1 OPTIMIZACIÓN (INDEXING)
-- =====================================================================
--
-- Con 60 filas en estudiante_cursada el planificador SIEMPRE elige
-- Seq Scan: leer una sola página de la tabla es más barato que usar
-- cualquier índice. Para que el EXPLAIN ANALYZE muestre una diferencia
-- real, la comparación se hace dentro de una transacción de prueba con
-- una carga masiva (2.000 estudiantes x 10 cursadas = 20.000 notas) que
-- después se deshace con ROLLBACK. Los índices definitivos se crean al
-- final de esta sección, fuera de la transacción.

BEGIN;

-- Carga masiva de prueba
INSERT INTO cursada (materia_id, comision, anio)
SELECT m.id, 'P' || g, 2024
FROM materia m CROSS JOIN generate_series(1, 5) g;        -- 100 cursadas más

INSERT INTO estudiante (nombre, apellido, ingreso, metadata)
SELECT 'Nombre' || g, 'Apellido' || g,
       ROW(5000 + g, DATE '2020-03-01', 'ISI')::ingreso,
       jsonb_build_object('intereses',
           (ARRAY['["IA","Redes"]', '["Cloud"]', '["Seguridad","IoT"]',
                  '["Bases de Datos","UX"]', '["Videojuegos"]'])[1 + g % 5]::jsonb)
FROM generate_series(1, 2000) g;

INSERT INTO estudiante_cursada (estudiante_id, cursada_id, nota_final)
SELECT e.id, c.id,
       ROW((1 + (e.id * 13 + c.id * 7) % 10)::numeric(4,2),
           DATE '2024-12-01', 'aprobado')::registro_nota
FROM (SELECT id FROM estudiante WHERE (ingreso).legajo > 5000) e
JOIN LATERAL (SELECT id FROM cursada WHERE comision LIKE 'P%'
              ORDER BY (id + e.id) % 100 LIMIT 10) c ON true;

ANALYZE estudiante_cursada;
ANALYZE estudiante;

-- Esperado después de la carga: 20.060 notas (60 reales + 20.000 de prueba)
SELECT count(*) AS notas_para_la_prueba FROM estudiante_cursada;

-- ---------------------------------------------------------------------
-- CÓMO LEER UN EXPLAIN ANALYZE
--   * Cada línea es un paso (nodo) del plan; los de más adentro se
--     ejecutan primero.
--   * "Seq Scan" = recorre la tabla completa.
--     "Index Scan" / "Bitmap Index Scan" = usa un índice.
--   * "Sort" = tiene que ordenar las filas en memoria.
--   * "Rows Removed by Filter" = filas que leyó y descartó (trabajo de más).
--   * "actual time" y "Execution Time" = tiempo real en milisegundos.
--     Los tiempos cambian según la computadora; lo que hay que comparar
--     es el TIPO de nodo y el orden de magnitud.
-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- a) EXPLAIN ANALYZE SIN índice
--    Consulta 1: ranking completo (la del Ejercicio 4.1)
--    Consulta 2: ranking de UNA cursada (el uso más frecuente: un
--                docente mira el ranking de su curso)
-- ---------------------------------------------------------------------
-- Esperado: WindowAgg <- Sort (Sort Key: cursada_id, nota DESC) <- Seq Scan
\echo '>>> 4.1 completo - SIN índice'
EXPLAIN ANALYZE
SELECT ec.cursada_id, ec.estudiante_id, (ec.nota_final).nota AS nota_final,
       RANK() OVER (PARTITION BY ec.cursada_id ORDER BY (ec.nota_final).nota DESC) AS ranking
FROM estudiante_cursada ec;

-- Esperado: Seq Scan con "Rows Removed by Filter: 19860" (lee las 20.060
-- filas para quedarse con 200) y después un Sort
\echo '>>> 4.1 para una cursada - SIN índice'
EXPLAIN ANALYZE
SELECT ec.cursada_id, ec.estudiante_id, (ec.nota_final).nota AS nota_final,
       RANK() OVER (PARTITION BY ec.cursada_id ORDER BY (ec.nota_final).nota DESC) AS ranking
FROM estudiante_cursada ec
WHERE ec.cursada_id = (SELECT min(id) FROM cursada WHERE comision LIKE 'P%');

-- ---------------------------------------------------------------------
-- b) Índice propuesto: B-Tree COMPUESTO sobre
--      (cursada_id, (nota_final).nota DESC)
--    - cursada_id primero: es la columna del PARTITION BY y del WHERE,
--      permite ir directo a las filas de una cursada.
--    - (nota_final).nota DESC después: es el ORDER BY de la ventana. El
--      índice ya entrega las filas en el orden que necesita RANK(), así
--      que desaparece el nodo Sort.
--    - Es un índice de EXPRESIÓN porque la nota está dentro del tipo
--      compuesto registro_nota.
--    - B-Tree porque se necesita igualdad + orden; GIN/GiST/BRIN no
--      sirven para ordenar.
--
--    Resultado esperado (los tiempos cambian según la máquina):
--    - Ranking completo: el Seq Scan + Sort pasa a ser un Index Scan sin
--      Sort, pero el tiempo total puede quedar parecido o incluso ser
--      MAYOR (en una de las pruebas: 13 ms sin índice vs 50 ms con
--      índice). Al leer TODA la tabla en el orden del índice se salta de
--      una página a otra para buscar cada fila (acceso aleatorio), y eso
--      puede costar más que leerla de corrido y ordenar en memoria. El
--      planificador estimó que el índice era más barato y no lo fue.
--      Conclusión: el índice conviene en consultas SELECTIVAS (como el
--      ranking de una cursada), que son el uso frecuente; para un reporte
--      de toda la tabla la ganancia de no ordenar solo se nota con
--      tablas grandes, cuando el Sort no entra en memoria (work_mem).
--    - Ranking de una cursada: el Seq Scan que descartaba ~19.800 filas
--      pasa a un Bitmap Index Scan que lee solo las ~200 de esa cursada
--      (en la prueba: de ~1 ms a ~0,2 ms).
-- ---------------------------------------------------------------------
CREATE INDEX idx_ec_cursada_nota
    ON estudiante_cursada (cursada_id, ((nota_final).nota) DESC);

ANALYZE estudiante_cursada;

-- Esperado: WindowAgg <- Index Scan using idx_ec_cursada_nota.
-- Ya NO aparece el nodo Sort: el índice entrega las filas ordenadas.
-- (El Execution Time puede no bajar, o incluso subir: ver la explicación
-- del punto b.)
\echo '>>> 4.1 completo - CON índice'
EXPLAIN ANALYZE
SELECT ec.cursada_id, ec.estudiante_id, (ec.nota_final).nota AS nota_final,
       RANK() OVER (PARTITION BY ec.cursada_id ORDER BY (ec.nota_final).nota DESC) AS ranking
FROM estudiante_cursada ec;

-- Esperado: Bitmap Index Scan on idx_ec_cursada_nota (Index Cond:
-- cursada_id = ...). Ya no hay "Rows Removed by Filter": solo lee las
-- ~200 filas de esa cursada. Execution Time varias veces menor.
\echo '>>> 4.1 para una cursada - CON índice'
EXPLAIN ANALYZE
SELECT ec.cursada_id, ec.estudiante_id, (ec.nota_final).nota AS nota_final,
       RANK() OVER (PARTITION BY ec.cursada_id ORDER BY (ec.nota_final).nota DESC) AS ranking
FROM estudiante_cursada ec
WHERE ec.cursada_id = (SELECT min(id) FROM cursada WHERE comision LIKE 'P%');

-- ---------------------------------------------------------------------
-- c) Índice GIN sobre estudiante.metadata (búsqueda de intereses)
--    La búsqueda "¿qué estudiantes tienen interés en IA?" se escribe
--    con el operador de contención @>, que es el que GIN acelera.
--    jsonb_path_ops: índice más chico y rápido, soporta @> (y @?, @@).
-- ---------------------------------------------------------------------
-- Esperado: Seq Scan on estudiante con Filter: (metadata @> ...) y
-- "Rows Removed by Filter" (~1600 descartadas)
\echo '>>> Búsqueda por interés - SIN índice GIN'
EXPLAIN ANALYZE
SELECT id, nombre, apellido FROM estudiante
WHERE metadata @> '{"intereses": ["Seguridad"]}';

CREATE INDEX idx_estudiante_metadata_gin
    ON estudiante USING GIN (metadata jsonb_path_ops);
ANALYZE estudiante;

-- Esperado: Bitmap Index Scan on idx_estudiante_metadata_gin
\echo '>>> Búsqueda por interés - CON índice GIN'
EXPLAIN ANALYZE
SELECT id, nombre, apellido FROM estudiante
WHERE metadata @> '{"intereses": ["Seguridad"]}';

-- Nota: metadata->'intereses' ? 'IA' también es una búsqueda válida, pero
-- el operador ? solo lo soporta la clase por defecto (jsonb_ops):
--   CREATE INDEX ... USING GIN (metadata);

ROLLBACK;   -- se deshace la carga masiva y los índices de prueba

-- Esperado: 60 (volvieron los datos reales del problema)
SELECT count(*) AS notas_despues_del_rollback FROM estudiante_cursada;

-- ---------------------------------------------------------------------
-- d) Índices definitivos sobre los datos reales del problema
-- ---------------------------------------------------------------------
CREATE INDEX idx_ec_cursada_nota
    ON estudiante_cursada (cursada_id, ((nota_final).nota) DESC);

CREATE INDEX idx_estudiante_metadata_gin
    ON estudiante USING GIN (metadata jsonb_path_ops);

ANALYZE estudiante_cursada;
ANALYZE estudiante;

-- Esperado: aparecen idx_ec_cursada_nota (btree) e idx_estudiante_metadata_gin (gin)
SELECT indexname, indexdef FROM pg_indexes
WHERE indexname IN ('idx_ec_cursada_nota', 'idx_estudiante_metadata_gin');

-- Búsqueda de intereses con los datos reales.
-- Esperado: los estudiantes con "IA" entre sus intereses (8 estudiantes: ids 1, 2, 4, 6, 9, 13, 16, 17)
SELECT id, nombre, apellido, metadata -> 'intereses' AS intereses
FROM estudiante
WHERE metadata @> '{"intereses": ["IA"]}'
ORDER BY id;


-- =====================================================================
-- 5.2 SEGURIDAD: ROLES + ROW LEVEL SECURITY
-- =====================================================================
--
-- Cómo se identifica a cada usuario:
--   * Estudiante: su usuario de PostgreSQL es 'est_' || legajo
--                 (ej: legajo 1001 -> usuario est_1001)
--   * Docente:    columna docente.usuario_db (ej: tit_1, jtp_2)
-- rol_estudiante y rol_docente son roles de grupo (NOLOGIN); los
-- usuarios reales son miembros de esos roles y heredan sus permisos.

CREATE ROLE rol_estudiante NOLOGIN;
CREATE ROLE rol_docente    NOLOGIN;

-- Usuarios de ejemplo para probar las políticas
CREATE ROLE est_1001 LOGIN PASSWORD 'est_1001' IN ROLE rol_estudiante;  -- Lucía Fernández
CREATE ROLE est_1002 LOGIN PASSWORD 'est_1002' IN ROLE rol_estudiante;  -- Tomás García
CREATE ROLE tit_1    LOGIN PASSWORD 'tit_1'    IN ROLE rol_docente;     -- Ricardo Sosa (equipo 1)
CREATE ROLE jtp_2    LOGIN PASSWORD 'jtp_2'    IN ROLE rol_docente;     -- Hernán Paz (equipo 2)

-- Permisos de tabla (RLS filtra filas, pero primero hace falta el GRANT)
GRANT CONNECT ON DATABASE universidad TO rol_estudiante, rol_docente;
GRANT USAGE ON SCHEMA public TO rol_estudiante, rol_docente;

GRANT SELECT ON estudiante TO rol_estudiante;
GRANT SELECT ON estudiante_cursada, cursada, docente_materia, materia TO rol_docente;
-- No se da permiso sobre persona: ver la pregunta 4 del Ejercicio 6 en el .docx de respuestas.

-- Función auxiliar: devuelve el id del docente que tiene ese usuario.
-- SECURITY DEFINER: corre con los permisos del dueño, así rol_docente no
-- necesita SELECT sobre la tabla docente (que tiene los sueldos).
-- El usuario se pasa como parámetro porque DENTRO de una función
-- SECURITY DEFINER current_user es el dueño de la función, no el
-- usuario conectado.
CREATE OR REPLACE FUNCTION docente_id_de(p_usuario text)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT id FROM docente WHERE usuario_db = p_usuario;
$$;
REVOKE ALL ON FUNCTION docente_id_de(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION docente_id_de(text) TO rol_docente;

-- Activar RLS
ALTER TABLE estudiante         ENABLE ROW LEVEL SECURITY;
ALTER TABLE estudiante_cursada ENABLE ROW LEVEL SECURITY;

-- Política 1 (Estudiante): cada estudiante ve solo su propio registro
CREATE POLICY pol_estudiante_propio
    ON estudiante
    FOR SELECT
    TO rol_estudiante
    USING (current_user = 'est_' || (ingreso).legajo);

-- Política 2 (Docente): ve las notas de las cursadas de las materias
-- en las que está asignado en docente_materia
CREATE POLICY pol_docente_sus_cursadas
    ON estudiante_cursada
    FOR SELECT
    TO rol_docente
    USING (EXISTS (
        SELECT 1
          FROM cursada c
          JOIN docente_materia dm ON dm.materia_id = c.materia_id
         WHERE c.id = estudiante_cursada.cursada_id
           AND dm.docente_id = docente_id_de(current_user)
    ));

-- Sin una política para él, cualquier otro rol (que no sea dueño ni
-- superusuario) no ve ninguna fila: RLS es "denegar por defecto".

-- =====================================================================
-- PRUEBAS DE SEGURIDAD
-- SET ROLE cambia el usuario actual. El superusuario y el dueño de la
-- tabla se saltean RLS, por eso para probar hay que cambiar de rol.
-- RESET ROLE vuelve a postgres.
-- =====================================================================

-- P1. RLS activado en las dos tablas
-- Esperado: estudiante y estudiante_cursada con relrowsecurity = t
SELECT relname AS tabla, relrowsecurity AS rls_activado
FROM pg_class
WHERE relname IN ('estudiante', 'estudiante_cursada');

-- P2. Roles creados y a qué grupo pertenece cada usuario
-- Esperado: est_1001 y est_1002 en rol_estudiante; tit_1 y jtp_2 en rol_docente
SELECT u.rolname AS usuario, g.rolname AS grupo
FROM pg_auth_members m
JOIN pg_roles u ON u.oid = m.member
JOIN pg_roles g ON g.oid = m.roleid
WHERE g.rolname IN ('rol_estudiante', 'rol_docente')
ORDER BY 2, 1;

-- P3. Como superusuario (postgres) se ve todo
-- Esperado: 20 estudiantes y 60 notas
SELECT current_user,
       (SELECT count(*) FROM estudiante)         AS estudiantes,
       (SELECT count(*) FROM estudiante_cursada) AS notas;

-- P4. Política 1: est_1001 ve solo su registro
-- Esperado: 1 fila, Lucía Fernández, legajo 1001
\echo '>>> P4: como est_1001'
SET ROLE est_1001;
SELECT current_user, id, nombre, apellido, (ingreso).legajo FROM estudiante;

-- P5. Aunque pida explícitamente a otro estudiante, no lo ve
-- Esperado: 0 filas (no da error: RLS simplemente oculta la fila)
SELECT id, nombre, apellido FROM estudiante WHERE id = 2;
RESET ROLE;

-- P6. Política 1 con otro usuario
-- Esperado: 1 fila, Tomás García, legajo 1002
\echo '>>> P6: como est_1002'
SET ROLE est_1002;
SELECT current_user, id, nombre, apellido, (ingreso).legajo FROM estudiante;
RESET ROLE;

-- P7. Política 2: tit_1 (equipo 1) ve solo las notas de sus materias
-- Esperado: 12 filas = 4 cursadas (ABD, Gestión de Datos, Redes de Datos,
-- Análisis Matemático I) x 3 estudiantes
\echo '>>> P7: como tit_1'
SET ROLE tit_1;
SELECT current_user, ec.cursada_id, m.nombre AS materia, ec.estudiante_id,
       (ec.nota_final).nota
FROM estudiante_cursada ec
JOIN cursada c ON c.id = ec.cursada_id
JOIN materia m ON m.id = c.materia_id
ORDER BY ec.cursada_id, ec.estudiante_id;

-- P8. tit_1 pide las notas de una cursada que no es suya (la 5)
-- Esperado: 0 filas
SELECT * FROM estudiante_cursada WHERE cursada_id = 5;
RESET ROLE;

-- P9. Política 2 con otro docente
-- Esperado: jtp_2 (equipo 2) ve las cursadas 5 a 8, 3 notas en cada una
\echo '>>> P9: como jtp_2'
SET ROLE jtp_2;
SELECT current_user, ec.cursada_id, count(*) AS notas_visibles
FROM estudiante_cursada ec GROUP BY ec.cursada_id ORDER BY 2;
RESET ROLE;

-- P10. Accesos que NO tienen permiso (GRANT): errores esperados
-- RLS filtra filas, pero antes PostgreSQL controla el permiso sobre la
-- tabla. Sin GRANT, la consulta ni siquiera llega a evaluar la política.
-- Esperado: 3 mensajes ERROR "permiso denegado a la tabla ..."
\set ON_ERROR_STOP off
\echo '>>> P10-a: est_1001 intenta ver notas (sin GRANT)'
SET ROLE est_1001;
SELECT * FROM estudiante_cursada;
RESET ROLE;

\echo '>>> P10-b: tit_1 intenta ver la tabla docente (sueldos, sin GRANT)'
SET ROLE tit_1;
SELECT nombre, sueldo FROM docente;
RESET ROLE;

\echo '>>> P10-c: est_1001 intenta modificar su registro (solo tiene SELECT)'
SET ROLE est_1001;
UPDATE estudiante SET nombre = 'Hackeado' WHERE id = 1;
RESET ROLE;
\set ON_ERROR_STOP on

-- P11. Políticas creadas
-- Esperado: pol_estudiante_propio en estudiante (rol_estudiante, SELECT)
-- y pol_docente_sus_cursadas en estudiante_cursada (rol_docente, SELECT)
SELECT tablename, policyname, roles, cmd, qual FROM pg_policies ORDER BY tablename;
