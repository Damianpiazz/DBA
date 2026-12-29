-- =====================================================================
-- EJERCICIO 6: Demostraciones prácticas de las respuestas conceptuales
-- (las respuestas están en "Respuestas Ejercicio 6.docx")
--
-- Cada demostración corre dentro de BEGIN ... ROLLBACK, así que NO
-- modifica la base: al terminar, todo queda como estaba.
-- Ejecutar después del Ejercicio 5:
--   psql -U postgres -d universidad -f 06_ej6_demostraciones.sql
-- =====================================================================

-- Algunas demostraciones tienen que dar error a propósito
\set ON_ERROR_STOP off

-- =====================================================================
-- PREGUNTA 1: ¿Qué pasa al eliminar Persona? ¿Y Empleado? ¿Y con CASCADE?
-- =====================================================================

-- 1-a) DROP TABLE persona SIN CASCADE
-- Esperado: ERROR "no se puede eliminar tabla persona porque otros objetos
-- dependen de ella", con la lista de dependencias: tablas hijas, funciones
-- que reciben esos tipos de fila y FOREIGN KEY que apuntan a las hijas.
\echo '>>> 1-a: DROP TABLE persona (sin CASCADE)'
BEGIN;
DROP TABLE persona;
ROLLBACK;

-- 1-b) DROP TABLE empleado SIN CASCADE
-- Esperado: ERROR con una lista más corta: solo docente, no_docente, sus
-- funciones y la FK de docente_materia. persona y estudiante no aparecen,
-- porque la dependencia va de la hija al padre, no al revés.
\echo '>>> 1-b: DROP TABLE empleado (sin CASCADE)'
BEGIN;
DROP TABLE empleado;
ROLLBACK;

-- 1-c) DROP TABLE empleado CASCADE
-- Esperado: NOTICE "eliminando además N objetos" con el detalle de lo que
-- se borra. Después:
--   * persona baja de 60 a 20 filas (solo quedan las de estudiante)
--   * docente_materia SIGUE existiendo (solo perdió su FK) y conserva sus 80 filas
--   * calcular_sueldo_neto SIGUE existiendo (CASCADE no ve dentro de su
--     cuerpo), pero al ejecutarla da error porque la tabla docente ya no existe
\echo '>>> 1-c: DROP TABLE empleado CASCADE'
BEGIN;
SELECT count(*) AS persona_antes FROM persona;
DROP TABLE empleado CASCADE;
SELECT count(*) AS persona_despues FROM persona;
SELECT count(*) AS docente_materia_sigue FROM docente_materia;
SELECT proname AS funcion_que_sigue_existiendo FROM pg_proc WHERE proname = 'calcular_sueldo_neto';
SAVEPOINT antes_de_error;
SELECT calcular_sueldo_neto(21);   -- ERROR esperado: no existe la relación docente
ROLLBACK TO SAVEPOINT antes_de_error;
ROLLBACK;

-- 1-d) Después de los ROLLBACK todo sigue igual
-- Esperado: 60 personas y 40 empleados
SELECT (SELECT count(*) FROM persona) AS personas, (SELECT count(*) FROM empleado) AS empleados;


-- =====================================================================
-- PREGUNTA 2: Trigger FOR EACH ROW vs FOR EACH STATEMENT
-- =====================================================================
-- Se cargan 20.000 no docentes de prueba y se les aumenta el sueldo con
-- un solo UPDATE, primero con el trigger de fila del Ejercicio 3 y
-- después con un trigger de sentencia que usa tablas de transición.
-- EXPLAIN ANALYZE muestra, al final, cuántas veces se ejecutó cada
-- trigger (calls) y cuánto tardó (time).
-- Esperado:
--   * FOR EACH ROW:       "Trigger trg_auditar_sueldo ... calls=20000"
--   * FOR EACH STATEMENT: "Trigger trg_auditar_sueldo_stmt ... calls=1"
--     y bastante menos tiempo dentro del trigger (en nuestra prueba: ~640 ms -> ~133 ms)
--   * En ambos casos se registran las mismas 20.000 filas de auditoría
--   * OJO: el "Execution Time" total puede quedar parecido, porque con
--     tablas de transición el UPDATE tiene que guardar una copia de todas
--     las filas viejas y nuevas (se ve en el tiempo del nodo Update).
\echo '>>> 2: FOR EACH ROW vs FOR EACH STATEMENT'
BEGIN;

INSERT INTO no_docente (nombre, apellido, sueldo, fecha_ingreso, antiguedad, area_trabajo)
SELECT 'Prueba', 'Masiva' || g, 500000, DATE '2020-03-01', 5, 'Prueba'
FROM generate_series(1, 20000) g;

-- a) Trigger FOR EACH ROW (el del Ejercicio 3)
SELECT count(*) AS auditoria_antes FROM auditoria_salarios;
EXPLAIN (ANALYZE, COSTS OFF)
UPDATE no_docente SET sueldo = sueldo * 1.05 WHERE area_trabajo = 'Prueba';
SELECT count(*) AS auditoria_con_row FROM auditoria_salarios;   -- 21 + 20.000

-- b) Se reemplaza por un trigger FOR EACH STATEMENT con tablas de
--    transición: "viejos" y "nuevos" contienen TODAS las filas afectadas
--    y se auditan con un único INSERT ... SELECT
DROP TRIGGER trg_auditar_sueldo ON no_docente;

CREATE FUNCTION fn_auditar_sueldo_stmt()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO auditoria_salarios (id_empleado, sueldo_anterior, sueldo_nuevo,
                                    usuario_db, fecha_hora)
    SELECT v.id, v.sueldo, n.sueldo, current_user, clock_timestamp()
      FROM viejos v
      JOIN nuevos n ON n.id = v.id
     WHERE v.sueldo IS DISTINCT FROM n.sueldo;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_auditar_sueldo_stmt
    AFTER UPDATE ON no_docente
    REFERENCING OLD TABLE AS viejos NEW TABLE AS nuevos
    FOR EACH STATEMENT
    EXECUTE FUNCTION fn_auditar_sueldo_stmt();

EXPLAIN (ANALYZE, COSTS OFF)
UPDATE no_docente SET sueldo = sueldo * 1.05 WHERE area_trabajo = 'Prueba';
SELECT count(*) AS auditoria_con_statement FROM auditoria_salarios;   -- 20.000 más

ROLLBACK;   -- se deshace todo: datos de prueba, auditoría y cambio de trigger

-- Esperado: la auditoría vuelve a 21 filas y el trigger original sigue en no_docente
SELECT count(*) AS auditoria_final FROM auditoria_salarios;
SELECT event_object_table, trigger_name FROM information_schema.triggers
WHERE event_object_table = 'no_docente';


-- =====================================================================
-- PREGUNTA 3: ¿Por qué GIN y no B-Tree en metadata (JSONB)?
-- =====================================================================
-- Se crea un B-Tree sobre metadata y se desactiva el índice GIN (dentro
-- de la transacción) para ver si el B-Tree sirve para buscar intereses.
-- enable_seqscan = off "obliga" al planificador a usar un índice si
-- puede: si igual hace Seq Scan, es porque NO PUEDE usar ese índice.
-- Esperado:
--   a) con solo el B-Tree: Seq Scan (el B-Tree no soporta @>)
--   b) con el GIN:         Bitmap Index Scan on idx_estudiante_metadata_gin
\echo '>>> 3: B-Tree vs GIN para buscar dentro de un JSONB'
BEGIN;
SET LOCAL enable_seqscan = off;

DROP INDEX idx_estudiante_metadata_gin;
CREATE INDEX idx_prueba_btree_metadata ON estudiante USING btree (metadata);

\echo '>>> 3-a: solo B-Tree'
EXPLAIN SELECT nombre FROM estudiante WHERE metadata @> '{"intereses": ["IA"]}';

-- Lo único que puede hacer un B-Tree sobre JSONB es comparar el documento
-- COMPLETO por igualdad: hay que conocer el JSON entero, cosa que no sirve
-- para buscar un interés.
\echo '>>> 3-a bis: B-Tree con igualdad del documento completo (sí lo usa)'
EXPLAIN SELECT nombre FROM estudiante
WHERE metadata = '{"intereses": ["IA", "Redes"], "colegio_secundario": "Escuela Técnica N°7"}';

ROLLBACK;   -- vuelve el índice GIN y se borra el B-Tree de prueba

BEGIN;
SET LOCAL enable_seqscan = off;
\echo '>>> 3-b: con GIN'
EXPLAIN SELECT nombre FROM estudiante WHERE metadata @> '{"intereses": ["IA"]}';
ROLLBACK;


-- =====================================================================
-- PREGUNTA 4: RLS vs VIEW con WHERE legajo = current_user
-- =====================================================================

-- 4-a) Alternativa con VIEW
-- Esperado: est_1001 ve solo su fila a través de la vista
\echo '>>> 4-a: alternativa con VIEW'
BEGIN;
CREATE VIEW v_mi_estudiante AS
    SELECT id, nombre, apellido, (ingreso).legajo AS legajo
      FROM estudiante
     WHERE 'est_' || (ingreso).legajo = current_user;
GRANT SELECT ON v_mi_estudiante TO rol_estudiante;
SET ROLE est_1001;
SELECT current_user, * FROM v_mi_estudiante;
RESET ROLE;
ROLLBACK;

-- 4-b) Desventaja de la VIEW: si el usuario tiene permiso sobre la tabla
-- base, la vista no lo protege. Se simula sacando RLS (como si la
-- seguridad dependiera solo de la vista).
-- Esperado: est_1001 ve a los 20 estudiantes consultando la tabla directamente
\echo '>>> 4-b: sin RLS, la protección de la vista se saltea consultando la tabla'
BEGIN;
ALTER TABLE estudiante DISABLE ROW LEVEL SECURITY;
SET ROLE est_1001;
SELECT count(*) AS estudiantes_visibles_sin_rls FROM estudiante;
RESET ROLE;
ROLLBACK;

-- 4-c) Con RLS, aunque consulte la tabla directamente, solo ve su fila
-- Esperado: 1
\echo '>>> 4-c: con RLS'
SET ROLE est_1001;
SELECT count(*) AS estudiantes_visibles_con_rls FROM estudiante;
RESET ROLE;

-- 4-d) Cuidado con la herencia: si se da permiso sobre la tabla PADRE
-- persona, al consultarla se aplican los permisos y políticas de persona
-- (que no tiene RLS), no los de estudiante.
-- Esperado: por estudiante ve 1 fila, pero por persona ve a los 20 estudiantes
\echo '>>> 4-d: RLS y herencia (consulta por la tabla padre)'
BEGIN;
GRANT SELECT ON persona TO rol_estudiante;
SET ROLE est_1001;
SELECT count(*) AS via_estudiante FROM estudiante;
SELECT count(*) FILTER (WHERE tableoid = 'estudiante'::regclass) AS estudiantes_via_persona
FROM persona;
RESET ROLE;
ROLLBACK;

-- 4-e) El dueño de la tabla / superusuario se saltea RLS
-- Esperado: postgres ve 20
\echo '>>> 4-e: el superusuario no está sujeto a RLS'
SELECT current_user, count(*) AS estudiantes FROM estudiante;

\set ON_ERROR_STOP on
\echo '>>> Fin de las demostraciones: la base quedó sin cambios.'
