# CloudBeaver — Guía de uso detallada

CloudBeaver es una consola de SQL y administrador de bases de datos que corre en el navegador. Permite navegar esquemas, ejecutar consultas, ver el historial, editar datos y administrar conexiones sin instalar ningún cliente local. En este repositorio se levanta como un servicio más de Docker Compose junto a MySQL y MongoDB.

---

## 1. Qué es CloudBeaver

Es una herramienta web de código abierto (DBeaver Cloud) basada en DBeaver. Soporta múltiples motores desde una sola interfaz:

| Motor | Driver en CloudBeaver | Puerto del contenedor |
|-------|----------------------|----------------------|
| MySQL 8.0 | MySQL / MariaDB | `3306` |
| MongoDB 7 | MongoDB | `27017` |
| PostgreSQL | PostgreSQL | `5432` |

---

## 2. Levantar el entorno

Desde la raíz del repositorio:

```bash
docker compose up -d
```

Esto levanta:

| Servicio | Contenedor | Puerto |
|----------|------------|--------|
| MySQL | `dba-mysql` | `localhost:3306` |
| MongoDB | `dba-mongodb` | `localhost:27017` |
| CloudBeaver | `dba-cloudbeaver` | `localhost:8978` |

> CloudBeaver depende de MySQL (`depends_on: condition: service_healthy`), así que arranca recién cuando MySQL responde al healthcheck.

Verificar estado:

```bash
docker compose ps
```

Esperado:

| Servicio | Estado | Puerto |
|----------|--------|--------|
| `dba-mysql` | `Up (healthy)` | `localhost:3306` |
| `dba-mongodb` | `Up (healthy)` | `localhost:27017` |
| `dba-cloudbeaver` | `Up` | `localhost:8978` |

---

## 3. Abrir CloudBeaver

URL:

```
http://localhost:8978
```

Si no responde:

1. Confirmá que Docker Desktop está corriendo.
2. Ejecutá `docker compose ps` y verificá que `dba-cloudbeaver` diga `Up`.
3. Si falló, revisá los logs:

```bash
docker compose logs -f cloudbeaver
```

---

## 4. Iniciar sesión

### Primera vez

Al entrar por primera vez, CloudBeaver pide:

| Paso | Qué hacer |
|------|-----------|
| 1 | Crear una **cuenta de administrador local** de CloudBeaver (usuario y contraseña nuevos). |
| 2 | Opcional: cambiar la contraseña del usuario `cbadmin` por defecto. |

> Estas credenciales son **solo del panel web de CloudBeaver**, no son las de MySQL/MongoDB. Anótalas: se guardan localmente en el volumen `cloudbeaver-data`.

### Sesiones posteriores

Ingresá con el usuario y contraseña que creaste en el primer acceso.

---

## 5. Crear una conexión a una base de datos

CloudBeaver no trae conexiones preconfiguradas. Hay que crearlas una por una.

### Pasos generales

1. Abrí `http://localhost:8978`.
2. Iniciá sesión.
3. En la barra lateral izquierda, haga clic en **Conexiones** → **Nueva conexión** (ícono de `+` o "Create connection").
4. Seleccioná el **driver** del motor al que querés conectar.
5. Completá los campos según la tabla de abajo.
6. Hacé clic en **Probar conexión** para validar.
7. Guardá la conexión.

---

### 5.1 Conexión a MySQL (`accidentes` y `music`)

| Campo | Valor |
|-------|-------|
| Driver | MySQL / MariaDB |
| Host | `mysql` |
| Puerto | `3306` |
| Base de datos | `accidentes` o `music` |
| Usuario | `root` |
| Contraseña | la de `.env` (`root` por defecto) |
| SSL | Desactivado |

> **Importante:** el Host debe ser `mysql` (el nombre del servicio en `docker-compose.yml`), **no** `localhost`. Desde el navegador, `localhost` apunta al contenedor de CloudBeaver, no al de MySQL. Dentro de la red de Docker, el nombre del servicio se resuelve por DNS interno.

### 5.2 Conexión a MongoDB (`ecommerce_db`)

| Campo | Valor |
|-------|-------|
| Driver | MongoDB |
| Host | `mongodb` |
| Puerto | `27017` |
| Base de datos | `ecommerce_db` |
| Usuario | `root` |
| Contraseña | la de `.env` (`root` por defecto) |
| Authentication database | `admin` (si aplica) |

> El contenedor de MongoDB arranca con autenticación habilitada mediante las variables `MONGO_INITDB_ROOT_USERNAME` y `MONGO_INITDB_ROOT_PASSWORD`.

### 5.3 Conexión a PostgreSQL (`universidad`)

| Campo | Valor |
|-------|-------|
| Driver | PostgreSQL |
| Host | `postgres` |
| Puerto | `5432` |
| Base de datos | `universidad` |
| Usuario | `postgres` |
| Contraseña | `postgres` |

---

## 6. ¿Por qué el host es el nombre del servicio y no `localhost`?

CloudBeaver corre dentro de un contenedor Docker. Cuando escribís `localhost` desde el navegador de tu máquina, llegás al contenedor de CloudBeaver. Pero cuando CloudBeaver intenta conectar a la base de datos, lo hace **desde dentro de su propio contenedor**, así que `localhost` apuntaría a sí mismo, donde no hay ningún motor de base de datos.

En cambio, usando el nombre del servicio (`mysql`, `mongodb`, `postgres`) se resuelve por el DNS interno de Docker Compose hacia el contenedor correcto.

```text
Tu máquina (navegador) ──localhost:8978──> contenedor cloudbeaver
                                               │
                                               │ red interna de Docker Compose
                                               ▼
                                        contenedor mysql (puerto 3306)
```

---

## 7. Navegar el esquema

Una vez creada y probada la conexión:

1. En la barra lateral, expandí la conexión que acabás de crear.
2. Verás la lista de **bases de datos** (schemas en PostgreSQL, catálogos en MySQL).
3. Expandí una base para ver sus **tablas / colecciones**.
4. Hacé clic en una tabla para ver:
   - Columnas, tipos, claves primarias y foráneas.
   - Datos de ejemplo (pestaña *Data*).
   - Índices y restricciones.

---

## 8. Ejecutar consultas

### Consulta SQL (MySQL / PostgreSQL)

1. Seleccioná la conexión en el panel izquierdo.
2. Abrí un **SQL Editor** (ícono de hoja de cálculo o "New SQL Editor").
3. Escribí la consulta:

```sql
SELECT * FROM info_accidente LIMIT 10;
```

4. Hacé clic en **Ejecutar** (o `Ctrl + Enter`).

### Consulta MongoDB

1. Seleccioná la conexión de MongoDB.
2. Abrí el **Mongo Shell** o el editor de consultas documental.
3. Escribí en lenguaje de consulta de MongoDB:

```javascript
db.Peliculas.find({ presupuesto: { $gt: 1000000 } })
```

4. Ejecutá.

---

## 9. Guardar y administrar conexiones

- Las conexiones guardadas persisten en el volumen `cloudbeaver-data`, así que sobreviven a un `docker compose down` (sin `-v`).
- Si hacés `docker compose down -v`, se borran los volúmenes y tendrás que recrear las conexiones.
- Para editar una conexión: clic derecho sobre ella → **Editar conexión**.
- Para borrarla: clic derecho → **Eliminar conexión**.

---

## 10. Comandos del ciclo de vida relacionados

| Comando | Efecto sobre CloudBeaver |
|---------|--------------------------|
| `docker compose up -d` | Levanta CloudBeaver si está parado |
| `docker compose ps` | Muestra si `dba-cloudbeaver` está `Up` |
| `docker compose logs -f cloudbeaver` | Sigue los logs en tiempo real |
| `docker compose down` | Detiene el contenedor, conserva datos y conexiones guardadas |
| `docker compose down -v` | Detiene y **borra todo**, incluidas las conexiones guardadas de CloudBeaver |

---

## 11. Solución de problemas comunes

| Problema | Causa probable | Solución |
|----------|----------------|----------|
| `localhost:8978` no responde | Contenedor no levantado | `docker compose up -d cloudbeaver` |
| No se puede conectar a MySQL | Host puesto como `localhost` | Cambiar Host a `mysql` |
| Error de autenticación en MySQL | Contraseña incorrecta | Verificar `.env` o usar `root` por defecto |
| No aparecen las tablas | Conectado a la base de datos equivocada | Seleccionar `accidentes` o `music` en el selector de base |
| Conexiones desaparecieron | Se hizo `down -v` | Recrear las conexiones manualmente |
| CloudBeaver pide crear cuenta de admin | Primera vez | Crear usuario y contraseña del panel web |

---

## 12. Datos de conexión rápida (resumen)

| Motor | Host | Puerto | Base | Usuario | Contraseña |
|-------|------|--------|------|---------|------------|
| MySQL | `mysql` | `3306` | `accidentes` / `music` | `root` | del `.env` (`root` por defecto) |
| MongoDB | `mongodb` | `27017` | `ecommerce_db` | `root` | del `.env` (`root` por defecto) |
| PostgreSQL | `postgres` | `5432` | `universidad` | `postgres` | `postgres` |

---

> **Tip:** Siempre que abras CloudBeaver, verificá primero con `docker compose ps` que todos los servicios estén `Up` (y `healthy` en el caso de MySQL y MongoDB) antes de intentar crear o probar conexiones.