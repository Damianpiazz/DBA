# Bases de Datos Relacionales - Employees

MySQL 8: base de datos de ejemplo `employees` con datos de empleados, departamentos, salarios y cargos. Es el dataset clásico de MySQL usado para practicar consultas SQL, joins, agregaciones y subconsultas.

## Dataset

La base `employees` contiene 6 tablas con datos de una empresa ficticia:

| Tabla | Descripción |
|---|---|
| `departments` | Departamentos de la empresa (9 departamentos) |
| `dept_emp` | Relación N:M entre empleados y departamentos con fechas |
| `dept_manager` | Relación de gerentes de departamento |
| `employees` | Datos personales de los empleados (nombre, fecha de nacimiento, género, fecha de contratación) |
| `salaries` | Historial de salarios por empleado con rango de fechas |
| `titles` | Historial de cargos/títulos por empleado con rango de fechas |

## Estructura de archivos

| Archivo | Propósito |
|---|---|
| `00_employees_dump.sql` | Dump completo de MySQL: crea la base `employees`, las 6 tablas y carga todos los datos |

## Cómo ejecutar

```sql
SOURCE employees/00_employees_dump.sql;
```

O desde la terminal:

```bash
docker compose exec mysql mysql -uroot -p --default-character-set=utf8mb4 -e "SOURCE employees/00_employees_dump.sql;"
```

> El dump crea la base de datos `employees` automáticamente con `CREATE DATABASE` y luego hace `USE employees`. No es necesario crear la base antes.

## Tablas y relaciones

| Tabla | Clave primaria | Claves foráneas |
|---|---|---|
| `departments` | `dept_no` | — |
| `dept_emp` | (`emp_no`, `dept_no`) | `emp_no` → `employees`, `dept_no` → `departments` |
| `dept_manager` | (`emp_no`, `dept_no`) | `emp_no` → `employees`, `dept_no` → `departments` |
| `employees` | `emp_no` | — |
| `salaries` | (`emp_no`, `from_date`) | `emp_no` → `employees` |
| `titles` | (`emp_no`, `title`, `from_date`) | `emp_no` → `employees` |

## Usuario creado

El dump también crea un usuario de MySQL:

```sql
CREATE USER 'employees'@'localhost' IDENTIFIED BY 'employees';
GRANT ALL ON employees.* TO 'employees'@'localhost';
```

## Resumen de conceptos usados

| Concepto | Dónde se usa |
|---|---|
| `CREATE DATABASE` / `USE` | Creación y selección de la base `employees` |
| `PRIMARY KEY` / `UNIQUE KEY` | Identificadores de tabla y unicidad de nombres de departamento |
| `FOREIGN KEY` + `ON DELETE CASCADE` | Integridad referencial entre las 6 tablas |
| `ENUM` | Género (`M`, `F`) en tabla `employees` |
| Rango de fechas (`from_date`, `to_date`) | Historial de departamentos, gerentes, salarios y cargos |
| `9999-01-01` | Fecha centinela para registros vigentes actuales |
