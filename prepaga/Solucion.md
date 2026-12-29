# Solución — Diseño de base de datos para empresa de medicina prepaga

Resolución del enunciado de [`Enunciado.md`](Enunciado.md).

---

## 1. Diagrama entidad-relación

### Principios de diseño

El eje del modelo es la **vigencia temporal**: planes, valores de prácticas, convenios con prestadores, coberturas y la pertenencia de un asociado a un grupo familiar cambian con el tiempo, y el enunciado exige poder reconstruir la situación vigente en cualquier fecha pasada. Por eso:

* Toda entidad normativa o relacional relevante se versiona con el par `(fecha_desde, fecha_hasta)`, usando la fecha centinela `'9999-01-01'` para el registro vigente.
* **Nunca se actualiza ni se borra un registro histórico**: para cambiar un valor se cierra la vigencia anterior (`fecha_hasta = fecha_actual - 1`) y se abre una nueva fila.
* La identidad del asociado se separa de su rol dentro del grupo familiar (ver consigna 6).
* Los catálogos (`Tipo_Ingreso`, `Tipo_Prestador`, `Tipo_Practica`, `Modalidad_Cobertura`, `Rol_Familiar`, `Estado_Civil`, `Pais`, `Especialidad`) son tablas parametrizables para incorporar nuevas modalidades sin modificar el DDL.

### Diagrama ER (Mermaid)

```mermaid
erDiagram
    PLAN ||--o{ PLAN_VIGENCIA : "versiona"
    PLAN ||--o{ COBERTURA : "define"
    MODALIDAD_COBERTURA ||--o{ COBERTURA : "clasifica"
    TIPO_PRACTICA ||--o{ PRACTICA : "clasifica"
    TIPO_PRACTICA ||--o{ COBERTURA : "aplica_a"
    PRACTICA ||--o{ COBERTURA : "cubre"
    PRACTICA ||--o{ NOMENCLADOR_VIGENCIA : "valora"
    PRACTICA ||--o{ PRACTICA_REQUISITO : "exige"
    PRACTICA ||--o{ PRESTACION : "se_realiza"

    TIPO_INGRESO ||--o{ ASOCIADO_PLAN : "clasifica"
    EMPRESA_CONVENIO ||--o{ ASOCIADO_PLAN : "deriva"
    PREPAGA_ORIGEN ||--o{ ASOCIADO_PLAN : "deriva"
    ASOCIADO ||--o{ ASOCIADO_PLAN : "tiene"
    PLAN ||--o{ ASOCIADO_PLAN : "adherido_a"

    ASOCIADO ||--o{ ASOCIADO_DOCUMENTO : "acredita"
    TIPO_DOCUMENTO ||--o{ ASOCIADO_DOCUMENTO : "tipifica"

    ASOCIADO ||--o{ GRUPO_FAMILIAR : "titulariza"
    GRUPO_FAMILIAR ||--o{ GRUPOFAMILIAR_ASOCIADO : "comprende"
    ASOCIADO ||--o{ GRUPOFAMILIAR_ASOCIADO : "pertenece"
    ROL_FAMILIAR ||--o{ GRUPOFAMILIAR_ASOCIADO : "desempena"

    TIPO_PRESTADOR ||--o{ PRESTADOR : "clasifica"
    PAIS ||--o{ PRESTADOR : "radica_en"
    PRESTADOR ||--o{ PRESTADOR_ESPECIALIDAD : "posee"
    ESPECIALIDAD ||--o{ PRESTADOR_ESPECIALIDAD : "describe"
    PRESTADOR ||--o{ CONVENIO_PRESTADOR : "convenido"
    EMPRESA_CONVENIO ||--o{ CONVENIO_PRESTADOR : "emisora"
    PRESTACION }o--|| PRESTADOR : "atendido_por"
    PRESTACION }o--|| ASOCIADO : "solicitado_por"
    PRESTACION ||--o{ AUTORIZACION : "evaluada_en"
    PRESTACION ||--o{ ANTECEDENTE_EXTERNO : "satisface_con"
    PRESTACION ||--o{ REQUISITO_VERIFICACION : "registra"
    PRESTACION ||--o{ AUDITORIA_LOG : "genera"

    LOTE_IMPORTACION ||--o{ PRESTADOR_EXTERIOR_STAGING : "carga"
    LOTE_IMPORTACION ||--o{ IMPORTACION_RECHAZO : "registra"

    PLAN {
        int plan_id PK
        string codigo UK
        string nombre
        string descripcion
    }
    PLAN_VIGENCIA {
        int plan_id PK,FK
        date fecha_desde PK
        date fecha_hasta
        decimal precio_mensual
        int edad_limite_hijo
        int edad_jubilacion
        bool permite_estudiante
    }
    ASOCIADO {
        int asociado_id PK
        string tipo_doc
        string nro_doc
        string nombre
        string apellido
        date fecha_nacimiento
        string sexo
        string estado_civil
        date fecha_estado_civil
        string email
        string telefono
        bool activo
    }
    ASOCIADO_DOCUMENTO {
        int documento_id PK
        int asociado_id FK
        int tipo_documento_id FK
        string numero
        date fecha_desde
        date fecha_hasta
        string archivo_respaldo
    }
    TIPO_DOCUMENTO {
        int tipo_documento_id PK
        string codigo UK
        string descripcion
        bool requiere_vigencia
    }
    ASOCIADO_PLAN {
        int asociado_id PK,FK
        int plan_id PK,FK
        date fecha_desde PK
        date fecha_hasta
        int tipo_ingreso_id FK
        int empresa_convenio_id FK
        int prepaga_origen_id FK
    }
    TIPO_INGRESO {
        int tipo_ingreso_id PK
        string codigo UK
        string descripcion
    }
    EMPRESA_CONVENIO {
        int empresa_convenio_id PK
        string cuit UK
        string razon_social
        string pais
        date fecha_desde
        date fecha_hasta
    }
    PREPAGA_ORIGEN {
        int prepaga_origen_id PK
        string nombre UK
        string cuit
    }
    GRUPO_FAMILIAR {
        int grupo_id PK
        int titular_id FK
        date fecha_desde
        date fecha_hasta
    }
    GRUPOFAMILIAR_ASOCIADO {
        int grupo_id PK,FK
        int asociado_id PK,FK
        date fecha_desde PK
        date fecha_hasta
        int rol_id FK
        int orden
        bool dependiente
        string estado
    }
    ROL_FAMILIAR {
        int rol_id PK
        string codigo UK
        string descripcion
    }
    PRACTICA {
        int practica_id PK
        int tipo_practica_id FK
        string codigo UK
        string nombre
        string descripcion
        bool requiere_autorizacion
        bool es_irreversible
        bool permite_repeticion
        int ventana_duplicidad_dias
        int tope_anual
    }
    TIPO_PRACTICA {
        int tipo_practica_id PK
        string codigo UK
        string descripcion
    }
    NOMENCLADOR_VIGENCIA {
        int practica_id PK,FK
        date fecha_desde PK
        date fecha_hasta
        decimal valor_referencia
        string version_nomenclador
    }
    PRACTICA_REQUISITO {
        int practica_id PK,FK
        int requisito_practica_id PK,FK
        bool admite_excepcion_externa
        bool admite_urgencia
    }
    COBERTURA {
        int cobertura_id PK
        int plan_id FK
        int tipo_practica_id FK
        int practica_id FK
        int modalidad_cobertura_id FK
        decimal porcentaje
        decimal tope_importe
        date fecha_desde
        date fecha_hasta
    }
    MODALIDAD_COBERTURA {
        int modalidad_cobertura_id PK
        string codigo UK
        string descripcion
    }
    PRESTADOR {
        int prestador_id PK
        int tipo_prestador_id FK
        int pais_id FK
        string identificador_externo
        string nombre
        string razon_social
        string matricula
        string direccion
        bool activo
    }
    TIPO_PRESTADOR {
        int tipo_prestador_id PK
        string codigo UK
        string descripcion
    }
    PAIS {
        int pais_id PK
        string codigo UK
        string nombre
    }
    PRESTADOR_ESPECIALIDAD {
        int prestador_id PK,FK
        int especialidad_id PK,FK
        date fecha_desde PK
        date fecha_hasta
    }
    ESPECIALIDAD {
        int especialidad_id PK
        string codigo UK
        string descripcion
    }
    CONVENIO_PRESTADOR {
        int convenio_id PK
        int prestador_id FK
        int empresa_convenio_id FK
        date fecha_desde
        date fecha_hasta
        decimal porcentaje_reintegro
        decimal arancel_convenido
    }
    PRESTACION {
        int prestacion_id PK
        int asociado_id FK
        int practica_id FK
        int prestador_id FK
        date fecha_solicitud
        date fecha_realizacion
        string estado
        string modalidad_cobertura
        decimal importe_solicitado
        decimal importe_cubierto
        string codigo_urgencia
    }
    AUTORIZACION {
        int autorizacion_id PK
        int prestacion_id FK
        string estado
        date fecha_decision
        string motivo
        string auditor
    }
    ANTECEDENTE_EXTERNO {
        int antecedente_id PK
        int prestacion_id FK
        int requisito_practica_id FK
        string tipo_excepcion
        string institucion_origen
        date fecha_realizacion
        string documento_respaldo
        bool validado_auditoria_medica
    }
    REQUISITO_VERIFICACION {
        int verificacion_id PK
        int prestacion_id FK
        int practica_requisito_id FK
        string resultado
        int prestacion_requisito_id FK
        int antecedente_externo_id FK
    }
    AUDITORIA_LOG {
        int log_id PK
        string tabla
        int id_registro
        string accion
        string regla
        string motivo
        date fecha
        string usuario
    }
    LOTE_IMPORTACION {
        int lote_id PK
        string empresa_origen
        string archivo
        date fecha_carga
        int total_filas
        int aceptadas
        int rechazadas
    }
    PRESTADOR_EXTERIOR_STAGING {
        int staging_id PK
        int lote_id FK
        int nro_fila
        string datos_crudos
    }
    IMPORTACION_RECHAZO {
        int rechazo_id PK
        int lote_id FK
        int nro_fila
        string motivo
        string datos_crudos
        date fecha
    }
```

### Explicación de los atributos

#### Catálogos y planes

| Entidad | Atributo | Explicación |
|---|---|---|
| `PLAN` | `plan_id` | Clave subrogada inmutable del plan. |
| | `codigo` | Código único de negocio; permite identificar el plan sin depender del nombre comercial. |
| | `nombre`, `descripcion` | Nombre comercial y detalle de la cobertura. |
| `PLAN_VIGENCIA` | `plan_id`, `fecha_desde` | PK compuesta: identifica cada versión del plan. |
| | `fecha_hasta` | Fin de vigencia (`'9999-01-01'` para la vigente). |
| | `precio_mensual` | Precio vigente en ese intervalo; permite reconstruir el valor en cualquier fecha. |
| | `edad_limite_hijo` | Edad tope para hijos sin acreditación de estudiante regular (p. ej. 18). |
| | `edad_jubilacion` | Edad a partir de la cual aplica la transición a plan de jubilados. |
| | `permite_estudiante` | Habilita la extensión de cobertura por constancia de alumno regular. |
| `TIPO_INGRESO` | `tipo_ingreso_id`, `codigo`, `descripcion` | Modalidad de incorporación: individual, grupo familiar, convenio empresarial, prepaga absorbida o futuras. |
| `MODALIDAD_COBERTURA` | `modalidad_cobertura_id`, `codigo`, `descripcion` | Autorización previa, reintegro, automática o futuras. |
| `TIPO_PRACTICA` | `tipo_practica_id`, `codigo`, `descripcion` | Nomenclada o no nomenclada; la segunda exige autorización explícita. |
| `ROL_FAMILIAR` | `rol_id`, `codigo`, `descripcion` | Titular, cónyuge, conviviente, hijo, familiar a cargo. |
| `TIPO_DOCUMENTO` | `tipo_documento_id`, `codigo`, `descripcion`, `requiere_vigencia` | DNI, pasaporte, partida de nacimiento, constancia de alumno regular, etc. |

#### Asociados y grupo familiar

| Entidad | Atributo | Explicación |
|---|---|---|
| `ASOCIADO` | `asociado_id` | **Clave primaria subrogada** inmutable (ver consigna 6). |
| | `tipo_doc`, `nro_doc` | Documento de identidad como atributo único opcional, no como PK. |
| | `nombre`, `apellido`, `sexo` | Datos personales; `sexo` interviene en reglas de compatibilidad biológica. |
| | `fecha_nacimiento` | Base para todas las reglas por edad; obligatoria (ver consigna 4). |
| | `estado_civil`, `fecha_estado_civil` | Estado civil y cuándo se registró el cambio; dispara auditoría (consigna 3). |
| | `email`, `telefono`, `activo` | Contacto y baja lógica (nunca se borra el asociado). |
| `ASOCIADO_DOCUMENTO` | `documento_id`, `tipo_documento_id`, `numero` | Acreditaciones con vigencia: constancia de estudiante, discapacidad, dependencia, etc. |
| | `fecha_desde`, `fecha_hasta`, `archivo_respaldo` | Intervalo de validez y respaldo documental para auditoría. |
| `ASOCIADO_PLAN` | `asociado_id`, `plan_id`, `fecha_desde` | PK compuesta: historial de afiliaciones del asociado a planes. |
| | `fecha_hasta` | Fin de la afiliación a ese plan (baja lógica o migración). |
| | `tipo_ingreso_id` | Modalidad por la que se incorporó. |
| | `empresa_convenio_id`, `prepaga_origen_id` | Origen externo cuando aplica convenio empresarial o absorción de prepaga. |
| `EMPRESA_CONVENIO` | `empresa_convenio_id`, `cuit`, `razon_social`, `pais`, `fecha_desde`, `fecha_hasta` | Empresas con convenio, nacionales o del exterior, con vigencia del acuerdo. |
| `PREPAGA_ORIGEN` | `prepaga_origen_id`, `nombre`, `cuit` | Prepaga absorbida de la que provienen asociados. |
| `GRUPO_FAMILIAR` | `grupo_id`, `titular_id` | Identifica el grupo y quién es su titular; el titular es un `ASOCIADO`. |
| | `fecha_desde`, `fecha_hasta` | Vigencia del grupo (permite escisiones por divorcio o emancipación). |
| `GRUPOFAMILIAR_ASOCIADO` | `grupo_id`, `asociado_id`, `fecha_desde` | PK compuesta: pertenencia temporal de un asociado a un grupo. |
| | `fecha_hasta`, `rol_id`, `orden` | Rol y número de orden **dentro del grupo**, nunca en la identidad del asociado. |
| | `dependiente` | Indica dependencia económica del titular (para familiares a cargo). |
| | `estado` | `ACTIVO`, `PENDIENTE_DOCUMENTACION`, `BAJA`, `AUDITORIA` (consignas 3 y 4). |

#### Prácticas, coberturas y prestaciones

| Entidad | Atributo | Explicación |
|---|---|---|
| `PRACTICA` | `practica_id`, `codigo`, `nombre`, `descripcion` | Identificación de la práctica médica o paramédica. |
| | `tipo_practica_id` | Nomenclada / no nomenclada. |
| | `requiere_autorizacion` | Obligatoriedad de autorización previa. |
| | `es_irreversible` | Marca prácticas de unicidad anatómica (apendicectomía) vs. repetibles (trasplante). |
| | `permite_repeticion` | Flag complementario para permitir múltiples aplicaciones. |
| | `ventana_duplicidad_dias`, `tope_anual` | Parámetros para reglas de auditoría (consigna 2). |
| `NOMENCLADOR_VIGENCIA` | `practica_id`, `fecha_desde`, `fecha_hasta`, `valor_referencia`, `version_nomenclador` | Histórico de valores del nomenclador, actualizado periódicamente sin perder el valor vigente en cada fecha. |
| `PRACTICA_REQUISITO` | `practica_id`, `requisito_practica_id` | Relación N:M de precondiciones (cirugía oncológica → biopsia previa). |
| | `admite_excepcion_externa`, `admite_urgencia` | Define si el requisito puede satisfacerse con evidencia externa o código de urgencia (consigna 5). |
| `COBERTURA` | `cobertura_id`, `plan_id`, `tipo_practica_id`, `practica_id` | Regla de cobertura parametrizable por plan y por tipo o práctica específica. |
| | `modalidad_cobertura_id`, `porcentaje`, `tope_importe` | Modalidad y porcentaje (total/parcial) con tope opcional. |
| | `fecha_desde`, `fecha_hasta` | Vigencia de la regla de cobertura. |
| `PRESTACION` | `prestacion_id`, `asociado_id`, `practica_id`, `prestador_id` | Registro de cada práctica solicitada o realizada. |
| | `fecha_solicitud`, `fecha_realizacion` | Fechas para reglas temporales y reconstrucción histórica. |
| | `estado` | `SOLICITADA`, `PENDIENTE`, `AUTORIZADA`, `RECHAZADA`, `REALIZADA`. |
| | `modalidad_cobertura`, `importe_solicitado`, `importe_cubierto` | Cómo se otorgó y cuánto cubrió la prepaga. |
| | `codigo_urgencia` | Permite tratar urgencias sin requisito previo local (consigna 5). |
| `AUTORIZACION` | `autorizacion_id`, `prestacion_id`, `estado`, `fecha_decision`, `motivo`, `auditor` | Trazabilidad de la decisión de autorización. |
| `ANTECEDENTE_EXTERNO` | `antecedente_id`, `prestacion_id`, `requisito_practica_id`, `tipo_excepcion` | Acreditación de un requisito cumplido fuera de la prepaga, antes de la afiliación o en urgencia. |
| | `institucion_origen`, `fecha_realizacion`, `documento_respaldo`, `validado_auditoria_medica` | Evidencia y validación médica del antecedente. |
| `REQUISITO_VERIFICACION` | `verificacion_id`, `prestacion_id`, `practica_requisito_id`, `resultado` | Guarda el resultado de la verificación del requisito en el momento de la autorización. |
| | `prestacion_requisito_id`, `antecedente_externo_id` | Referencia al requisito local o al antecedente externo que lo satisfizo. |
| `AUDITORIA_LOG` | `log_id`, `tabla`, `id_registro`, `accion`, `regla`, `motivo`, `fecha`, `usuario` | Bitácora central de eventos de auditoría generados por triggers. |

#### Prestadores e importación del exterior

| Entidad | Atributo | Explicación |
|---|---|---|
| `PRESTADOR` | `prestador_id`, `tipo_prestador_id`, `pais_id` | Identidad y tipología: médico particular, clínica/sanatorio, asociación médica, enfermero, no médico (gimnasio, kinesiólogo, cuidador), empresa exterior. |
| | `identificador_externo` | ID del padrón de origen, para deduplicar cargas periódicas. |
| | `nombre`, `razon_social`, `matricula`, `direccion`, `activo` | Datos de contacto, habilitación profesional y baja lógica. |
| `PRESTADOR_ESPECIALIDAD` | `prestador_id`, `especialidad_id`, `fecha_desde`, `fecha_hasta` | Especialidades vigentes; permite validar coherencia prestador–práctica. |
| `CONVENIO_PRESTADOR` | `convenio_id`, `prestador_id`, `empresa_convenio_id` | Vincula prestador con la empresa emisora del convenio. |
| | `fecha_desde`, `fecha_hasta`, `porcentaje_reintegro`, `arancel_convenido` | Vigencia y condiciones económicas del convenio. |
| `LOTE_IMPORTACION` | `lote_id`, `empresa_origen`, `archivo`, `fecha_carga`, `total_filas`, `aceptadas`, `rechazadas` | Trazabilidad de cada carga de padrón exterior. |
| `PRESTADOR_EXTERIOR_STAGING` | `staging_id`, `lote_id`, `nro_fila`, `datos_crudos` | Área de staging sin restricciones de integridad, previa a la validación. |
| `IMPORTACION_RECHAZO` | `rechazo_id`, `lote_id`, `nro_fila`, `motivo`, `datos_crudos`, `fecha` | Cuarentena de registros inválidos para corrección y devolución. |

---

## 2. Reglas de auditoría para prácticas

Las reglas se parametrizan en `PRACTICA` y se evalúan al solicitar/autorizar una `PRESTACION`, registrando el resultado en `AUDITORIA_LOG` o bloqueando la operación según la severidad.

| # | Regla | Justificación y resolución en el modelo |
|---|---|---|
| **R1** | **Unicidad anatómica irreversible** | No se puede extirpar el apéndice dos veces al mismo asociado, pero sí realizar dos trasplantes. Se resuelve con `PRACTICA.es_irreversible = 1` y `permite_repeticion = 0`: el trigger `tr_auditoria_practica_irreversible` busca una `PRESTACION` previa de esa práctica para el mismo `asociado_id` y **rechaza** el alta. Las prácticas con `permite_repeticion = 1` quedan exentas. |
| **R2** | **Compatibilidad biológica y sexo-edad** | Una histerectomía no corresponde a un asociado de sexo masculino; una prostatectomía, a uno femenino; ciertas prácticas pediátricas tienen tope etario. Se valida `ASOCIADO.sexo` y `fecha_nacimiento` contra parámetros de la práctica; si hay incompatibilidad **rechaza** y deja constancia en `AUDITORIA_LOG`. |
| **R3** | **No duplicidad temporal** | Evita facturar dos veces la misma práctica en una ventana corta (p. ej. dos sesiones idénticas el mismo día o dos estudios de laboratorio iguales en 48 h). Se usa `PRACTICA.ventana_duplicidad_dias`: si existe otra `PRESTACION` del mismo asociado y práctica dentro de la ventana, **rechaza** o **registra para auditoría** según la práctica. |
| **R4** | **Topes cuantitativos por plan y período** | Sesiones de kinesiología o terapias con límite anual/mensual según el plan contratado. Se verifica `PRACTICA.tope_anual` y `COBERTURA.tope_importe` acumulando prestaciones del asociado en el período; al superar el tope **rechaza** la autorización o **deja pendiente** de aprobación médica. |
| **R5** | **Coherencia prestador–práctica** | Un kinesiólogo no puede facturar una cirugía; un gimnasio no puede emitir una práctica quirúrgica. Se cruza `PRESTADOR_ESPECIALIDAD` con la especialidad requerida por la práctica y `TIPO_PRESTADOR`; si no coincide **rechaza** o **registra para auditoría**. |
| **R6** | **Vigencia de cobertura, plan y convenio** | La práctica debe estar cubierta por el `PLAN` vigente del asociado a `fecha_solicitud`, y el prestador debe tener `CONVENIO_PRESTADOR` vigente en esa misma fecha. Se resuelve consultando los intervalos `(fecha_desde, fecha_hasta)` de `ASOCIADO_PLAN`, `COBERTURA` y `CONVENIO_PRESTADOR`; si no hay vigencia **rechaza**. |
| **R7** | **Requisitos previos** | Ver consigna 5: toda práctica con `PRACTICA_REQUISITO` debe acreditar el requisito en `PRESTACION` o en `ANTECEDENTE_EXTERNO`, salvo urgencia. |

> **Nota:** `es_irreversible` y `permite_repeticion` son dos flags separados a propósito: una apendicectomía es irreversible y no repetible; un trasplante es irreversible en el órgano pero **sí** puede repetirse (retrasplante), o un mismo asociado puede recibir trasplantes de distintos órganos.

---

## 3. Estado civil y grupo familiar

### Problemáticas detectadas

* **Matrimonio / unión convivencial:** incorporación de un nuevo cónyuge o conviviente al grupo; riesgo de doble vínculo activo si el asociado ya figura en otro grupo (doble cobertura).
* **Divorcio:** escisión del grupo familiar, cambio de titularidad o baja de uno de los cónyuges, con efectos retroactivos sobre la vigencia de la cobertura.
* **Viudez:** el cónyuge supérstite puede continuar el plan familiar o traspasar la titularidad; requiere revisión, no rechazo automático.
* **Nuevo matrimonio del titular:** debe cerrarse la vigencia del vínculo anterior antes de abrir el nuevo, para evitar solapamientos.
* **Hijos que forman su propia familia:** pueden pasar de ser hijos en el grupo de sus padres a titulares de un grupo propio, con posibilidad de doble afiliación transitoria.
* **Fallecimiento del titular:** debe designarse un nuevo titular mientras queden integrantes activos; no se puede dejar un grupo sin titular.

### Consideraciones en el diagrama

1. `ASOCIADO` guarda `estado_civil` y `fecha_estado_civil`, pero **no** guarda el grupo ni el rol: esos datos viven en `GRUPOFAMILIAR_ASOCIADO`, con vigencia `(fecha_desde, fecha_hasta)`.
2. `GRUPO_FAMILIAR` referencia al `titular_id` y también tiene vigencia, de modo que ante un divorcio o fallecimiento se cierra un grupo y se abre otro sin destruir el historial.
3. El rol (`ROL_FAMILIAR`) es un catálogo independiente, de modo que un mismo asociado puede tener distintos roles en distintos períodos (de hijo a titular) sin cambiar su `asociado_id`.
4. `GRUPOFAMILIAR_ASOCIADO.estado` permite registrar situaciones `PENDIENTE_DOCUMENTACION` o `AUDITORIA` sin bloquear necesariamente la operación.
5. `AUDITORIA_LOG` centraliza los eventos que requieren revisión humana, con `regla`, `motivo`, `fecha` y `usuario`.

### Triggers propuestos

| # | Trigger | Evento | Comportamiento | Motivo |
|---|---|---|---|---|
| **T1** | `tr_grupo_unico_conyuge` | `BEFORE INSERT / UPDATE` sobre `GRUPOFAMILIAR_ASOCIADO` con `rol_id` ∈ {CÓNYUGE, CONVIVIENTE} | **Rechaza** | Impide un segundo cónyuge/conviviente vigente en el mismo grupo y también impide que un asociado figure simultáneamente como cónyuge en dos grupos activos (doble cobertura). |
| **T2** | `tr_cambio_estado_civil_auditoria` | `AFTER UPDATE` de `ASOCIADO.estado_civil` a VIUDO o DIVORCIADO | **Registra para auditoría** | Inserta en `AUDITORIA_LOG` para revisar continuidad del plan familiar, exclusión del ex-cónyuge y eventual traspaso de titularidad; no rechaza porque el cambio civil es un hecho externo que debe reflejarse. |
| **T3** | `tr_baja_titular_grupo` | `BEFORE UPDATE` de `GRUPOFAMILIAR_ASOCIADO` (o `GRUPO_FAMILIAR.titular_id`) que da de baja al titular | **Rechaza** si quedan integrantes activos sin nuevo titular; **registra para auditoría** si se designa sucesor | Garantiza que ningún grupo activo quede acéfalo y deja traza del traspaso por fallecimiento, divorcio o emancipación. |
| **T4** | `tr_emancipacion_hijo_nuevo_grupo` | `AFTER INSERT` de `GRUPO_FAMILIAR` cuyo titular ya pertenecía como HIJO a otro grupo | **Registra para auditoría** (y bloquea la doble pertenencia activa mediante T1/T3) | Detecta hijos que forman su propia familia para cerrar su vínculo anterior y revisar cobertura duplicada. |

---

## 4. Reglas por edad

### Consideraciones y validaciones en el diagrama

* `ASOCIADO.fecha_nacimiento` es **obligatoria y no nullable**; toda regla etaria se calcula a la fecha de la solicitud (no a la fecha actual), usando `fecha_solicitud` de `PRESTACION` o `fecha_desde` de `GRUPOFAMILIAR_ASOCIADO`. Esto permite evaluar correctamente el histórico.
* `PLAN_VIGENCIA` parametriza `edad_limite_hijo`, `permite_estudiante` y `edad_jubilacion` por versión del plan.
* `ASOCIADO_DOCUMENTO` guarda constancias de alumno regular, discapacidad o dependencia con su propio intervalo de vigencia, de modo que una constancia vencida no habilite cobertura.
* `GRUPOFAMILIAR_ASOCIADO.estado` y `PRESTACION.estado` incluyen `PENDIENTE` / `PENDIENTE_DOCUMENTACION` para no rechazar de forma definitiva cuando solo falta documentación acreditante.
* Se define un **período de gracia** (p. ej. hasta 3 meses después del cumpleaños) configurable en el plan, para no cortar la cobertura sin aviso.

### Triggers propuestos

| # | Trigger | Evento | Comportamiento | Motivo |
|---|---|---|---|---|
| **T5** | `tr_cobertura_hijo_mayoria` | `BEFORE INSERT / UPDATE` de `GRUPOFAMILIAR_ASOCIADO` con `rol_id = HIJO` | **Rechaza** si la edad ≥ `edad_limite_hijo` y no aplica extensión; **deja pendiente** (`PENDIENTE_DOCUMENTACION`) si `permite_estudiante = 1` pero no hay `ASOCIADO_DOCUMENTO` vigente; **registra para auditoría** si está dentro del período de gracia | Cubre los tres desenlaces del enunciado con una sola validación parametrizada. |
| **T6** | `tr_solicitud_edad_limite` | `BEFORE INSERT` de `PRESTACION` | **Rechaza** si el asociado superó la edad límite sin constancia vigente y sin código de urgencia; **deja pendiente** si la constancia está en trámite | Evita autorizar prácticas a un hijo que ya perdió la cobertura, pero permite regularizar documentación. |
| **T7** | `tr_familiar_dependiente_edad` | `BEFORE INSERT` de `GRUPOFAMILIAR_ASOCIADO` con `dependiente = 1` | **Rechaza** si excede la edad máxima de familiar a cargo sin acreditación de dependencia; **registra para auditoría** si la documentación está en revisión | Contempla padres u otros familiares dependientes con requisitos propios. |
| **T8** | `tr_transicion_jubilado` | `AFTER UPDATE` de `ASOCIADO.fecha_nacimiento` (corrección) o al cruzar `edad_jubilacion` en la evaluación de cobertura | **Registra para auditoría** | Marca el paso a plan de jubilados y revisión de beneficios, sin alterar automáticamente el plan contratado. |

---

## 5. Prácticas con requisitos previos

### Problemáticas

Una práctica con requisito previo (cirugía oncológica → biopsia) puede solicitarse cuando el requisito **no figura en la base local** por varias razones legítimas:

1. **Realizado fuera de la prepaga** (otra institución, derivación externa).
2. **Previo a la afiliación** del asociado, por lo que nunca se registró en este sistema.
3. **Urgencia médica**, donde no hay tiempo de esperar el trámite ni la práctica previa.
4. **Pérdida o migración de datos históricos** de una prepaga absorbida.

Un trigger que simplemente exija una fila en `PRESTACION` para la práctica requisito produciría **falsos rechazos** en todos esos casos.

### Resolución en el modelo

* `PRACTICA_REQUISITO` declara la dependencia y dos flags: `admite_excepcion_externa` y `admite_urgencia`. **No es una FK obligatoria** de `PRESTACION`, sino una regla declarativa que se resuelve en el momento de la autorización.
* `ANTECEDENTE_EXTERNO` representa un requisito satisfecho por evidencia no local, con `tipo_excepcion` (`EXTERNO`, `PRE_AFILIACION`, `URGENCIA`), institución de origen, fecha, documento respaldo y `validado_auditoria_medica`.
* `PRESTACION.codigo_urgencia` permite acreditar el caso de urgencia sin inventar una prestación previa inexistente.
* `REQUISITO_VERIFICACION` guarda **qué se usó** para satisfacer el requisito (prestación local o antecedente externo) y el resultado, de modo que la decisión sea auditable años después.

### Flujo de validación

1. Al autorizar una práctica, se consultan sus filas en `PRACTICA_REQUISITO`.
2. Se busca una `PRESTACION` previa del mismo asociado con estado `REALIZADA` y fecha anterior a `fecha_solicitud`.
3. Si no existe, se verifica `ANTECEDENTE_EXTERNO` validado por auditoría médica, o `codigo_urgencia` si `admite_urgencia = 1`.
4. Se graba `REQUISITO_VERIFICACION` con el resultado.
5. Si no se satisface ninguna vía: **rechaza** si la práctica no admite excepción, o **deja pendiente** de auditoría médica si `admite_excepcion_externa = 1`.

> Este diseño preserva la integridad clínica sin falsificar el historial de prestaciones: nunca se inserta una `PRESTACION` falsa para "tapar" el requisito faltante.

---

## 6. Clave primaria del asociado

### ¿Es correcto usar el DNI?

**No.** El DNI no cumple con los requisitos de una clave primaria relacional:

* **No es inmutable:** puede cambiar por corrección registral, renovación o errores de carga; un recién nacido puede afiliarse antes de tener DNI asignado.
* **No es universal:** los asociados extranjeros pueden tener pasaporte o residencia sin DNI argentino.
* **No es completo:** no identifica de manera unívoca a personas en todos los casos sin acompañarlo del `tipo_doc`.

En cambio, `(tipo_doc, nro_doc)` es un buen **atributo único opcional** (con restricción `UNIQUE` sobre la combinación, permitiendo `NULL` para quienes aún no lo tienen), y conviene guardarlo también en `ASOCIADO_DOCUMENTO` por si cambia con el tiempo.

### ¿Y el número de orden dentro del grupo (`00` titular, `01` cónyuge, `02+` hijos)?

**Tampoco.** Es una decisión que rompe la normalización y la estabilidad referencial:

* **Codifica semántica de negocio dentro de la clave:** el número de orden indica el rol y la posición familiar, que cambian con los eventos del enunciado.
* **Ante divorcio, fallecimiento del titular (`00`), nuevo matrimonio o emancipación de un hijo (`02` que pasa a ser titular `00`), la clave primaria mutaría.**
* Al mutar la PK, se romperían **todas las claves foráneas históricas** de `PRESTACION`, `AUTORIZACION`, `ASOCIADO_PLAN`, facturación y auditoría, o bien obligarían a reescribir el historial, destruyendo la trazabilidad exigida.
* Además, un mismo asociado puede pertenecer a más de un grupo a lo largo del tiempo, o incluso transitoriamente a dos, por lo que el orden no es una propiedad de la persona sino de la **relación**.

### Decisión adoptada

* `ASOCIADO.asociado_id`: **entero autoincremental (clave subrogada)**, inmutable, sin significado de negocio, usado como PK y referenciado por todas las FKs.
* `ASOCIADO (tipo_doc, nro_doc)`: `UNIQUE` opcional, con validación de formato según `tipo_doc`.
* `ROL_FAMILIAR` y `GRUPOFAMILIAR_ASOCIADO.orden`: atributos de la **relación temporal** entre asociado y grupo, con vigencia `(fecha_desde, fecha_hasta)`, nunca parte de la identidad del asociado.
* `GRUPO_FAMILIAR.grupo_id`: PK propia del grupo, con `titular_id` como FK hacia `ASOCIADO`, actualizable por traspaso sin tocar a las personas.

---

## 7. Importación de prestadores del exterior

### Consideraciones generales

Los padrones llegan periódicamente de empresas prestadoras con convenio en el exterior. La carga es un proceso **ETL con staging**, no una inserción directa en producción:

* El formato y la calidad del origen no están bajo control de la prepaga.
* Un lote puede tener filas inválidas que **no deben abortar** el lote completo ni insertarse parcialmente en tablas productivas.
* Los prestadores que desaparecen de un padrón deben darse de **baja lógica** sin borrar su historial de prestaciones.

### Esquema de soporte

* `LOTE_IMPORTACION`: identifica cada archivo recibido, con empresa emisora, fecha y contadores de filas aceptadas/rechazadas.
* `PRESTADOR_EXTERIOR_STAGING`: tabla temporal sin FKs restrictivas, con `datos_crudos`, `lote_id` y `nro_fila`.
* `IMPORTACION_RECHAZO`: cuarentena con `motivo`, `datos_crudos` y referencia al lote, para devolución o corrección manual.
* `PRESTADOR` + `CONVENIO_PRESTADOR` separados: el mismo prestador puede tener varios convenios o vigencias; la baja se registra cerrando `fecha_hasta`.

### Validaciones durante la carga

| Validación | Qué comprueba | Acción si falla |
|---|---|---|
| **Integridad de tipos y obligatoriedad** | Tipos de dato parseables; campos obligatorios presentes (`identificador_externo`, `nombre`, `pais`, `tipo_prestador`) | Rechazo a cuarentena con código de motivo |
| **Normalización de catálogos** | País, ciudad y especialidad contra `PAIS` y `ESPECIALIDAD`; detectar aliases o variantes de escritura | Normalizar si el mapeo es inequívoco; si no, rechazar con motivo `CATALOGO_NO_RESOLUBLE` |
| **Detección de duplicados** | Unicidad de `(empresa_origen, identificador_externo)` dentro del lote y contra `PRESTADOR` existente | En el lote: rechazar la segunda aparición. Contra producción: actualizar datos/abrir nueva vigencia en lugar de insertar duplicado |
| **Vigencia del convenio** | Que `EMPRESA_CONVENIO` esté activa a la fecha del padrón | Rechazar con motivo `CONVENIO_NO_VIGENTE` |
| **Rangos de fechas y coherencia** | `fecha_desde <= fecha_hasta`, fechas dentro de límites razonables, coherencia `TIPO_PRESTADOR` ↔ `ESPECIALIDAD` | Rechazar con motivo descriptivo |
| **Habilitación profesional** | Matrícula o registro obligatorio según `TIPO_PRESTADOR` | Marcar `PENDIENTE_VALIDACION` o rechazar según el tipo |

### Destino de los registros

1. **Válidos:** upsert controlado en `PRESTADOR` por `(empresa_origen, identificador_externo)` y alta/renovación de `CONVENIO_PRESTADOR` con vigencia `(fecha_desde, fecha_hasta)`.
2. **Inválidos:** `IMPORTACION_RECHAZO` con `lote_id`, `nro_fila`, `motivo`, `datos_crudos` y `fecha`; el lote continúa y al final se reporta el resumen para corrección y reenvío.
3. **Ausentes del padrón vigente:** baja lógica cerrando `fecha_hasta` en `CONVENIO_PRESTADOR` (y en `PRESTADOR_ESPECIALIDAD` si corresponde), **sin eliminar** `PRESTADOR` ni sus `PRESTACION` históricas.

### Consideraciones en el diagrama

* `PRESTADOR` está desacoplado de `CONVENIO_PRESTADOR` y de `EMPRESA_CONVENIO`, lo que permite múltiples convenios por prestador y varias vigencias por convenio.
* `PAIS`, `ESPECIALIDAD` y `TIPO_PRESTADOR` son catálogos normalizados que absorben la heterogeneidad del origen.
* `LOTE_IMPORTACION`, `PRESTADOR_EXTERIOR_STAGING` e `IMPORTACION_RECHAZO` hacen auditable todo el proceso de carga, cumpliendo además con la trazabilidad histórica solicitada en el enunciado.

---

## Aclaración: casos adicionales detectados

Además de lo pedido explícitamente, el modelo contempla:

* **Baja lógica en lugar de borrado físico** en asociados, planes, prestadores y vínculos, para no perder nunca el estado vigente en una fecha pasada.
* **Historial de cambios de documento** (`ASOCIADO_DOCUMENTO`) ante correcciones o renovaciones.
* **Trazabilidad de autorizaciones** (`AUTORIZACION`) con auditor, fecha y motivo, separada de la prestación.
* **Coberturas parametrizables** por plan, tipo de práctica o práctica específica, con porcentaje total/parcial y tope de importe.
* **Doble cobertura activa** evitada en `GRUPOFAMILIAR_ASOCIADO` mediante validación de vigencias solapadas.
