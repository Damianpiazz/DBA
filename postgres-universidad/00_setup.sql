-- =====================================================================
-- Universidad - Bases de Datos Objeto Relacionales
-- 00_setup.sql : crea la base de datos del problema desde cero
-- Ejecutar conectado a la base "postgres" con un superusuario:
--   psql -U postgres -f 00_setup.sql
-- =====================================================================

\connect postgres

DROP DATABASE IF EXISTS universidad;

-- Los roles son globales al cluster: se borran acá para que el problema
-- se pueda volver a correr desde cero (se crean en el Ejercicio 5).
DROP ROLE IF EXISTS est_1001;
DROP ROLE IF EXISTS est_1002;
DROP ROLE IF EXISTS tit_1;
DROP ROLE IF EXISTS jtp_2;
DROP ROLE IF EXISTS rol_estudiante;
DROP ROLE IF EXISTS rol_docente;

CREATE DATABASE universidad;

\echo 'Base universidad creada. Siguiente: psql -U postgres -d universidad -f 01_ej1_modelo.sql'
