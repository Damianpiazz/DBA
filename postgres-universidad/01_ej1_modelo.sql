-- =====================================================================
-- EJERCICIO 1: Modelado y Expansión Objeto-Relacional con JSONB
-- Ejecutar: psql -U postgres -d universidad -f 01_ej1_modelo.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1.2 DOMINIOS (tipos con restricción)
-- ---------------------------------------------------------------------

-- Antigüedad en años: entero entre 0 y 50
CREATE DOMAIN tipo_antiguedad AS integer
    CHECK (VALUE >= 0 AND VALUE <= 50);

-- Dedicación docente: los tres valores que usa calcular_sueldo_neto()
CREATE DOMAIN tipo_dedicacion AS text
    CHECK (VALUE IN ('simple', 'semi-exclusiva', 'exclusiva'));

-- Rol del docente en una materia (cadena de mando del Ejercicio 4.3)
CREATE DOMAIN tipo_docente AS text
    CHECK (VALUE IN ('titular', 'adjunto', 'jtp', 'ayudante', 'ayudante alumno'));

-- ---------------------------------------------------------------------
-- 1.2 TIPOS COMPUESTOS
-- (CREATE TYPE no admite restricciones; los CHECK van en la tabla)
-- ---------------------------------------------------------------------

-- Datos de ingreso del estudiante a la facultad
CREATE TYPE ingreso AS (
    legajo  integer,
    fecha   date,
    carrera text
);

-- Nota final de un estudiante en una cursada
CREATE TYPE registro_nota AS (
    nota      numeric(4,2),
    fecha     date,
    condicion text          -- 'promocionado', 'aprobado', 'desaprobado'
);

-- ---------------------------------------------------------------------
-- 1.1 TABLAS BASE Y HERENCIA
--   persona
--     ├── estudiante
--     └── empleado
--           ├── docente
--           └── no_docente
-- ---------------------------------------------------------------------

CREATE TABLE persona (
    id               serial PRIMARY KEY,
    nombre           text NOT NULL,
    apellido         text NOT NULL,
    fecha_nacimiento date
);

-- IMPORTANTE: PRIMARY KEY, UNIQUE, FOREIGN KEY e índices NO se heredan.
-- Por eso cada tabla hija vuelve a declarar su PRIMARY KEY (id).
-- El DEFAULT nextval() del serial SÍ se hereda: todas las tablas de la
-- jerarquía comparten la misma secuencia y los id no se repiten entre
-- tablas (salvo que alguien inserte un id a mano).

CREATE TABLE estudiante (
    ingreso  ingreso NOT NULL,
    metadata jsonb   NOT NULL DEFAULT '{}'::jsonb,   -- 1.3 columna JSONB
    PRIMARY KEY (id),
    CHECK ((ingreso).legajo IS NOT NULL)
) INHERITS (persona);

-- El legajo no se puede repetir (UNIQUE no acepta expresiones, se usa
-- un índice único sobre el campo del tipo compuesto)
CREATE UNIQUE INDEX estudiante_legajo_uk ON estudiante (((ingreso).legajo));

CREATE TABLE empleado (
    sueldo        numeric(12,2)   NOT NULL CHECK (sueldo >= 0),
    antiguedad    tipo_antiguedad NOT NULL DEFAULT 0,
    fecha_ingreso date            NOT NULL,   -- necesaria para el Ej. 4.2
    PRIMARY KEY (id)
) INHERITS (persona);

CREATE TABLE docente (
    tipo_dedicacion tipo_dedicacion NOT NULL,
    usuario_db      text UNIQUE,   -- usuario de PostgreSQL del docente (Ej. 5 RLS)
    reporta_a       integer,        -- Ej. 4.3: cadena de mando (autoreferencia a docente)
    PRIMARY KEY (id)
) INHERITS (empleado);

CREATE TABLE no_docente (
    area_trabajo text NOT NULL,
    PRIMARY KEY (id)
) INHERITS (empleado);

-- ---------------------------------------------------------------------
-- MATERIA y CURSADA
-- ---------------------------------------------------------------------

CREATE TABLE materia (
    id      serial PRIMARY KEY,
    nombre  text    NOT NULL UNIQUE,
    horas   integer NOT NULL CHECK (horas > 0),
    -- 1.3 JSONB: array de unidades temáticas
    -- [{"unidad": 1, "tema": "...", "subtemas": ["...", "..."]}, ...]
    temario jsonb   NOT NULL DEFAULT '[]'::jsonb,
    CHECK (jsonb_typeof(temario) = 'array')
);

CREATE TABLE cursada (
    id         serial PRIMARY KEY,
    materia_id integer NOT NULL REFERENCES materia(id),
    comision   text    NOT NULL,
    anio       integer NOT NULL CHECK (anio BETWEEN 2000 AND 2100),
    UNIQUE (materia_id, comision, anio)
);

-- ---------------------------------------------------------------------
-- 1.4 RELACIONES N-M (tablas asociativas)
-- ---------------------------------------------------------------------

-- Estudiante N-M Cursada, con la nota final (tipo compuesto registro_nota)
CREATE TABLE estudiante_cursada (
    estudiante_id integer NOT NULL REFERENCES estudiante(id) ON DELETE CASCADE,
    cursada_id    integer NOT NULL REFERENCES cursada(id)    ON DELETE CASCADE,
    nota_final    registro_nota,
    PRIMARY KEY (estudiante_id, cursada_id),
    CHECK ((nota_final).nota IS NULL OR (nota_final).nota BETWEEN 1 AND 10),
    CHECK ((nota_final).condicion IS NULL
           OR (nota_final).condicion IN ('promocionado', 'aprobado', 'desaprobado'))
);

-- Docente N-M Materia, con el rol (dominio tipo_docente)
CREATE TABLE docente_materia (
    docente_id integer      NOT NULL REFERENCES docente(id) ON DELETE CASCADE,
    materia_id integer      NOT NULL REFERENCES materia(id) ON DELETE CASCADE,
    rol        tipo_docente NOT NULL,
    PRIMARY KEY (docente_id, materia_id)
);

\echo 'Ejercicio 1: modelo creado.'

-- =====================================================================
-- PRUEBAS DEL EJERCICIO 1
-- =====================================================================

-- ---------------------------------------------------------------------
-- P1. Ver los objetos creados
-- Esperado:
--   \dD -> 3 dominios (tipo_antiguedad, tipo_dedicacion, tipo_docente)
--   \dT -> los 2 tipos compuestos (ingreso, registro_nota) + los 3 dominios
--   \dt -> 9 tablas
-- ---------------------------------------------------------------------
\dD
\dT
\dt

-- ---------------------------------------------------------------------
-- P2. Herencia: docente recibe las columnas de empleado y de persona
-- Esperado: además de tipo_dedicacion y usuario_db aparecen id, nombre,
-- apellido, fecha_nacimiento (de persona) y sueldo, antiguedad,
-- fecha_ingreso (de empleado), sin haberlas escrito en su CREATE TABLE.
-- Al final del \d figura "Hereda: empleado".
-- ---------------------------------------------------------------------
\d docente

-- Jerarquía completa, leída del catálogo pg_inherits
-- Esperado: estudiante->persona, empleado->persona,
--           docente->empleado, no_docente->empleado
SELECT inhrelid::regclass AS tabla_hija, inhparent::regclass AS tabla_padre
FROM pg_inherits
ORDER BY 2, 1;

-- ---------------------------------------------------------------------
-- P3. Las restricciones rechazan datos inválidos
-- Cada prueba intenta algo que NO debería permitirse. Si la base lo
-- rechaza se muestra "OK"; si lo acepta, "FALLO".
-- Esperado: 6 mensajes NOTICE que empiezan con "OK".
-- (Las pruebas usan casts o id explícitos para no consumir valores de
-- las secuencias: así los id de la carga de datos empiezan en 1.)
-- ---------------------------------------------------------------------
DO $$
BEGIN
    -- 1) Dominio tipo_dedicacion: 'parcial' no está entre los valores permitidos
    BEGIN
        PERFORM 'parcial'::tipo_dedicacion;
        RAISE NOTICE 'FALLO 1: tipo_dedicacion aceptó ''parcial''';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'OK 1: tipo_dedicacion rechaza ''parcial''';
    END;

    -- 2) Dominio tipo_antiguedad: no puede ser negativa
    BEGIN
        PERFORM (-1)::tipo_antiguedad;
        RAISE NOTICE 'FALLO 2: tipo_antiguedad aceptó -1';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'OK 2: tipo_antiguedad rechaza -1';
    END;

    -- 3) Dominio tipo_docente: 'jefe' no es un rol válido
    BEGIN
        PERFORM 'jefe'::tipo_docente;
        RAISE NOTICE 'FALLO 3: tipo_docente aceptó ''jefe''';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'OK 3: tipo_docente rechaza ''jefe''';
    END;

    -- 4) temario tiene que ser un array JSON, no un objeto
    BEGIN
        INSERT INTO materia (id, nombre, horas, temario)
        VALUES (-1, 'Prueba', 10, '{"unidad": 1}');
        RAISE NOTICE 'FALLO 4: materia aceptó un temario que no es array';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'OK 4: temario rechaza un objeto JSON (debe ser array)';
    END;

    -- 5) La nota final (campo del tipo compuesto) tiene que estar entre 1 y 10
    BEGIN
        INSERT INTO estudiante_cursada (estudiante_id, cursada_id, nota_final)
        VALUES (-1, -1, ROW(15, '2025-12-01', 'aprobado')::registro_nota);
        RAISE NOTICE 'FALLO 5: se aceptó una nota de 15';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'OK 5: nota_final rechaza una nota de 15';
    END;

    -- 6) FOREIGN KEY: no se puede anotar a un estudiante que no existe
    BEGIN
        INSERT INTO estudiante_cursada (estudiante_id, cursada_id)
        VALUES (-1, -1);
        RAISE NOTICE 'FALLO 6: se aceptó una inscripción a ids inexistentes';
    EXCEPTION WHEN foreign_key_violation THEN
        RAISE NOTICE 'OK 6: la FK rechaza un estudiante/cursada inexistente';
    END;
END;
$$;