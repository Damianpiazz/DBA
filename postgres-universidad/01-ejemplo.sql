-- ====================================================================
-- EJEMPLOS DE ADMINISTRACIÓN DE BASE DE DATOS
-- Tema: PostGIS y pgcrypto
-- ====================================================================

-- ====================================================================
-- PARTE 1: CONFIGURACIÓN INICIAL
-- ====================================================================

-- Habilitar las extensiones necesarias
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Verificar versiones instaladas
SELECT PostGIS_Version();
SELECT * FROM pg_available_extensions WHERE name IN ('postgis', 'pgcrypto');

-- ====================================================================
-- PARTE 2: EJEMPLOS DE POSTGIS (Sistema de Información Geográfica)
-- ====================================================================

-- --------------------------------------------------------------------
-- Ejemplo 1: Crear tabla con geometrías básicas
-- --------------------------------------------------------------------

-- Tabla de ciudades con puntos geográficos
CREATE TABLE ciudades (
    id SERIAL PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    poblacion INTEGER,
    ubicacion GEOMETRY(Point, 4326) -- SRID 4326 = WGS84 (GPS)
);

-- Insertar algunas ciudades de Argentina
INSERT INTO ciudades (nombre, poblacion, ubicacion) VALUES
    ('Buenos Aires', 3000000, ST_SetSRID(ST_MakePoint(-58.3816, -34.6037), 4326)),
    ('Córdoba', 1500000, ST_SetSRID(ST_MakePoint(-64.1810, -31.4201), 4326)),
    ('Rosario', 1200000, ST_SetSRID(ST_MakePoint(-60.6393, -32.9468), 4326)),
    ('Mendoza', 115000, ST_SetSRID(ST_MakePoint(-68.8458, -32.8895), 4326)),
    ('La Plata', 800000, ST_SetSRID(ST_MakePoint(-57.9545, -34.9215), 4326));

-- Consultar datos geográficos
SELECT nombre, ST_AsText(ubicacion) as coordenadas, ST_X(ubicacion) as longitud, ST_Y(ubicacion) as latitud
FROM ciudades;

-- --------------------------------------------------------------------
-- Ejemplo 2: Cálculo de distancias
-- --------------------------------------------------------------------

-- Distancia entre dos ciudades (en metros)
SELECT 
    c1.nombre AS ciudad_origen,
    c2.nombre AS ciudad_destino,
    ROUND(ST_Distance(c1.ubicacion::geography, c2.ubicacion::geography)) AS distancia_metros,
    ROUND(ST_Distance(c1.ubicacion::geography, c2.ubicacion::geography) / 1000) AS distancia_km
FROM ciudades c1, ciudades c2
WHERE c1.nombre = 'Buenos Aires' AND c2.nombre = 'Córdoba';

-- Encontrar las ciudades más cercanas a Buenos Aires (dentro de 100 km)
SELECT 
    nombre,
    ROUND(ST_Distance(ubicacion::geography, 
        (SELECT ubicacion::geography FROM ciudades WHERE nombre = 'Buenos Aires'))) AS distancia_metros
FROM ciudades
WHERE nombre != 'Buenos Aires'
    AND ST_DWithin(
        ubicacion::geography,
        (SELECT ubicacion::geography FROM ciudades WHERE nombre = 'Buenos Aires'),
        100000  -- 100 km en metros
    )
ORDER BY distancia_metros;

-- --------------------------------------------------------------------
-- Ejemplo 3: Trabajar con polígonos (áreas geográficas)
-- --------------------------------------------------------------------

-- Tabla de provincias con polígonos
CREATE TABLE provincias (
    id SERIAL PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    area GEOMETRY(Polygon, 4326)
);

-- Insertar una provincia simplificada (Buenos Aires - solo ejemplo)
INSERT INTO provincias (nombre, area) VALUES
    ('Buenos Aires', ST_SetSRID(ST_GeomFromText('POLYGON((
        -57.5 -33.5,
        -57.5 -39.5,
        -62.5 -39.5,
        -62.5 -33.5,
        -57.5 -33.5
    ))'), 4326));

-- Verificar qué ciudades están dentro de una provincia
SELECT c.nombre, p.nombre AS provincia
FROM ciudades c
JOIN provincias p ON ST_Within(c.ubicacion, p.area);

-- Calcular el área de un polígono (en metros cuadrados y kilómetros cuadrados)
SELECT 
    nombre,
    ROUND(ST_Area(area::geography)) AS area_m2,
    ROUND(ST_Area(area::geography) / 1000000) AS area_km2
FROM provincias;

-- --------------------------------------------------------------------
-- Ejemplo 4: Trabajar con líneas (rutas, caminos)
-- --------------------------------------------------------------------

CREATE TABLE rutas (
    id SERIAL PRIMARY KEY,
    nombre VARCHAR(100),
    ciudad_origen_id INTEGER REFERENCES ciudades(id),
    ciudad_destino_id INTEGER REFERENCES ciudades(id),
    camino GEOMETRY(LineString, 4326)
);

-- Crear una ruta entre dos ciudades
INSERT INTO rutas (nombre, ciudad_origen_id, ciudad_destino_id, camino)
SELECT 
    'Ruta BA-Córdoba',
    c1.id,
    c2.id,
    ST_MakeLine(c1.ubicacion, c2.ubicacion)
FROM ciudades c1, ciudades c2
WHERE c1.nombre = 'Buenos Aires' AND c2.nombre = 'Córdoba';

-- Consultar longitud de rutas
SELECT 
    nombre,
    ROUND(ST_Length(camino::geography) / 1000) AS longitud_km
FROM rutas;

-- --------------------------------------------------------------------
-- Ejemplo 5: Crear un buffer (área de influencia)
-- --------------------------------------------------------------------

-- Crear un buffer de 50 km alrededor de Buenos Aires
SELECT 
    nombre,
    ST_AsText(ST_Buffer(ubicacion::geography, 50000)::geometry) AS buffer_50km
FROM ciudades
WHERE nombre = 'Buenos Aires';

-- Contar cuántas ciudades están dentro del buffer de 50km de Buenos Aires
SELECT COUNT(*) as ciudades_cercanas
FROM ciudades
WHERE ST_DWithin(
    ubicacion::geography,
    (SELECT ubicacion::geography FROM ciudades WHERE nombre = 'Buenos Aires'),
    50000
) AND nombre != 'Buenos Aires';

-- --------------------------------------------------------------------
-- Ejemplo 6: Índices espaciales para mejorar rendimiento
-- --------------------------------------------------------------------

-- Crear un índice espacial GIST
CREATE INDEX idx_ciudades_ubicacion ON ciudades USING GIST(ubicacion);
CREATE INDEX idx_provincias_area ON provincias USING GIST(area);

-- Verificar el uso del índice
EXPLAIN ANALYZE
SELECT nombre 
FROM ciudades
WHERE ST_DWithin(
    ubicacion::geography,
    ST_SetSRID(ST_MakePoint(-58.3816, -34.6037), 4326)::geography,
    100000
);

-- ====================================================================
-- PARTE 3: EJEMPLOS DE PGCRYPTO (Encriptación)
-- ====================================================================

-- --------------------------------------------------------------------
-- Ejemplo 7: Hash de contraseñas
-- --------------------------------------------------------------------

-- Tabla de usuarios con contraseñas encriptadas
CREATE TABLE usuarios (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100),
    password_hash TEXT NOT NULL,
    fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Insertar usuarios con contraseñas hasheadas (usando crypt con bcrypt)
INSERT INTO usuarios (username, email, password_hash) VALUES
    ('juan.perez', 'juan@example.com', crypt('mi_password_123', gen_salt('bf'))),
    ('maria.garcia', 'maria@example.com', crypt('super_secreto', gen_salt('bf'))),
    ('carlos.lopez', 'carlos@example.com', crypt('password456', gen_salt('bf')));

-- Verificar una contraseña (autenticación)
SELECT 
    username,
    CASE 
        WHEN password_hash = crypt('mi_password_123', password_hash) THEN 'Contraseña correcta'
        ELSE 'Contraseña incorrecta'
    END AS resultado
FROM usuarios
WHERE username = 'juan.perez';

-- Función para autenticación de usuario
CREATE OR REPLACE FUNCTION autenticar_usuario(
    p_username VARCHAR,
    p_password TEXT
) RETURNS BOOLEAN AS $$
DECLARE
    v_password_hash TEXT;
BEGIN
    SELECT password_hash INTO v_password_hash
    FROM usuarios
    WHERE username = p_username;
    
    IF v_password_hash IS NULL THEN
        RETURN FALSE;
    END IF;
    
    RETURN v_password_hash = crypt(p_password, v_password_hash);
END;
$$ LANGUAGE plpgsql;

-- Usar la función de autenticación
SELECT autenticar_usuario('juan.perez', 'mi_password_123') AS autenticado;
SELECT autenticar_usuario('juan.perez', 'password_incorrecta') AS autenticado;

-- --------------------------------------------------------------------
-- Ejemplo 8: Diferentes algoritmos de hash
-- --------------------------------------------------------------------

-- Comparar diferentes algoritmos de hash
CREATE TABLE comparacion_hash (
    algoritmo VARCHAR(20),
    hash_resultado TEXT
);

INSERT INTO comparacion_hash (algoritmo, hash_resultado) VALUES
    ('MD5', digest('texto_secreto', 'md5')::text),
    ('SHA1', digest('texto_secreto', 'sha1')::text),
    ('SHA256', digest('texto_secreto', 'sha256')::text),
    ('SHA512', digest('texto_secreto', 'sha512')::text);

SELECT * FROM comparacion_hash;

-- Ejemplo de uso de MD5 (no recomendado para contraseñas, solo para checksums)
SELECT encode(digest('mi_texto', 'md5'), 'hex') AS md5_hex;

-- --------------------------------------------------------------------
-- Ejemplo 9: Encriptación simétrica (PGP)
-- --------------------------------------------------------------------

-- Tabla con datos sensibles encriptados
CREATE TABLE datos_sensibles (
    id SERIAL PRIMARY KEY,
    usuario_id INTEGER REFERENCES usuarios(id),
    tipo_documento VARCHAR(50),
    documento_encriptado BYTEA,
    fecha_almacenamiento TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Clave de encriptación (en producción, esto debe estar en un lugar seguro)
-- NOTA: En un entorno real, NUNCA guardar la clave en el código
DO $$
DECLARE
    clave_secreta TEXT := 'mi_clave_super_secreta_2024';
    datos_sensibles_texto TEXT := 'DNI: 12345678, Tarjeta: 1234-5678-9012-3456';
BEGIN
    -- Insertar datos encriptados
    INSERT INTO datos_sensibles (usuario_id, tipo_documento, documento_encriptado)
    VALUES (
        1,
        'Información Personal',
        pgp_sym_encrypt(datos_sensibles_texto, clave_secreta)
    );
END $$;

-- Desencriptar datos (necesita la clave correcta)
SELECT 
    id,
    tipo_documento,
    pgp_sym_decrypt(documento_encriptado, 'mi_clave_super_secreta_2024') AS datos_desencriptados
FROM datos_sensibles;

-- Intentar desencriptar con clave incorrecta (generará error)
-- SELECT pgp_sym_decrypt(documento_encriptado, 'clave_incorrecta') FROM datos_sensibles;

-- --------------------------------------------------------------------
-- Ejemplo 10: Encriptación asimétrica (con claves públicas/privadas)
-- --------------------------------------------------------------------

-- Primero generamos un par de claves (esto normalmente se hace fuera de la BD)
-- Para este ejemplo, usaremos claves simplificadas

CREATE TABLE claves_pgp (
    id SERIAL PRIMARY KEY,
    usuario_id INTEGER REFERENCES usuarios(id),
    clave_publica TEXT,
    clave_privada TEXT, -- En producción, NUNCA guardar la clave privada aquí
    fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Ejemplo de encriptación con clave pública y desencriptación con clave privada
-- (Requiere claves PGP reales generadas externamente)
-- Este es un ejemplo conceptual:
/*
-- Encriptar con clave pública
SELECT pgp_pub_encrypt('mensaje secreto', dearmor(clave_publica))
FROM claves_pgp WHERE usuario_id = 1;

-- Desencriptar con clave privada
SELECT pgp_pub_decrypt(mensaje_encriptado, dearmor(clave_privada))
FROM claves_pgp WHERE usuario_id = 1;
*/

-- --------------------------------------------------------------------
-- Ejemplo 11: Generar tokens aleatorios seguros
-- --------------------------------------------------------------------

-- Generar tokens para recuperación de contraseña
CREATE TABLE tokens_recuperacion (
    id SERIAL PRIMARY KEY,
    usuario_id INTEGER REFERENCES usuarios(id),
    token TEXT UNIQUE NOT NULL,
    fecha_expiracion TIMESTAMP NOT NULL,
    usado BOOLEAN DEFAULT FALSE
);

-- Insertar token de recuperación
INSERT INTO tokens_recuperacion (usuario_id, token, fecha_expiracion)
VALUES (
    1,
    encode(gen_random_bytes(32), 'hex'),
    CURRENT_TIMESTAMP + INTERVAL '1 hour'
);

-- Ver tokens activos
SELECT 
    u.username,
    t.token,
    t.fecha_expiracion,
    CASE 
        WHEN t.fecha_expiracion > CURRENT_TIMESTAMP AND NOT t.usado THEN 'Válido'
        ELSE 'Expirado/Usado'
    END AS estado
FROM tokens_recuperacion t
JOIN usuarios u ON t.usuario_id = u.id;

-- --------------------------------------------------------------------
-- Ejemplo 12: Generar UUID seguros
-- --------------------------------------------------------------------

-- Generar UUIDs para identificadores únicos
SELECT gen_random_uuid() AS uuid_aleatorio;

-- Tabla con UUID como clave primaria
CREATE TABLE sesiones (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    usuario_id INTEGER REFERENCES usuarios(id),
    token_sesion TEXT DEFAULT encode(gen_random_bytes(32), 'hex'),
    ip_address INET,
    fecha_inicio TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    fecha_ultimo_acceso TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Insertar una sesión
INSERT INTO sesiones (usuario_id, ip_address)
VALUES (1, '192.168.1.100');

SELECT * FROM sesiones;

-- ====================================================================
-- PARTE 4: COMBINANDO POSTGIS Y PGCRYPTO
-- ====================================================================

-- --------------------------------------------------------------------
-- Ejemplo 13: Almacenar ubicaciones de usuarios de forma segura
-- --------------------------------------------------------------------

CREATE TABLE ubicaciones_privadas (
    id SERIAL PRIMARY KEY,
    usuario_id INTEGER REFERENCES usuarios(id),
    ubicacion_encriptada BYTEA,
    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Función para guardar ubicación encriptada
CREATE OR REPLACE FUNCTION guardar_ubicacion_privada(
    p_usuario_id INTEGER,
    p_longitud DOUBLE PRECISION,
    p_latitud DOUBLE PRECISION,
    p_clave TEXT
) RETURNS INTEGER AS $$
DECLARE
    v_ubicacion GEOMETRY;
    v_ubicacion_texto TEXT;
    v_id INTEGER;
BEGIN
    -- Crear el punto geográfico
    v_ubicacion := ST_SetSRID(ST_MakePoint(p_longitud, p_latitud), 4326);
    v_ubicacion_texto := ST_AsText(v_ubicacion);
    
    -- Encriptar y guardar
    INSERT INTO ubicaciones_privadas (usuario_id, ubicacion_encriptada)
    VALUES (p_usuario_id, pgp_sym_encrypt(v_ubicacion_texto, p_clave))
    RETURNING id INTO v_id;
    
    RETURN v_id;
END;
$$ LANGUAGE plpgsql;

-- Función para recuperar ubicación desencriptada
CREATE OR REPLACE FUNCTION obtener_ubicacion_privada(
    p_id INTEGER,
    p_clave TEXT
) RETURNS TABLE(longitud DOUBLE PRECISION, latitud DOUBLE PRECISION) AS $$
DECLARE
    v_ubicacion_texto TEXT;
    v_ubicacion GEOMETRY;
BEGIN
    -- Desencriptar
    SELECT pgp_sym_decrypt(ubicacion_encriptada, p_clave)::TEXT
    INTO v_ubicacion_texto
    FROM ubicaciones_privadas
    WHERE id = p_id;
    
    -- Convertir de texto a geometría
    v_ubicacion := ST_GeomFromText(v_ubicacion_texto, 4326);
    
    -- Retornar coordenadas
    RETURN QUERY
    SELECT ST_X(v_ubicacion), ST_Y(v_ubicacion);
END;
$$ LANGUAGE plpgsql;

-- Usar las funciones
SELECT guardar_ubicacion_privada(1, -58.3816, -34.6037, 'mi_clave_secreta');

-- Recuperar ubicación
SELECT * FROM obtener_ubicacion_privada(1, 'mi_clave_secreta');

-- --------------------------------------------------------------------
-- Ejemplo 14: Auditoría de accesos con hash de integridad
-- --------------------------------------------------------------------

CREATE TABLE auditoria_accesos (
    id SERIAL PRIMARY KEY,
    usuario_id INTEGER REFERENCES usuarios(id),
    accion VARCHAR(100),
    detalles TEXT,
    hash_integridad TEXT,
    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Función para registrar acción con hash de integridad
CREATE OR REPLACE FUNCTION registrar_accion_auditoria(
    p_usuario_id INTEGER,
    p_accion VARCHAR,
    p_detalles TEXT
) RETURNS VOID AS $$
DECLARE
    v_datos_completos TEXT;
    v_hash TEXT;
BEGIN
    -- Crear string con todos los datos
    v_datos_completos := p_usuario_id::TEXT || p_accion || p_detalles || CURRENT_TIMESTAMP::TEXT;
    
    -- Generar hash SHA256
    v_hash := encode(digest(v_datos_completos, 'sha256'), 'hex');
    
    -- Insertar registro
    INSERT INTO auditoria_accesos (usuario_id, accion, detalles, hash_integridad)
    VALUES (p_usuario_id, p_accion, p_detalles, v_hash);
END;
$$ LANGUAGE plpgsql;

-- Registrar algunas acciones
SELECT registrar_accion_auditoria(1, 'LOGIN', 'Acceso desde IP 192.168.1.100');
SELECT registrar_accion_auditoria(1, 'CONSULTA_UBICACION', 'Consultó ubicaciones cercanas');

SELECT * FROM auditoria_accesos;

-- ====================================================================
-- PARTE 5: CONSULTAS AVANZADAS Y OPTIMIZACIÓN
-- ====================================================================

-- --------------------------------------------------------------------
-- Ejemplo 15: Vista materializada con datos geográficos
-- --------------------------------------------------------------------

CREATE MATERIALIZED VIEW ciudades_con_estadisticas AS
SELECT 
    c.id,
    c.nombre,
    c.poblacion,
    c.ubicacion,
    ST_X(c.ubicacion) as longitud,
    ST_Y(c.ubicacion) as latitud,
    (
        SELECT COUNT(*)
        FROM ciudades c2
        WHERE ST_DWithin(c.ubicacion::geography, c2.ubicacion::geography, 50000)
            AND c2.id != c.id
    ) AS ciudades_cercanas_50km
FROM ciudades c;

-- Crear índice en la vista materializada
CREATE INDEX idx_mv_ciudades_ubicacion ON ciudades_con_estadisticas USING GIST(ubicacion);

-- Consultar la vista materializada
SELECT * FROM ciudades_con_estadisticas;

-- Refrescar la vista cuando hay cambios
-- REFRESH MATERIALIZED VIEW ciudades_con_estadisticas;

-- --------------------------------------------------------------------
-- Ejemplo 16: Trigger para hashear contraseñas automáticamente
-- --------------------------------------------------------------------

-- Tabla de ejemplo para triggers
CREATE TABLE usuarios_auto (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    password_plain TEXT, -- Solo temporal, se limpiará
    password_hash TEXT,
    fecha_creacion TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Función trigger para hashear contraseñas
CREATE OR REPLACE FUNCTION hashear_password_trigger()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.password_plain IS NOT NULL THEN
        NEW.password_hash := crypt(NEW.password_plain, gen_salt('bf'));
        NEW.password_plain := NULL; -- Limpiar la contraseña en texto plano
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Crear trigger
CREATE TRIGGER trigger_hashear_password
    BEFORE INSERT OR UPDATE ON usuarios_auto
    FOR EACH ROW
    EXECUTE FUNCTION hashear_password_trigger();

-- Probar el trigger
INSERT INTO usuarios_auto (username, password_plain) VALUES
    ('test.user', 'mi_password_temporal');

-- Verificar que la contraseña fue hasheada y limpiada
SELECT username, password_plain, password_hash FROM usuarios_auto;

-- ====================================================================
-- PARTE 6: LIMPIEZA Y MANTENIMIENTO
-- ====================================================================

-- Ver el tamaño de las tablas con datos espaciales
SELECT 
    schemaname,
    tablename,
    pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;

-- Vacuum y análisis para optimización
-- VACUUM ANALYZE ciudades;
-- VACUUM ANALYZE usuarios;

-- Ver estadísticas de uso de índices espaciales
SELECT 
    schemaname,
    tablename,
    indexname,
    idx_scan AS index_scans,
    idx_tup_read AS tuples_read,
    idx_tup_fetch AS tuples_fetched
FROM pg_stat_user_indexes
WHERE indexname LIKE '%gist%'
ORDER BY idx_scan DESC; 

-- ====================================================================
-- FIN DE LOS EJEMPLOS
-- ====================================================================

