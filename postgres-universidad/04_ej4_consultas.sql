-- =====================================================================
-- EJERCICIO 4: Consultas Analíticas Avanzadas
-- Los datos (>= 20 tuplas por tabla) se cargaron en 01b_carga_datos.sql
-- Ejecutar: psql -U postgres -d universidad -f 04_ej4_consultas.sql
-- =====================================================================

-- =====================================================================
-- 4.1 RANKING DE ESTUDIANTES POR CURSADA
-- =====================================================================
-- Función de ventana: calcula un valor para cada fila mirando un grupo
-- de filas relacionadas, sin agruparlas (a diferencia de GROUP BY, que
-- devolvería una fila por cursada).
--   PARTITION BY cursada_id          -> el ranking se reinicia en cada cursada
--   ORDER BY (nota_final).nota DESC  -> la nota más alta queda en el puesto 1
-- RANK() deja huecos ante empates (1, 1, 3); DENSE_RANK() no (1, 1, 2).
-- ---------------------------------------------------------------------
-- Esperado: 60 filas, 3 por cursada, con ranking 1, 2, 3 en cada una.
-- Ejemplo cursada 1: estudiante 7 (9.00) -> 1°, 14 (4.00) -> 2°, 1 (3.00) -> 3°
SELECT ec.cursada_id,
       ec.estudiante_id,
       (ec.nota_final).nota AS nota_final,
       RANK()       OVER (PARTITION BY ec.cursada_id
                          ORDER BY (ec.nota_final).nota DESC) AS ranking,
       DENSE_RANK() OVER (PARTITION BY ec.cursada_id
                          ORDER BY (ec.nota_final).nota DESC) AS ranking_denso
FROM estudiante_cursada ec
ORDER BY ec.cursada_id, ranking;

-- PRUEBA 4.1-a: el ranking se reinicia en cada cursada
-- Esperado: 20 cursadas, cada una con 3 estudiantes y puestos del 1 al 3
SELECT cursada_id, count(*) AS estudiantes, min(ranking), max(ranking)
FROM (SELECT cursada_id,
             RANK() OVER (PARTITION BY cursada_id
                          ORDER BY (nota_final).nota DESC) AS ranking
      FROM estudiante_cursada) r
GROUP BY cursada_id
ORDER BY cursada_id;

-- PRUEBA 4.1-b: diferencia entre RANK y DENSE_RANK ante un empate
-- Los datos cargados no tienen empates, así que se crea uno dentro de una
-- transacción: el estudiante 14 pasa de 4 a 9 en la cursada 1 y empata
-- con el estudiante 7.
-- Esperado: los dos con 9.00 quedan 1° en ambos rankings. El estudiante 1
-- (3.00) queda 3° con RANK (se salteó el 2) y 2° con DENSE_RANK.
BEGIN;
UPDATE estudiante_cursada
   SET nota_final = ROW(9, (nota_final).fecha, 'promocionado')::registro_nota
 WHERE cursada_id = 1 AND estudiante_id = 14;

SELECT ec.cursada_id, ec.estudiante_id, (ec.nota_final).nota AS nota_final,
       RANK()       OVER (PARTITION BY ec.cursada_id ORDER BY (ec.nota_final).nota DESC) AS ranking,
       DENSE_RANK() OVER (PARTITION BY ec.cursada_id ORDER BY (ec.nota_final).nota DESC) AS ranking_denso
FROM estudiante_cursada ec
WHERE ec.cursada_id = 1
ORDER BY ranking;
ROLLBACK;   -- se deshace el empate de prueba


-- =====================================================================
-- 4.2 PROMEDIO MÓVIL DE ANTIGÜEDAD
-- =====================================================================
-- Se consulta "empleado", que incluye las filas de docente y no_docente
-- (40 empleados).
-- ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING define una "ventana" con las
-- 3 filas anteriores a la actual (sin incluirla), según el orden por
-- fecha de ingreso. Se agrega e.id al ORDER BY para desempatar si dos
-- empleados ingresaron el mismo día.
-- ---------------------------------------------------------------------
-- Esperado: 40 filas ordenadas por fecha_ingreso. Las primeras:
--   1° Graciela Morales (1989, 36 años) -> NULL (no hay nadie antes)
--   2° Oscar Moreno     (1990, 34)      -> 36.00 (solo Morales)
--   3° Rubén Toledo     (1991, 34)      -> 35.00 = (36 + 34) / 2
--   4° Ricardo Sosa     (1992, 33)      -> 34.67 = (36 + 34 + 34) / 3
--   5° Sergio Ledesma   (1993, 31)      -> 33.67 = (34 + 34 + 33) / 3
--      (Morales ya salió de la ventana: es un promedio "móvil")
SELECT e.nombre,
       e.apellido,
       e.fecha_ingreso,
       e.antiguedad,
       round(AVG(e.antiguedad) OVER (ORDER BY e.fecha_ingreso, e.id
                                    ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING), 2)
           AS promedio_antiguedad_3_anteriores
FROM empleado e
ORDER BY e.fecha_ingreso, e.id;

-- PRUEBA 4.2: comparar el promedio con la cuenta "a mano"
-- LAG(x, n) devuelve el valor de n filas antes. Se arma el promedio
-- manualmente con los 3 valores anteriores y se compara con el de la
-- ventana.
-- Esperado: coincide = true en las 37 filas que tienen 3 anteriores
-- (las 3 primeras tienen menos y se excluyen).
WITH datos AS (
    SELECT e.id, e.nombre, e.apellido, e.antiguedad,
           AVG(e.antiguedad) OVER w3 AS prom_ventana,
           LAG(e.antiguedad, 1) OVER w AS ant1,
           LAG(e.antiguedad, 2) OVER w AS ant2,
           LAG(e.antiguedad, 3) OVER w AS ant3
    FROM empleado e
    WINDOW w  AS (ORDER BY e.fecha_ingreso, e.id),
           w3 AS (ORDER BY e.fecha_ingreso, e.id
                  ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING)
)
SELECT count(*) AS filas_comparadas,
       bool_and(round(prom_ventana, 2) = round((ant1 + ant2 + ant3) / 3.0, 2)) AS coincide
FROM datos
WHERE ant3 IS NOT NULL;


-- =====================================================================
-- 4.3 JERARQUÍA DE DOCENTES (RECURSIVE CTE)
-- =====================================================================

-- La columna reporta_a se creó en 01_ej1_modelo.sql (modelo de datos).

-- Cadena de mando de cada uno de los 5 equipos:
--   ayudante alumno (aal_N) -> ayudante (ayu_N) -> jtp (jtp_N) -> titular (tit_N)
UPDATE docente d
   SET reporta_a = jefe.id
  FROM docente jefe
 WHERE split_part(jefe.usuario_db, '_', 2) = split_part(d.usuario_db, '_', 2)
   AND split_part(jefe.usuario_db, '_', 1) =
       CASE split_part(d.usuario_db, '_', 1)
            WHEN 'aal' THEN 'ayu'
            WHEN 'ayu' THEN 'jtp'
            WHEN 'jtp' THEN 'tit'
       END;
-- Esperado: "UPDATE 15". Los 5 titulares quedan con reporta_a = NULL:
-- son la raíz de la jerarquía.

-- PRUEBA 4.3-a: cada docente con su jefe directo
-- Esperado: 20 filas; los titulares sin jefe y el resto con el jefe de su equipo
SELECT d.id, get_nombre_completo(d) AS docente, d.usuario_db,
       d.reporta_a, get_nombre_completo(j) AS reporta_a_nombre
FROM docente d
LEFT JOIN docente j ON j.id = d.reporta_a
ORDER BY d.id;

-- ---------------------------------------------------------------------
-- Consulta recursiva
-- Un WITH RECURSIVE tiene dos partes unidas por UNION ALL:
--   * Caso base: la fila de partida, el ayudante alumno pedido. Se
--     valida que realmente tenga ese rol en docente_materia.
--   * Paso recursivo: busca al docente cuyo id es el reporta_a de la
--     fila anterior, y así va subiendo un nivel por vez.
--   * Termina sola cuando reporta_a es NULL (llegó al titular), porque
--     el JOIN ya no encuentra a nadie.
-- ---------------------------------------------------------------------
-- Esperado: 4 filas, de abajo hacia arriba:
--   1 Lara Vega (ayudante alumno) -> 2 Pablo Quiroga (ayudante)
--   -> 3 Marta Ibarra (jtp) -> 4 Ricardo Sosa (titular)
-- Para consultar otro ayudante alumno, cambiar 'aal_1' en el caso base.
WITH RECURSIVE cadena_mando AS (
    -- caso base
    SELECT d.id, d.nombre, d.apellido, d.reporta_a, 1 AS nivel
      FROM docente d
     WHERE d.id = (SELECT id FROM docente WHERE usuario_db = 'aal_1')
       AND EXISTS (SELECT 1 FROM docente_materia dm
                    WHERE dm.docente_id = d.id AND dm.rol = 'ayudante alumno')
    UNION ALL
    -- paso recursivo
    SELECT jefe.id, jefe.nombre, jefe.apellido, jefe.reporta_a, cm.nivel + 1
      FROM docente jefe
      JOIN cadena_mando cm ON jefe.id = cm.reporta_a
)
SELECT cm.nivel,
       cm.id,
       cm.nombre || ' ' || cm.apellido AS docente,
       (SELECT string_agg(DISTINCT dm.rol, ', ')
          FROM docente_materia dm WHERE dm.docente_id = cm.id) AS rol
FROM cadena_mando cm
ORDER BY cm.nivel;

-- Variante reutilizable: la misma consulta dentro de una función que
-- recibe el id del ayudante alumno
CREATE OR REPLACE FUNCTION get_cadena_mando(p_docente_id integer)
RETURNS TABLE (nivel integer, id integer, docente text, rol text)
LANGUAGE sql
AS $$
    WITH RECURSIVE cadena_mando AS (
        SELECT d.id, d.nombre, d.apellido, d.reporta_a, 1 AS nivel
          FROM docente d
         WHERE d.id = p_docente_id
           AND EXISTS (SELECT 1 FROM docente_materia dm
                        WHERE dm.docente_id = d.id AND dm.rol = 'ayudante alumno')
        UNION ALL
        SELECT jefe.id, jefe.nombre, jefe.apellido, jefe.reporta_a, cm.nivel + 1
          FROM docente jefe
          JOIN cadena_mando cm ON jefe.id = cm.reporta_a
    )
    SELECT cm.nivel, cm.id, cm.nombre || ' ' || cm.apellido,
           (SELECT string_agg(DISTINCT dm.rol, ', ')
              FROM docente_materia dm WHERE dm.docente_id = cm.id)
      FROM cadena_mando cm
     ORDER BY cm.nivel;
$$;

-- PRUEBA 4.3-b: otro equipo, usando la función
-- Esperado: Abril Luna -> Emiliano Godoy -> Silvia Ríos -> Jorge Navarro
SELECT * FROM get_cadena_mando((SELECT id FROM docente WHERE usuario_db = 'aal_3'));

-- PRUEBA 4.3-c: si el id no es de un ayudante alumno no devuelve nada
-- Esperado: 0 filas (Ricardo Sosa es titular, no ayudante alumno)
SELECT * FROM get_cadena_mando((SELECT id FROM docente WHERE usuario_db = 'tit_1'));

-- PRUEBA 4.3-d: las cadenas de los 5 ayudantes alumno a la vez
-- Esperado: 5 filas, todas con 4 niveles, terminando en un titular
SELECT get_nombre_completo(d) AS ayudante_alumno,
       (SELECT count(*) FROM get_cadena_mando(d.id)) AS niveles,
       (SELECT c.docente FROM get_cadena_mando(d.id) c
         ORDER BY c.nivel DESC LIMIT 1) AS titular
FROM docente d
WHERE d.usuario_db LIKE 'aal_%'
ORDER BY d.usuario_db;