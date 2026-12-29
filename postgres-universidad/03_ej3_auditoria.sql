-- =====================================================================
-- EJERCICIO 3: Auditoría y Concurrencia (Triggers)
-- Ejecutar: psql -U postgres -d universidad -f 03_ej3_auditoria.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- 3.1 Tabla de auditoría
-- ---------------------------------------------------------------------
CREATE TABLE auditoria_salarios (
    id_auditoria   serial PRIMARY KEY,
    id_empleado    integer,
    sueldo_anterior numeric,
    sueldo_nuevo   numeric,
    usuario_db     text,
    fecha_hora     timestamp
);
-- id_empleado no tiene FOREIGN KEY: los empleados están repartidos en
-- empleado, docente y no_docente, y una FK solo puede apuntar a una tabla.

-- ---------------------------------------------------------------------
-- 3.2 Función de trigger
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_auditar_sueldo()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO auditoria_salarios (id_empleado, sueldo_anterior, sueldo_nuevo,
                                    usuario_db, fecha_hora)
    VALUES (OLD.id, OLD.sueldo, NEW.sueldo, current_user, clock_timestamp());
    RETURN NULL;   -- en un trigger AFTER el valor de retorno se ignora
END;
$$;

-- ---------------------------------------------------------------------
-- 3.3 Asignación del trigger: AFTER UPDATE, solo si cambió el sueldo
--
-- Los triggers NO se heredan. Un UPDATE sobre "empleado" que modifica
-- filas guardadas en docente o no_docente dispara los triggers de fila
-- de esas tablas hijas, no el de empleado. Por eso el mismo trigger se
-- crea en las tres tablas.
--
-- "UPDATE OF sueldo" limita el disparo a sentencias que mencionan la
-- columna; la cláusula WHEN asegura que el valor realmente cambió
-- (IS DISTINCT FROM también contempla los NULL).
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_auditar_sueldo
    AFTER UPDATE OF sueldo ON empleado
    FOR EACH ROW
    WHEN (OLD.sueldo IS DISTINCT FROM NEW.sueldo)
    EXECUTE FUNCTION fn_auditar_sueldo();

CREATE TRIGGER trg_auditar_sueldo
    AFTER UPDATE OF sueldo ON docente
    FOR EACH ROW
    WHEN (OLD.sueldo IS DISTINCT FROM NEW.sueldo)
    EXECUTE FUNCTION fn_auditar_sueldo();

CREATE TRIGGER trg_auditar_sueldo
    AFTER UPDATE OF sueldo ON no_docente
    FOR EACH ROW
    WHEN (OLD.sueldo IS DISTINCT FROM NEW.sueldo)
    EXECUTE FUNCTION fn_auditar_sueldo();

-- =====================================================================
-- PRUEBAS DEL EJERCICIO 3
-- =====================================================================

-- P1. El trigger quedó creado en las tres tablas
-- Esperado: 3 filas (empleado, docente, no_docente), todas con
-- trg_auditar_sueldo. Está en las tres porque los triggers no se heredan.
SELECT event_object_table AS tabla, trigger_name, action_timing, event_manipulation
FROM information_schema.triggers
WHERE trigger_name = 'trg_auditar_sueldo'
ORDER BY 1;

-- P2. Antes de cualquier UPDATE la auditoría está vacía
-- Esperado: 0 (los INSERT de la carga de datos no disparan este trigger,
-- que es solo AFTER UPDATE)
SELECT count(*) AS auditoria_antes FROM auditoria_salarios;

-- P3. Aumento del 10% a todos los docentes, actualizando desde la tabla
--     PADRE empleado
-- Esperado: "UPDATE 20" y 20 filas nuevas en la auditoría. Aunque el UPDATE
-- se hace sobre empleado, las filas están guardadas en docente, así que
-- se dispara el trigger de docente para cada una.
UPDATE empleado SET sueldo = round(sueldo * 1.10, 2)
WHERE id IN (SELECT id FROM docente);

SELECT count(*) AS auditoria_despues_aumento FROM auditoria_salarios;   -- Esperado: 20

-- P4. Aumento de 50.000 a un no docente (Marcelo Vera)
-- Esperado: 1 fila nueva (total 21), sueldo 860.000 -> 910.000
UPDATE no_docente SET sueldo = sueldo + 50000
WHERE nombre = 'Marcelo' AND apellido = 'Vera';

-- P5. UPDATE que deja el MISMO sueldo
-- Esperado: "UPDATE 1" (la fila se actualiza) pero NO se audita, por la
-- condición WHEN (OLD.sueldo IS DISTINCT FROM NEW.sueldo). Sigue en 21.
UPDATE docente SET sueldo = sueldo WHERE usuario_db = 'tit_1';

-- P6. UPDATE de OTRA columna
-- Esperado: "UPDATE 1" pero NO se audita, porque el trigger es
-- UPDATE OF sueldo y esta sentencia no toca sueldo. Sigue en 21.
UPDATE no_docente SET area_trabajo = 'Sistemas'
WHERE nombre = 'Ariel' AND apellido = 'Correa';

SELECT count(*) AS filas_auditadas FROM auditoria_salarios;   -- Esperado: 21

-- P7. Contenido de la auditoría
-- Esperado: 21 filas. Para cada una, sueldo_nuevo = sueldo_anterior x 1,10
-- (docentes) o + 50.000 (Vera); usuario_db = postgres (el usuario que hizo
-- el UPDATE); fecha_hora = el momento de la ejecución.
-- Ejemplo: Sosa 1.650.000 -> 1.815.000
SELECT a.id_auditoria, a.id_empleado, get_nombre_completo(p) AS empleado,
       p.tableoid::regclass AS tabla,
       a.sueldo_anterior, a.sueldo_nuevo,
       a.sueldo_nuevo - a.sueldo_anterior AS diferencia,
       a.usuario_db, a.fecha_hora
FROM auditoria_salarios a
JOIN persona p ON p.id = a.id_empleado
ORDER BY a.id_auditoria;

-- P8. La auditoría es parte de la misma transacción que el UPDATE
-- Si el UPDATE se deshace con ROLLBACK, también se deshace su registro de
-- auditoría: nunca queda un aumento auditado que no ocurrió.
-- Esperado: dentro de la transacción 22 filas; después del ROLLBACK, 21.
BEGIN;
UPDATE docente SET sueldo = sueldo + 1 WHERE usuario_db = 'jtp_1';
SELECT count(*) AS dentro_de_la_transaccion FROM auditoria_salarios;   -- 22
ROLLBACK;
SELECT count(*) AS despues_del_rollback FROM auditoria_salarios;       -- 21