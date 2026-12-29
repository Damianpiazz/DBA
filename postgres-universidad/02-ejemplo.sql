-- PostgreSQL Class Examples
-- File: Postgres_Clase_Ejemplos.sql
-- Created: 2025-09-30
-- Instructions:
--  1) Ejecutar como superusuario (por ejemplo: psql -U postgres -f Postgres_Clase_Ejemplos.sql)
--  2) O copiar/pegar los bloques en psql/pgAdmin Query Tool durante la demostración.
--  3) Algunos comandos (CREATE DATABASE, CREATE ROLE) requieren permisos de administrador.
--  4) Las líneas que comienzan con \ (backslash) son meta-comandos de psql.

\echo '--- INICIO DEL SCRIPT: Ejemplos para la clase de PostgreSQL ---'

-- ------------------------------------------------------------
-- LIMPIEZA INICIAL (si existe)
-- ------------------------------------------------------------
\connect postgres
DROP DATABASE IF EXISTS testdb;
DROP ROLE IF EXISTS alumno;
-- (Los drops siguientes se ejecutan en la DB testdb, se repetirán después si es necesario)
\echo 'Limpieza inicial completada.'

-- ------------------------------------------------------------
-- 1) CREAR ROL Y BASE DE DATOS
-- ------------------------------------------------------------
-- Ejecutar como superusuario (ej: usuario "postgres")
CREATE ROLE alumno WITH LOGIN PASSWORD '1234';
CREATE DATABASE testdb OWNER alumno;

\echo 'Rol "alumno" y base "testdb" creados.'

-- Conectarse a la base de ejemplo
\connect testdb

-- ------------------------------------------------------------
-- 2) TABLAS Y HERENCIA (persona y profesor)
-- ------------------------------------------------------------
-- Eliminamos si existen (seguro porque acabamos de crear/conectar)
DROP TABLE IF EXISTS profesor CASCADE;
DROP TABLE IF EXISTS persona CASCADE;

-- Tabla padre
CREATE TABLE persona (
   id INT PRIMARY KEY,
   primer_nombre TEXT NOT NULL,
   segundo_nombre TEXT,
   apellido TEXT NOT NULL,
   fecha_nacimiento DATE
);

-- Tabla hija que hereda de persona (ejemplo de herencia en PostgreSQL)
CREATE TABLE profesor (
   materia TEXT NOT NULL
) INHERITS (persona);

\echo 'Tablas persona y profesor creadas (herencia).'

-- Insertar datos de ejemplo
INSERT INTO persona (id, primer_nombre, segundo_nombre, apellido, fecha_nacimiento)
VALUES
  (1, 'Juan', 'Carlos', 'Pérez', '1990-05-10');

INSERT INTO profesor (id, primer_nombre, segundo_nombre, apellido, fecha_nacimiento, materia)
VALUES
  (2, 'Ana', 'María', 'Gómez', '1985-03-15', 'Bases de Datos');

\echo 'Datos de ejemplo insertados en persona y profesor.'

-- Consultas para mostrar comportamiento de herencia
-- (la tabla padre "persona" mostrará filas de persona y de las tablas hijas por defecto)
-- Ver todos los registros (incluye los de las tablas hijas)
SELECT 'SELECT * FROM persona (incluye hijas):' AS info;
SELECT * FROM persona ORDER BY id;
-- Ver solo los registros de la tabla padre (ONLY)
SELECT 'SELECT * FROM ONLY persona (solo padre):' AS info;
SELECT * FROM ONLY persona ORDER BY id;

-- Mostrar definición de tablas
\dt persona profesor
\d persona
\d profesor

-- ------------------------------------------------------------
-- 3) FUNCIONES (Getters / Setters) usando tipos compuestos (row types)
-- ------------------------------------------------------------
-- Creamos funciones que reciben como parámetro el tipo "persona" / "profesor"
-- Nota: en PostgreSQL, existe implícitamente un tipo compuesto con el mismo nombre
-- que la tabla "persona" y "profesor" una vez creada la tabla.

-- Función que recibe un registro de tipo persona y devuelve nombre completo
CREATE OR REPLACE FUNCTION get_nombres(p persona)
RETURNS TEXT
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN TRIM(CONCAT(p.primer_nombre, ' ', COALESCE(p.segundo_nombre, '')));
END;
$$;

-- Función para obtener materia de un profesor (recibe tipo profesor)
CREATE OR REPLACE FUNCTION get_materia(p profesor)
RETURNS TEXT
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN p.materia;
END;
$$;

\echo 'Funciones get_nombres y get_materia creadas.'

-- Uso de las funciones
SELECT 'get_nombres(persona):' AS info;
SELECT get_nombres(p) FROM persona p ORDER BY id;

SELECT 'get_materia(profesor):' AS info;
SELECT get_materia(p) FROM profesor p ORDER BY id;

-- Ejemplo de eliminación de funciones (si se necesita)
-- DROP FUNCTION IF EXISTS get_nombres(persona);
-- DROP FUNCTION IF EXISTS get_materia(profesor);

-- ------------------------------------------------------------
-- 4) DOMINIOS (CREATE DOMAIN) - tipo con restricción
-- ------------------------------------------------------------
-- Crear dominio positive_int
DROP DOMAIN IF EXISTS positive_int;
CREATE DOMAIN positive_int AS INTEGER CHECK (VALUE > 0);

-- Usar dominio en una tabla
DROP TABLE IF EXISTS test_positive;
CREATE TABLE test_positive (
   num positive_int
);

-- Insertar valor válido (ejecutar)
INSERT INTO test_positive VALUES (1);

-- Si quisieras probar un valor inválido, descomenta la siguiente línea:
-- INSERT INTO test_positive VALUES (-1); -- producirá error por constraint del dominio

\echo 'Dominio positive_int creado y probado.'

-- Ejemplo de dominio con valores restringidos (talles)
DROP DOMAIN IF EXISTS talles;
CREATE DOMAIN talles AS TEXT CHECK (VALUE IN ('SM', 'MD', 'LG'));

-- Agregar columna con dominio a persona (ejemplo)
ALTER TABLE persona ADD COLUMN IF NOT EXISTS talle talles;
-- Insertar ejemplo usando dominio
UPDATE persona SET talle = 'MD' WHERE id = 1;
-- UPDATE persona SET talle = 'XL' WHERE id = 1; -- produciría error

-- ------------------------------------------------------------
-- 5) TIPOS COMPUESTOS (CREATE TYPE) y uso
-- ------------------------------------------------------------
-- Crear tipo compuesto
DROP TYPE IF EXISTS item_compra;
CREATE TYPE item_compra AS (
   nombre_producto TEXT,
   precio NUMERIC
);

-- Usar tipo compuesto en una tabla
DROP TABLE IF EXISTS compras;
CREATE TABLE compras (
   item item_compra,
   cantidad INT
);

-- Insertar datos
INSERT INTO compras VALUES (ROW('Producto 1', 10.50), 1);
INSERT INTO compras VALUES (ROW('Producto 2', 4.00), 3);

-- Consultas sobre tipo compuesto
SELECT 'SELECT (item).nombre_producto, (item).precio, cantidad FROM compras:' AS info;
SELECT (item).nombre_producto AS producto, (item).precio AS precio, cantidad FROM compras;

-- Expandir campo compuesto para ver columnas como tabla
SELECT 'SELECT (item).* FROM compras:' AS info;
SELECT (item).* FROM compras;

-- Crear función que recibe item_compra
CREATE OR REPLACE FUNCTION get_precio_item(it item_compra)
RETURNS NUMERIC
LANGUAGE SQL
AS $$
  SELECT $1.precio;
$$;

SELECT 'get_precio_item(item):' AS info;
SELECT get_precio_item(item) FROM compras;

\echo 'Tipos compuestos y tabla compras creados y consultados.'

-- ------------------------------------------------------------
-- 6) JSONB y índices GIN (ejemplo de performance)
-- ------------------------------------------------------------
DROP TABLE IF EXISTS empleados;
CREATE TABLE empleados (
   id SERIAL PRIMARY KEY,
   nombre TEXT,
   data JSONB
);

-- Insertar datos de ejemplo
INSERT INTO empleados (nombre, data) VALUES
  ('Pedro', '{"ciudad": "La Plata", "telefono": "12345", "edad": 30}'),
  ('Lucia', '{"ciudad": "Buenos Aires", "telefono": "67890", "edad": 25}'),
  ('Marcos', '{"ciudad": "La Plata", "telefono": "55555", "edad": 40}');

-- Query antes de índice (EXPLAIN ANALYZE)
SELECT 'EXPLAIN ANALYZE before index:' AS info;
EXPLAIN ANALYZE
SELECT id, nombre, data->>'telefono' AS telefono
FROM empleados
WHERE data->>'ciudad' = 'La Plata';

-- Crear índice GIN para acelerar búsquedas sobre JSONB
CREATE INDEX IF NOT EXISTS idx_empleados_data ON empleados USING GIN (data);

-- Forzar replanificar estadísticas
ANALYZE empleados;

-- Query después de índice
SELECT 'EXPLAIN ANALYZE after index (GIN):' AS info;
EXPLAIN ANALYZE
SELECT id, nombre, data->>'telefono' AS telefono
FROM empleados
WHERE data->>'ciudad' = 'La Plata';

\echo 'Ejemplo JSONB e índice GIN ejecutado.'

-- ------------------------------------------------------------
-- 7) ÍNDICES GENERALES (B-TREE) y EXPLAIN
-- ------------------------------------------------------------
-- Crear índice B-Tree sobre apellido (si existiera una columna apellido en persona)
CREATE INDEX IF NOT EXISTS idx_persona_apellido ON persona (apellido);
ANALYZE persona;

SELECT 'EXPLAIN SELECT usando índice B-Tree:' AS info;
EXPLAIN ANALYZE SELECT * FROM persona WHERE apellido = 'Pérez';

-- ------------------------------------------------------------
-- 8) VACUUM / ANALYZE y monitoreo
-- ------------------------------------------------------------
-- Ejecutar VACUUM (modo verbose para mostrar información)
VACUUM VERBOSE persona;
ANALYZE persona;

-- Ver actividad actual
SELECT * FROM pg_stat_activity ORDER BY state, pid LIMIT 20;

-- Ver estadísticas de tablas
SELECT schemaname,relname,n_tup_ins,n_tup_upd,n_tup_del,n_tup_hot_upd FROM pg_stat_all_tables WHERE schemaname = 'public' ORDER BY relname;

\echo 'Mantenimiento (VACUUM/ANALYZE) y monitoreo mostrados.'

-- ------------------------------------------------------------
-- 9) EXTENSIONES (ejemplos)
-- ------------------------------------------------------------
-- Crear extensiones (pueden no estar disponibles en todas las instalaciones)
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
-- PostGIS no se crea aquí porque requiere extensión espacial instalada y librerías del sistema:
-- CREATE EXTENSION IF NOT EXISTS postgis;

-- Uso de uuid-ossp
-- (Nota: la función uuid_generate_v4() proviene de uuid-ossp)
SELECT 'uuid_generate_v4() example:' AS info;
SELECT uuid_generate_v4() AS ejemplo_uuid;

-- Uso de pgcrypto (digest)
SELECT 'pgcrypto digest example (SHA256):' AS info;
SELECT encode(digest('contraseña_de_prueba', 'sha256'), 'hex') AS sha256_hex;

-- ------------------------------------------------------------
-- 10) BACKUP Y RESTAURACIÓN (comentarios; ejecutar en shell)
-- ------------------------------------------------------------
-- Ejemplos (ejecutar desde la shell, no desde psql):
-- pg_dump -U alumno -d testdb -F p -f backup_testdb.sql
-- pg_dump -U alumno -d testdb -F c -f backup_testdb_custom.dump  # formato custom
-- Restaurar (formato texto):
-- psql -U alumno -d testdb -f backup_testdb.sql
-- Restaurar (formato custom):
-- pg_restore -U alumno -d testdb backup_testdb_custom.dump

-- Copia física (basebackup), ejemplo (ejecutar en shell como usuario del sistema o postgres):
-- pg_basebackup -D /ruta/destino -Fp -Xs -P -h localhost -U replication_user

\echo 'Se incluyen ejemplos de backup (comandos shell comentados).'

-- ------------------------------------------------------------
-- 11) PERMISOS / GRANT / REVOKE
-- ------------------------------------------------------------
-- Permisos de ejemplo
GRANT CONNECT ON DATABASE testdb TO alumno;
GRANT USAGE ON SCHEMA public TO alumno;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO alumno;

-- Para futuros objetos automáticos:
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO alumno;

\echo 'Permisos otorgados al rol alumno (ejemplo).'

-- ------------------------------------------------------------
-- 12) LIMPIEZA FINAL (descomentar si querés borrar todo al terminar)
-- ------------------------------------------------------------
-- DROP TABLE IF EXISTS compras, empleados, test_positive CASCADE;
-- DROP TABLE IF EXISTS profesor, persona CASCADE;
-- DROP TYPE IF EXISTS item_compra;
-- DROP DOMAIN IF EXISTS positive_int, talles;
-- DROP DATABASE IF EXISTS testdb;
-- DROP ROLE IF EXISTS alumno;

\echo '--- FIN DEL SCRIPT ---'
