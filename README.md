# DBA

[![MySQL 8.0](https://img.shields.io/badge/MySQL-8.0-blue?logo=mysql)](https://www.mysql.com/)
[![PostgreSQL 16](https://img.shields.io/badge/PostgreSQL-16-blue?logo=postgresql)](https://www.postgresql.org/)
[![MongoDB 7](https://img.shields.io/badge/MongoDB-7-green?logo=mongodb)](https://www.mongodb.com/)
[![Docker Compose](https://img.shields.io/badge/Docker-Compose-blue?logo=docker)](https://docs.docker.com/compose/)
[![Python 3](https://img.shields.io/badge/Python-3-yellow?logo=python)](https://www.python.org/)
[![SQL](https://img.shields.io/badge/SQL-standard-purple)](https://en.wikipedia.org/wiki/SQL)
[![CloudBeaver](https://img.shields.io/badge/CloudBeaver-visualizador-lightgrey)](https://cloudbeaver.io/)

Repositorio de problemas de bases de datos por dominio, con un entorno de MySQL 8 levantado por Docker Compose y un visualizador web (CloudBeaver) para consultarlo desde el navegador.

## Estructura del repo

| Ruta | Contenido |
|---|---|
| `mysql-accidentes/` | SQL Básico 2: análisis de accidentes de tráfico en España (MySQL) |
| `mysql-music/` | SQL Avanzado: vistas, stored procedures y triggers (MySQL) |
| `postgres-universidad/` | Bases de Datos Objeto Relacionales (PostgreSQL) |
| `mongo-ecommerce/` | Bases de Datos NoSQL Documentales (MongoDB) |
| `employees/` | Base de datos de ejemplo `employees` de MySQL (departamentos, empleados, salarios, cargos) |
| `docker-compose.yml` | Servicios de MySQL 8.0 y CloudBeaver |
| `.env.example` | Ejemplo de variables de entorno para el compose |

Cada problema es **independiente**: usan bases distintas (`mysql-accidentes` y `mysql-music`) y se pueden cargar y resolver uno sin el otro.

---

## Requisitos

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) instalado y corriendo.
- Docker Compose v2 (viene incluido con Docker Desktop).

Para verificar que todo esté listo:

```bash
docker --version
docker compose version
docker info --format '{{.ServerVersion}}'
```

Si `docker info` falla con *"failed to connect to the docker API"*, el daemon está apagado: abrí Docker Desktop y esperá a que aparezca el ícono en la bandeja del sistema.

---

## Levantar la base con Docker

### 1. Definir la contraseña de root (opcional)

```bash
cp .env.example .env
```

`.env` está en `.gitignore` y no se commitea. Si no se crea, se usa `root` como contraseña por defecto.

### 2. Levantar los servicios

```bash
docker compose up -d
```

Baja las imágenes `mysql:8.0` y `dbeaver/cloudbeaver` la primera vez (tarda unos minutos) y levanta los dos contenedores.

### 3. Verificar

```bash
docker compose ps
```

Estado esperado:

| Servicio | Estado | Puerto |
|---|---|---|
| `dba-mysql` | `Up (healthy)` | `localhost:3306` |
| `dba-cloudbeaver` | `Up` | `localhost:8978` |

> **Esperar a que `mysql` diga `healthy`** antes de conectarse. El healthcheck sondea el servidor cada 5s y tarda unos 20 segundos en el primer arranque. CloudBeaver arranca recién cuando MySQL está listo (`depends_on: condition: service_healthy`).

### Comandos del ciclo de vida

| Comando | Descripción |
|---|---|
| `docker compose up -d` | Levanta los servicios en segundo plano |
| `docker compose ps` | Muestra el estado de los contenedores |
| `docker compose logs -f mysql` | Sigue los logs de MySQL en tiempo real |
| `docker compose down` | Detiene los contenedores **conservando** los datos |
| `docker compose down -v` | Detiene y **borra los volúmenes** (pierde todas las bases) |

Los datos viven en el volumen `mysql-data`, así que sobreviven a un `down` y a los reinicios de la máquina. El volumen `cloudbeaver-data` guarda las conexiones guardadas del panel.

> **No hay seeds automáticos**: el server arranca vacío y los `.sql` se cargan a mano (ver [Cargar los datos](#cargar-los-datos)).

---

## Entrar al visualizador de la base (CloudBeaver)

CloudBeaver es una consola de SQL en el navegador: permite navegar el esquema, correr queries, ver el historial y editar datos sin instalar nada.

### 1. Abrir la URL

```
http://localhost:8978
```

Si no responde, revisá que el servicio esté arriba con `docker compose ps`.

### 2. Iniciar sesión

| Campo | Valor |
|---|---|
| Usuario | `cbadmin` |
| Contraseña | `cloudbeaver` |

> En el primer ingreso CloudBeaver pide **cambiar la contraseña** del admin o crear un usuario propio. Anotala: es local a este panel, no es la contraseña de MySQL.

### 3. Crear la conexión a MySQL

Este es el paso con el que más se falla. Al crear la conexión nueva usá:

| Campo | Valor |
|---|---|
| Host | **`mysql`** |
| Puerto | `3306` |
| Base de datos | `accidentes` o `music` |
| Usuario | `root` |
| Contraseña | la del `.env` (`root` por defecto) |

> **¿Por qué `mysql` y no `localhost`?** CloudBeaver y MySQL son dos contenedores distintos en la misma red de Compose. Desde adentro del navegador, `localhost` apunta al **propio contenedor de CloudBeaver**, que no tiene ningún MySQL. El nombre del servicio en el compose (`mysql`) se resuelve por DNS interno hacia el contenedor correcto.
>
> `localhost:3306` solo funciona desde **fuera** de los contenedores, es decir desde tu terminal o desde Workbench.

### 4. Bases disponibles

| Base | Dominio | Contenido |
|---|---|---|
| `mysql-accidentes` | accidentes | 5 tablas normalizadas con los accidentes |
| `mysql-music` | music | 11 tablas con artistas, álbumes, canciones y playlists |

Ambas aparecen en el árbol lateral una vez cargadas. Para listarlas desde la terminal:

```bash
docker compose exec mysql mysql -uroot -p -e "SHOW DATABASES;"
```

---

## Conectar CloudBeaver a todas las bases de datos

CloudBeaver puede conectarse a **MySQL, MongoDB y PostgreSQL** desde la misma interfaz web. Al crear una nueva conexión usá los siguientes datos:

| Servicio | Host | Puerto | Base de datos | Usuario | Contraseña |
|---|---|---|---|---|---|
| `dba-mysql` | `mysql` | `3306` | `accidentes` o `music` | `root` | del `.env` (`root` por defecto) |
| `dba-mongodb` | `mongodb` | `27017` | `ecommerce_db` | `root` | del `.env` (`root` por defecto) |
| `dba-postgres` | `postgres` | `5432` | `universidad` | `postgres` | `postgres` |

> **Importante:** el Host debe ser el **nombre del servicio** en el `docker-compose.yml` (`mysql`, `mongodb`, `postgres`), no `localhost`. Desde el navegador de tu máquina, `localhost` apunta al contenedor de CloudBeaver, no al contenedor de la base de datos. Desde dentro de la red de Compose, el nombre del servicio se resuelve por DNS interno al contenedor correcto.

### Pasos en CloudBeaver

1. Abrí `http://localhost:8978`
2. Iniciá sesión (`cbadmin` / `cloudbeaver`)
3. Creá una conexión nueva → elegí el driver correspondiente (MySQL, MongoDB o PostgreSQL)
4. Completá Host, Puerto, Base de datos, Usuario y Contraseña según la tabla de arriba
5. Probá la conexión y guardála

---

## Conectar por terminal

Alternativa al navegador, usando el cliente MySQL instalado en la máquina:

```bash
mysql -u root -p --default-character-set=utf8mb4
```

Desde dentro del contenedor:

```bash
docker compose exec mysql mysql -uroot -p
```

> El flag `--default-character-set=utf8mb4` es importante: sin él los acentos de los datos pueden mostrarse corruptos.

---

## Cargar los datos

Los `.sql` están en **UTF-8 sin BOM con finales CRLF**, y se cargan con `SOURCE` para preservar la codificación. **No** usar el pipeline de PowerShell (`Get-Content | mysql`), que degrada los caracteres acentuados a `?`.

### Accidentes — base `mysql-accidentes`

```sql
SOURCE mysql-accidentes/ejercicio01_ddl.sql;
SOURCE mysql-accidentes/ejercicio02_aux_staging_ddl.sql;
SOURCE mysql-accidentes/ejercicio02_aux_staging_dml.sql;
SOURCE mysql-accidentes/ejercicio02_dml.sql;
SOURCE mysql-accidentes/ejercicio03_consultas.sql;
```

> **El orden importa**: `ejercicio01_ddl.sql` va primero porque es el único que crea la base con `CREATE DATABASE`. Los dos archivos `aux_staging` **no tienen `USE`**, así que corren sobre la base que ya quedó seleccionada. `ejercicio03_consultas.sql` son las consultas de verificación, se corre al final.

Conteos esperados:

| Tabla | Filas |
|---|---|
| `provincia` | 52 |
| `comunidad_autonoma` | 19 |
| `accidentes` (staging) | 208 |
| `info_accidente` | 208 |
| `anio` | 2 |
| `tipo_via` | 2 |

Validación rápida:

```bash
docker compose exec mysql mysql -uroot -p --default-character-set=utf8mb4 mysql-accidentes \
  -e "SELECT (SELECT COUNT(*) FROM provincia) AS provincia, (SELECT COUNT(*) FROM info_accidente) AS info;"
```

### Music — base `mysql-music`

```sql
SOURCE mysql-music/00_ddl_music.sql;
SOURCE mysql-music/01_datos_de_prueba.sql;
SOURCE mysql-music/soluciones_music.sql;
```

Conteos esperados:

| Tabla | Filas |
|---|---|
| `artist` | 6 |
| `album` | 8 |
| `song` | 20 |
| `user` | 6 |
| `playlist` | 5 |
| `playlist_has_song` | 14 |

> La base **Chinook** que usan los ejercicios 02 al 10 del problema music **no está en el repo**. Hay que crearla aparte (ver `mysql-music/schema chinook.png` y `mysql-music/SqlAvanzado.pdf`).

---

## Resetear el entorno

```bash
docker compose down -v && docker compose up -d
```

Borra los volúmenes y arranca un MySQL vacío. Después hay que volver a cargar los datos de cada problema. Usar `down` sin `-v` si lo único que querés es parar el entorno sin perder nada.

---

## Documentación

| Documento | Contenido |
|---|---|
| [mysql-accidentes/README.md](mysql-accidentes/README.md) | Esquema de la base `mysql-accidentes`, las 10 queries y sus resultados |
| [mysql-music/README.md](mysql-music/README.md) | Esquema de `mysql-music`, los 16 ejercicios y lo que debe devolver cada uno |
| [postgres-universidad/README.md](postgres-universidad/README.md) | Esquema de `postgres-universidad` en PostgreSQL, los 6 ejercicios y los resultados reales verificados |
| [mongo-ecommerce/README.md](mongo-ecommerce/README.md) | Esquema de `mongo-ecommerce` en MongoDB, los 10 ejercicios y los resultados reales verificados |
| [employees/README.md](employees/README.md) | Esquema de la base `employees` de MySQL: departamentos, empleados, salarios y cargos |

---

## Nuevos Dominios Agregados

Además de los problemas originales (`mysql-accidentes` y `mysql-music`), este repositorio incluye dos dominios adicionales:

| Dominio | Motor | Descripción |
|---|---|---|
| `postgres-universidad/` | PostgreSQL 16 | Bases de Datos Objeto Relacionales: herencia de tablas, dominios, tipos compuestos, JSONB, funciones PL/pgSQL, triggers de auditoría, consultas analíticas (ranking, promedio móvil, CTE recursiva), seguridad a nivel de fila (RLS) e índices. |
| `mongo-ecommerce/` | MongoDB 7 | Bases de Datos NoSQL Documentales: consultas sobre subdocumentos y arrays (`$all`, `$elemMatch`), proyecciones, índices (compuesto, texto, multikey, TTL), plan de ejecución con `explain("executionStats")`, agregación (`$match`, `$group`, `$sort`, `$unwind`, `$lookup`, `$facet`) y validación de esquemas con `$jsonSchema`. |

Cada dominio tiene su propio `README.md` con los enunciados completos, estructura de archivos, cómo ejecutar y resultados reales verificados.

---

## Comandos Útiles del Entorno (de comandos.md)

# Comandos útiles

Listado y explicación de los comandos usados para gestionar MySQL y MongoDB.

## Índice

- [Levantar con Docker](#levantar-con-docker)
- [Servicio de MySQL](#servicio-de-mysql)
- [Cliente MySQL](#cliente-mysql)
- [Inspección de tablas](#inspección-de-tablas)
- [Carga de datos](#carga-de-datos)
- [Servicio de MongoDB](#servicio-de-mongodb)
- [Cliente MongoDB (mongosh)](#cliente-mongodb-mongosh)

---

## Levantar con Docker

Levanta MySQL 8.0 y CloudBeaver (panel web) usando Docker Compose.

| Comando | Descripción |
|---|---|
| `docker compose up -d` | Levanta los servicios en segundo plano |
| `docker compose ps` | Muestra el estado (esperar `healthy` en `mysql`) |
| `docker compose down` | Detiene los contenedores y conserva los datos |
| `docker compose down -v` | Detiene y borra los volúmenes (pierde todas las bases) |
| `docker compose logs -f mysql` | Sigue los logs de MySQL en tiempo real |

### Datos de conexión

| Servicio | Dónde | Credenciales |
|---|---|---|
| MySQL | `localhost:3306` | usuario `root`, contraseña `root` |
| MongoDB | `localhost:27017` | usuario `root`, contraseña `root` |
| CloudBeaver | `http://localhost:8978` | admin por defecto `cbadmin` / `cloudbeaver` |

> La contraseña de root se define en el archivo `.env` (copiar `.env.example` y ajustar). Si no existe `.env`, se usa `root`.

> Al crear la conexión en CloudBeaver usá host **`mysql`** (el nombre del servicio dentro de la red de Compose), puerto `3306` y usuario `root`. `localhost` desde el navegador apunta al propio contenedor de CloudBeaver, no al de MySQL.

---

## Servicio de MySQL

| Comando | Descripción |
|---|---|
| `net start MySQL80` | Inicia el servicio de MySQL (más rápido desde PowerShell que `Start-Service` cuando falla) |
| `Get-Service -Name "MySQL80"` | Muestra el estado del servicio (Running / Stopped) |
| `Start-Service -Name "MySQL80"` | Inicia el servicio vía PowerShell |

> Nota: en PowerShell `Start-Service` puede lanzar un error "no se puede abrir el servicio" aunque realmente lo deje corriendo; verificá siempre el estado con `Get-Service`.

---

## Cliente MySQL

La ruta del cliente en este equipo es:

```
C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe
```

| Comando | Descripción |
|---|---|
| `mysql -u root -p` | Conecta al servidor pidiendo contraseña interactivamente |
| `mysql -u root -p"<pass>"` | Conecta pasando la contraseña inline (no usar en producción) |
| `mysql -u root -p"<pass>" --default-character-set=utf8mb4` | Conecta forzando el juego de caracteres UTF-8 (necesario para tildes) |
| `mysql -u root -p"<pass>" -t <base>` | Ejecuta consultas con salida en formato de tabla (bordes `\|`) |

> El warning `Using a password on the command line interface can be insecure` es normal y se puede ignorar en un entorno local.

---

## Inspección de tablas

> Se usa `-e "<consulta>"` para ejecutar SQL directo sin entrar al cliente interactivo, y `\G` (en vez de `;`) para salida vertical en una sola columna por campo.

| Comando | Descripción |
|---|---|
| `mysql ... -e "SHOW DATABASES;"` | Lista todas las bases de datos |
| `mysql ... <base> -e "SHOW TABLES;"` | Lista las tablas de la base indicada |
| `mysql ... <base> -e "SHOW CREATE TABLE <tabla>\G"` | Muestra el DDL completo de una tabla (columnas, tipos, PKs, FKs, charset) |
| `mysql ... <base> -e "DESCRIBE <tabla>;"` | Muestra columnas, tipos, nulabilidad y claves de una tabla |
| `mysql ... <base> -e "SELECT COUNT(*) AS n FROM <tabla>;"` | Cuenta los registros de una tabla (para validar la carga) |
| `mysql ... <base> -e "SELECT DISTINCT <col> FROM <tabla>;"` | Lista valores únicos de una columna (para validar contenido) |
| `mysql ... <base> -e "SELECT HEX(<col>) FROM <tabla> LIMIT n;"` | Muestra los bytes hexadecimales de un campo para diagnosticar problemas de encoding |

### Ejemplos usados

```bash
# Ver todas las tablas de la base `mysql-accidentes`
mysql -u root -p"<pass>" mysql-accidentes -e "SHOW TABLES;"

# Ver la estructura completa de la tabla de hechos
mysql -u root -p"<pass>" mysql-accidentes -e "SHOW CREATE TABLE info_accidente\G"

# Contar registros de la staging table y de las normalizadas
mysql -u root -p"<pass>" mysql-accidentes -e "SELECT COUNT(*) AS n FROM accidentes;"
mysql -u root -p"<pass>" mysql-accidentes -e "SELECT (SELECT COUNT(*) FROM info_accidente) AS info, (SELECT COUNT(*) FROM provincia) AS prov;"

# Detectar caracteres corruptos (el `3F` = '?' revela un encoding roto)
mysql -u root -p"<pass>" --default-character-set=utf8mb4 mysql-accidentes -e "SELECT DISTINCT HEX(ccaa) FROM accidentes LIMIT 3;"
```

---

## Carga de datos

| Comando | Descripción |
|---|---|
| `Get-Content <archivo>.sql -Raw | mysql ...` | Carga un script por el pipeline de PowerShell (**NO recomendado**: puede degradar la codificación de caracteres) |
| `mysql ... -e "source <ruta>\<archivo>.sql"` | Ejecuta un script dentro del cliente con `source` (**recomendado**: preserva la codificación UTF-8) |

> **Gotcha de encoding**: los scripts `.sql` de este repo están guardados en **UTF-8 sin BOM** con finales de línea CRLF. Si se cargan por el pipeline de PowerShell (`Get-Content | mysql`), los caracteres acentuados (Á, í, ó) pueden convertirse en `?`. La forma robusta es cargarlos con `source` dentro del cliente MySQL con `--default-character-set=utf8mb4`.

### Orden de carga recomendado

```bash
mysql -u root -p"<pass>" mysql-accidentes -e "source E:\Repo\DBA\mysql-accidentes\ejercicio02_aux_staging_ddl.sql"
mysql -u root -p"<pass>" mysql-accidentes -e "source E:\Repo\DBA\mysql-accidentes\ejercicio02_aux_staging_dml.sql"
mysql -u root -p"<pass>" mysql-accidentes -e "source E:\Repo\DBA\mysql-accidentes\ejercicio01_ddl.sql"
mysql -u root -p"<pass>" mysql-accidentes -e "source E:\Repo\DBA\mysql-accidentes\ejercicio02_dml.sql"
```

---

## Servicio de MongoDB

Levanta el contenedor de MongoDB definido en `docker-compose.yml`.

| Comando | Descripción |
|---|---|
| `docker compose up -d mongodb` | Levanta solo el servicio de MongoDB en segundo plano |
| `docker compose ps` | Muestra el estado (esperar `healthy` en `mongodb`) |
| `docker compose logs -f mongodb` | Sigue los logs de MongoDB en tiempo real |
| `docker compose down` | Detiene los contenedores y conserva los volúmenes |

> Al crear la conexión en CloudBeaver usá host **`mongodb`** (el nombre del servicio dentro de la red de Compose), puerto `27017` y usuario `root`.

---

## Cliente MongoDB (mongosh)

La ruta del cliente en este equipo es:

```
C:\Program Files\MongoDB\Tools\100\bin\mongosh.exe
```

| Comando | Descripción |
|---|---|
| `mongosh "mongodb://root:root@localhost:27017"` | Conecta al servidor pasando credenciales en la URI |
| `mongosh --eval "db.runCommand({ ping: 1 })"` | Ejecuta un comando directo (útil para probar conectividad) |
| `show dbs` | Lista todas las bases de datos (dentro del cliente interactivo) |
| `use <base>` | Cambia a la base indicada (dentro del cliente interactivo) |
| `show collections` | Lista las colecciones de la base actual (dentro del cliente interactivo) |
| `db.<coleccion>.find().pretty()` | Muestra los documentos de una colección con formato legible |
| `db.<coleccion>.countDocuments()` | Cuenta los documentos de una colección |
| `db.<coleccion>.insertOne({ ... })` | Inserta un solo documento en la colección |
| `db.<coleccion>.find({ <campo>: <valor> })` | Filtra documentos por campo y valor |

> La URI incluye usuario y contraseña porque el contenedor arranca con autenticación habilitada (`MONGO_INITDB_ROOT_USERNAME` / `MONGO_INITDB_ROOT_PASSWORD`).

### Ejemplos usados

```bash
# Conectar y listar bases de datos
mongosh "mongodb://root:root@localhost:27017" --eval "show dbs"

# Ver colecciones de una base
mongosh "mongodb://root:root@localhost:27017/<base>" --eval "show collections"

# Contar documentos de una colección
mongosh "mongodb://root:root@localhost:27017/<base>" --eval "db.<coleccion>.countDocuments()"
```

---

## Tratado Técnico DBA (de DBA.md)

# Ingeniería de Persistencia, Motores de Bases de Datos y Seguridad Fundacional en la Nube: Un Tratado Técnico de Bajo Nivel

La administración moderna de datos exige dominar simultáneamente la teoría formal de las relaciones, la mecánica interna de los motores de ejecución y transaccionalidad, la extensibilidad objeto-relacional, el procesamiento documental distribuido y los controles criptográficos y de acceso en infraestructura en la nube. Esta monografía desarrolla a nivel técnico de implementación los fundamentos de los sistemas de gestión de bases de datos relacionales, objeto-relacionales y documentales, junto con la bibliografía de referencia (*SQL and Relational Theory*, *SQL Pocket Guide*, *Learning SQL*, *MySQL Cookbook* y *Automating Security in the Cloud* de O'Reilly).

---

## 1. Anatomía de los Motores de Persistencia y Evolución de Paradigmas

Un sistema de base de datos constituye un almacén de información organizada o estructurada cuyos datos mantienen relaciones o vínculos explícitos, y cuya estructura interna de almacenamiento queda determinada por el modelo de datos subyacente. Los motores se organizan según cuatro paradigmas clásicos —relacional (basado en tablas), dimensional, orientado a objetos y de grafos— a los que se suman las arquitecturas NoSQL contemporáneas documentales, de clave-valor y de almacenes de columnas anchas.

### 1.1 Arquitectura Interna de un Motor Relacional (RDBMS)

Desde la perspectiva de ejecución de bajo nivel, el procesamiento de una sentencia SQL atraviesa una tubería estrictamente estratificada antes de tocar el almacenamiento físico:

1. **Capa de Consulta (`SQL Query`)**: Recibe la sentencia declarativa en texto plano.
2. **Procesador de Lenguaje de Consultas (`Query Language Processor`)**: Compuesto por el **Parser** (analizador léxico y sintáctico) y el **Optimizer** (optimizador de consultas), encargado de validar la gramática, resolver identificadores contra el diccionario de datos y determinar el plan de ejecución más eficiente.
3. **Motor del DBMS (`DBMS Engine`)**: Integrado por el **File Manager** (gestor de archivos en disco, asignación de páginas y estructuras de índices) y el **Transaction Manager** (gestor de transacciones que garantiza propiedades ACID mediante bitácoras, confirmaciones y reversiones).
4. **Base de Datos Física (`Physical Database`)**: Representa los archivos binarios, tablas e índices persistidos en el sistema de almacenamiento.

### 1.2 Comparativa Arquitectónica entre Paradigmas de Persistencia

La elección de un motor de persistencia responde a un compromiso entre profundidad funcional, rigidez estructural y capacidad de escalamiento distribuido, tal como ilustra la curva *The Database Landscape*.

| Dimensión Técnica                    | RDBMS (MySQL / MariaDB)                                              | ORDBMS (PostgreSQL)                                                                 | NoSQL Documental (MongoDB)                                                                 |
| :------------------------------------- | :------------------------------------------------------------------- | :---------------------------------------------------------------------------------- | :----------------------------------------------------------------------------------------- |
| **Unidad de almacenamiento**     | Tabla (*Relation*) con filas (*Tuples*) de esquema fijo          | Tabla con soporte de herencia simple y múltiple (`INHERITS`)                     | Colección (*Collection*) de documentos de estructura similar a JSON de esquema flexible |
| **Identificación de registros** | Clave primaria (`PRIMARY KEY`) explícita o interna                | Clave primaria no heredable automáticamente en tablas hijas                        | Campo `_id` con identificador único `ObjectId` generado automáticamente              |
| **Extensibilidad de tipos**      | Tipos primitivos estándar (numéricos, cadenas, fechas, BLOB)       | Tipos compuestos (`CREATE TYPE`) y dominios con restricciones (`CREATE DOMAIN`) | Pares clave-valor flexibles, subdocumentos anidados y arreglos                             |
| **Relaciones y uniones**         | Claves foráneas (`FOREIGN KEY`) y operaciones `JOIN`            | Claves foráneas y `JOIN` relacional más funciones polimórficas                 | Embebido (*Embedding*), enlazado (*Linking*) y etapa `$lookup`                       |
| **Modelo de escalabilidad**      | Escalamiento vertical tradicional                                    | Escalamiento vertical y soporte nativo de vistas materializadas                     | Escalamiento horizontal nativo mediante clústeres y particionamiento                      |
| **Control transaccional**        | Transacciones ACID (`START TRANSACTION`, `COMMIT`, `ROLLBACK`) | Transacciones ACID completas y control de acceso vía `pg_hba.conf`               | Alta disponibilidad distribuida y control de acceso activable por configuración           |

Esta transición entre paradigmas muestra que los RDBMS maximizan la profundidad funcional y la integridad referencial declarativa, mientras que las bases NoSQL priorizan la escalabilidad horizontal sobre hardware distribuido y la iteración rápida sobre datos semiestructurados o no estructurados. En el siguiente capítulo se diseccionan los fundamentos formales del modelo relacional que sustentan la primera columna de esta arquitectura.

---

## 2. Fundamentos Formales del Modelo Relacional, Modelado DER y SQL Básico

### 2.1 Estructura Matemática de la Relación Base $R$

En la teoría relacional, una tabla física representa una **relación base** $R$ (*Relation variable*). Formalmente, $R$ se descompone en dos partes estructurales:

* **Cabecera (*Heading*)**: Conjunto no ordenado de atributos (columnas) $A_1, \dots, A_n$, cada uno ligado a un dominio de valores válido.
* **Cuerpo (*Body*)**: Conjunto no ordenado de tuplas (filas) compuestas por valores pertenecientes a los dominios correspondientes. Al tratarse de conjuntos matemáticos, ni los atributos ni las tuplas poseen un orden intrínseco garantizado sin una cláusula explícita de ordenamiento.

### 2.2 Taxonomía Formal de Claves e Integridad Referencial

La identificación unívoca y la vinculación cruzada entre relaciones descansan en cinco categorías de claves:

* **Clave candidata**: Columna o conjunto de columnas capaz de identificar de forma única cualquier tupla de la tabla sin recurrir a datos externos. Una relación puede poseer múltiples claves candidatas.
* **Clave primaria (`PK`, `PRIMARY KEY`)**: Única clave candidata seleccionada para identificar de manera unívoca cada tupla de la relación. Debe cumplir estrictamente con unicidad y no nulidad (`NOT NULL UNIQUE`). Si no se define explícitamente, ciertos DBMS generan internamente una clave primaria entera autoincremental, aunque su conveniencia depende del diseño.
* **Clave compuesta**: Clave primaria conformada por dos o más columnas, habitual en tablas asociativas de relaciones muchos a muchos.
* **Clave foránea (`FK`, `FOREIGN KEY`)**: Atributo o conjunto de atributos que referencia a una clave única (generalmente la `PK`) de otra tabla. No requiere unicidad en la tabla de origen, pero garantiza la integridad referencial respecto a la tabla referenciada.
* **Clave de índice**: Estructura de datos auxiliar construida sobre una o más columnas para acelerar la recuperación aleatoria y el acceso ordenado sin ejecutar recorridos completos sobre todas las tuplas.

### 2.3 Transformación del Modelo Entidad-Relación (DER) a Esquema Físico

El pasaje de un Diagrama Entidad-Relación (DER) a tablas relacionales sigue reglas determinísticas según la cardinalidad:

1. **Relaciones 1 a 1**: Cada entidad se transforma en una tabla; la clave primaria de una pasa como clave foránea a la otra.
2. **Relaciones 1 a N**: Cada entidad se convierte en tabla; se propaga la clave primaria de la entidad de cardinalidad `1` hacia la tabla de cardinalidad `N` como clave foránea (`NOT NULL` si la participación es obligatoria).
3. **Relaciones N a M**: Tanto las entidades como la relación se materializan en tablas independientes, conformándose la clave primaria de la tabla intermedia mediante las claves primarias de ambas entidades participantes.

El diseño de una plataforma de catálogo musical ejemplifica estas reglas en código DDL ejecutable: relaciones 1:N obligatorias (`album.id_artist` hacia `artist.id`, y `song.id_album` hacia `album.id`), relaciones N:M con clave primaria compuesta (`user_has_playlist`, `playlist_has_song`, `user_likes_artist`, `user_likes_album`, `user_likes_song`) y una relación N:M recursiva sobre la misma entidad (`user_friend_of_user` con `id_user_1` e `id_user_2` referenciando ambos a `user(id)`):

```sql
CREATE TABLE album (
	id INT,
	title VARCHAR(255),
	released_year INT,
	id_artist INT NOT NULL,
	CONSTRAINT pk_album PRIMARY KEY(id),
	CONSTRAINT fk_album_artist FOREIGN KEY(id_artist) REFERENCES artist(id)
);

CREATE TABLE user_friend_of_user (
	id_user_1 INT,
	id_user_2 INT,
	CONSTRAINT pk_user_friend_of_user PRIMARY KEY(id_user_1, id_user_2),
	CONSTRAINT fk_user_friend_of_user1 FOREIGN KEY(id_user_1) REFERENCES user(id),
	CONSTRAINT fk_user_friend_of_user2 FOREIGN KEY(id_user_2) REFERENCES user(id)
);
```

### 2.4 Sub-lenguajes SQL, Tipos de Datos y Semántica DML/DQL

El estándar SQL, basado en el álgebra relacional y de naturaleza *case-insensitive*, se divide en cinco sub-lenguajes operativos:

| Sub-lenguaje                                     | Propósito Técnico                                     | Sentencias Representativas                                                  |
| :----------------------------------------------- | :------------------------------------------------------ | :-------------------------------------------------------------------------- |
| **DDL** (*Data Definition Language*)     | Definición y modificación estructural de objetos      | `CREATE TABLE`, `ALTER TABLE`, `DROP TABLE`, `TRUNCATE`, `RENAME` |
| **DML** (*Data Manipulation Language*)   | Inserción, modificación y borrado de tuplas           | `INSERT`, `UPDATE`, `DELETE`                                          |
| **DQL** (*Data Query Language*)          | Recuperación y combinación de conjuntos de resultados | `SELECT`, `JOIN`                                                        |
| **DCL** (*Data Control Language*)        | Administración de privilegios y control de acceso      | `GRANT`, `REVOKE`                                                       |
| **TCL** (*Transaction Control Language*) | Demarcación y atomicidad de unidades de trabajo        | `COMMIT`, `ROLLBACK`                                                    |

A nivel de almacenamiento de tipos de datos, se distinguen:

* **Numéricos exactos vs. aproximados**: Los exactos (`INT`, `DECIMAL` con precisión y escala) preservan representación exacta; los aproximados (`FLOAT`, `DOUBLE`, `REAL`) operan en coma flotante.
* **Temporales**: `DATE` (`yyyy-mm-dd`) y `DATETIME` (`yyyy-mm-dd hh-mm-ss`).
* **Cadenas y binarios**: `CHAR(n)` asigna longitud fija; `VARCHAR(n)` asigna longitud variable hasta el máximo `n`; `TEXT` y `BLOB` almacenan cuerpos extensos de texto o datos binarios.

En manipulación de datos destacan dos detalles críticos de bajo nivel: primero, omitir la cláusula `WHERE` en `UPDATE` o `DELETE` afecta la totalidad de las tuplas de la tabla; segundo, para vaciar por completo una tabla es preferible emplear `TRUNCATE` (operación DDL) en lugar de un `DELETE` sin `WHERE`. Asimismo, en consultas relacionales, `INNER JOIN` evalúa la intersección de columnas emparejadas (típicamente `PK = FK`), descartando cualquier fila sin coincidencia en ambas relaciones.

---

## 3. Programación Avanzada en Motores Relacionales (MySQL / InnoDB)

### 3.1 Restricciones de Integridad y Anatomía de un Dump de Producción

Más allá de `PRIMARY KEY` y `FOREIGN KEY`, el DDL avanzado permite imponer restricciones de dominio y unicidad compuesta mediante `UNIQUE(col1, col2)` y predicados de validación por fila con `CHECK`, tanto en la creación de la tabla como mediante `ALTER TABLE mi_tabla ADD CONSTRAINT es_adulto CHECK(edad >= 18)`.

El análisis de un volcado generado por `mysqldump` para una base de datos corporativa de gestión de personal en el motor **InnoDB** revela las técnicas de bajo nivel empleadas para restaurar grandes volúmenes de datos de forma consistente y veloz:

* **Comentarios condicionales específicos de versión**: Sintaxis como `/*!32312 IF NOT EXISTS*/` o `/*!40100 DEFAULT CHARACTER SET utf8 */` asegura portabilidad entre versiones de MySQL sin romper parsers estándar.
* **Preservación de variables de sesión**: Se resguarda y restaura `@@character_set_client` antes y después de cada `CREATE TABLE` para evitar corrupción de codificación `utf8`.
* **Bloqueo e inhibición de índices durante carga masiva**: Antes de ejecutar los `INSERT` masivos, el volcado emite `LOCK TABLES salaries WRITE;` seguido de `/*!40000 ALTER TABLE salaries DISABLE KEYS */;`, evitando el recálculo incremental de índices por cada tupla insertada.
* **Modelado de vigencia temporal**: Las tablas históricas como `salaries` registran intervalos cerrados mediante pares `(from_date, to_date)`, utilizando la fecha centinela `'9999-01-01'` para identificar el registro vigente actual.

### 3.2 Vistas, Vistas Materializadas y Stored Procedures

Una **vista** (`CREATE VIEW`) es una *stored query* o tabla virtual cuya definición almacenada contiene únicamente la consulta `SELECT` subyacente, nunca una copia de los datos. En consecuencia, al ejecutar `DROP VIEW` no se elimina ningún registro de las tablas base, y si se elimina una columna referenciada en la tabla base, la vista deja de funcionar. Sus cuatro funciones arquitectónicas son: privacidad de información (proyección filtrada), optimización lógica de consultas complejas recurrentes, provisión de entornos de prueba seguros mediante `GRANT` y ahorro de almacenamiento.

En contraste con las vistas estándar, las **vistas materializadas** persisten físicamente el resultado precalculado. Mientras PostgreSQL posee soporte nativo (y DB2 las denomina *materialized query tables*, y SQL Server *vistas indexadas*), MySQL/MariaDB carece de soporte nativo y requiere emulación mediante permisos, triggers y stored procedures.

La distinción operativa entre vistas y procedimientos almacenados es taxativa: las vistas no aceptan parámetros y se destinan a lectura y *reporting*; los **Stored Procedures** sí son parametrizables (`IN`, `OUT`) y se utilizan para encapsular lógica de escritura (`INSERT`, `UPDATE`, `DELETE`) o cómputos parametrizados. La redefinición dinámica de vistas se realiza con `CREATE OR REPLACE VIEW v_catalogo`, mientras que la definición de procedimientos como `sp_contar_canciones` requiere cambiar el delimitador del cliente (`DELIMITER //`) para que el punto y coma interno no aborte la definición:

```sql
DELIMITER //
CREATE PROCEDURE sp_contar_canciones(IN p_id_album INT, OUT p_cantidad INT)
BEGIN
    SELECT COUNT(*) INTO p_cantidad
    FROM song
    WHERE id_album = p_id_album;
END//
DELIMITER ;

CALL sp_contar_canciones(7, @cant);
SELECT @cant;
```

### 3.3 Triggers, Pseudoregistros `OLD`/`NEW` y Flujo de Ejecución

Un **trigger** o disparador es un objeto asociado a una tabla que se ejecuta automáticamente ante eventos DML (`INSERT`, `UPDATE`, `DELETE`) en momento `BEFORE` o `AFTER` por cada fila afectada (`FOR EACH ROW`). Nunca se invoca manualmente con `CALL`.

El acceso al estado de la tupla se realiza mediante los pseudoregistros `OLD` y `NEW`:

* En `BEFORE INSERT`, el trigger puede interceptar y mutar los valores entrantes antes de la escritura física en disco, como ocurre al forzar un contador inicial con `SET NEW.num_times_played = 0;` (donde al insertar una fila con un valor arbitrario de reproducciones, el registro persiste en 0).
* En `AFTER UPDATE`, coexisten `OLD` (estado previo) y `NEW` (estado posterior), permitiendo auditar deltas exactos: `VALUES (NEW.id, OLD.num_times_played, NEW.num_times_played, CURDATE())`.
* En `AFTER DELETE`, únicamente existe `OLD` para leer la fila eliminada (nunca `NEW`).

Una práctica recomendada de arquitectura consiste en desacoplar la lógica haciendo que los triggers invoquen directamente a *stored procedures*, facilitando la reutilización y replicación de la lógica de negocio. De este modo, disparadores como `tr_user_insert` y `tr_playlist_song_delete` delegan la auditoría en un procedimiento centralizado `sp_registrar_log`:

```sql
DELIMITER //
CREATE PROCEDURE sp_registrar_log(IN p_tabla VARCHAR(50), IN p_id INT, IN p_accion VARCHAR(10))
BEGIN
    INSERT INTO logs(tabla, id_registro, accion, fecha)
    VALUES (p_tabla, p_id, p_accion, CURDATE());
END//

CREATE TRIGGER tr_user_insert AFTER INSERT
ON user
FOR EACH ROW
BEGIN
    CALL sp_registrar_log('user', NEW.id, 'INSERT');
END//
DELIMITER ;
```

La inspección y remoción de disparadores se efectúa mediante `SHOW TRIGGERS;` y `DROP TRIGGER <nombre>;`.

### 3.4 Control de Acceso (DCL), Roles, Transacciones ACID y Backups

En MySQL, las identidades se definen mediante el par `'usuario'@'host'` (admitiendo comodines como `'%.%.%.%'`), consultables en `mysql.user` o mediante `SELECT CURRENT_USER();`. Los privilegios (`SELECT`, `INSERT`, `UPDATE`, `DELETE`, `INDEX`, `CREATE`, `ALTER`, `DROP`, `EXECUTE`, `ALL` —que excluye `GRANT OPTION`— y `USAGE` —que equivale a ausencia de privilegios—) se asignan granularmente por objeto o incluso por columna:

```sql
GRANT SELECT, INSERT, UPDATE, DELETE
ON mi_bd.mi_tabla (col_1, col_2)
TO 'user_2'@'localhost';
```

Para cuentas endurecidas, `ALTER USER` permite bloquear cuentas (`ACCOUNT LOCK`), imponer cuotas horarias (`MAX_QUERIES_PER_HOUR`, `MAX_UPDATES_PER_HOUR`) y forzar rotación de contraseñas (`PASSWORD EXPIRE INTERVAL 60 DAY`). Cuando los permisos se repiten entre perfiles, se encapsulan en roles (`CREATE ROLE`, `GRANT <rol> TO <usuario>`), los cuales permanecen inactivos al iniciar sesión hasta que se habilitan explícitamente mediante `SET DEFAULT ROLE [rol | ALL | NONE] TO 'usuario'@'host';` y se verifican con `SELECT CURRENT_ROLE();`.

En el plano transaccional (TCL), MySQL opera por defecto con `autocommit = 1`, confirmando cada sentencia DML de forma irreversible. Para garantizar atomicidad ACID en operaciones compuestas (como crear una entidad y asociarla simultáneamente a sus registros dependientes), se deshabilita temporalmente mediante `SET autocommit = 0;` o se delimita explícitamente con `START TRANSACTION; ... COMMIT;` (o `ROLLBACK;` ante fallos). Finalmente, la persistencia física externa se gestiona con `mysqldump` (por tablas, bases de datos específicas, `--all-databases` o tabla `mysql.user`) y se restaura vía redirección estándar `mysql mi_bd < backup.sql` o `mysqlimport`.

---

## 4. Bases de Datos Objeto-Relacionales (ORDBMS): Internals de PostgreSQL

Un ORDBMS extiende el modelo relacional incorporando directamente objetos, clases y herencia en el esquema y en el lenguaje de consulta. PostgreSQL implementa esta convergencia mediante tres pilares: abstracción y encapsulamiento (vía vistas y permisos), herencia de tablas y funciones/tipos definidos por el usuario.

### 4.1 Control de Bajo Nivel mediante Archivos de Configuración

El comportamiento del servidor PostgreSQL se gobierna a través de tres ficheros de configuración cuyas rutas en tiempo de ejecución se inspeccionan con `SHOW config_file;`, `SHOW hba_file;` y `SHOW ident_file;`:

1. **`postgresql.conf`**: Controla parámetros globales del motor (conexiones máximas, asignación de memoria, caché, entre otros).
2. **`pg_hba.conf`**: Define reglas de acceso por tipo de conexión (`local`, `host`), base de datos, usuario, dirección IP y método de autenticación (`trust` sin contraseña, `reject`, `md5` con contraseña cifrada, `ident`).
3. **`pg_ident.conf`**: Mapea identidades de usuarios del sistema operativo cliente hacia roles de PostgreSQL cuando se utiliza el método `ident`.

Los cambios en estos archivos se recargan en caliente sin reiniciar el servicio mediante `SELECT pg_reload_conf();` desde SQL o `pg_ctl –D /usr/local/var/postgres reload` desde la línea de comandos. La gestión de usuarios y roles en `psql` utiliza `\du` para listar, `CREATE USER`, `\password`, `ALTER USER ... WITH PASSWORD`, `GRANT`/`REVOKE` y `ALTER ... WITH <ROLE>`.

### 4.2 Herencia de Tablas (`INHERITS`), `ONLY` y `CASCADE`

A diferencia de Oracle, DB2 o Informix (limitados a herencia simple), PostgreSQL soporta **herencia múltiple** de tablas mediante la cláusula `INHERITS`:

```sql
CREATE TABLE profesor (
    materia text NOT NULL
) INHERITS (persona);
```

A nivel interno, la herencia en PostgreSQL presenta una asimetría crítica que todo administrador debe considerar para evitar fallos de integridad:

| Elemento de Esquema o Dato                    | ¿Se hereda en la tabla hija? | Implicación Operativa                                                                  |
| :-------------------------------------------- | :---------------------------- | :-------------------------------------------------------------------------------------- |
| Definición de columnas y valores `DEFAULT` | **Sí**                 | La tabla hija incorpora los atributos estructurales del padre                           |
| Restricciones `CHECK`                       | **Sí**                 | Se propagan las validaciones de dominio por fila                                        |
| Funciones de tabla                            | **Sí**                 | Permiten polimorfismo sobre la jerarquía                                               |
| Datos (tuplas)                                | **No**                  | Las filas insertadas en la hija no se copian a la tabla padre                           |
| Índices, `PRIMARY KEY` y `FOREIGN KEY`   | **No**                  | Deben declararse explícitamente en cada tabla hija; no hay unicidad global automática |
| Reglas y Triggers                             | **No**                  | No se disparan automáticamente en las tablas hijas                                     |

Aunque no existe herencia física de datos, una consulta `SELECT` sobre la tabla padre (`persona`) accede también a las columnas compartidas de todas sus tablas hijas (`profesor`). Para restringir la lectura exclusivamente a las tuplas "puras" de la tabla padre debe emplearse el modificador `ONLY` (por ejemplo, `FROM ONLY persona`). Asimismo, eliminar una tabla hija retira sus datos de la vista del padre, mientras que `DROP TABLE persona CASCADE;` destruye también las tablas hijas dependientes.

### 4.3 Funciones vs. Stored Procedures, Polimorfismo y Extensibilidad de Tipos

En PostgreSQL existen tres diferencias estructurales entre Funciones y Stored Procedures:

1. Las **Funciones** deben devolver obligatoriamente un valor; en los Stored Procedures es opcional.
2. Las **Funciones** aceptan únicamente parámetros de entrada; los Stored Procedures admiten parámetros de entrada y salida.
3. Las **Funciones** pueden invocarse desde Stored Procedures, pero los Stored Procedures no pueden invocarse desde Funciones.

Las funciones se heredan y soportan **polimorfismo**, permitiendo emular *getters/setters* orientados a objetos mediante la recepción del registro completo de la tabla como argumento (`$1.id`), listables con `\df`:

```sql
CREATE OR REPLACE FUNCTION get_nombres(profesor)
RETURNS text
LANGUAGE SQL AS $$
    SELECT CONCAT(primer_nombre, 'y', segundo_nombre)
    FROM persona
    WHERE id = $1.id;
$$;
```

Para abstraer reglas repetitivas y estructuras complejas, PostgreSQL ofrece dos mecanismos de tipado fuerte:

* **Dominios (`CREATE DOMAIN`)**: Crean un tipo de dato escalar con restricciones `CHECK` embebidas (por ejemplo, `CREATE DOMAIN positive_int AS integer CHECK (VALUE > 0);`), inspeccionables con `\dD` y eliminables con `DROP DOMAIN`.
* **Tipos compuestos (`CREATE TYPE`)**: Declaran estructuras de múltiples atributos reutilizables como columnas en tablas (`CREATE TYPE coordenada AS (x integer, y integer);`), aunque a diferencia de `CREATE TABLE` no admiten restricciones internas.

---

## 5. Bases de Datos NoSQL y Documentales: Arquitectura de MongoDB

### 5.1 Paradigma NoSQL, Escalabilidad y Mapeo SQL ↔ MongoDB

Las bases de datos NoSQL (*Non SQL*, *Non relational*, *Not Only SQL*) surgen para gestionar grandes volúmenes de datos semiestructurados y no estructurados mediante esquemas flexibles y APIs optimizadas para patrones de acceso específicos. Frente al escalamiento vertical tradicional (añadir hardware más potente y costoso a un único nodo), MongoDB (*humongous*) está diseñado en su núcleo como un sistema distribuido orientado a documentos con alta disponibilidad, particionamiento y escalabilidad horizontal sobre clústeres de hardware. A partir de MongoDB 3.0, las mejoras de almacenamiento y ejecución reportaron incrementos de rendimiento de 7x a 10x con una reducción de almacenamiento del 50% al 80%, respaldados por drivers oficiales (*Factory*: Java, .NET, PHP, Ruby, C++, JavaScript, C, Perl, Scala, Python y Node.js) y comunitarios (Erlang, Haskell, R, MATLAB, Clojure, entre otros).

La correspondencia estructural y sintáctica entre un RDBMS y MongoDB es directa:

| Concepto RDBMS | Equivalente en MongoDB            | Sintaxis de Consulta SQL                                | Equivalente en MongoDB Shell                                |
| :------------- | :-------------------------------- | :------------------------------------------------------ | :---------------------------------------------------------- |
| Database       | Database                          | `SELECT id, user_id, status FROM people`              | `db.people.find({}, { user_id: 1, status: 1 })`           |
| Table          | Collection                        | `SELECT user_id, status FROM people`                  | `db.people.find({}, { user_id: 1, status: 1, _id: 0 })`   |
| Index          | Index                             | `SELECT * FROM people WHERE status != "A"`            | `db.people.find({ status: { $ne: "A" } })`                |
| Row            | Document                          | `SELECT * FROM people WHERE status = "A" OR age = 50` | `db.people.find({ $or: [{ status: "A" }, { age: 50 }] })` |
| Column         | Field                             | `SELECT * FROM people WHERE age > 25 AND age <= 50`   | `db.people.find({ age: { $gt: 25, $lte: 50 } })`          |
| Join           | Embedding / Linking / `$lookup` | `SELECT * FROM people WHERE user_id LIKE "%bc%"`      | `db.people.find({ user_id: /bc/ })`                       |

### 5.2 Modelo Documental, `ObjectId` e Ingesta Masiva

En MongoDB, los datos son el esquema: cada documento es una estructura de pares clave-valor similar a JSON que puede variar su estructura respecto a otros documentos de la misma colección y mapearse directamente a objetos de aplicación. Cada documento recibe automáticamente una clave primaria única denominada `_id` de tipo `ObjectId`.

El servidor se inicia especificando puerto y directorio de datos (`mongod --port 27017 --dbpath /data`) y se opera mediante el cliente `mongo --host 10.10.8.1 --port 27017` o herramientas gráficas como Robo 3T y MongoDB Compass. La ingesta masiva desde fuentes externas estructuradas (JSON o CSV con cabecera) se ejecuta mediante `mongoimport`:

```bash
mongoimport --file datos.json --type json --db ejemplos --collection Alumnos
mongoimport --file catalogo.csv --type csv --headerline --db ejemplos --collection Peliculas
```

### 5.3 Operaciones CRUD, Cursores, Operadores y Consultas Anidadas

Las operaciones básicas siguen la forma `db.<collection>.<method>(<filter>, <options>)` e incluyen `insertOne()`, `insertMany()`, `find()`, `updateOne()`, `updateMany()`, `replaceOne()`, `deleteOne()` y `deleteMany()` (junto a `insert()`, `update()` y `remove()` en la sintaxis clásica). El método `find()` retorna un cursor sobre el cual pueden encadenarse modificadores de paginación y ordenamiento: `.limit(n)`, `.skip(m)`, `.sort({ campo: 1 | -1 })` y `.count()`.

Para filtrado avanzado, MongoDB provee operadores de comparación (`$gt`, `$lt`, `$lte`, `$ne`, `$in`), lógicos (`$and`, `$or`, o AND implícito separando campos por coma), de existencia (`$exists: 0`), expresiones regulares (`/^star/i` o `{ $regex: /^star/i }`) y extracción de valores únicos (`distinct("scores.type", { _id: { $gt: 5, $lt: 10 }})`). Sobre colecciones de registros cinematográficos con campos numéricos de presupuesto y recaudación, estas primitivas permiten combinar filtros booleanos, paginación y ordenamiento compuesto:

```javascript
db.Peliculas.find({
	nombre: "Star Wars",
	$or: [
		{ presupuesto: { $gt: 1000000 } },
		{ recaudacion: { $gt: 500000 } }
	]
})

db.Peliculas.find({ presupuesto: 1000000 }, {}).limit(10).sort({ presupuesto: 1, nombre: 1 })
```

Un punto crítico de bajo nivel reside en la diferencia semántica al consultar **arreglos de subdocumentos** (como un arreglo `scores` embebido en documentos de alumnos):

* **Dot-notation sin `$elemMatch`**: `db.Alumnos.find({ "scores.type": "quiz", "scores.score": { $gt: 90 } })` verifica cada condición por separado sobre *cualquier* elemento del arreglo. Si un elemento tiene `type: "quiz"` (con nota 50) y *otro* elemento distinto tiene `score: 95` (de tipo `"exam"`), el documento coincide erróneamente.
* **Operador `$elemMatch`**: Exige que **un mismo elemento** dentro del arreglo satisfaga simultáneamente todas las condiciones:

```javascript
db.Alumnos.find({
    scores: { $elemMatch: { type: "quiz", score: { $gt: 90 } } }
})
```

### 5.4 Aggregation Pipeline

El framework de agregación (`db.<collection>.aggregate([...])`) procesa documentos secuencialmente a través de etapas (*stages*), donde el orden de ejecución impacta directamente en la semántica y el rendimiento (filtrar con `$match` antes de proyectar con `$project` reduce el volumen de datos procesados):

* **`$match`**: Filtra documentos equivalentes a `WHERE`.
* **`$project`**: Selecciona, excluye (`_id: 0`) o computa nuevos campos (por ejemplo, `fullname: { $concat: ['$name', ' ', '$lastname'] }`).
* **`$unwind`**: Descompone un campo de arreglo (como `"$scores"`), generando un documento independiente por cada elemento del arreglo.
* **`$group`**: Agrupa documentos por una clave `_id` (o `_id: null` para consolidar toda la colección en un único grupo) y aplica acumuladores como `$avg` y `$sum`.
* **`$sort`**: Ordena el flujo resultante ascendente (`1`) o descendente (`-1`).

```javascript
db.Alumnos.aggregate([
  { $match: { lastname: "Mcconnell" } },
  { $unwind: "$scores" },
  { $group: {
     _id: "$_id",
     cantidad: { $sum: 1 },
     promedio: { $avg: "$scores.score" }
  }},
  { $sort: { _id: 1 } }
])
```

### 5.5 Seguridad y Control de Acceso en MongoDB

En su instalación base, MongoDB **no incluye usuarios ni control de acceso habilitado**. Para endurecer el motor, es obligatorio conmutar a la base `admin`, crear usuarios con roles específicos (`read`, `userAdminAnyDatabase`, `root`) mediante `db.createUser(...)` o `db.updateUser(...)`, y reiniciar el demonio forzando autenticación:

```bash
mongod --auth --port 27017 --dbpath data
mongo -u "user" -p "1234" --authenticationDatabase "admin"
```

---

## 6. Ingeniería de Datos en Dominios de Alta Complejidad Temporal y Normativa

El diseño de bases de datos para sistemas empresariales con fuerte regulación y reglas cambiantes —como una entidad de medicina prepaga— exige combinar modelado relacional extensible, trazabilidad temporal histórica, lógica reactiva en motor y tuberías de ingestión resilientes.

### 6.1 Modelado Entidad-Relación y Trazabilidad Histórica Temporal

El desafío central de estos dominios reside en que **planes, valores de prácticas, convenios con prestadores y la composición de los asociados evolucionan con el tiempo**, por lo que el esquema debe permitir reconstruir con exactitud la situación vigente en cualquier fecha histórica sin pérdida de información:

* **Asociados y Modalidades de Incorporación**: Se requiere una entidad `Asociado` desacoplada de su forma de ingreso (individual, grupo familiar a cargo de un titular, empleado por convenio empresarial, socio absorbido de otra prepaga u otras futuras modalidades), modelando la pertenencia a grupos familiares mediante una entidad asociativa temporal con intervalos de vigencia `(fecha_desde, fecha_hasta)` y rol/vínculo dentro del grupo.
* **Prestadores**: Entidad generalizada o tipificada que abarca médicos particulares, clínicas, sanatorios, asociaciones médicas, enfermeros, prestadores no médicos (gimnasios, kinesiólogos, cuidadores) y empresas prestadoras por convenio en el exterior para cobertura en viajes, manteniendo historiales de vigencia de convenios y aranceles.
* **Prácticas Nomencladas y No Nomencladas**: El diseño debe abstraer la categoría de práctica para incorporar nuevos tipos en el futuro sin alterar el esquema DDL, diferenciando prácticas incluidas en un nomenclador (con historial de valores) de prácticas no nomencladas que exigen flujo de autorización explícito.
* **Coberturas**: Tabla parametrizada por plan, tipo de práctica, modalidad de otorgamiento (autorización previa, reintegro, automática o futuras modalidades) y porcentaje de cobertura (total o parcial), versionada por rangos de fechas.

### 6.2 Reglas de Auditoría, Estado Civil y Reglas Etarias mediante Triggers

La integridad normativa del negocio se implementa mediante lógica reactiva en base de datos a través de triggers y reglas de auditoría:

* **Auditoría de Prácticas**: Comprende el control de unicidad anatómica/clínica irreversible (impedir segunda apendicectomía sobre el mismo asociado, permitiendo múltiples trasplantes), verificación de incompatibilidad biológica/sexo-edad, detección de duplicidad temporal de prácticas idénticas en ventanas cortas, control de topes anuales/mensuales por plan y validación de coherencia entre especialidad del prestador y práctica solicitada.
* **Problemáticas de Estado Civil y Grupo Familiar**: Matrimonio, divorcio, viudez, uniones convivenciales e hijos que emancipan su propia familia generan transiciones de titularidad, exclusión de cónyuges o escisión de grupos. Los triggers correspondientes deben distinguir entre **rechazo inmediato** (por ejemplo, intentar dar de alta un segundo cónyuge vigente simultáneamente en el mismo grupo) y **registro para auditoría** (por ejemplo, cambio de estado civil a viudez que dispara revisión de continuidad de plan familiar o traspaso de titularidad al cónyuge supérstite).
* **Reglas por Edad**: La cobertura depende dinámicamente de la edad cronológica (pérdida de cobertura de hijos al cumplir 18 años salvo acreditación de alumno regular, topes para familiares dependientes, transición a planes de asociados jubilados). Los triggers ante solicitudes de prácticas o renovaciones deben poder: **rechazar** si la edad supera el límite sin certificado vigente, dejar en estado **pendiente** si falta documentación acreditante (por ejemplo, constancia de alumno regular), o **registrar para auditoría** si ocurre en períodos de gracia o transición.

### 6.3 Prácticas con Requisitos Previos sin Historial Local

Cuando una práctica (por ejemplo, cirugía oncológica) exige una práctica previa (biopsia), la ausencia del requisito en la base local puede deberse a estudios realizados fuera de la prepaga, previos a la afiliación o situaciones de urgencia médica. El modelo debe evitar un bloqueo rígido basado únicamente en la tabla local de prestaciones realizadas, incorporando una entidad o atributo de **excepción/acreditación externa** (registro de antecedente externo validado por auditoría médica o código de urgencia) que satisfaga la precondición referencial sin corromper la trazabilidad.

### 6.4 Selección de Clave Primaria: Análisis de Inmutabilidad frente a Identificadores Naturales

La elección de la clave primaria en entidades de personas y grupos familiares requiere evaluar rigurosamente la inmutabilidad y universalidad frente a identificadores del dominio como el DNI o el número de orden familiar (`00` titular, `01` cónyuge, `02+` hijos):

* **Inviabilidad del DNI como PK**: El DNI no es inmutable ni universal (existen asociados extranjeros con pasaporte, recién nacidos en trámite sin DNI asignado, errores registrales o cambios de documento, además de potenciales colisiones históricas o duplicidades). Debe modelarse como atributo único opcional/compuesto `(tipo_doc, nro_doc)`, utilizando una **clave subrogada entera autoincremental** (`id_asociado`) como `PRIMARY KEY` inmutable.
* **Inviabilidad del número de orden (`00`, `01`, `02+`) como PK**: Codifica semántica de negocio y posición familiar dentro de la clave primaria. Ante un divorcio, fallecimiento del titular (`00`), nuevo matrimonio o emancipación de un hijo (`02`) que pasa a ser titular (`00`) de su propio grupo, la clave primaria mutaría, rompiendo todas las claves foráneas históricas de prácticas, autorizaciones y facturación. El rol y orden dentro del grupo pertenecen a la relación temporal `GrupoFamiliar_Asociado`, nunca a la identidad primaria de la persona.

### 6.5 Pipeline ETL de Importación de Padrones Externos

La carga periódica de padrones enviados por convenios en el exterior exige una arquitectura de *staging* (tablas temporales de carga) previa a la inserción en tablas productivas:

1. **Validaciones en carga**: Verificación de integridad de tipos, obligatoriedad de identificadores externos, normalización de países/ciudades/especialidades, detección de duplicados y validación de vigencia del convenio con la empresa emisora.
2. **Manejo de registros rechazados**: Los registros inválidos no deben abortar el lote completo ni insertarse parcialmente en producción; deben aislarse en una **tabla de cuarentena/errores de importación** con código de motivo, lote de origen y timestamp para su devolución o corrección manual, registrando además bajas lógicas (cierre de `fecha_hasta`) para prestadores que desaparecen del padrón vigente sin borrar su historial clínico pasado.

---

## 7. Seguridad Fundacional y Automatización en la Nube (O'Reilly)

La obra *Automating Security in the Cloud* traslada el gobierno y la seguridad de datos e infraestructura desde perímetros físicos estáticos hacia controles programáticos, reproducibles y auditables en entornos *cloud*.

### 7.1 Línea Base Consensuada: CIS AWS Foundation Benchmark

Toda implementación en la nube —regulada o no— requiere una fundación segura basada en estándares consensuados por practicantes. El **CIS AWS Foundation Benchmark** provee configuraciones probadas y agnósticas a la arquitectura que cubren AWS Identity and Access Management (IAM), AWS Config, AWS CloudTrail, AWS CloudWatch, AWS Simple Notification Service (SNS), AWS Simple Storage Service (S3) y AWS VPC (Default), eliminando la improvisación y habilitando la evaluación continua automatizada.

### 7.2 IAM, Principio de Mínimo Privilegio, Roles STS y Segregación de Funciones

Trasladar cargas de trabajo reguladas (sujetas a marcos como **Sarbanes-Oxley**, **Gramm-Leach-Bliley Act** o **HIPAA**) o heredar malas prácticas *on-premise* (como dominios Windows NT sin mínimo privilegio o auditorías deficientes) hacia la nube —incluso mediante identidad federada o *Single Sign-On* (SSO)— multiplica el riesgo porque **cada recurso en la nube es potencialmente un punto de acceso (*endpoint*) alcanzable**. El **Principio de Mínimo Privilegio** (*Least Privilege*) exige que cada sujeto (usuario, proceso o aplicación) acceda exclusivamente a los recursos estrictamente necesarios para su función legítima, aportando tres beneficios directos: mejor estabilidad del servicio (alcance acotado de cambios), mayor seguridad (contención de vulnerabilidades) y facilidad de despliegue.

La implementación técnica según las recomendaciones del CIS Benchmark impone cuatro reglas estrictas:

* **Políticas sobre Grupos y Roles, nunca sobre Usuarios**: Por defecto, usuarios, grupos y roles carecen de todo acceso. Adjuntar políticas IAM exclusivamente a grupos y roles reduce la complejidad administrativa y evita la acumulación inadvertida de privilegios excesivos.
* **Prohibición de credenciales estáticas compartidas y uso de Roles con AWS STS**: Un rol IAM es un contenedor de permisos similar al RBAC de Unix en el que no se puede iniciar sesión directamente, sino que debe ser asumido. Al asumir un rol, el **Security Token Service (STS)** genera dinámicamente credenciales efímeras (un token, una *AWS Access Key* y una *AWS Secret Access Key*) con expiración configurable entre **15 minutos y 36 horas** (12 horas por defecto), eliminando el riesgo de credenciales grabadas en código fuente (*hard-wired*).
* **Segregación de Entornos**: Los equipos de desarrollo operan únicamente en desarrollo y pruebas; solo operaciones despliega y mantiene producción.
* **Segregación de Funciones (*Separation of Duties*, SoD)**: La cuenta *root* no debe utilizarse para administración rutinaria. Tras habilitar el registro de logs, deben crearse al menos dos roles privilegiados separados —**IAM Master** e **IAM Manager**— para administrar IAM y asignar permisos a otros servicios, impidiendo que una sola persona controle toda la cadena de fraude o error.

### 7.3 Auditoría Inmutable, Cifrado SSE-KMS, Integridad y GRC Automatizado

Habilitar el registro de auditoría debe ser la **segunda acción inmediata** al inicializar una cuenta en la nube (antes incluso de configurar los roles privilegiados). La arquitectura de monitoreo y cumplimiento de bajo nivel se articula mediante cinco controles técnicos del CIS Benchmark:

| Control Técnico                                      | Recomendación CIS | Mecanismo Interno y Propósito de Seguridad                                                                                                                                                                                                                                      |
| :---------------------------------------------------- | :----------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **AWS CloudTrail Multi-región**                | `2.1`            | Registra todas las llamadas a la API (Consola, SDKs, CLI, CloudFormation) en todas las regiones, capturando identidad del llamador, timestamp, IP origen, parámetros y respuesta.                                                                                               |
| **Protección del Bucket S3 de Logs**           | `2.3`            | La política o ACL del bucket S3 destino debe prohibir todo acceso público para evitar que un atacante identifique debilidades de configuración.                                                                                                                               |
| **Cifrado en Reposo SSE-KMS**                   | `2.7`            | Cifrado del lado del servidor mediante **AWS KMS** y claves maestras del cliente (**CMK**) protegidas en **Hardware Security Modules (HSM)**. Exige doble autorización para leer: permiso de lectura en S3 y permiso de descifrado en la política de la CMK. |
| **Validación de Integridad de Logs**           | `2.2`            | Genera archivos *digest* firmados digitalmente que permiten verificar criptográficamente que los archivos de log no fueron alterados ni eliminados tras su entrega.                                                                                                           |
| **Monitoreo en Tiempo Real (CloudWatch + SNS)** | `3.1`            | Envío de logs de CloudTrail a CloudWatch Logs con filtros métricos y alarmas ante llamadas API no autorizadas, más notificaciones vía SNS ante entregas de logs.                                                                                                           |

Complementariamente, **AWS Config** registra y evalúa continuamente las configuraciones de los recursos frente a reglas de cumplimiento. A escala empresarial, las soluciones **GRC (Governance, Risk, and Compliance)** conscientes de la nube automatizan el aprovisionamiento conforme a políticas en tiempo real, detectan violaciones de Segregación de Funciones (SoD) y monitorean cambios fraudulentos sobre identidades privilegiadas.

---

## 8. Síntesis Arquitectónica y Criterios de Selección

La integración de los modelos relacionales, objeto-relacionales, documentales y de seguridad en la nube demuestra que la arquitectura de datos no admite soluciones monolíticas. Cuando el dominio exige invariantes referenciales estrictos, trazabilidad histórica temporal auditable y atomicidad transaccional sobre múltiples entidades —como en sistemas de salud con reglas normativas complejas o catálogos multimedia con grafos sociales—, los motores relacionales (MySQL/InnoDB) y objeto-relacionales (PostgreSQL con herencia y dominios tipados) proporcionan garantías estructurales mediante restricciones `CHECK`, claves foráneas, triggers `BEFORE`/`AFTER` y control transaccional ACID.

Cuando la prioridad se desplaza hacia esquemas polimórficos, ingesta de documentos heterogéneos y escalamiento horizontal distribuido, MongoDB ofrece un modelo documental flexible con consultas sobre estructuras anidadas (`$elemMatch`) y pipelines de agregación (`$unwind`, `$group`), a costa de exigir disciplina explícita de aplicación y activación manual de autenticación (`--auth`). Finalmente, cualquier motor de datos desplegado en infraestructura moderna hereda su superficie de exposición de la capa de identidad y auditoría subyacente: sin mínimo privilegio, credenciales efímeras STS, segregación de funciones y bitácoras cifradas y firmadas en CloudTrail, la integridad lógica de la base de datos queda comprometida por la infraestructura que la aloja.

---

## 9. Bases de Datos Distribuidas (S.A.B.D.)

Las **Bases de Datos Distribuidas (BDD)** surgen de la combinación de dos tecnologías fundamentales:

* La tecnología de **bases de datos**.
* La tecnología de **redes y comunicación de datos**.

### Ventajas de la computación distribuida

Las BDD incorporan al ámbito de la gestión de datos los beneficios del procesamiento distribuido. Desde el punto de vista económico, este enfoque resulta viable por dos motivos principales:

1. Permite aprovechar mejor la capacidad de cómputo para resolver tareas complejas.
2. Facilita la gestión independiente de cada nodo en la ejecución de sus tareas locales (**autonomía**).

### Definiciones clave

* **Base de Datos Distribuida (BDD):** conjunto de múltiples bases de datos relacionadas lógicamente, repartidas en una red de computadoras y administradas por un SGBDD.
* **Sistema de Gestión de Bases de Datos Distribuido (SGBDD):** software encargado de gestionar las BDD, haciendo que la distribución física resulte transparente para el usuario.

$$\text{SISTEMA DE BDD} = \text{BDD} + \text{SGBDD}$$

### Diferentes arquitecturas de sistemas de bases de datos

#### (a) Arquitectura con "nada compartido" (*Shared-Nothing*)

Cada sistema de computador cuenta con su propia CPU, memoria y base de datos, y se interconectan a través de un conmutador.

```mermaid
flowchart TB
    subgraph C1["Sistema de computador 1"]
        CPU1["CPU"] --- DB1[("DB")]
        CPU1 --- MEM1["MEMORIA"]
    end
    subgraph C2["Sistema de computador 2"]
        CPU2["CPU"] --- DB2[("DB")]
        CPU2 --- MEM2["MEMORIA"]
    end
    subgraph Cn["Sistema de computador n"]
        CPUn["CPU"] --- DBn[("DB")]
        CPUn --- MEMn["MEMORIA"]
    end
    SW["Conmutador"]
    C1 --- SW
    C2 --- SW
    SW --- Cn
```

#### (b) Arquitectura en red con una BD centralizada en uno de los sitios

Los distintos nodos se comunican mediante una red, pero los datos residen únicamente en un sitio central.

```mermaid
flowchart TB
    DB1[("DB1")] --- SC["Sitio central (Chicago)"] --- DB2[("DB2")]
    SC --- RED(("Red de comunicaciones"))
    SF["Sitio (San Francisco)"] --- RED
    NY["Sitio (New York)"] --- RED
    LA["Sitio (Los Angeles)"] --- RED
    AT["Sitio (Atlanta)"] --- RED
```

#### Verdadera arquitectura de una Base de Datos Distribuida

Cada sitio conectado a la red dispone de su propia base de datos local, integradas lógicamente.

```mermaid
flowchart TB
    RED(("Red de comunicaciones"))
    S1["Sitio 1"] --- DB1[("DB")]
    S2["Sitio 2"] --- DB2[("DB")]
    S3["Sitio 3"] --- DB3[("DB")]
    S4["Sitio 4"] --- DB4[("DB")]
    S5["Sitio 5"] --- DB5[("DB")]

    S1 --- RED
    S2 --- RED
    S3 --- RED
    S4 --- RED
    S5 --- RED
```

### Conceptos de nodos y transacciones

Los datos deben residir físicamente en más de un sitio. Cada sede o equipo funciona como un **nodo de la red** capaz de ejecutar tanto transacciones **locales** como **globales**.

* **Esquema lógico global único:** los datos están integrados lógicamente para permitir su consulta y actualización de forma local o remota. Una sola operación puede acceder a información ubicada en múltiples sedes.

#### Tipos de transacciones

* **Locales:** solo acceden a los datos almacenados en el mismo nodo donde se inició la transacción.
* **Globales:** acceden a datos que residen en nodos diferentes al nodo origen de la transacción.

### Pasos a seguir para diseñar una BDD

1. **Diseño del esquema conceptual:** describe la base de datos integrada, abarcando todos los datos que utilizan las aplicaciones del sistema.
2. **Diseño físico:** mapea el esquema conceptual a las áreas de almacenamiento y define los métodos de acceso.
3. **Diseño de la fragmentación:** determina cómo se subdividen las relaciones globales en fragmentos horizontales, verticales o mixtos.
4. **Diseño de la asignación de fragmentos:** define la ubicación física de cada fragmento en los diferentes nodos de la red.

### Diseño de BDD — Las 12 Reglas de Date

#### 1. Autonomía local

Los sitios de un sistema distribuido deben operar con la mayor independencia posible.

* Cada nodo posee su propio DBMS.
* El DBMS local administra todos los aspectos del nodo.
* Los accesos locales utilizan exclusivamente recursos locales.
* Los nodos cooperan entre sí cuando se requiere acceso distribuido.

#### 2. No es necesario un sitio central

Todos los nodos deben tener la misma jerarquía.

* Contar con un nodo central generaría un **cuello de botella**.
* Introduciría vulnerabilidad: una falla en el sitio central detendría todo el sistema.
* Aunque el protocolo de *commit* de dos fases requiere un coordinador central, este rol solo se asume temporalmente durante la ejecución de una transacción específica.

#### 3. Operación continua

Un sistema de BDD idealmente no debería salir nunca de servicio. Para asegurar alta confiabilidad y disponibilidad se necesita:

* Soporte para copias de seguridad en línea (*backups* totales o incrementales).
* Mecanismos de recuperación rápida de la base de datos.
* Un DBMS tolerante a fallos respaldado por hardware adecuado.

#### 4. Independencia de localización

Los usuarios y aplicaciones no deben necesitar saber dónde se almacenan físicamente los datos; deben operar como si todo fuera local.

* Esto evita tener que diferenciar entre datos locales y remotos, simplificando el desarrollo de aplicaciones.
* **Punto crítico: el Diccionario de Datos (DD):**
  * Los datos se referencian mediante alias.
  * El DD almacena la relación entre los elementos, sus alias y sus ubicaciones.
  * El DDBMS debe mantener actualizado el DD incluso si los datos migran entre sitios.
  * El DD suele estar replicado en los distintos nodos y sus copias deben mantenerse sincronizadas.

#### 5. Independencia de fragmentación de datos

Los usuarios interactúan con el sistema como si las tablas no estuvieran fragmentadas, sin conocer la división física de cada colección lógica.

* La fragmentación se aplica principalmente por motivos de **rendimiento**.
* Al ubicar los datos en el sitio donde se consultan con mayor frecuencia, se maximizan las operaciones locales y se minimiza el tráfico en la red.

#### 6. Independencia de la replicación de datos

Los usuarios no deben preocuparse por si los datos tienen o no copias en otros nodos.

* **Mejor rendimiento:** las consultas se resuelven sobre copias locales sin requerir comunicación remota.
* **Mejor disponibilidad:** mientras exista al menos una copia accesible, el dato sigue disponible.
* **Desventaja:** la necesidad de propagar y sincronizar las actualizaciones en todas las réplicas.

#### 7. Procesamiento de consultas distribuidas

* El rendimiento de una consulta no debería depender del sitio desde el cual se ejecuta.
* El sistema debe contar con mecanismos de optimización enfocados especialmente en minimizar el tráfico de datos a través de la red.

#### 8. Gestión de transacciones distribuidas

El sistema requiere mecanismos robustos para el control de concurrencia y la recuperación ante fallos en entornos distribuidos:

* Garantizar la **atomicidad** de las transacciones.
* Control de recuperación de la información.
* Control de concurrencia.
* Uso de protocolos de confirmación como el de **dos fases** o **tres fases**.

#### 9. Independencia de hardware

El mismo DBMS debe poder ejecutarse sobre distintas plataformas de hardware.

#### 10. Independencia del Sistema Operativo

El mismo DBMS debe ser capaz de operar en nodos con diferentes sistemas operativos.

#### 11. Independencia de red

El sistema distribuido debe funcionar correctamente sobre diversas redes de comunicación.

#### 12. Independencia del DBMS (Bases de datos federadas)

Debe admitirse la heterogeneidad: diferentes nodos pueden emplear distintos SGBD (e incluso distintos modelos de datos), siempre que compartan una interfaz común.

### Ventajas, complejidad e inconvenientes de las BDD

#### 1. Gestión de datos distribuidos con diferentes niveles de transparencia

* **Transparencia de distribución:** oculta al usuario los detalles de ubicación y almacenamiento físico de las tablas en el sistema.
* **Transparencia de red:** libera al usuario de conocer los aspectos operativos de la red.
  * *Transparencia de localización:* permite lanzar tareas desde cualquier nodo.
  * *Transparencia de nombres:* permite referenciar cualquier objeto por su nombre desde cualquier ubicación sin ambigüedades.

* **Transparencia de replicación:** permite almacenar copias de datos en varios nodos para elevar la disponibilidad, fiabilidad y rendimiento, ocultando al usuario la existencia de dichas réplicas.
* **Transparencia de fragmentación:** transforma automáticamente una consulta global en múltiples subconsultas sobre los fragmentos sin que el usuario lo perciba.
  * **Fragmentación horizontal:** divide una relación en subconjuntos de filas (tuplas).
  * **Fragmentación vertical:** divide una relación en subrelaciones definidas por subconjuntos de columnas (atributos).

#### 2. Incremento de la fiabilidad y disponibilidad

* **Fiabilidad:** probabilidad de que el sistema se mantenga operativo (sin caídas) la mayor parte del tiempo.
* **Disponibilidad:** probabilidad de que el sistema esté accesible de forma continua durante un intervalo determinado.

Al distribuir datos y software en múltiples nodos:

* Si un sitio falla, los demás pueden continuar operando.
* La replicación estratégica permite que una transacción obtenga un dato desde cualquiera de los nodos que posean una copia.
* A diferencia de un sistema centralizado, una caída parcial solo afecta a una porción de los datos mientras el resto sigue accesible.

#### Complejidad del sistema (capacidades requeridas del SGBDD)

La distribución incrementa la complejidad de diseño e implementación. El SGBDD debe ser capaz de:

* Rastrear la distribución, fragmentación y replicación mediante un catálogo extendido.
* Acceder a sitios remotos y transferir consultas y resultados por la red.
* Planificar la ejecución de transacciones distribuidas, sincronizando el acceso y preservando la integridad global.
* Seleccionar a qué réplica acceder y mantener la consistencia entre todas las copias.
* Recuperarse tanto de caídas de nodos individuales como de fallos en los enlaces de comunicación.
* Administrar la seguridad, privilegios de autorización y control de acceso en transacciones distribuidas.
* Gestionar el directorio o catálogo distribuido (metadatos), ya sea de forma global o local en cada sitio.

#### Inconvenientes de las BDD

* **Mayor costo de desarrollo de software:** coordinar múltiples nodos agrega complejidad y encarece el desarrollo.
* **Mayor probabilidad de errores:** el paralelismo dificulta verificar la corrección de los algoritmos y los procesos de recuperación.
* **Problemas de sincronización y detección de caídas:** es más complejo identificar con certeza si un nodo se ha caído.
* **Sobrecarga de procesamiento:** el intercambio de mensajes y los algoritmos de coordinación generan un costo extra inexistente en sistemas centralizados.

### Recuperación

* **Fallos en transacciones distribuidas:** pueden ocurrir si alguno de los nodos involucrados falla durante la ejecución de la transacción.
* **Fallos en los enlaces de comunicación:** el sistema debe gestionar pérdidas de conectividad entre sitios. El escenario más crítico es la **partición de la red**, donde esta se divide en dos o más subredes aisladas entre sí.

### Transacciones distribuidas: Protocolo de compromiso en dos fases (*Two-Phase Commit*)

1. El **coordinador** envía una solicitud de voto (*vote request*) a todos los nodos participantes.
2. Cada **participante** responde con su voto (**Sí** o **No**). Si alguno vota *No*, la transacción se aborta (*abort*).
3. El coordinador recolecta todos los votos:
   * Si todos votaron *Sí*, el coordinador confirma y envía un mensaje **commit** a todos los participantes.
   * Si algún voto fue *No*, decide abortar y envía un mensaje **abort** a quienes habían votado afirmativamente.
4. Cada participante que votó *Sí* aguarda la decisión final (*commit* o *abort*) del coordinador para finalizar o deshacer la transacción.

---

## 10. Optimización de Consultas y Reglas de Equivalencia (S.A.B.D.)

### Modelo de costo

* Factor de selectividad
* Costo de los operadores del Álgebra Relacional
  * Select
  * Project.
  * Join
  * Order
  * Árbol de ejecución físico
* Evaluar el árbol de ejecución físico.
  * Materialización
  * Encausamiento

### Pasos del procesamiento de una consulta

```mermaid
flowchart LR
    A["Consulta de alto nivel<br/>(Select * From R1 Where Cond)"] --> B{"Analizador y traductor"}
    B --> D1[("Diccionario de datos")]
    B --> C["Expresión en Álgebra Relacional<br/>(ρ_Cond(R1))"]
    C --> E{"Optimizador"}
    E --> D2[("Estadísticas de los datos")]
    E --> F["Plan de ejecución<br/>(Búsqueda binaria)"]
    F --> G{"Motor de evaluación"}
    G --> D3[("Base de datos")]
    G --> H["Resultado de la consulta"]
```

**Ejemplo de resultado:**

| A1 | A2 | A3 |
| :--- | :--- | :--- |
| xx | yy | zz |
| xy | yy | xz |

*Fuente: Silberschatz, Korth, & Sudarshan, 2006*

### Optimización de consultas

* Transformación del árbol canónico (Reglas de Equivalencia)
* Técnicas de optimización
* Factor de Selectividad
* Costos de los operadores

### Expresiones equivalentes

Una expresión en un álgebra es equivalente a otra, si el resultado es el mismo.

$$a \times b + a \times c = a \times (b + c)$$

```mermaid
flowchart TD
    subgraph L["a × b + a × c"]
        P1["+"] --> M1["×"]
        P1 --> M2["×"]
        M1 --> A1["a"]
        M1 --> B1["b"]
        M2 --> A2["a"]
        M2 --> C1["c"]
    end
    subgraph R["a × (b + c)"]
        M3["×"] --> A3["a"]
        M3 --> P2["+"]
        P2 --> B2["b"]
        P2 --> C2["c"]
    end
```

### Expresiones equivalentes (cont.)

* Una expresión del AR es equivalente a otra, si el resultado es el mismo.
* Sin embargo una expresión equivalente puede ser más eficiente que otra en tiempo de respuesta.
* Para hallar expresiones equivalentes se usan reglas, las cuales vienen del álgebra de conjuntos.

### Propiedades del Álgebra Relacional

1. Cascada de selecciones
2. Conmutatividad de la selección
3. Cascada de proyecciones
4. Distributividad de la proyección y la selección
5. Conmutatividad del Join y el Producto Cartesiano
6. Distributividad de la selección con respecto al Join y al producto cartesiano
7. Distributividad de la proyección con respecto al Join y al producto cartesiano

### Propiedades del Álgebra Relacional (cont.)

8. Conmutatividad de la unión y la intersección
9. Asociatividad de la unión, la intersección, y el producto cartesiano
10. Distributividad de la selección con respecto a la Unión y la Intersección
11. Distributividad de la proyección con respecto a la Unión y la Intersección
12. Conversión del Producto Cartesiano en Join

### Reglas de equivalencia

#### 1. Cascada de selecciones

$$\sigma_{c_1 \text{ and } c_2 \text{ and } \dots \text{ and } c_n}(R) \equiv \sigma_{c_1}(\sigma_{c_2}(\dots \sigma_{c_n}(R) \dots))$$

Donde $c_1, c_2, \dots, c_n$ son condiciones booleanas.

#### Ejemplo con tablas

**Tabla original ($R$):**

| CI | CodB |
| :--- | :--- |
| 123 | 1 |
| 234 | 1 |
| 123 | 2 |

**Aplicación directa:** $\sigma_{CodB = 1 \text{ and } CI = '123'}(R)$

| CI | CodB |
| :--- | :--- |
| 123 | 1 |

**Aplicación en cascada:**

1. $\sigma_{CodB = 1}(R)$:

| CI | CodB |
| :--- | :--- |
| 123 | 1 |
| 234 | 1 |

2. $\sigma_{CI = 123}(\sigma_{CodB = 1}(R))$:

| CI | CodB |
| :--- | :--- |
| 123 | 1 |

#### Representación en árbol

```mermaid
flowchart BT
    subgraph Izq[" "]
        R1[" "] --> S123(["σ c1 and c2 and c3"]) --> Out1[" "]
    end
    subgraph Der[" "]
        R2[" "] --> Sc1(["σ c1"]) --> Sc2(["σ c2"]) --> Sc3(["σ c3"]) --> Out2[" "]
    end
```

#### 2. Conmutatividad de la selección

$$\sigma_{c_1}(\sigma_{c_2}(R)) \equiv \sigma_{c_2}(\sigma_{c_1}(R))$$

```mermaid
flowchart BT
    subgraph Izq[" "]
        R1[" "] --> Sc1a(["σ c1"]) --> Sc2a(["σ c2"]) --> Out1[" "]
    end
    subgraph Der[" "]
        R2[" "] --> Sc2b(["σ c2"]) --> Sc1b(["σ c1"]) --> Out2[" "]
    end
```

#### 3. Cascada de proyecciones

$$\pi_{A_1}(\pi_{A_1 \dots A_{n-1}}(\pi_{A_1 \dots A_n}(R))) \equiv \pi_{A_1}(R)$$

#### Ejemplo con tablas

**Tabla original ($R$):**

| CI | CodB | Desc |
| :--- | :--- | :--- |
| 123 | 1 | Malta |
| 234 | 1 | Malta |
| 254 | 2 | 7 up |

**$\Pi_{CI, CodB}(R)$:**

| CI | CodB |
| :--- | :--- |
| 123 | 1 |
| 234 | 1 |
| 254 | 2 |

**$\Pi_{CI}(R)$:**

| CI |
| :--- |
| 123 |
| 234 |
| 254 |

#### Representación en árbol

```mermaid
flowchart BT
    subgraph Izq[" "]
        R1[" "] --> P1(["Π A1..An"]) --> P2(["Π A1..An-1"]) --> P3(["Π A1"]) --> Out1[" "]
    end
    subgraph Der[" "]
        R2[" "] --> P4(["Π A1"]) --> Out2[" "]
    end
```

#### 4. Distributividad de la proyección y la selección

$$\pi_{A_1 \dots A_n}(\sigma_c(R)) \equiv \sigma_c(\pi_{A_1 \dots A_n}(R))$$

$$\text{Si } Atrib(c) \subseteq \{A_1, \dots, A_n\}$$

#### Ejemplo con tablas

**Tabla original ($R$):**

| CI | CodB |
| :--- | :--- |
| 123 | 1 |
| 234 | 1 |
| 123 | 2 |

**Camino 1:** $\sigma_{CodB=1}(R) \rightarrow \Pi_{CodB}(\dots)$

| CI | CodB |
| :--- | :--- |
| 123 | 1 |
| 234 | 1 |

$\rightarrow$

| CodB |
| :--- |
| 1 |
| 1 |

**Camino 2:** $\Pi_{CodB}(R) \rightarrow \sigma_{CodB=1}(\dots)$

| CodB |
| :--- |
| 1 |
| 1 |
| 2 |

$\rightarrow$

| CodB |
| :--- |
| 1 |
| 1 |

#### 5. Conmutatividad del Join y del Producto cartesiano

$$R1 \bowtie R2 \equiv R2 \bowtie R1$$

$$R1 \times R2 \equiv R2 \times R1$$

```mermaid
flowchart BT
    subgraph Izq[" "]
        R1a(["R1"]) --> J1(("⋈"))
        R2a(["R2"]) --> J1
    end
    subgraph Der[" "]
        R2b(["R2"]) --> J2(("⋈"))
        R1b(["R1"]) --> J2
    end
```

#### 6. Distributividad de la selección con respecto al Join y al Producto cartesiano

$$\sigma_{c_1 \text{ and } c_2}(R1 \bowtie | \times R2) \equiv \sigma_{c_1}(R1) \bowtie | \times \sigma_{c_2}(R2)$$

$$\text{Si } Att(c_1) \subseteq Att(R1) \text{ y Si } Att(c_2) \subseteq Att(R2)$$

*Esta regla permite desplazar las selecciones hacia abajo en el árbol.*

#### Ejemplo con tablas

**$R1$:**

| CI | CodB |
| :--- | :--- |
| 123 | 1 |
| 234 | 1 |
| 234 | 2 |

**$R2$:**

| CodB | Desc |
| :--- | :--- |
| 1 | Malta |
| 2 | 7 up |

**$R1 \bowtie R2$:**

| CI | CodB | Desc |
| :--- | :--- | :--- |
| 123 | 1 | Malta |
| 234 | 1 | Malta |
| 234 | 2 | 7 up |

**$\sigma_{Desc = 'Malta' \text{ and } CI = 234}(R1 \bowtie R2)$:**

| CI | CodB | Desc |
| :--- | :--- | :--- |
| 234 | 1 | Malta |

**Aplicando la regla (desplazando selecciones):**

* $\sigma_{CI = 234}(R1)$:

| CI | CodB |
| :--- | :--- |
| 234 | 1 |
| 234 | 2 |

* $\sigma_{Desc = 'Malta'}(R2)$:

| CodB | Desc |
| :--- | :--- |
| 1 | Malta |

* $\sigma_{CI = 234}(R1) \bowtie \sigma_{Desc = 'Malta'}(R2)$:

| CI | CodB | Desc |
| :--- | :--- | :--- |
| 234 | 1 | Malta |

#### Representación en árbol

```mermaid
flowchart BT
    subgraph Izq[" "]
        R2a(["R2"]) --> J1(("⋈"))
        R1a(["R1"]) --> J1
        J1 --> S12(["σ c1 and c2"]) --> Out1[" "]
    end
    subgraph Med[" "]
        R1b(["R1"]) --> J2(("⋈"))
        R2b(["R2"]) --> J2
        J2 --> S1(["σ c1"]) --> S2(["σ c2"]) --> Out2[" "]
    end
    subgraph Der[" "]
        R1c(["R1"]) --> S1c(["σ c1"]) --> J3(("⋈"))
        R2c(["R2"]) --> S2c(["σ c2"]) --> J3
        J3 --> Out3[" "]
    end
```

#### 7. Distributividad de la proyección con respecto al Join y al Producto cartesiano

$$\pi_{A_1 \dots A_n}(R1 \bowtie_{Cond} R2) \equiv \pi_A(R1) \bowtie_{Cond} \pi_B(R2)$$

$$A = Att(Cond_{R1}) \cup (Att(R1) \cap \{A_1 \dots A_n\})$$

$$B = Att(Cond_{R2}) \cup (Att(R2) \cap \{A_1 \dots A_n\})$$

*Esta regla permite empujar las proyecciones hacia abajo en el árbol.*

#### Ejemplo con tablas

**$R1$:**

| CI | CodB | Fecha |
| :--- | :--- | :--- |
| 123 | 1 | 10/08/2013 |
| 234 | 1 | 12/06/2013 |
| 234 | 2 | 25/10/2013 |

**$R2$:**

| CodB | Desc | Vol |
| :--- | :--- | :--- |
| 1 | Malta | 500 |
| 2 | 7 up | 1500 |

**$R1 \bowtie R2$:**

| CI | CodB | Fecha | Desc | Vol |
| :--- | :--- | :--- | :--- | :--- |
| 123 | 1 | 10/08/2013 | Malta | 500 |
| 234 | 1 | 12/06/2013 | Malta | 500 |
| 234 | 2 | 25/10/2013 | 7 up | 1500 |

**Lado izquierdo:** $\Pi_{CI, CodB, Desc}(R1 \bowtie R2)$

| CI | CodB | Desc |
| :--- | :--- | :--- |
| 123 | 1 | Malta |
| 234 | 1 | Malta |
| 234 | 2 | 7 up |

**Lado derecho:** $\Pi_{CI, CodB}(R1) \bowtie \Pi_{CodB, Desc}(R2)$

* $\Pi_{CI, CodB}(R1)$:

| CI | CodB |
| :--- | :--- |
| 123 | 1 |
| 234 | 1 |
| 234 | 2 |

* $\Pi_{CodB, Desc}(R2)$:

| CodB | Desc |
| :--- | :--- |
| 1 | Malta |
| 2 | 7 up |

* Resultado final ($\Pi_{CI, CodB}(R1) \bowtie \Pi_{CodB, Desc}(R2)$):

| CI | CodB | Desc |
| :--- | :--- | :--- |
| 123 | 1 | Malta |
| 234 | 1 | Malta |
| 234 | 2 | 7 up |

#### Representación en árbol

```mermaid
flowchart BT
    subgraph Izq[" "]
        R2a(["R2"]) --> J1(("⋈"))
        R1a(["R1"]) --> J1
        J1 --> P1(["Π A1..An"]) --> Out1[" "]
    end
    subgraph Der[" "]
        R1b(["R1"]) --> PA(["Π A"]) --> J2(("⋈"))
        R2b(["R2"]) --> PB(["Π B"]) --> J2
        J2 --> Out2[" "]
    end
```

#### 8. Conmutatividad de la unión y la intersección

#### 9. Asociatividad de la unión, la intersección, y el producto cartesiano

$$(R1 \cup R2) \cup R3 \equiv R1 \cup (R2 \cup R3)$$

$$(R1 \cap R2) \cap R3 \equiv R1 \cap (R2 \cap R3)$$

#### 10. Distributividad de la selección con respecto a la Unión y la Intersección

#### 11. Distributividad de la proyección con respecto a la Unión y la Intersección

#### 12. Conversión del Producto Cartesiano en Join

$$\sigma_{Cond}(R_1 \times R_2) \equiv R_1 \bowtie_{Cond} R_2$$

Si `cond` es una igualdad de atributos de `R1` y `R2`.

```mermaid
flowchart BT
    subgraph Izq[" "]
        R2a(["R2"]) --> X(("×"))
        R1a(["R1"]) --> X
        X --> S(["σ A1=A2"]) --> Out1[" "]
    end
    subgraph Der[" "]
        R2b(["R2"]) --> J(("⋈"))
        R1b(["R1"]) --> J
        J --> Out2[" "]
    end
```