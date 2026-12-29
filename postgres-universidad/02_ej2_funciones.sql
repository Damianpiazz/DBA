-- =====================================================================
-- EJERCICIO 2: Lógica de Negocio con Funciones y JSON (PL/pgSQL)
-- Ejecutar: psql -U postgres -d universidad -f 02_ej2_funciones.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- 2.1 Persona - get_nombre_completo()
-- Recibe una fila de tipo persona ("getter" objeto-relacional).
-- Como estudiante, empleado, docente y no_docente heredan de persona,
-- la función se puede usar con filas de cualquiera de ellas.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_nombre_completo(p persona)
RETURNS text
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN p.nombre || ' ' || p.apellido;
END;
$$;

-- PRUEBA 2.1: la misma función sirve para la tabla padre y para las hijas
-- Esperado: los 5 primeros son estudiantes (columna tabla = estudiante),
-- porque se consulta persona y las filas están guardadas en la hija.
SELECT get_nombre_completo(p) AS nombre_completo, p.tableoid::regclass AS tabla
FROM persona p ORDER BY p.id LIMIT 5;

-- Esperado: Lucía Fernández, Tomás García, Martina López.
-- Funciona aunque la función pide un parámetro de tipo "persona": una
-- fila de una tabla hija se convierte sola al tipo del padre (herencia).
SELECT get_nombre_completo(e) AS estudiante FROM estudiante e ORDER BY e.id LIMIT 3;
-- Esperado: Ricardo Sosa, Marta Ibarra, Pablo Quiroga (docente hereda de
-- empleado, que hereda de persona: dos niveles)
SELECT get_nombre_completo(d) AS docente    FROM docente d    ORDER BY d.id LIMIT 3;

-- ---------------------------------------------------------------------
-- 2.2 Docente - calcular_sueldo_neto(docente_id)
--   neto = sueldo
--        + sueldo * bonus_dedicacion   (exclusiva 20%, semi 10%, simple 5%)
--        + sueldo * antiguedad * 0.01
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION calcular_sueldo_neto(p_docente_id integer)
RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
    v_sueldo     numeric;
    v_antiguedad integer;
    v_dedicacion text;
    v_bonus      numeric;
BEGIN
    SELECT sueldo, antiguedad, tipo_dedicacion
      INTO v_sueldo, v_antiguedad, v_dedicacion
      FROM docente
     WHERE id = p_docente_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe un docente con id %', p_docente_id;
    END IF;

    v_bonus := CASE v_dedicacion
                   WHEN 'exclusiva'      THEN 0.20
                   WHEN 'semi-exclusiva' THEN 0.10
                   WHEN 'simple'         THEN 0.05
               END;

    RETURN round(v_sueldo
                 + v_sueldo * v_bonus
                 + v_sueldo * v_antiguedad * 0.01, 2);
END;
$$;

-- PRUEBA 2.2: sueldo neto de los 20 docentes
-- Verificación a mano de tres casos (uno por dedicación):
--   Sosa    (exclusiva, 33 años):  1.650.000 x (1 + 0,20 + 0,33) = 2.524.500
--   Ibarra  (semi, 18 años):       1.150.000 x (1 + 0,10 + 0,18) = 1.472.000
--   Quiroga (simple, 10 años):       820.000 x (1 + 0,05 + 0,10) =   943.000
SELECT id, get_nombre_completo(d) AS docente, tipo_dedicacion, antiguedad,
       sueldo, calcular_sueldo_neto(id) AS sueldo_neto
FROM docente d ORDER BY id;

-- Caso de error: id que no es de un docente (el 1 es una estudiante)
-- Esperado: NOTICE "OK: ..." porque la función lanza una excepción en vez
-- de devolver NULL en silencio.
DO $$
BEGIN
    PERFORM calcular_sueldo_neto(1);
    RAISE NOTICE 'FALLO: calcular_sueldo_neto(1) no dio error';
EXCEPTION WHEN raise_exception THEN
    RAISE NOTICE 'OK: calcular_sueldo_neto(1) -> %', SQLERRM;
END;
$$;

-- ---------------------------------------------------------------------
-- 2.3 Materia - get_temas_principales(materia_id) RETURNS SETOF text
-- jsonb_array_elements() abre el array en una fila por unidad y
-- el operador ->> extrae la clave "tema" como texto.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_temas_principales(p_materia_id integer)
RETURNS SETOF text
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT unidad ->> 'tema'
      FROM materia m,
           jsonb_array_elements(m.temario) AS unidad
     WHERE m.id = p_materia_id
     ORDER BY (unidad ->> 'unidad')::int;
END;
$$;

-- PRUEBA 2.3 (materia 1 = Administración de Bases de Datos)
-- Esperado: 4 filas, en orden de unidad: Introducción a SQL, Bases de
-- datos objeto relacionales, Seguridad, Optimización.
-- Solo el valor de "tema", sin "unidad" ni "subtemas".
SELECT * FROM get_temas_principales(1);

-- Lo que hace la función por dentro, paso a paso:
-- jsonb_array_elements() convierte el array en una fila por unidad
SELECT unidad FROM materia, jsonb_array_elements(temario) AS unidad WHERE id = 1;
-- y ->> 'tema' extrae solo esa clave como texto
SELECT unidad ->> 'tema' AS tema FROM materia, jsonb_array_elements(temario) AS unidad WHERE id = 1;

-- Materia sin datos detallados (id 4): 3 temas generados
SELECT * FROM get_temas_principales(4);

-- ---------------------------------------------------------------------
-- 2.4 Estudiante - get_intereses_comunes(estudiante_id_1, estudiante_id_2)
-- jsonb_array_elements_text() abre el array "intereses" de cada
-- estudiante e INTERSECT devuelve los que están en los dos.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_intereses_comunes(p_estudiante_id_1 integer,
                                                 p_estudiante_id_2 integer)
RETURNS SETOF text
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT jsonb_array_elements_text(metadata -> 'intereses')
      FROM estudiante WHERE id = p_estudiante_id_1
    INTERSECT
    SELECT jsonb_array_elements_text(metadata -> 'intereses')
      FROM estudiante WHERE id = p_estudiante_id_2;
END;
$$;

-- PRUEBA 2.4
-- Primero, los intereses de cada estudiante para poder comparar
SELECT id, nombre, metadata -> 'intereses' AS intereses
FROM estudiante WHERE id IN (1, 2, 3, 9) ORDER BY id;

-- Lucía (1: IA, Bases de Datos, Data Science) vs Sofía (9: Data Science, IA, Bases de Datos)
-- Esperado: 3 filas (los tres coinciden; el orden puede variar)
SELECT * FROM get_intereses_comunes(1, 9);
-- Lucía (1) vs Tomás (2: Redes, Seguridad, IA)
-- Esperado: 1 fila: IA
SELECT * FROM get_intereses_comunes(1, 2);
-- Lucía (1) vs Martina (3: Desarrollo Web, UX)
-- Esperado: 0 filas (no comparten ninguno; no es un error)
SELECT * FROM get_intereses_comunes(1, 3);


-- =====================================================================
-- EXTRA: resto de los métodos del diagrama de clases
-- =====================================================================

-- Empleado.get_sueldo() y Docente.get_sueldo(): POLIMORFISMO.
-- Misma función con distinto tipo de parámetro: para un docente se
-- devuelve el sueldo neto con bonus; para otro empleado, el sueldo base.
CREATE OR REPLACE FUNCTION get_sueldo(e empleado)
RETURNS numeric LANGUAGE plpgsql AS $$
BEGIN
    RETURN e.sueldo;
END; $$;

CREATE OR REPLACE FUNCTION get_sueldo(d docente)
RETURNS numeric LANGUAGE plpgsql AS $$
BEGIN
    RETURN calcular_sueldo_neto(d.id);
END; $$;

-- PRUEBA de polimorfismo
-- Esperado: para docentes get_sueldo devuelve el NETO (igual que
-- calcular_sueldo_neto); para no docentes, el sueldo base sin cambios.
-- PostgreSQL elige la versión según el tipo de fila que recibe.
SELECT get_nombre_completo(d) AS docente, d.sueldo, get_sueldo(d) AS get_sueldo_docente
FROM docente d ORDER BY id LIMIT 3;
SELECT get_nombre_completo(n) AS no_docente, n.sueldo, get_sueldo(n) AS get_sueldo_empleado
FROM no_docente n ORDER BY id LIMIT 3;

-- NoDocente.get_area_trabajo()
CREATE OR REPLACE FUNCTION get_area_trabajo(n no_docente)
RETURNS text LANGUAGE plpgsql AS $$
BEGIN
    RETURN n.area_trabajo;
END; $$;

-- Estudiante.get_promedio()
CREATE OR REPLACE FUNCTION get_promedio(e estudiante)
RETURNS numeric LANGUAGE plpgsql AS $$
DECLARE v numeric;
BEGIN
    SELECT round(avg((ec.nota_final).nota), 2) INTO v
      FROM estudiante_cursada ec
     WHERE ec.estudiante_id = e.id;
    RETURN v;
END; $$;

-- Estudiante.get_materias_aprobadas()  (nota >= 6)
CREATE OR REPLACE FUNCTION get_materias_aprobadas(e estudiante)
RETURNS SETOF text LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT m.nombre
      FROM estudiante_cursada ec
      JOIN cursada c ON c.id = ec.cursada_id
      JOIN materia m ON m.id = c.materia_id
     WHERE ec.estudiante_id = e.id
       AND (ec.nota_final).nota >= 6
     ORDER BY m.nombre;
END; $$;

-- Docente.get_materias()
CREATE OR REPLACE FUNCTION get_materias(d docente)
RETURNS SETOF text LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT m.nombre FROM docente_materia dm
      JOIN materia m ON m.id = dm.materia_id
     WHERE dm.docente_id = d.id ORDER BY m.nombre;
END; $$;

-- Cursada.get_estudiantes()
CREATE OR REPLACE FUNCTION get_estudiantes(c cursada)
RETURNS SETOF text LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT get_nombre_completo(e) FROM estudiante_cursada ec
      JOIN estudiante e ON e.id = ec.estudiante_id
     WHERE ec.cursada_id = c.id ORDER BY 1;
END; $$;

-- Cursada.get_docentes()
CREATE OR REPLACE FUNCTION get_docentes(c cursada)
RETURNS SETOF text LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT get_nombre_completo(d) || ' (' || dm.rol || ')'
      FROM docente_materia dm
      JOIN docente d ON d.id = dm.docente_id
     WHERE dm.materia_id = c.materia_id ORDER BY 1;
END; $$;

-- Materia.set_materia(): "setter" que actualiza nombre y horas
CREATE OR REPLACE FUNCTION set_materia(p_materia_id integer, p_nombre text, p_horas integer)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    UPDATE materia SET nombre = p_nombre, horas = p_horas WHERE id = p_materia_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe la materia %', p_materia_id;
    END IF;
END; $$;

-- Pruebas de los métodos extra
-- Esperado: Lucía 6.00 (notas 3, 6 y 9), Tomás 7.00, Martina 5.00, ...
SELECT get_nombre_completo(e) AS estudiante, get_promedio(e) AS promedio
FROM estudiante e ORDER BY id LIMIT 5;
-- Notas de Lucía, para comparar con lo que devuelven las funciones
SELECT m.nombre, (ec.nota_final).nota
FROM estudiante_cursada ec JOIN cursada c ON c.id = ec.cursada_id
JOIN materia m ON m.id = c.materia_id WHERE ec.estudiante_id = 1 ORDER BY 2;
-- Esperado: solo las de nota >= 6 -> 2 materias
SELECT get_materias_aprobadas(e) AS aprobadas FROM estudiante e WHERE id = 1;
SELECT get_area_trabajo(n) AS area FROM no_docente n ORDER BY id LIMIT 3;
-- Esperado: las 4 materias del equipo 1
SELECT get_materias(d) AS materias_de_sosa FROM docente d WHERE usuario_db = 'tit_1';
-- Esperado: 3 estudiantes
SELECT get_estudiantes(c) AS estudiantes_cursada_1 FROM cursada c WHERE id = 1;
-- Esperado: los 4 docentes del equipo 1, cada uno con su rol
SELECT get_docentes(c) AS docentes_cursada_1 FROM cursada c WHERE id = 1;

-- Setter: se cambian las horas de una materia y se verifica.
-- Esperado: horas = 100 dentro de la transacción; el ROLLBACK deja el
-- valor original (160) para no alterar los datos del problema.
BEGIN;
SELECT set_materia(4, 'Análisis Matemático I', 100);
SELECT id, nombre, horas FROM materia WHERE id = 4;
ROLLBACK;
SELECT id, nombre, horas FROM materia WHERE id = 4;

\df