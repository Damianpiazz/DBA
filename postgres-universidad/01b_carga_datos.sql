-- =====================================================================
-- CARGA DE DATOS (requisito del Ejercicio 4: al menos 20 tuplas por tabla)
-- Se carga antes de los Ejercicios 2 y 3 para poder probar las funciones
-- y el trigger con datos reales.
-- Ejecutar: psql -U postgres -d universidad -f 01b_carga_datos.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- ESTUDIANTES (20)
-- ---------------------------------------------------------------------
INSERT INTO estudiante (nombre, apellido, fecha_nacimiento, ingreso, metadata) VALUES
('Lucía',     'Fernández', '2003-04-12', ROW(1001, '2021-03-01', 'ISI'), '{"intereses": ["IA", "Bases de Datos", "Data Science"], "colegio_secundario": "Colegio Nacional La Plata", "linkedin": "linkedin.com/in/lfernandez"}'),
('Tomás',     'García',    '2002-09-30', ROW(1002, '2020-03-01', 'ISI'), '{"intereses": ["Redes", "Seguridad", "IA"], "colegio_secundario": "Liceo Víctor Mercante"}'),
('Martina',   'López',     '2004-01-18', ROW(1003, '2022-03-01', 'ISI'), '{"intereses": ["Desarrollo Web", "UX"], "colegio_secundario": "Escuela Técnica N°1", "linkedin": "linkedin.com/in/mlopez"}'),
('Santiago',  'Martínez',  '2003-07-05', ROW(1004, '2021-03-01', 'ISI'), '{"intereses": ["IA", "Robótica", "IoT"], "colegio_secundario": "Escuela Técnica N°5"}'),
('Valentina', 'Rodríguez', '2002-11-22', ROW(1005, '2020-03-01', 'ISI'), '{"intereses": ["Bases de Datos", "Cloud"], "colegio_secundario": "Colegio San Luis"}'),
('Mateo',     'Gómez',     '2004-03-14', ROW(1006, '2022-03-01', 'ISI'), '{"intereses": ["Videojuegos", "Desarrollo Web", "IA"], "colegio_secundario": "Colegio Nacional La Plata"}'),
('Camila',    'Díaz',      '2003-06-09', ROW(1007, '2021-03-01', 'ISI'), '{"intereses": ["Seguridad", "Redes", "Cloud"], "colegio_secundario": "Liceo Víctor Mercante", "linkedin": "linkedin.com/in/cdiaz"}'),
('Benjamín',  'Pérez',     '2005-02-27', ROW(1008, '2023-03-01', 'ISI'), '{"intereses": ["IoT", "Robótica"], "colegio_secundario": "Escuela Técnica N°7"}'),
('Sofía',     'Sánchez',   '2004-08-16', ROW(1009, '2022-03-01', 'ISI'), '{"intereses": ["Data Science", "IA", "Bases de Datos"], "colegio_secundario": "Colegio Inmaculada"}'),
('Joaquín',   'Romero',    '2003-12-01', ROW(1010, '2021-03-01', 'ISI'), '{"intereses": ["Redes", "IoT"], "colegio_secundario": "Escuela Técnica N°1"}'),
('Agustina',  'Torres',    '2005-05-20', ROW(1011, '2023-03-01', 'ISI'), '{"intereses": ["UX", "Desarrollo Web", "Videojuegos"], "colegio_secundario": "Colegio San Cayetano"}'),
('Facundo',   'Álvarez',   '2002-10-11', ROW(1012, '2020-03-01', 'ISI'), '{"intereses": ["Cloud", "Seguridad"], "colegio_secundario": "Colegio Nacional La Plata", "linkedin": "linkedin.com/in/falvarez"}'),
('Julieta',   'Ruiz',      '2004-04-03', ROW(1013, '2022-03-01', 'ISI'), '{"intereses": ["IA", "Data Science"], "colegio_secundario": "Liceo Víctor Mercante"}'),
('Nicolás',   'Ramírez',   '2005-09-08', ROW(1014, '2023-03-01', 'ISI'), '{"intereses": ["Videojuegos", "Robótica"], "colegio_secundario": "Escuela Técnica N°5"}'),
('Florencia', 'Flores',    '2003-01-25', ROW(1015, '2021-03-01', 'ISI'), '{"intereses": ["Bases de Datos", "Desarrollo Web"], "colegio_secundario": "Colegio Inmaculada"}'),
('Lautaro',   'Acosta',    '2006-03-17', ROW(1016, '2024-03-01', 'ISI'), '{"intereses": ["IA", "Redes"], "colegio_secundario": "Escuela Técnica N°7"}'),
('Milagros',  'Benítez',   '2004-07-29', ROW(1017, '2022-03-01', 'ISI'), '{"intereses": ["Seguridad", "IA", "Cloud"], "colegio_secundario": "Colegio San Luis"}'),
('Ignacio',   'Medina',    '2006-06-13', ROW(1018, '2024-03-01', 'ISI'), '{"intereses": ["IoT", "Cloud"], "colegio_secundario": "Colegio Nacional La Plata"}'),
('Catalina',  'Herrera',   '2005-11-04', ROW(1019, '2023-03-01', 'ISI'), '{"intereses": ["Data Science", "Bases de Datos", "UX"], "colegio_secundario": "Colegio San Cayetano"}'),
('Franco',    'Castro',    '2006-08-21', ROW(1020, '2024-03-01', 'ISI'), '{"intereses": ["Redes", "Seguridad"], "colegio_secundario": "Liceo Víctor Mercante", "linkedin": "linkedin.com/in/fcastro"}');

-- ---------------------------------------------------------------------
-- DOCENTES (20): 5 equipos de cátedra, cada uno con
--   titular -> jtp -> ayudante -> ayudante alumno
-- usuario_db: tit_N, jtp_N, ayu_N, aal_N  (N = número de equipo)
-- La antigüedad se calcula a partir de la fecha de ingreso (al 01/03/2025)
-- ---------------------------------------------------------------------
INSERT INTO docente (nombre, apellido, fecha_nacimiento, sueldo, fecha_ingreso, antiguedad, tipo_dedicacion, usuario_db)
SELECT nombre, apellido, nac::date, sueldo, ing::date,
       date_part('year', age(DATE '2025-03-01', ing::date))::int,
       dedicacion, usuario
FROM (VALUES
 ('Ricardo',   'Sosa',      '1965-02-10', 1650000, '1992-03-01', 'exclusiva',      'tit_1'),
 ('Marta',     'Ibarra',    '1978-05-22', 1150000, '2006-08-01', 'semi-exclusiva', 'jtp_1'),
 ('Pablo',     'Quiroga',   '1988-09-14',  820000, '2015-03-01', 'simple',         'ayu_1'),
 ('Lara',      'Vega',      '2001-01-30',  410000, '2023-03-01', 'simple',         'aal_1'),
 ('Graciela',  'Morales',   '1962-07-03', 1720000, '1989-03-01', 'exclusiva',      'tit_2'),
 ('Hernán',    'Paz',       '1980-11-11', 1090000, '2009-03-01', 'exclusiva',      'jtp_2'),
 ('Daniela',   'Cabrera',   '1990-04-25',  790000, '2017-08-01', 'semi-exclusiva', 'ayu_2'),
 ('Bruno',     'Ojeda',     '2002-06-19',  400000, '2024-03-01', 'simple',         'aal_2'),
 ('Jorge',     'Navarro',   '1970-12-08', 1580000, '1998-03-01', 'exclusiva',      'tit_3'),
 ('Silvia',    'Ríos',      '1983-03-17', 1120000, '2011-03-01', 'semi-exclusiva', 'jtp_3'),
 ('Emiliano',  'Godoy',     '1992-08-29',  805000, '2019-03-01', 'simple',         'ayu_3'),
 ('Abril',     'Luna',      '2001-10-05',  415000, '2022-08-01', 'simple',         'aal_3'),
 ('Beatriz',   'Molina',    '1967-01-21', 1690000, '1994-08-01', 'semi-exclusiva', 'tit_4'),
 ('Gustavo',   'Ortiz',     '1979-06-30', 1130000, '2007-03-01', 'semi-exclusiva', 'jtp_4'),
 ('Romina',    'Silva',     '1991-02-14',  830000, '2018-03-01', 'semi-exclusiva', 'ayu_4'),
 ('Tobías',    'Peralta',   '2002-12-12',  405000, '2024-08-01', 'simple',         'aal_4'),
 ('Alejandro', 'Domínguez', '1968-09-09', 1610000, '1996-03-01', 'exclusiva',      'tit_5'),
 ('Natalia',   'Giménez',   '1985-04-04', 1100000, '2013-03-01', 'simple',         'jtp_5'),
 ('Diego',     'Carrizo',   '1993-07-07',  810000, '2020-03-01', 'simple',         'ayu_5'),
 ('Micaela',   'Aguirre',   '2003-05-15',  400000, '2025-03-01', 'simple',         'aal_5')
) AS v(nombre, apellido, nac, sueldo, ing, dedicacion, usuario);

-- ---------------------------------------------------------------------
-- NO DOCENTES (20)
-- ---------------------------------------------------------------------
INSERT INTO no_docente (nombre, apellido, fecha_nacimiento, sueldo, fecha_ingreso, antiguedad, area_trabajo)
SELECT nombre, apellido, nac::date, sueldo, ing::date,
       date_part('year', age(DATE '2025-03-01', ing::date))::int, area
FROM (VALUES
 ('Claudia',  'Mendoza',  '1970-03-12', 950000, '1995-05-02', 'Alumnos'),
 ('Raúl',     'Figueroa', '1975-08-08', 900000, '2000-02-01', 'Mantenimiento'),
 ('Andrea',   'Juárez',   '1982-01-19', 880000, '2008-04-01', 'Bedelía'),
 ('Sergio',   'Ledesma',  '1968-11-27', 990000, '1993-09-01', 'Tesorería'),
 ('Patricia', 'Cáceres',  '1979-05-05', 870000, '2004-03-15', 'Biblioteca'),
 ('Marcelo',  'Vera',     '1985-10-10', 860000, '2010-07-01', 'Sistemas'),
 ('Liliana',  'Rojas',    '1972-02-02', 940000, '1999-03-01', 'Alumnos'),
 ('Fernando', 'Arias',    '1990-06-16', 820000, '2016-02-01', 'Mantenimiento'),
 ('Verónica', 'Sandoval', '1987-09-23', 845000, '2012-11-01', 'Secretaría Académica'),
 ('Oscar',    'Moreno',   '1965-04-30', 1000000,'1990-08-01', 'Tesorería'),
 ('Gabriela', 'Ponce',    '1993-12-03', 800000, '2019-05-01', 'Bedelía'),
 ('Héctor',   'Villalba', '1971-07-14', 930000, '1997-03-01', 'Mantenimiento'),
 ('Mónica',   'Bustos',   '1984-03-28', 855000, '2011-03-01', 'Biblioteca'),
 ('Ariel',    'Correa',   '1995-01-09', 790000, '2021-03-01', 'Sistemas'),
 ('Susana',   'Maldonado','1969-10-18', 960000, '1994-03-01', 'Secretaría Académica'),
 ('Leandro',  'Ferreyra', '1989-08-01', 830000, '2014-09-01', 'Sistemas'),
 ('Cecilia',  'Ayala',    '1992-05-25', 810000, '2018-03-01', 'Alumnos'),
 ('Walter',   'Coronel',  '1976-12-30', 910000, '2002-06-01', 'Mantenimiento'),
 ('Noelia',   'Miranda',  '1996-02-17', 780000, '2022-03-01', 'Bedelía'),
 ('Rubén',    'Toledo',   '1966-09-05', 985000, '1991-03-01', 'Tesorería')
) AS v(nombre, apellido, nac, sueldo, ing, area);

-- ---------------------------------------------------------------------
-- MATERIAS (20) con temario JSONB
-- Tres materias con temario detallado; el resto con 3 unidades generadas
-- ---------------------------------------------------------------------
INSERT INTO materia (nombre, horas, temario) VALUES
('Administración de Bases de Datos', 96, '[
  {"unidad": 1, "tema": "Introducción a SQL", "subtemas": ["SELECT", "FROM", "WHERE"]},
  {"unidad": 2, "tema": "Bases de datos objeto relacionales", "subtemas": ["Herencia", "Dominios", "Tipos compuestos"]},
  {"unidad": 3, "tema": "Seguridad", "subtemas": ["Roles", "GRANT/REVOKE", "RLS"]},
  {"unidad": 4, "tema": "Optimización", "subtemas": ["Índices", "EXPLAIN ANALYZE", "VACUUM"]}
]'),
('Gestión de Datos', 96, '[
  {"unidad": 1, "tema": "Modelo relacional", "subtemas": ["Relaciones", "Claves", "Integridad"]},
  {"unidad": 2, "tema": "Normalización", "subtemas": ["1FN", "2FN", "3FN", "FNBC"]},
  {"unidad": 3, "tema": "Transacciones", "subtemas": ["ACID", "Concurrencia", "Bloqueos"]}
]'),
('Redes de Datos', 128, '[
  {"unidad": 1, "tema": "Modelo OSI y TCP/IP", "subtemas": ["Capas", "Encapsulamiento"]},
  {"unidad": 2, "tema": "Direccionamiento IP", "subtemas": ["Subredes", "VLSM", "CIDR"]},
  {"unidad": 3, "tema": "Ruteo", "subtemas": ["Estático", "RIP", "OSPF"]},
  {"unidad": 4, "tema": "Capa de transporte", "subtemas": ["TCP", "UDP", "Control de congestión"]}
]');

INSERT INTO materia (nombre, horas, temario)
SELECT m.nombre, m.horas,
       jsonb_build_array(
         jsonb_build_object('unidad', 1, 'tema', 'Introducción a ' || m.nombre,
                            'subtemas', jsonb_build_array('Conceptos básicos', 'Historia')),
         jsonb_build_object('unidad', 2, 'tema', 'Fundamentos de ' || m.nombre,
                            'subtemas', jsonb_build_array('Teoría', 'Ejercicios')),
         jsonb_build_object('unidad', 3, 'tema', 'Aplicaciones de ' || m.nombre,
                            'subtemas', jsonb_build_array('Casos prácticos', 'Trabajo final')))
FROM (VALUES
 ('Análisis Matemático I', 160), ('Álgebra y Geometría Analítica', 160),
 ('Algoritmos y Estructuras de Datos', 160), ('Sistemas y Organizaciones', 96),
 ('Arquitectura de Computadoras', 128), ('Física I', 160),
 ('Sintaxis y Semántica de los Lenguajes', 128), ('Paradigmas de Programación', 128),
 ('Sistemas Operativos', 128), ('Análisis de Sistemas', 192),
 ('Diseño de Sistemas', 192), ('Comunicaciones', 128),
 ('Investigación Operativa', 160), ('Simulación', 128),
 ('Inteligencia Artificial', 96), ('Legislación', 64),
 ('Ingeniería y Sociedad', 64)
) AS m(nombre, horas);

-- ---------------------------------------------------------------------
-- CURSADAS (20): una por materia, comisión S1, año 2025
-- ---------------------------------------------------------------------
INSERT INTO cursada (materia_id, comision, anio)
SELECT id, 'S1', 2025 FROM materia ORDER BY id;

-- ---------------------------------------------------------------------
-- ESTUDIANTE_CURSADA (60): cada estudiante cursa 3 materias
-- Notas generadas de forma determinística entre 2 y 10
-- ---------------------------------------------------------------------
INSERT INTO estudiante_cursada (estudiante_id, cursada_id, nota_final)
SELECT e.id, c.id,
       ROW(n.nota,
           DATE '2025-12-01' + (e.rn % 10)::int,
           CASE WHEN n.nota >= 8 THEN 'promocionado'
                WHEN n.nota >= 6 THEN 'aprobado'
                ELSE 'desaprobado' END)::registro_nota
FROM (SELECT id, row_number() OVER (ORDER BY id) AS rn FROM estudiante) e
CROSS JOIN generate_series(0, 2) AS k
JOIN (SELECT id, row_number() OVER (ORDER BY id) AS rn FROM cursada) c
     ON c.rn = ((e.rn + k * 7 - 1) % 20) + 1
CROSS JOIN LATERAL (SELECT (2 + (e.rn * 7 + c.rn * 3) % 9)::numeric(4,2) AS nota) n;

-- ---------------------------------------------------------------------
-- DOCENTE_MATERIA (80): el equipo N dicta las materias 4N-3 .. 4N
-- El rol sale del prefijo de usuario_db
-- ---------------------------------------------------------------------
INSERT INTO docente_materia (docente_id, materia_id, rol)
SELECT d.id, m.id,
       CASE split_part(d.usuario_db, '_', 1)
            WHEN 'tit' THEN 'titular'
            WHEN 'jtp' THEN 'jtp'
            WHEN 'ayu' THEN 'ayudante'
            ELSE 'ayudante alumno' END
FROM docente d
JOIN (SELECT id, row_number() OVER (ORDER BY id) AS rn FROM materia) m
     ON (m.rn - 1) / 4 + 1 = split_part(d.usuario_db, '_', 2)::int;

-- =====================================================================
-- PRUEBAS DE LA CARGA DE DATOS
-- =====================================================================

-- ---------------------------------------------------------------------
-- P1. Cantidades
-- Esperado: estudiante, docente, no_docente, materia y cursada = 20;
-- persona = 60 y empleado = 40, porque al consultar el padre se
-- incluyen las filas de sus tablas hijas;
-- estudiante_cursada = 60 (3 por estudiante); docente_materia = 80
-- (cada docente en las 4 materias de su equipo).
-- ---------------------------------------------------------------------
SELECT 'persona (incluye hijas)' AS tabla, count(*) FROM persona
UNION ALL SELECT 'estudiante',         count(*) FROM estudiante
UNION ALL SELECT 'empleado (incluye hijas)', count(*) FROM empleado
UNION ALL SELECT 'docente',            count(*) FROM docente
UNION ALL SELECT 'no_docente',         count(*) FROM no_docente
UNION ALL SELECT 'materia',            count(*) FROM materia
UNION ALL SELECT 'cursada',            count(*) FROM cursada
UNION ALL SELECT 'estudiante_cursada', count(*) FROM estudiante_cursada
UNION ALL SELECT 'docente_materia',    count(*) FROM docente_materia;

-- ---------------------------------------------------------------------
-- P2. Herencia: ¿en qué tabla está guardada realmente cada fila?
-- tableoid es una columna de sistema que indica la tabla física.
-- Esperado: 20 en estudiante, 20 en docente y 20 en no_docente.
-- ONLY persona devuelve 0, porque no se cargaron personas "puras":
-- todas las filas viven en las tablas hijas.
-- ---------------------------------------------------------------------
SELECT tableoid::regclass AS tabla_real, count(*), min(id), max(id)
FROM persona
GROUP BY tableoid
ORDER BY min(id);
-- Los id van de 1 a 20, de 21 a 40 y de 41 a 60 sin repetirse, porque
-- todas las tablas usan la secuencia heredada de persona.

SELECT count(*) AS solo_persona FROM ONLY persona;   -- Esperado: 0

-- ---------------------------------------------------------------------
-- P3. La PRIMARY KEY no se hereda
-- Se inserta a mano un docente con id = 1, que ya usa la estudiante
-- Lucía. Se acepta porque la PK de docente solo controla la tabla
-- docente. Al consultar persona aparecen dos filas con id 1.
-- Esperado: 2 filas (estudiante y docente), y después ROLLBACK la deshace.
-- ---------------------------------------------------------------------
BEGIN;
INSERT INTO docente (id, nombre, apellido, sueldo, fecha_ingreso, tipo_dedicacion)
VALUES (1, 'Prueba', 'Duplicada', 1000, '2020-03-01', 'simple');
SELECT id, nombre, apellido, tableoid::regclass AS tabla FROM persona WHERE id = 1;
ROLLBACK;

-- ---------------------------------------------------------------------
-- P4. Acceso a los tipos compuestos
-- (columna).campo lee un campo; (columna).* lo expande en columnas.
-- Esperado: legajos 1001, 1002, 1003 con su fecha de ingreso y carrera ISI.
-- ---------------------------------------------------------------------
SELECT nombre, apellido, (ingreso).legajo, (ingreso).fecha, (ingreso).carrera
FROM estudiante ORDER BY id LIMIT 3;

SELECT estudiante_id, cursada_id, (nota_final).*
FROM estudiante_cursada ORDER BY estudiante_id, cursada_id LIMIT 3;

-- ---------------------------------------------------------------------
-- P5. Contenido de las columnas JSONB
-- -> devuelve JSON y ->> devuelve texto. Una clave que no existe da NULL.
-- Esperado: Martina (id 3) tiene linkedin; Tomás (id 2) no, y por eso
-- aparece vacío (NULL).
-- ---------------------------------------------------------------------
SELECT nombre, metadata -> 'intereses' AS intereses,
       metadata ->> 'colegio_secundario' AS colegio,
       metadata ->> 'linkedin' AS linkedin
FROM estudiante ORDER BY id LIMIT 3;

-- Cantidad de unidades del temario de las 3 materias detalladas
-- Esperado: ABD 4, Gestión de Datos 3, Redes de Datos 4
SELECT nombre, jsonb_array_length(temario) AS unidades
FROM materia ORDER BY id LIMIT 3;

-- ---------------------------------------------------------------------
-- P6. Valores de los dominios efectivamente cargados
-- Esperado: exclusiva 5, semi-exclusiva 6, simple 9
-- ---------------------------------------------------------------------
SELECT tipo_dedicacion, count(*) FROM docente GROUP BY 1 ORDER BY 1;