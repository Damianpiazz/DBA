
---------------------------------------------------------------------------------------
-- POSTGRESQL COMANDOS
---------------------------------------------------------------------------------------

$ pg_ctl -D /usr/local/var/postgres start

$ psql --help -- opciones generales
$ psql -V -- version
$ psql -l -- ver BDs disponibles

$ psql
$ psql -U root -- conexión a BD postgres (default), con usuario root
$ psql -d <DB> -U <USER> -- conexión a <DB>, con usuario <USER>

$ export PGDATABASE=postgres -- definir BD default
$ export PGDATA=<DATA_PATH> -- definir dónde guardar los datos

\? -- comandos disponibles

\h -- sentencias SQL disponibles 
\q -- salir
\l \list -- ver listado de BDs
\c \connect <DB> -- conectarse a una BDs
\dt -- ver listado de tablas
\df -- ver listado de funciones
\d <TABLA> -- ver definición de la tabla

\conninfo -- ver info de la conexión actual
\timing on -- ver tiempos de ejecución de las sentencias
\g -- ejecutar la sentencia anterior de nuevo
\s -- ver historial de sentencias


---------------------------------------------------------------------------------------
-- USUARIOS
---------------------------------------------------------------------------------------

\du -- listado de usuarios
SELECT CURRENT_USER; -- ver usuario conectado
CREATE USER user_1; -- crear usuario

\password user_1; -- setear contraseña a usuario
ALTER USER user_1 WITH PASSWORD 'user_1';

DROP USER user_1; -- eliminar usuario

SHOW config_file; -- /usr/local/var/postgres/postgresql.conf
SHOW hba_file; -- /usr/local/var/postgres/pg_hba.conf
SHOW ident_file -- /usr/local/var/postgres/pg_ident.conf

SELECT pg_reload_conf();

---------------------------------------------------------------------------------------
-- HERENCIA DE TABLAS
---------------------------------------------------------------------------------------

CREATE DATABASE test_db;
\c test_db;

CREATE TABLE persona (
  id int NOT NULL,
  primer_nombre text NOT NULL,
  segundo_nombre text,
  apellido text NOT NULL,
  fecha_nacimiento date,
  UNIQUE(id)
);
\d persona;

INSERT INTO persona (id, primer_nombre, segundo_nombre, apellido, fecha_nacimiento)
VALUES
(1, 'Juan', 'Martin', 'Perez', '1990-01-01'),
(2, 'Maria', 'Julia', 'Gomez', '1992-05-23');

CREATE TABLE profesor (
  id int NOT NULL,
  primer_nombre text NOT NULL,
  segundo_nombre text,
  apellido text NOT NULL,
  fecha_nacimiento date,
  materia text NOT NULL,
  UNIQUE (id)
);

DROP TABLE profesor CASCADE;

CREATE TABLE profesor (
  materia text NOT NULL
) INHERITS (persona);

INSERT INTO profesor (id, primer_nombre, segundo_nombre, apellido, fecha_nacimiento, materia)
VALUES
(3, 'Martin', NULL, 'Ramirez', '1968-06-18', 'Musica'),
(4, 'Jose', 'Luis', 'Gonzalez', '1954-10-02', 'Ingles'),
(5, 'Ana', 'María', 'Lopez', '1957-08-15', 'Fisica');

SELECT * FROM profesor;
SELECT * FROM persona;
SELECT * FROM ONLY persona;


---------------------------------------------------------------------------------------
-- HERENCIA DE FUNCIONES
---------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION get_nombres(persona)
RETURNS text
LANGUAGE SQL AS
$$
  SELECT CONCAT(primer_nombre, ' ', segundo_nombre)
  FROM persona
  WHERE id=$1.id;
$$;
\df

SELECT get_nombres(persona) FROM persona;
SELECT get_nombres(persona) FROM ONLY persona;
SELECT get_nombres(p) FROM persona p;


CREATE OR REPLACE FUNCTION get_nombres(profesor)
RETURNS text
LANGUAGE SQL AS
$$
  SELECT CONCAT(primer_nombre, ' y ', segundo_nombre)
  FROM profesor
  WHERE id=$1.id;
$$;
\df

SELECT get_nombres(p) FROM profesor p;
DROP FUNCTION get_nombres(profesor);
SELECT get_nombres(p) FROM profesor p;

CREATE OR REPLACE FUNCTION get_materia(profesor)
RETURNS text
LANGUAGE SQL AS
$$
  SELECT materia
  FROM profesor
  WHERE id=$1.id;
$$;
\df

SELECT get_materia(p) FROM profesor p;

SELECT get_materia(p) materia
FROM profesor p
WHERE materia = 'Ingles';


---------------------------------------------------------------------------------------
-- DOMINIO DE DATOS
---------------------------------------------------------------------------------------

CREATE DOMAIN positive_int
AS integer
CHECK (VALUE > 0);

\dD

CREATE TABLE test_positive (
  num positive_int
);

INSERT INTO test_positive VALUES(1);
INSERT INTO test_positive VALUES(-1);

CREATE DOMAIN talles
AS text
CHECK (VALUE IN ('SM', 'MD', 'LG'));

ALTER TABLE persona
ADD COLUMN talle talles;

\d persona


---------------------------------------------------------------------------------------
-- TIPOS DE DATO COMPUESTOS
---------------------------------------------------------------------------------------

CREATE TYPE coordenada AS (
  x integer,
  y integer
);

CREATE TYPE item_compra AS (
  nombre_producto text,
  precio numeric
);

\dT
\d item_compra


CREATE TABLE compras (
  item item_compra,
  cantidad positive_int
);

INSERT INTO compras VALUES (('Producto 1', 10.50), 1);
INSERT INTO compras VALUES (('Producto 2', 4.00), 3);

SELECT * FROM compras;
SELECT item FROM compras;
SELECT (item).precio AS precio_item FROM compras;

SELECT (item).* FROM compras;

CREATE OR REPLACE FUNCTION precio_item(item_compra)
RETURNS numeric
LANGUAGE SQL AS
$$
  SELECT $1.precio;
$$;

SELECT precio_item(item) FROM compras;
