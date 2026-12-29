# Bases de Datos Objeto Relacionales - Universidad

PostgreSQL: herencia de tablas, dominios, tipos compuestos, JSONB, funciones PL/pgSQL, triggers de auditoría, consultas analíticas (ranking, promedio móvil, CTE recursiva), seguridad a nivel de fila (RLS) e índices.

El trabajo tiene **seis ejercicios** que se ejecutan en orden sobre la base `universidad` en PostgreSQL.

## Entorno

El problema se resuelve con **PostgreSQL 16** (probado en 16.16, Windows). Se conecta con `psql` o `pgAdmin`, corriendo como superusuario `postgres`.

## Cómo ejecutar

Ejecutar los scripts en orden, desde la carpeta del trabajo, como superusuario postgres:

```sql
\i 00_setup.sql
\c universidad
\encoding UTF8
\i 01_ej1_modelo.sql
\i 01b_carga_datos.sql
\i 02_ej2_funciones.sql
\i 03_ej3_auditoria.sql
\i 04_ej4_consultas.sql
\i 05_ej5_seguridad_optimizacion.sql
\i 06_ej6_demostraciones.sql
```

Desde la terminal:

```bash
psql -U postgres -f 00_setup.sql
psql -U postgres -d universidad -f 01_ej1_modelo.sql
# ... y así con el resto, en el mismo orden
```

> `00_setup.sql` borra y vuelve a crear la base `universidad` y los roles del problema, así todo se puede volver a correr desde cero. `06_ej6_demostraciones.sql` trabaja dentro de transacciones con `ROLLBACK` y no modifica la base. Cada script tiene al final pruebas con el resultado esperado comentado.

## Estructura de archivos

| Archivo | Propósito |
|---|---|
| `00_setup.sql` | Crea la base `universidad` |
| `01_ej1_modelo.sql` | Ej. 1: dominios, tipos compuestos, herencia, JSONB, tablas N-M |
| `01b_carga_datos.sql` | Carga de >= 20 tuplas por tabla (pedida en el Ej. 4) |
| `02_ej2_funciones.sql` | Ej. 2: funciones PL/pgSQL y métodos del diagrama |
| `03_ej3_auditoria.sql` | Ej. 3: auditoría de sueldos con trigger |
| `04_ej4_consultas.sql` | Ej. 4: ranking, promedio móvil, CTE recursiva |
| `05_ej5_seguridad_optimizacion.sql` | Ej. 5: índices + EXPLAIN ANALYZE, roles y RLS |
| `06_ej6_demostraciones.sql` | Ej. 6: demostración práctica de cada respuesta conceptual |
| `integrantes.txt` | Integrantes del grupo |

## Modelo de datos

El diagrama de clases (UML con herencia y clases de asociación) se traduce a PostgreSQL así:

| Tabla / tipo | Clase | Notas |
|---|---|---|
| `Persona` | entidad padre | nombre, apellido, fecha_nacimiento, get_nombre_completo() |
| `Empleado` | hereda de `Persona` | sueldo, antigüedad, get_sueldo() |
| `Estudiante` | hereda de `Persona` | ingreso, get_materias_aprobadas(), get_promedio() |
| `Docente` | hereda de `Empleado` | tipo_dedicación, get_materias(), get_sueldo() |
| `NoDocente` | hereda de `Empleado` | area_trabajo, get_area_trabajo() |
| `Materia` | entidad | nombre, horas, set_materia() |
| `Cursada` | asociación | comision, año, get_estudiantes(), get_docentes() |
| `EstudianteCursada` | clase de asociación N:M | nota_final |
| `DocenteMateria` | clase de asociación N:M | rol |

Herencia implementada con `INHERITS`: `Empleado INHERITS (Persona)`, `Estudiante INHERITS (Persona)`, `Docente INHERITS (Empleado)`, `NoDocente INHERITS (Empleado)`.

## Ejercicio 1: Modelado y Expansión Objeto-Relacional con JSONB

Manteniendo el diagrama de clases original como base (`Persona`, `Empleado`, `Estudiante`, `Docente`, etc.), se implementa el modelo en PostgreSQL con las siguientes modificaciones:

1. **Tablas Base y Herencia:** implementar la estructura de herencia (`Persona` como tabla padre de `Estudiante` y `Empleado`; `Empleado` como padre de `Docente` y `No docente`).
2. **Tipos Compuestos y Dominios:** crear y utilizar los dominios (`tipo_antiguedad`, `tipo_dedicacion`, `tipo_docente`) y los tipos compuestos (`ingreso`, `registro_nota`) definidos en el TP original.
3. **Expansión con JSONB:**
   - En la tabla `Materia`, añadir una columna `temario` de tipo `JSONB`. Almacena un array de objetos, donde cada objeto representa una unidad temática (ej: `{"unidad": 1, "tema": "Introducción a SQL", "subtemas": ["SELECT", "FROM", "WHERE"]}`).
   - En la tabla `Estudiante`, añadir una columna `metadata` de tipo `JSONB`. Almacena datos variables y no estructurados del estudiante (ej: `{"intereses": ["IA", "Redes"], "colegio_secundario": "Colegio X", "linkedin": "..."}`).
4. **Relaciones:** implementar las tablas asociativas `EstudianteCursada` y `DocenteMateria` para gestionar las relaciones N-M.

## Ejercicio 2: Lógica de Negocio con Funciones y JSON

Crear las siguientes funciones en PL/pgSQL para encapsular la lógica de negocio y operar sobre los nuevos tipos de datos:

1. **Persona - `get_nombre_completo()`.**
2. **Docente - `calcular_sueldo_neto()`:** recibe un `docente_id`. Calcula el sueldo base más un bonus:
   - `tipo_dedicacion` `'exclusiva'`: +20%
   - `tipo_dedicacion` `'semi-exclusiva'`: +10%
   - `tipo_dedicacion` `'simple'`: +5%
   - Además, se suma el bonus por antigüedad (`sueldo * antigüedad * 0.01`).
3. **Materia - `get_temas_principales(materia_id)`:** consulta la columna `temario` (`JSONB`) y devuelve un `SETOF TEXT` con los valores de la clave `"tema"` de cada unidad. Requiere operadores y funciones JSONB.
4. **Estudiante - `get_intereses_comunes(estudiante_id_1, estudiante_id_2)`:** compara los arrays de la clave `"intereses"` dentro de la columna `metadata` (`JSONB`) de dos estudiantes y devuelve los intereses que ambos comparten.

## Ejercicio 3: Auditoría y Concurrencia (Triggers)

Implementar un sistema de auditoría para monitorear cambios sensibles en los datos:

1. **Tabla de Auditoría:** crear una tabla `auditoria_salarios` con columnas: `id_auditoria` (`serial`), `id_empleado` (`integer`), `sueldo_anterior` (`numeric`), `sueldo_nuevo` (`numeric`), `usuario_db` (`text`), `fecha_hora` (`timestamp`).
2. **Función de Trigger:** crear una función de trigger que inserte un nuevo registro en `auditoria_salarios` con los datos correspondientes.
3. **Asignación de Trigger:** asociar la función a la tabla `Empleado` para que se dispare `AFTER UPDATE` solo si el valor de la columna `sueldo` ha cambiado.

## Ejercicio 4: Consultas Analíticas Avanzadas

Cargar al menos 20 tuplas por tabla para obtener resultados significativos:

1. **Ranking de Estudiantes por Cursada:** generar un reporte que muestre `cursada_id`, `estudiante_id`, `nota_final` y un ranking del estudiante dentro de su propia cursada.
2. **Promedio Móvil de Antigüedad:** generar un reporte de todos los Empleados ordenados por fecha de ingreso, que muestre su `nombre`, `apellido`, `antiguedad` y el promedio de antigüedad de los 3 empleados que ingresaron inmediatamente antes que él.
3. **Jerarquía de Docentes (Recursive CTE):**
   - **Modificación al modelo:** añadir una columna `reporta_a` en la tabla `Docente` para simular una jerarquía (ej: Ayudante reporta a JTP, JTP reporta a Titular).
   - **Consulta:** escribir una consulta recursiva que, dado el id de un `'ayudante alumno'`, devuelva su cadena de mando completa hasta el `'titular'`.

## Ejercicio 5: Seguridad y Optimización

Implementar medidas de seguridad a nivel de fila y optimizar las consultas más frecuentes:

1. **Optimización (Indexing):**
   - Analizar la consulta del Ejercicio 4.1 (Ranking de Estudiantes). Ejecutar un `EXPLAIN ANALYZE` de la consulta.
   - Proponer y crear el/los índice(s) que optimicen dicha consulta.
   - Justificar la elección del tipo de índice (ej: B-Tree, Compuesto) y volver a ejecutar el `EXPLAIN ANALYZE` para demostrar la mejora.
   - Proponer y crear un índice `GIN` sobre la columna `metadata` (`JSONB`) de la tabla `Estudiante` para acelerar las búsquedas de intereses.
2. **Seguridad:**
   - Crear dos nuevos roles: `rol_docente` y `rol_estudiante`.
   - Activar RLS en las tablas `Estudiante` y `EstudianteCursada`.
   - **Política 1 (Estudiante):** crear una política para que los usuarios con `rol_estudiante` solo puedan ver su propio registro en la tabla `Estudiante`.
   - **Política 2 (Docente):** crear una política para que los usuarios con `rol_docente` solo puedan ver las notas (`EstudianteCursada`) de las cursadas (`Cursada`) en las que ellos están asignados (`DocenteMateria`).

## Ejercicio 6: Respuestas conceptuales

Responder conceptualmente:

1. ¿Qué sucede si eliminamos la tabla `Persona`? ¿Y si eliminamos `Empleado`? ¿Qué diferencia introduce `CASCADE`?
2. ¿Cuál es la diferencia de rendimiento entre un Trigger `FOR EACH ROW` vs. `FOR EACH STATEMENT` en el contexto del Ejercicio 3?
3. ¿Por qué se utilizó un índice `GIN` en `metadata` (`JSONB`) en lugar de un B-Tree estándar?
4. ¿Qué ventajas y desventajas tiene implementar la Política 1 (Estudiante) del Ejercicio 5 usando RLS en lugar de una `VIEW` con `WHERE legajo = current_user`?

## Resumen de conceptos usados

| Concepto | Dónde se usa |
|---|---|
| `CREATE DOMAIN` | Ej. 1 (dominios) |
| `CREATE TYPE` (compuesto) | Ej. 1 (`ingreso`, `registro_nota`) |
| `INHERITS` (herencia de tablas) | Ej. 1 (`Persona`, `Empleado`, ...) |
| Columna `JSONB` | Ej. 1 (`Materia.temario`, `Estudiante.metadata`) |
| Funciones PL/pgSQL | Ej. 2 |
| `SETOF TEXT` / operadores JSONB | Ej. 2 (`get_temas_principales`) |
| Trigger `AFTER UPDATE` + tabla de auditoría | Ej. 3 |
| Funciones ventana (`RANK`) | Ej. 4.1 |
| `LAG` / promedio móvil | Ej. 4.2 |
| `WITH RECURSIVE` (CTE recursiva) | Ej. 4.3 |
| `EXPLAIN ANALYZE` + índices B-Tree/GIN | Ej. 5.1 |
| Roles + RLS (Row Level Security) | Ej. 5.2 |

---

## Resultados reales (verificados)

Todos los scripts se ejecutaron sobre PostgreSQL 16 en Docker y produjeron los resultados esperados.

### Ejercicio 1 — Modelo creado

```
CREATE DOMAIN
CREATE DOMAIN
CREATE DOMAIN
CREATE TYPE
CREATE TYPE
CREATE TABLE
...
Ejercicio 1: modelo creado.
```

- 3 dominios (`tipo_antiguedad`, `tipo_dedicacion`, `tipo_docente`), 2 tipos compuestos (`ingreso`, `registro_nota`), 9 tablas.
- Herencia verificada: `estudiante → persona`, `empleado → persona`, `docente → empleado`, `no_docente → empleado`.
- 6 pruebas de validación: todas `OK` (dominios rechazan valores inválidos, `temario` debe ser array, nota entre 1 y 10, FK rechaza ids inexistentes).

### Ejercicio 1b — Carga de datos

```
 tabla           | count
-----------------+-------
 persona         |    60
 estudiante      |    20
 empleado        |    40
 docente         |    20
 no_docente      |    20
 materia         |    20
 cursada         |    20
 estudiante_cursada |   60
 docente_materia |    80
```

Todas las tablas con >= 20 tuplas, IDs sin solaparse entre tablas hijas.

### Ejercicio 2 — Funciones PL/pgSQL

- `get_nombre_completo()`: funciona con filas de `persona`, `estudiante`, `docente` (polimorfismo por herencia).
- `calcular_sueldo_neto()`: Ricardo Sosa (exclusiva, 33 años) → 2.524.500; Marta Ibarra (semi, 18 años) → 1.472.000; Pablo Quiroga (simple, 10 años) → 943.000.
- `get_temas_principales(1)`: 4 temas (Introducción a SQL, Bases de datos objeto relacionales, Seguridad, Optimización).
- `get_intereses_comunes(1, 9)`: 3 intereses comunes (IA, Bases de Datos, Data Science).
- 13 funciones creadas en total.

### Ejercicio 3 — Auditoría de sueldos

```
 tabla      | trigger_name     | timing | manipulation
------------+------------------+--------+-------------
 docente    | trg_auditar_sueldo | AFTER  | UPDATE
 empleado   | trg_auditar_sueldo | AFTER  | UPDATE
 no_docente | trg_auditar_sueldo | AFTER  | UPDATE
```

- UPDATE de 20 docentes (+10%) → 20 filas en auditoría.
- UPDATE de 1 no_docente (+50.000) → 21 filas total.
- UPDATE mismo sueldo / otra columna → no se audita (condición `WHEN`).
- ROLLBACK deshace también los registros de auditoría (22 → 21).

### Ejercicio 4 — Consultas analíticas

- **4.1 Ranking:** 60 filas, 20 cursadas × 3 estudiantes, ranking 1-3 por cursada. `RANK()` vs `DENSE_RANK()` ante empate: 3 vs 2.
- **4.2 Promedio móvil:** 40 filas, primero NULL, luego promedios de 3 anteriores. Coincide con cálculo manual en 37/37 filas.
- **4.3 CTE recursiva:** cadena de mando de 4 niveles (ayudante alumno → ayudante → jtp → titular), verificada para los 5 equipos.

### Ejercicio 5 — Seguridad y optimización

- **4.1 SIN índice:** `Seq Scan`, 26.5 ms. **CON índice compuesto:** `Index Scan` / `Bitmap Heap Scan`, ~2.1 ms.
- **Búsqueda por interés SIN GIN:** `Seq Scan`, 1.1 ms. **CON GIN:** `Bitmap Index Scan`, 0.3 ms.
- **RLS:** `est_1001` ve solo su propio registro (1 fila), `tit_1` ve 12 notas de sus 4 cursadas, `jtp_2` ve 4 cursadas.
- **Sin RLS:** se ven las 20 filas (la protección se saltea).
- **Superusuario (`postgres`):** no está sujeto a RLS, ve las 20 filas.

### Ejercicio 6 — Demostraciones conceptuales

- `DROP TABLE persona` sin `CASCADE` → error (dependencias). Con `CASCADE` → borra 7 objetos, `persona` queda con 20 filas (solo las hijas directas).
- Trigger `FOR EACH ROW` (20.000 calls, 443 ms) vs `FOR EACH STATEMENT` (1 call, 283 ms).
- B-Tree no sirve para `@>` en JSONB (`Seq Scan`), GIN sí (`Bitmap Index Scan`).
- VIEW sin RLS se saltea consultando la tabla base (20 filas); con RLS se respeta (1 fila).
