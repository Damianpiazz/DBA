# Administración de Bases de Datos

### Consigna

Se desea diseñar la base de datos de una empresa de medicina prepaga, similar a las que operan en el país (por ejemplo, OSDE, MEDIFE). La empresa ofrece distintos planes de cobertura, afilia personas y grupos familiares, y mantiene convenios con prestadores que brindan las prácticas médicas a sus asociados.

### Asociados

Los asociados pueden incorporarse de distintas formas:

* De manera individual.
* Como grupo familiar, a cargo de un titular.
* Como empleados de una empresa con la que existe un convenio.
* Como socios provenientes de otra prepaga absorbida por la empresa.
* Por otras modalidades que puedan surgir.

El grupo familiar puede incluir cónyuge o conviviente, hijos y otros familiares a cargo. Deben contemplarse distintos tipos de cobertura familiar, edades límite para los hijos, familiares dependientes, asociados jubilados y los cambios que se producen en la composición del grupo a lo largo del tiempo.

### Prestadores

Los prestadores pueden ser:

* Médicos particulares.
* Clínicas y sanatorios.
* Asociaciones médicas.
* Enfermeros.
* Gimnasios, kinesiólogo, cuidador y otros prestadores no médicos.
* Empresas prestadoras con las que existe un convenio, en particular en el exterior, para la cobertura durante viajes.

### Prácticas

Las prácticas pueden ser nomencladas, es decir, incluidas en un nomenclador que se actualiza periódicamente, o no nomencladas, en cuyo caso requieren autorización. El diseño debe permitir incorporar nuevos tipos de prácticas en el futuro sin modificar su estructura.

### Coberturas

Las coberturas pueden otorgarse:

* Por autorización previa.
* Por reintegro.
* De forma automática.
* Por otras modalidades que puedan surgir.

En todos los casos, la cobertura puede ser total o parcial.

### Consideraciones generales

Los planes, los valores de las prácticas, los convenios con prestadores y la situación de cada asociado cambian con el tiempo. El diseño debe permitir conocer cuál era la situación vigente en cualquier fecha pasada.

---

## Se pide

### 1. Diagrama entidad-relación

Cree el diagrama entidad-relación. Explique cada uno de los atributos.

### 2. Reglas de auditoría para prácticas

Plantee como mínimo cinco reglas de auditoría para prácticas. Por ejemplo, a una misma persona no se le puede extirpar el apéndice dos veces, pero sí puede recibir dos trasplantes.

### 3. Estado civil y grupo familiar

Analice las distintas problemáticas que surgen del estado civil del titular y de los integrantes del grupo familiar (matrimonio, divorcio, viudez, uniones convivenciales, hijos que forman su propia familia, etc.). Enumere al menos tres triggers que implementaría al respecto, indicando si cada uno rechaza la operación o la registra para auditoría. Explique qué consideraciones tuvo en el armado del diagrama para soportar estos casos.

### 4. Reglas por edad

Muchas reglas de la prepaga dependen de la edad de los asociados (por ejemplo, un hijo pierde la cobertura al cumplir 18 años si no acredita ser estudiante regular). Enumere al menos tres triggers que implementaría al respecto, indicando si cada uno rechaza la operación, la deja pendiente o la registra para auditoría. Explique qué consideraciones y validaciones tuvo en el armado del diagrama para soportar estos casos.

### 5. Prácticas con requisitos previos

Algunas prácticas requieren que el paciente se haya realizado previamente otra práctica (por ejemplo, una cirugía oncológica requiere una biopsia previa). Analice las problemáticas que surgen cuando se solicita la autorización de una práctica cuyo requisito previo no figura en la base de datos (prácticas realizadas fuera de la prepaga, antes de la afiliación, urgencias, etc.). Explique qué consideraciones tuvo en el armado del diagrama para soportar estos casos.

### 6. Clave primaria del asociado

¿Qué utilizaría como clave primaria del asociado principal? ¿Es correcto utilizar el DNI? ¿Por qué? ¿Qué opina de utilizar un número de orden dentro del grupo familiar, en donde 00 es el titular, 01 el cónyuge y 02 en adelante los hijos?

### 7. Importación de prestadores del exterior

La empresa recibe periódicamente, de sus empresas prestadoras por convenio en el exterior, la lista de prestadores disponibles para la cobertura durante viajes. Analice las consideraciones que debe tener en cuenta para importar esa información a la base de datos. Indique qué validaciones aplicaría durante la carga y qué haría con los registros que no las cumplan. Explique qué consideraciones tuvo en el armado del diagrama para soportar estos casos.

---

## Aclaración

Las validaciones, reglas y situaciones mencionadas en esta consigna son obligatorias, pero orientativas: no constituyen una lista exhaustiva. Cualquier otra regla, validación o caso que considere relevante para el dominio del problema puede incorporarlo a su diseño, siempre que lo justifique y explique cómo lo resuelve en el modelo. Se valorará el análisis propio y la detección de problemáticas no planteadas explícitamente en el enunciado.
