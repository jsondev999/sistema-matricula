# AUDITORÍA TÉCNICA Y ACADÉMICA INTEGRAL
## Sistema Web de Matrícula Universitaria – UNJBG (ESIS)

**Rol Evaluador:** Auditor Técnico y Profesor Universitario de Base de Datos  
**Fecha de Auditoría:** 14 de diciembre de 2026  
**Repositorio Auditado:** `sistema-matricula/`  
**Alcance Revisado:**
- Base de Datos MySQL: [`database/`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/) (`01_schema.sql`, `02_stored_procedures.sql`, `03_functions.sql`, `04_views.sql`, `05_seeds.sql`, `06_estudiantes_reales.sql`, `database_completo.sql`, `pruebas_mysql.txt`)
- Backend PHP: [`backend/`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/) (`config/`, `helpers/`, `api/auth/`, `api/portafolio/`, `api/cola/`, `api/matricula/`, `api/reportes/`)
- Frontend React: [`frontend/src/`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/) (`pages/`, `components/`, `context/`, `services/`)
- Mockups: [`mockups/`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/mockups/) (`inicio_sesion.png`, `portafolio.png`, `cola.png`, `matricula.png`)
- Diagramas y Modelo Relacional: [`modelo_relacional.pdf`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/modelo_relacional.pdf) y [`diagramas/`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/diagramas/) (`casos-de-uso/`, `secuencia/`)
- Documentación: [`REQUERIMIENTOS.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/REQUERIMIENTOS.md), [`DOCUMENTACION_BD.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/DOCUMENTACION_BD.md), [`ARQUITECTURA_Y_ESTRUCTURA.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/ARQUITECTURA_Y_ESTRUCTURA.md), [`README.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/README.md), [`INFORME_FINAL_Y_SUSTENTACION.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/INFORME_FINAL_Y_SUSTENTACION.md), [`informe_sustentacion.tex`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/informe_sustentacion.tex)

---

## Resumen Ejecutivo y Scorecard de Cumplimiento

El proyecto presenta una arquitectura técnica sólida en su núcleo transaccional (3FN en MySQL InnoDB, bloqueo pesimista con `SELECT ... FOR UPDATE`, backend en PHP 8 puro con PDO Singleton sin ORM y flujo React funcional de 5 pantallas). Sin embargo, **no está listo para entrega ni sustentación sin correcciones previas**: existen omisiones obligatorias de rúbrica (**0 triggers**, ausencia de **SPs CRUD** generales y **ausencia de reportes gerenciales/académicos**), bugs funcionales críticos en PHP y SQL (timeout inoperante en cola, pago siempre mostrado como pendiente, confirmación sin validar pago, IDOR en ficha), y **contradicciones severas entre la documentación `.md` y el código real**.

| # | Requisito Obligatorio de Entrega | Estado | Nivel Estimado | Hallazgo Principal |
| :---: | :--- | :---: | :---: | :--- |
| **1** | **Base de Datos MySQL (`database/`)** | ⚠️ Parcial | **65%** | 18 tablas en 3FN, seeds, 5 SPs transaccionales, 3 funciones y 2 vistas, pero **0 triggers**, sin SPs CRUD y sin validación de pago/adelanto/prerrequisitos en SPs. |
| **2** | **Backend PHP (`backend/`)** | ⚠️ Parcial | **75%** | 100% PHP puro con PDO Singleton sin ORM; llama a los 5 SPs y 3 funciones, pero ignora `vw_catalogo_oferta_academica`, tiene SQL directo suelto y bugs críticos (`posicion.php`, `proforma.php`, `generar_ficha.php`, `login.php`). |
| **3** | **Coherencia Mockups, Casos de Uso y Frontend/Backend** | ⚠️ Parcial | **70%** | Flujo base funciona de extremo a extremo, pero faltan elementos prometidos en `cola.png`, `matricula.png` e `inicio_sesion.png`, funciones a medias (`recuperar.php`, PDF real, adelanto) y contradicciones fuertes en los `.md`. |
| **4** | **Reportes Importantes** | ❌ Insuficiente | **25%** | Solo existe la Ficha individual (`vw_ficha_matricula` / `generar_ficha.php`). Faltan completamente vistas y reportes de gestión académica (matriculados, vacantes, pagos, condición, portafolio, carga docente). |
| **5** | **Modelo Relacional (`modelo_relacional.pdf` y `diagramas/`)** | ✅ Alto | **90%** | Coincidencia 100% en las 18 tablas, campos, tipos y 23 FKs entre `modelo_relacional.pdf` y `01_schema.sql`; cajas truncadas con `...` en el PDF y desfases en `DOCUMENTACION_BD.md` y `.puml`. |

---

## ✅ Lo que ya cumple al 100%

### 1. Base de Datos MySQL (`database/`)
- **Diseño relacional en Tercera Forma Normal (3FN) con motor `InnoDB` y `utf8mb4_unicode_ci`:** [`database/01_schema.sql`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/01_schema.sql) define 18 tablas bien normalizadas (`facultad`, `escuela_profesional`, `sede`, `periodo_academico`, `cronograma_matricula`, `tipo_documento_requisito`, `estudiante`, `portafolio_documento`, `cola_virtual`, `plan_estudios`, `curso`, `prerrequisito_curso`, `docente`, `seccion`, `horario_seccion`, `pago_matricula`, `matricula`, `detalle_matricula`), con llaves primarias `AUTO_INCREMENT`, restricciones `UNIQUE` (`uk_estudiante_documento`, `uk_curso_prerrequisito`, `uk_curso_periodo_grupo`, `uk_estudiante_periodo`, `uk_matricula_seccion`), integridad referencial `FOREIGN KEY` (`ON DELETE RESTRICT` / `CASCADE` / `SET NULL`) e índices compuestos (`idx_cronograma_rango`, `idx_estudiante_login`, `idx_cola_posicion`, `idx_curso_ciclo`, `idx_horario_dia_horas`).
- **Control de concurrencia con Bloqueo Pesimista (`SELECT ... FOR UPDATE`):** En [`database/02_stored_procedures.sql`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/02_stored_procedures.sql#L68-L186), `sp_matricular_curso` abre una transacción ACID (`START TRANSACTION`, `COMMIT`, `ROLLBACK` y `DECLARE EXIT HANDLER FOR SQLEXCEPTION`), bloquea la fila de `seccion` con `FOR UPDATE`, verifica vacantes disponibles, evita duplicidad de curso en la proforma, controla el tope de créditos y actualiza `vacantes_disponibles` y `total_creditos` atómicamente.
- **5 Procedimientos Almacenados de negocio operativos:** `sp_determinar_limite_creditos`, `sp_matricular_curso`, `sp_desmatricular_curso`, `sp_confirmar_matricula` y `sp_cancelar_reserva_timeout`.
- **3 Funciones Almacenadas operativas:** En [`database/03_functions.sql`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/03_functions.sql), `fn_validar_cronograma`, `fn_validar_cruces_horario` (lógica correcta de intersección `[inicio1, fin1) ∩ [inicio2, fin2)`) y `fn_validar_requisitos_completos`.
- **2 Vistas base creadas:** En [`database/04_views.sql`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/04_views.sql), `vw_ficha_matricula` y `vw_catalogo_oferta_academica`.
- **Script unificado ejecutable y población de datos de prueba:** [`database/database_completo.sql`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/database_completo.sql) (1,146 líneas) consolida DDL, SPs, funciones, vistas y semillas (`05_seeds.sql` + `06_estudiantes_reales.sql`, sumando 72 estudiantes: 5 casos de prueba específicos + 67 estudiantes reales).
- **Guía de pruebas en texto plano:** [`database/pruebas_mysql.txt`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/pruebas_mysql.txt) documenta 9 casos de prueba SQL paso a paso.

### 2. Backend PHP (`backend/`)
- **PHP 8 puro con PDO y cero ORM/Frameworks:** Confirmado en toda la carpeta [`backend/`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/). No existen dependencias de Composer, Eloquent, Doctrine, Laravel ni Symfony.
- **Conexión PDO Singleton robusta:** [`backend/config/database.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/config/database.php) configura `PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION`, `PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC`, `PDO::ATTR_EMULATE_PREPARES => false` (sentencias preparadas nativas) y `SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci`.
- **Uso real de Procedimientos Almacenados, Funciones y Vistas desde PHP:**
  - `CALL sp_matricular_curso(...)` en [`backend/api/matricula/agregar_curso.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/agregar_curso.php#L42-L50).
  - `CALL sp_desmatricular_curso(...)` en [`backend/api/matricula/retirar_curso.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/retirar_curso.php#L38-L45).
  - `CALL sp_confirmar_matricula(...)` en [`backend/api/matricula/confirmar.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/confirmar.php#L55-L59).
  - `CALL sp_determinar_limite_creditos(...)` en [`backend/api/matricula/creditos.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/creditos.php#L16-L21).
  - `CALL sp_cancelar_reserva_timeout(...)` en [`backend/api/matricula/timeout.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/timeout.php#L20-L24) (y en [`posicion.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/posicion.php#L65), aunque allí queda bloqueado por un bug que se detalla en la sección de errores).
  - `SELECT fn_validar_cronograma(...)` en [`backend/api/auth/login.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/auth/login.php#L55).
  - `SELECT fn_validar_requisitos_completos(...)` en [`backend/api/portafolio/estado.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/portafolio/estado.php#L30), [`backend/api/portafolio/subir.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/portafolio/subir.php#L80) y [`backend/api/cola/ingresar.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/ingresar.php#L18).
  - `SELECT fn_validar_cruces_horario(...)` en [`backend/api/matricula/proforma.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/proforma.php#L85).
  - `SELECT * FROM vw_ficha_matricula` en [`backend/api/reportes/generar_ficha.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/reportes/generar_ficha.php#L21).
- **Infraestructura HTTP limpia:** Cabeceras CORS ([`cors.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/config/cors.php)), helpers JSON ([`response.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/helpers/response.php)), firma HMAC-SHA256 ([`auth_middleware.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/helpers/auth_middleware.php)) y carga física de archivos JPG/PNG ≤ 2 MB ([`subir.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/portafolio/subir.php)).

### 3. Frontend React (`frontend/`)
- **Flujo completo de 5 pantallas operativas:** [`LoginPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/LoginPage.jsx), [`PortafolioPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/PortafolioPage.jsx), [`ColaVirtualPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/ColaVirtualPage.jsx), [`MatriculaPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/MatriculaPage.jsx) y [`ConfirmacionPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/ConfirmacionPage.jsx), apoyadas por [`Navbar.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/components/Navbar.jsx), [`CountdownTimer.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/components/CountdownTimer.jsx) y [`ScheduleGrid.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/components/ScheduleGrid.jsx).
- **Visualización semanal de horarios y alerta de cruces:** `ScheduleGrid.jsx` renderiza la grilla Lunes–Sábado (`08:00` a `18:00`) y resalta en rojo los bloques en conflicto recibidos del backend.

### 4. Modelo Relacional (`modelo_relacional.pdf`)
- **Coincidencia estructural 100% con `01_schema.sql`:** Las 18 tablas, todos los nombres de columnas, tipos de datos (`BOOLEAN` representado como `TINYINT(1)` e `INT` como `INT(11)` en MySQL Workbench), llaves primarias/foráneas (23 FKs) y las 2 vistas (`vw_catalogo_oferta_academica` y `vw_ficha_matricula`) coinciden exactamente con el DDL de [`database/01_schema.sql`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/01_schema.sql).

---

## ⚠️ Errores críticos o cosas que te harían perder puntos

### 2.1. Base de Datos MySQL (`database/`)

1. **AUSENCIA TOTAL DE TRIGGERS (0 Triggers — Pérdida directa de puntos):**
   - No existe ningún `CREATE TRIGGER` en [`database/`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/) (ni archivo de triggers, ni mención dentro de [`database_completo.sql`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/database_completo.sql)).
   - En una evaluación de Base de Datos que exige explícitamente triggers, esto penaliza la rúbrica de forma directa. Faltan disparadores clave de integridad y auditoría:
     - **Inmutabilidad de matrícula confirmada (`BEFORE UPDATE` en `matricula`):** Impedir a nivel de BD que una matrícula con `OLD.estado = 'CONFIRMADA'` o `OLD.es_editable = FALSE` vuelva a `PROFORMA` o modifique `total_creditos` / `id_pago` mediante SQL directo (actualmente solo se valida en el SP, pero un `UPDATE` directo lo vulnera).
     - **Protección de `detalle_matricula` (`BEFORE INSERT` y `BEFORE DELETE`):** Bloquear inserciones o eliminaciones si la matrícula padre no está en `'PROFORMA'` con `es_editable = TRUE`.
     - **Integridad de vacantes (`BEFORE UPDATE` en `seccion`):** Garantizar que `vacantes_disponibles` nunca sea `< 0` ni `> vacantes_totales`, y sincronizar automáticamente `estado = IF(NEW.vacantes_disponibles = 0, 'CERRADA', 'ABIERTA')`.
     - **Validación de rango horario (`BEFORE INSERT` / `BEFORE UPDATE` en `horario_seccion`):** Validar con `SIGNAL SQLSTATE '45000'` que `hora_fin > hora_inicio`.
     - **Auditoría transaccional (`AFTER INSERT` / `AFTER UPDATE` en `matricula`):** Registrar cambios de estado (`PROFORMA` → `CONFIRMADA` / `CANCELADA`) en una tabla `auditoria_matricula`.

2. **Falta de Procedimientos Almacenados CRUD:**
   - Los 5 SPs existentes cubren únicamente el flujo transaccional de matrícula/timeout/créditos.
   - No existen SPs CRUD para los demás módulos activos del sistema (subir documento de portafolio, ingresar/avanzar en cola virtual, crear/reactivar proforma, registrar pago) ni SPs de mantenimiento CRUD para entidades maestras (`estudiante`, `curso`, `seccion`, `docente`, `pago_matricula`), por lo que el backend PHP ejecuta `INSERT`, `UPDATE` y `DELETE` directos sobre la BD.

3. **`sp_confirmar_matricula` NO valida el pago ([`database/02_stored_procedures.sql:258-341`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/02_stored_procedures.sql#L258-L341)):**
   - El SP lee `m.id_pago INTO v_id_pago` (línea 280), pero **jamás comprueba si `v_id_pago IS NULL`** ni verifica en `pago_matricula` que el estado del pago sea `'PAGADO'` o `'EXONERADO'`.
   - En consecuencia, un alumno sin pago (como el alumno `5`, `2021-119099`, que no tiene fila en `pago_matricula`) puede confirmar su matrícula sin haber pagado, contradiciendo directamente **CU-06**, **RF-18**, **RF-19** y [`ARQUITECTURA_Y_ESTRUCTURA.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/ARQUITECTURA_Y_ESTRUCTURA.md#L165).

4. **Reglas académicas incompletas o sin protección en SPs (`database/02_stored_procedures.sql`):**
   - **Prerrequisitos sin validar:** Existe la tabla `prerrequisito_curso` con el registro `(6, 1)` (*Inteligencia Artificial* exige *Base de Datos II*), pero ni `sp_matricular_curso` ni ningún otro SP/función la consulta. Tampoco existe una tabla de historial académico / cursos aprobados para verificar qué cursos aprobó el estudiante.
   - **Adelanto de cursos sin restricción (`IS-601`, ciclo 6):** `sp_matricular_curso` no valida la regla de `RF-12` / `CU-04` según la cual solo estudiantes `DESTACADO` (`promedio_ponderado >= 14.00`) pueden adelantar asignaturas de ciclos superiores. Hoy un estudiante `REGULAR` o `ESPECIAL` puede matricularse en `IS-601`.
   - **Falta `EXIT HANDLER` en `sp_cancelar_reserva_timeout` ([líneas 348-394](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/02_stored_procedures.sql#L348-L394)):** Si ocurre un error SQL dentro de `START TRANSACTION`, no hay `ROLLBACK` automático.
   - **Falta bloqueo `FOR UPDATE` y tope superior en `sp_desmatricular_curso` ([líneas 230-247](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/02_stored_procedures.sql#L230-L247)):** Incrementa `vacantes_disponibles + 1` sin `SELECT ... FOR UPDATE` sobre `seccion` y sin verificar `vacantes_disponibles < vacantes_totales`.

5. **Errores de diseño SQL, orden de ejecución y datos semilla:**
   - **Función `DETERMINISTIC` usando `NOW()`:** En [`database/03_functions.sql:21`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/03_functions.sql#L21), `fn_validar_cronograma` está marcada como `DETERMINISTIC`, aunque depende de `NOW()` y de lecturas en tabla. Debe declararse `NOT DETERMINISTIC READS SQL DATA` (y contemplar `SET GLOBAL log_bin_trust_function_creators = 1;` o privilegios si el servidor tiene binary logging activo).
   - **Filtro faltante en `fn_validar_cruces_horario` ([`03_functions.sql:63-72`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/03_functions.sql#L63-L72)):** No filtra `dm1.estado <> 'LIBERADO' AND dm2.estado <> 'LIBERADO'`.
   - **Orden lógico de los archivos modulares:** `02_stored_procedures.sql` se numera antes que `03_functions.sql`, aunque `sp_confirmar_matricula` invoca a `fn_validar_cruces_horario`. Aunque MySQL resuelve nombres de funciones en tiempo de ejecución, el orden correcto de compilación limpia es: `01_schema` → `02_functions` → `03_stored_procedures` → `04_triggers` → `05_views` → `06_seeds`.
   - **Inconsistencia de condición académica en `06_estudiantes_reales.sql` y `database_completo.sql` ([líneas 1055-1114](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/database_completo.sql#L1055-L1114)):** 12 estudiantes con promedio entre `14.00` y `14.80` (`2024-119004`, `10`, `15`, `18`, `22`, `31`, `35`, `42`, `47`, `53`, `55`, `59`, `66`) están insertados con `condicion_academica = 'REGULAR'` y `creditos_permitidos = 23`, mientras que `sp_determinar_limite_creditos` establece `>= 14.00` como `'DESTACADO'` (`28` créditos). Al iniciar sesión y llamar a `creditos.php`, el SP les cambia la condición a `DESTACADO`, generando discordancia entre el dato sembrado y el calculado.
   - **Semillas sin matrículas confirmadas:** Ni [`05_seeds.sql`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/05_seeds.sql) ni [`database_completo.sql`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/database_completo.sql) incluyen una matrícula `CONFIRMADA` con `detalle_matricula`, por lo que `vw_ficha_matricula` y cualquier vista de reporte de matriculados nacen vacíos al importar el script.

---

### 2.2. Backend PHP (`backend/`)

1. **BUG CRÍTICO — Timeout automático inoperante y código muerto en [`backend/api/cola/posicion.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/posicion.php#L18-L72):**
   - Al inicio del archivo (líneas 18–25) se ejecuta:
     ```sql
     UPDATE cola_virtual SET estado_turno = 'EXPIRADO'
     WHERE estado_turno = 'TURNO_HABILITADO' AND fecha_expiracion IS NOT NULL AND fecha_expiracion < NOW()
     ```
   - Esto provoca dos fallos graves:
     1. **Los usuarios que abandonan la cola/matrícula nunca liberan sus vacantes reservadas**, porque ese `UPDATE` marca el turno como `'EXPIRADO'` sin llamar a `sp_cancelar_reserva_timeout`.
     2. **El bloque de las líneas 60–72 se vuelve código muerto** para el usuario actual cuando su reloj vence en la cola: la línea 18 ya cambió su `estado_turno` a `'EXPIRADO'`, por lo que cae en la línea 42 y **nunca ejecuta `CALL sp_cancelar_reserva_timeout`** (línea 65).

2. **Consultas SQL directas sueltas en lugar de SPs y Vistas:**
   - **Vista `vw_catalogo_oferta_academica` sin usar:** [`backend/api/matricula/catalogo.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/catalogo.php#L16-L57) ignora la vista de oferta académica y ejecuta un patrón **N+1** con múltiples consultas directas (`curso`, luego `seccion` por curso, luego `horario_seccion` por sección).
   - **Bug de ordenamiento en `catalogo.php:39`:** Usa `ORDER BY FIELD(dia_semana, 'LUNES', 'MARTES', 'MIÉRCOLES', 'JUEVES', 'VIERNES', 'SÁBADO')` con tildes, pero el `ENUM` en BD es `'MIERCOLES'` y `'SABADO'` (sin tildes). `FIELD()` devuelve `0` para esos dos días, colocándolos antes que `LUNES`.
   - **DML directo disperso en PHP:** [`cola/ingresar.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/ingresar.php), [`cola/posicion.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/posicion.php), [`portafolio/subir.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/portafolio/subir.php) y [`matricula/perfil.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/perfil.php) ejecutan `INSERT`/`UPDATE`/`DELETE` directos en lugar de encapsularlos en SPs.
   - **Comparación con valores de ENUM inexistentes:** `cola/ingresar.php` (líneas 39 y 91) y `cola/posicion.php` (línea 42) evalúan `'CANCELADA'` en `cola_virtual.estado_turno` (ENUM real: `'EN_ESPERA', 'TURNO_HABILITADO', 'EN_MATRICULA', 'EXPIRADO', 'FINALIZADO'`) y `'EXPIRADA'` en `matricula.estado` (ENUM real: `'PROFORMA', 'CONFIRMADA', 'CANCELADA', 'ANULADA'`).
   - **Posible condición de carrera en `cola/ingresar.php:46-55`:** Calcula `MAX(posicion) + 1` fuera de transacción con bloqueo; bajo concurrencia real dos estudiantes podrían obtener la misma posición `#1` simultáneamente.

3. **BUG FUNCIONAL — Estado de pago siempre `PENDIENTE` en [`backend/api/matricula/proforma.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/proforma.php#L18-L27):**
   - `proforma.php` hace `LEFT JOIN pago_matricula pm ON m.id_pago = pm.id_pago`.
   - Como `matricula.id_pago` nace `NULL` y recién se asigna dentro de [`confirmar.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/confirmar.php#L49-L52), **durante toda la pantalla de matrícula el estado de pago se muestra erróneamente como `PENDIENTE` en rojo**, incluso para los estudiantes `3` y `4` que sí tienen pago `'PAGADO'` en `pago_matricula`.

4. **Vulnerabilidades de seguridad y validaciones incompletas:**
   - **IDOR y ausencia de control de estado en [`backend/api/reportes/generar_ficha.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/reportes/generar_ficha.php#L9-L29):** No llama a `verificar_token()` ni valida que la matrícula pertenezca al estudiante autenticado (cualquier persona puede consultar la ficha de otro alumno cambiando `?id=1`, `?id=2`, etc.). Además no filtra `estado_matricula = 'CONFIRMADA'`, emitiendo una "Ficha Oficial de Matrícula" para una proforma sin confirmar o cancelada.
   - **Backdoor de contraseña en [`backend/api/auth/login.php:49`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/auth/login.php#L49):** La expresión `password_verify($password, $estudiante['password_hash']) || ($password === '123456')` omite el hash criptográfico y permite entrar con `'123456'` sin importar qué hash tenga el registro en MySQL.
   - **Tokens sin expiración ni revocación:** [`auth_middleware.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/helpers/auth_middleware.php#L23-L60) incluye `timestamp` en el payload del token pero nunca verifica si expiró; [`logout.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/auth/logout.php) no invalida el token en el servidor (RF-02 incompleto).
   - **Validación débil de archivos en [`portafolio/subir.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/portafolio/subir.php#L35-L45):** Solo valida la extensión del nombre de archivo (no valida el MIME real con `finfo_file()` ni `getimagesize()`) y crea carpetas con permisos `0777`.
   - **Recuperación de contraseña simulada en [`auth/recuperar.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/auth/recuperar.php):** Solo verifica código + correo y responde un mensaje de éxito, sin generar token temporal ni actualizar `password_hash` en BD.

---

### 2.3. Coherencia con Mockups, Requerimientos y Casos de Uso

#### A. Brechas entre Mockups / Casos de Uso y la Implementación Real

| Pantalla / Módulo | Referencia | Implementación Actual | Brechas Detectadas (Qué falta o quedó a medias) |
| :--- | :--- | :--- | :--- |
| **Login y Recuperación** | [`mockups/inicio_sesion.png`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/mockups/inicio_sesion.png), RF-01 a RF-04, `CU-01` | [`LoginPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/LoginPage.jsx), [`login.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/auth/login.php), [`recuperar.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/auth/recuperar.php) | • Falta botón de ojo para mostrar/ocultar contraseña.<br>• Falta botón rápido de prueba para alumno **ESPECIAL** (`2021-119099`, 11 cr.) en `LoginPage.jsx`.<br>• RF-03 (`Actualizar Contraseña`) está a medias: no existe flujo real de cambio de contraseña.<br>• Mockup muestra marca *"Universidad Sideral"* mientras la app usa *"UNJBG"*. |
| **Portafolio de Admisión** | [`mockups/portafolio.png`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/mockups/portafolio.png), RF-05, RF-06, `CU-02` | [`PortafolioPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/PortafolioPage.jsx), [`estado.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/portafolio/estado.php), [`subir.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/portafolio/subir.php) | • [`PortafolioPage.jsx:50,107`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/PortafolioPage.jsx#L50) solo considera `ENTREGADO` (si en BD pasa a `VALIDADO`, la UI lo muestra como no entregado).<br>• Si un archivo ya está `ENTREGADO`, la UI oculta el botón y no permite reemplazarlo (aunque `subir.php` sí soporta `ON DUPLICATE KEY UPDATE`).<br>• Falta la indicación del mockup en DNI (*"Imagen visible de ambas caras"*). |
| **Cola Virtual y Timer** | [`mockups/cola.png`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/mockups/cola.png), RF-07 a RF-09, `CU-03` | [`ColaVirtualPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/ColaVirtualPage.jsx), [`CountdownTimer.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/components/CountdownTimer.jsx), [`ingresar.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/ingresar.php), [`posicion.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/posicion.php) | • Faltan varios indicadores prometidos en `mockups/cola.png`: anillo circular de progreso, **"Turno en atención N.º X"**, barra de progreso, **"Hay N estudiantes antes que tú"** y tarjeta **"Posición X de Y"**.<br>• `CU-03` indica redirección automática al panel al activarse el turno; la UI actual exige clic manual (útil en demo, pero difiere de `CU-03`).<br>• `CountdownTimer.jsx` lee `localStorage.getItem("turno_segundos")` solo al montar y **no** lo actualiza ni consulta al servidor, por lo que recargar la página (`F5`) en `MatriculaPage` reinicia visualmente los 5 minutos. |
| **Matrícula, Créditos y Horario** | [`mockups/matricula.png`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/mockups/matricula.png), RF-10 a RF-18, `CU-04`, `CU-05` | [`MatriculaPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/MatriculaPage.jsx), [`ScheduleGrid.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/components/ScheduleGrid.jsx) | • Falta la **tarjeta leyenda de clasificación** (`Especial`, `Regular`, `Destacado`) y los **"Créditos preestablecidos del ciclo"** mostrados en `mockups/matricula.png` y `UC_VerCreditos`.<br>• No restringe ni distingue visualmente cursos de adelanto (`IS-601`) solo para `DESTACADO` (`RF-12`, `UC_Adelanto`).<br>• `puedeConfirmar` en [`MatriculaPage.jsx:157-161`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/MatriculaPage.jsx#L157-L161) **no verifica** que `estado_pago === 'PAGADO'`.<br>• `ScheduleGrid.jsx` solo cubre de `08:00` a `18:00` con pasos de 1 hora exacta (si hubiera cursos a las `19:00` o con minutos `:30`, no se dibujan bien). |
| **Confirmación y Ficha PDF** | RF-19 a RF-21, `CU-06`, [`validacion.puml`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/diagramas/secuencia/validacion.puml) | [`ConfirmacionPage.jsx`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/ConfirmacionPage.jsx), [`confirmar.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/confirmar.php), [`generar_ficha.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/reportes/generar_ficha.php) | • [`ConfirmacionPage.jsx:36,102`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/ConfirmacionPage.jsx#L36) usa fallbacks hardcodeados (`\|\| 1` para `matId` y `\|\| 12` para `total_creditos`, erróneo para alumnos `ESPECIAL` que llevan ≤ 11 cr.).<br>• `generar_ficha.php` **no genera un PDF binario real** (FPDF/DomPDF como afirman `04_views.sql`, `CU-06` y `validacion.puml`), sino HTML con `window.print()`.<br>• El QR en `generar_ficha.php:275-278` es un texto estático `[ CÓDIGO QR DE VERIFICACIÓN ] UNJBG-VERIFIED-2026`, no un código QR real del `codigo_verificacion` SHA-256. |

#### B. Contradicciones graves entre la documentación `.md` y el sistema real (Alto riesgo ante preguntas del jurado)

1. **[`README.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/README.md#L70-L106):**
   - Indica que el script crea la base de datos `sistema_matricula_unjbg` (en [`01_schema.sql:8`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/01_schema.sql#L8) se llama `sistema_matricula`).
   - Lista cuentas de prueba que **no existen** en `05_seeds.sql` (`password123`, *Carlos Mendoza*, *Lucía Paredes*, *Ana Sofía Quispe* `2022-119015`, *Diego Huamán* `2021-119030`, *Juan Pérez* `2023-119001`). Las reales son `123456` con *Juan Carlos Pérez* (`2026-119001`), *María Fernanda Gómez* (`2026-119002`), *Kevin Arnold Mamani* (`2023-119010`), *Andrea Sofía López* (`2022-119005`) y *Christian David Huanca* (`2021-119099`).
2. **[`INFORME_FINAL_Y_SUSTENTACION.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/INFORME_FINAL_Y_SUSTENTACION.md#L59-L119):**
   - En la guía de demostración pide matricular *"Cálculo I"* y *"Física General"* (cursos inexistentes en `05_seeds.sql`) e iniciar sesión con *"Carlos Mendoza"*.
   - Afirma que Alumno Especial es `PPA < 12.0` y Regular `12.0 <= PPA < 14.0`, mientras que [`sp_determinar_limite_creditos`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/02_stored_procedures.sql#L39-L54) evalúa `< 11.00` y `11.00 a 13.99`.
   - Declara en el encabezado *"100% Operativo y Validado"* cuando faltan triggers, reportes y fallan validaciones descritas en el mismo informe.
3. **[`DOCUMENTACION_BD.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/DOCUMENTACION_BD.md#L13-L303):**
   - La sección 1 dice *"15 entidades normalizadas en 3FN"*, cuando en realidad hay **18 tablas**.
   - Omite el campo `created_at` en el diccionario y diagrama Mermaid de 10 tablas que sí lo tienen en `01_schema.sql`.
   - Documenta valores `DEFAULT` incorrectos: `pago_matricula.estado` como `'PENDIENTE'` (en SQL es `'PAGADO'`), `matricula.monto_total` como `0.00` (en SQL es `120.00`).
   - Describe `pago_matricula` → `matricula` como relación `1:1`, pero `matricula.id_pago` no tiene restricción `UNIQUE` en `01_schema.sql`.
4. **[`ARQUITECTURA_Y_ESTRUCTURA.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/ARQUITECTURA_Y_ESTRUCTURA.md#L55-L104):**
   - Lista archivos inexistentes en el repositorio: `backend/helpers/validator.php`, `backend/api/matricula/pago_estado.php`, `QueueCard.jsx`, `CourseCard.jsx`, `ProformaTable.jsx`, `ConflictAlert.jsx`, `WaitingRoomPage.jsx` y afirma usar `React Router DOM` (no está en `package.json`).
5. **[`ESPECIFICACION_CASOS_DE_USO.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/diagramas/casos-de-uso/ESPECIFICACION_CASOS_DE_USO.md) y [`diagramas/secuencia/*.puml`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/diagramas/secuencia/):**
   - Mencionan *"Laravel Sanctum / JWT"*, tablas inexistentes (`detalle_proforma`, `proforma_bloqueo`), y rutas de API obsoletas (`/api/v1/cola/posicion`, `/api/login.php`, `/api/cola.php`, `/api/matricular.php`, `/api/portafolio_upload.php`, `/api/generar_pdf.php`).

---

### 2.4. Reportes Importantes (Faltante Crítico para Sustentación)

Actualmente el sistema **solo cuenta con 1 reporte transaccional individual**: la ficha de matrícula por estudiante ([`vw_ficha_matricula`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/04_views.sql#L14-L57) consumida por [`generar_ficha.php`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/reportes/generar_ficha.php)).

**No existe ningún reporte consolidado, estadístico ni de control académico** (ni vistas SQL, ni procedimientos de reporte, ni endpoints PHP, ni vista/modal de reportes) para demostrar la potencia de SQL ante el docente.

#### Reportes indispensables que deberían existir antes de la sustentación:

| Vista / Reporte Sugerido | Qué muestra en la sustentación | Tablas Involucradas | Estado Actual |
| :--- | :--- | :--- | :---: |
| **1. `vw_reporte_matriculados_curso`** | Matriculados confirmados vs en proforma por asignatura, ciclo, sección (A/B), turno, docente y % de ocupación. | `curso`, `seccion`, `periodo_academico`, `docente`, `detalle_matricula`, `matricula` | ❌ No existe |
| **2. `vw_reporte_vacantes_disponibles`** | Monitor de vacantes totales, ocupadas (`vacantes_totales - vacantes_disponibles`), disponibles y estado (`ABIERTA`/`CERRADA`/crítica). | `seccion`, `curso`, `periodo_academico`, `docente` | ❌ No existe |
| **3. `vw_reporte_pagos_recaudacion`** | Estado de pagos por estudiante, nro. de operación, monto y resumen de recaudación por periodo (`PAGADO`, `PENDIENTE`, `EXONERADO`, `RECHAZADO`). | `pago_matricula`, `estudiante`, `periodo_academico`, `matricula` | ❌ No existe |
| **4. `vw_reporte_condicion_academica`** | Distribución de estudiantes por condición (`ESPECIAL`, `REGULAR`, `DESTACADO`), promedio ponderado, créditos permitidos vs créditos matriculados y estado de matrícula. | `estudiante`, `escuela_profesional`, `matricula` | ❌ No existe |
| **5. `vw_reporte_portafolio_ingresantes`** | Control de ingresantes (`es_ingresante = TRUE`): cuántos de los 4 documentos obligatorios han entregado y si están aptos para pasar a cola. | `estudiante`, `portafolio_documento`, `tipo_documento_requisito` | ❌ No existe |
| **6. `vw_reporte_carga_docente`** | Carga horaria y cantidad de alumnos matriculados por cada docente y sección. | `docente`, `seccion`, `curso`, `horario_seccion`, `detalle_matricula` | ❌ No existe |

> **Nota académica sobre Historial Académico:** El esquema actual (`01_schema.sql`) **no posee** una tabla `historial_academico` ni registro de notas de ciclos anteriores (solo almacena `promedio_ponderado` acumulado en `estudiante`). Si en la sustentación se promete un reporte de historial académico o validación real de cursos aprobados para `prerrequisito_curso`, se debe agregar la tabla `historial_academico` (o acotar explícitamente en la documentación que el historial de ciclos previos pertenece al sistema académico externo).

---

### 2.5. Modelo Relacional (`modelo_relacional.pdf` y `diagramas/`)

#### Verificación 1 a 1 (`modelo_relacional.pdf` vs `database/01_schema.sql`):
- **Tablas (18/18):** Todas las tablas coinciden exactamente en nombre y columnas: `facultad`, `escuela_profesional`, `sede`, `periodo_academico`, `cronograma_matricula`, `tipo_documento_requisito`, `estudiante`, `portafolio_documento`, `cola_virtual`, `plan_estudios`, `curso`, `prerrequisito_curso`, `docente`, `seccion`, `horario_seccion`, `pago_matricula`, `matricula`, `detalle_matricula`.
- **Vistas (2/2):** Aparecen `vw_catalogo_oferta_academica` y `vw_ficha_matricula`.
- **Relaciones:** Las 23 llaves foráneas y la relación reflexiva `curso` → `prerrequisito_curso` coinciden con las cardinalidades dibujadas en MySQL Workbench.

#### Observaciones que restan puntos:
1. **Etiquetas truncadas en [`modelo_relacional.pdf`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/modelo_relacional.pdf):** Al exportar con cajas estrechas en MySQL Workbench, múltiples nombres de tablas y tipos aparecen cortados con `...` (`escuela_profesio...`, `cronograma_matric...`, `periodo_academi...`, `portafolio_documen...`, `tipo_documento_requisi...`, `prerrequisito_cur...`, `detalle_matric...`, `ENUM(...)`, `DECIMAL(4,...`). En sustentación o revisión impresa impide verificar al 100% los tipos sin abrir el `.sql`.
2. **Desfase con [`DOCUMENTACION_BD.md`](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/DOCUMENTACION_BD.md):** El diagrama Mermaid y el diccionario de datos omiten `created_at`, tienen defaults erróneos y declaran `1:1` entre `pago_matricula` y `matricula` sin `UNIQUE` en `matricula.id_pago`.
3. **Actualización obligatoria tras correcciones:** Si hoy se agrega una tabla `auditoria_matricula` (para triggers), una restricción `UNIQUE(id_pago)` o las nuevas vistas de reporte, **se deberá re-exportar `modelo_relacional.pdf`** desde MySQL Workbench para conservar la coincidencia al 100%.

---

## 🛠️ Plan paso a paso de lo que debemos corregir o completar hoy antes de generar el paquete final de entrega

El plan está ordenado por prioridad de impacto en la nota (de bloqueantes de rúbrica a pulido de entrega):

### Fase 1 (P0 — Crítico): Completar y blindar la Base de Datos MySQL (`database/`)
1. **Agregar tabla de auditoría y crear `database/04_triggers.sql` (mínimo 5 triggers demostrables):**
   - Agregar tabla `auditoria_matricula` (`id_auditoria`, `id_matricula`, `accion`, `estado_anterior`, `estado_nuevo`, `detalle`, `fecha_evento`) en `01_schema.sql`.
   - Implementar triggers:
     1. `trg_matricula_bloquear_edicion` (`BEFORE UPDATE` en `matricula`): impide modificar una matrícula cuando `OLD.estado = 'CONFIRMADA'` o `OLD.es_editable = FALSE` (excepto transición controlada si aplica, lanzando `SIGNAL SQLSTATE '45000'`).
     2. `trg_detalle_proteger_confirmada_ins` y `trg_detalle_proteger_confirmada_del` (`BEFORE INSERT` / `BEFORE DELETE` en `detalle_matricula`): bloquea cambios si la matrícula no está en `'PROFORMA'` con `es_editable = TRUE`.
     3. `trg_seccion_validar_vacantes` (`BEFORE UPDATE` en `seccion`): impide `vacantes_disponibles < 0` o `> vacantes_totales` y sincroniza `estado` (`ABIERTA`/`CERRADA`).
     4. `trg_horario_validar_horas` (`BEFORE INSERT` / `BEFORE UPDATE` en `horario_seccion`): exige `NEW.hora_fin > NEW.hora_inicio`.
     5. `trg_matricula_auditoria_update` (`AFTER UPDATE` en `matricula`): registra en `auditoria_matricula` cada cambio de estado (`PROFORMA` → `CONFIRMADA` / `CANCELADA`).
2. **Corregir reglas de negocio en Procedimientos Almacenados y Funciones:**
   - En `sp_confirmar_matricula`: validar obligatoriamente que `v_id_pago IS NOT NULL` y que exista en `pago_matricula` con `estado IN ('PAGADO', 'EXONERADO')`; si no, devolver código `402` o `400` con mensaje claro.
   - En `sp_matricular_curso`: restringir cursos con `ciclo > 5` (como `IS-601`) solo a estudiantes con `condicion_academica = 'DESTACADO'`.
   - En `sp_desmatricular_curso`: agregar `SELECT vacantes_disponibles, vacantes_totales ... FOR UPDATE` y validar que no supere `vacantes_totales`.
   - En `sp_cancelar_reserva_timeout`: añadir `DECLARE EXIT HANDLER FOR SQLEXCEPTION` con `ROLLBACK`.
   - En `fn_validar_cronograma`: cambiar `DETERMINISTIC` por `NOT DETERMINISTIC READS SQL DATA`.
   - En `fn_validar_cruces_horario`: filtrar `AND dm1.estado <> 'LIBERADO' AND dm2.estado <> 'LIBERADO'`.
3. **Añadir Procedimientos Almacenados CRUD completos (`03_stored_procedures.sql`):**
   - SPs transaccionales/operativos faltantes para que PHP no haga DML suelto: `sp_registrar_documento_portafolio`, `sp_ingresar_cola_virtual`, `sp_obtener_o_crear_proforma`.
   - SPs CRUD de mantenimiento administrativo para entidades clave (al menos `sp_crud_estudiante`, `sp_crud_curso`, `sp_crud_seccion` o procedimientos separados `sp_crear_*`, `sp_actualizar_*`, `sp_eliminar_*`, `sp_listar_*` según estilo del curso).
4. **Corregir semillas y reordenar scripts ejecutables:**
   - Ajustar en `06_estudiantes_reales.sql` los 12 alumnos con promedio `>= 14.00` a `DESTACADO` (`28` créditos).
   - Agregar en `05_seeds.sql` al menos 1 o 2 matrículas ya en estado `'CONFIRMADA'` (con su `detalle_matricula` y `pago_matricula`) para que `vw_ficha_matricula` y todas las vistas de reportes devuelvan datos reales inmediatamente después de importar.
   - Ordenar la secuencia de ejecución: `01_schema.sql` → `02_functions.sql` → `03_stored_procedures.sql` → `04_triggers.sql` → `05_views.sql` → `06_seeds.sql` → `07_estudiantes_reales.sql`, y regenerar `database_completo.sql`.

### Fase 2 (P0/P1): Implementar Vistas y Reportes para Sustentación
1. **Agregar 6 vistas de reporte en `05_views.sql`:** `vw_reporte_matriculados_curso`, `vw_reporte_vacantes_disponibles`, `vw_reporte_pagos_recaudacion`, `vw_reporte_condicion_academica`, `vw_reporte_portafolio_ingresantes` y `vw_reporte_carga_docente`.
2. **Crear endpoint PHP de reportes (`backend/api/reportes/estadisticas.php`):** En PHP puro con PDO consultando directamente las 6 vistas (opcionalmente un botón/modal de *"Reportes Académicos"* en el frontend o demostración directa vía endpoint/SQL en `pruebas_mysql.txt`).
3. **Ampliar `database/pruebas_mysql.txt`:** Agregar casos de prueba ejecutables para los nuevos **triggers** (intento de editar matrícula confirmada, vacantes negativas, auditoría), **SPs CRUD** y los **6 reportes** con `SELECT * FROM vw_reporte_...`.

### Fase 3 (P1): Corregir Bugs Críticos y Seguridad en Backend PHP (`backend/`)
1. **Reparar `backend/api/cola/posicion.php`:** Eliminar el `UPDATE` masivo ciego de las líneas 18–25 o reemplazarlo por una iteración/SP que invoque `sp_cancelar_reserva_timeout` para cada turno expirado, asegurando que al expirar el tiempo las vacantes reservadas se restituyan en la BD.
2. **Refactorizar `backend/api/matricula/catalogo.php`:** Consultar `vw_catalogo_oferta_academica` (eliminando el N+1) y corregir `FIELD(dia_semana, 'LUNES', 'MARTES', 'MIERCOLES', 'JUEVES', 'VIERNES', 'SABADO')` sin tildes.
3. **Reparar `backend/api/matricula/proforma.php`:** Obtener el estado de pago real buscando el pago del estudiante en `pago_matricula` para el periodo activo (`WHERE id_estudiante = ? AND id_periodo = ?`) aunque `matricula.id_pago` aún sea `NULL`, para que el indicador `PAGADO`/`PENDIENTE` sea verídico antes de confirmar.
4. **Asegurar `backend/api/reportes/generar_ficha.php`:**
   - Exigir autenticación/propiedad (token por `Authorization` o token firmado temporal en query para descarga en nueva pestaña).
   - Filtrar `AND estado_matricula = 'CONFIRMADA'` para no emitir fichas de proformas sin confirmar.
   - Generar un código QR real (SVG en PHP o QR en cliente JS con el `codigo_verificacion` SHA-256) en lugar del texto `[ CÓDIGO QR DE VERIFICACIÓN ]`.
5. **Endurecer autenticación y carga de archivos:**
   - Verificar que el hash bcrypt en seeds corresponda a `'123456'` y **eliminar** el backdoor `|| ($password === '123456')` de `login.php`.
   - Validar expiración de token en `auth_middleware.php` e invalidación real en `logout.php` (o tabla de sesiones/tokens revocados).
   - Validar MIME real con `finfo_file` en `portafolio/subir.php` y cambiar `0777` por `0755`.
   - Migrar las operaciones DML de `cola/ingresar.php`, `portafolio/subir.php` y `matricula/perfil.php` a los nuevos SPs.
   - Implementar flujo real o claramente acotado de `recuperar.php` (si se promete RF-03 completo, agregar tabla/campos de reset y cambio de contraseña).

### Fase 4 (P2): Alinear Frontend React (`frontend/`) con Mockups y Casos de Uso
1. **`LoginPage.jsx`:** Agregar botón de ojo para mostrar/ocultar contraseña y añadir el botón rápido para la cuenta `ESPECIAL` (`2021-119099`).
2. **`PortafolioPage.jsx`:** Considerar válidos tanto `'ENTREGADO'` como `'VALIDADO'`, habilitar botón *"Reemplazar"* si desea actualizar un archivo ya subido, y añadir la nota guía en DNI (*"Imagen visible de ambas caras"*).
3. **`ColaVirtualPage.jsx` y `CountdownTimer.jsx`:** Agregar los indicadores visuales de `mockups/cola.png` (turno en atención actual, cantidad exacta de estudiantes delante, posición `X de Y`, barra/anillo de progreso) y sincronizar el temporizador contra `fecha_expiracion` del servidor / `localStorage` en cada segundo para que un `F5` no reinicie los 5 minutos.
4. **`MatriculaPage.jsx` y `ConfirmacionPage.jsx`:**
   - Mostrar la tarjeta leyenda de condiciones (`Especial`, `Regular`, `Destacado`) como en `mockups/matricula.png`.
   - Indicar visualmente qué cursos son de adelanto (`Ciclo 6 - Solo Destacados`) y deshabilitar su botón si el estudiante no es `DESTACADO`.
   - Verificar `proforma?.estado_pago === 'PAGADO'` en `puedeConfirmar`.
   - Eliminar los fallbacks `|| 12` y `|| 1` en `ConfirmacionPage.jsx`.

### Fase 5 (P2): Sincronizar Modelo Relacional, Diagramas, Documentación y Prueba Final
1. **Re-exportar `modelo_relacional.pdf`:** Ampliar las cajas en MySQL Workbench para que no aparezcan nombres ni tipos cortados con `...`, e incluir `auditoria_matricula` y las nuevas vistas/índices.
2. **Unificar toda la documentación `.md` y diagramas `.puml`:**
   - Corregir `README.md` (BD `sistema_matricula` y cuentas reales de `05_seeds.sql`).
   - Corregir `INFORME_FINAL_Y_SUSTENTACION.md` (cursos reales, umbrales reales `< 11.00`, `11.00-13.99`, `>= 14.00`, usuario real).
   - Corregir `DOCUMENTACION_BD.md` (18/19 tablas, incluir `created_at`, defaults reales y cardinalidades reales).
   - Corregir `ARQUITECTURA_Y_ESTRUCTURA.md`, `ESPECIFICACION_CASOS_DE_USO.md` y `diagramas/secuencia/*.puml` para que reflejen los nombres reales de archivos, tablas y endpoints PHP.
3. **Verificación integral pre-empaquetado:**
   - Importar `database_completo.sql` desde cero en MySQL limpio (sin errores ni warnings).
   - Ejecutar de principio a fin `database/pruebas_mysql.txt` (SPs, funciones, triggers, CRUD, vistas y reportes).
   - Probar en navegador los 5 escenarios: Ingresante bloqueado → subida 4 docs → Cola → Regular (cruce + retiro + confirmación) → Destacado (28 cr. + adelanto) → Especial (11 cr.) → Timeout 5 min → Ficha oficial → Reportes.


---

## ✅ Estado de Cierre de Auditoría (Fases 1 a 5 Aplicadas)

Todas las brechas técnicas y documentales identificadas en esta auditoría fueron resueltas en 5 fases incrementales:

| Fase | Alcance Ejecutado | Commit | Estado |
| :---: | :--- | :---: | :---: |
| **Fase 1** | Reorganización secuencial `01`–`07`, tabla `auditoria_matricula` (19 tablas), 9 triggers (`04_triggers.sql`), 19 SPs (transaccionales + operativos + CRUD), validación de pago obligatorio y adelanto por condición, corrección de seeds (`>= 14.00` a `DESTACADO`), `database_completo.sql` y 12 casos en `pruebas_mysql.txt`. | `0f36ec9` | ✅ Completada |
| **Fase 2** | 6 vistas de reporte (`vw_reporte_*`), Caso 13 en `pruebas_mysql.txt`, endpoint PHP puro `backend/api/reportes/estadisticas.php` y modal interactivo `ReportesModal.jsx` integrado en `Navbar.jsx`. | `b85c5b6` | ✅ Completada |
| **Fase 3** | Hash Bcrypt real en semillas, eliminación de backdoor en `login.php`, expiración y revocación de tokens HMAC, recuperación real en 2 pasos, fix de timeout en `posicion.php`, fix de pago real en `proforma.php`, uso de `vw_catalogo_oferta_academica` sin N+1 en `catalogo.php`, validación MIME real en `subir.php`, cierre de IDOR + filtro `CONFIRMADA` + QR SVG en `generar_ficha.php`. | `314e449` | ✅ Completada |
| **Fase 4** | Toggle de contraseña, acceso rápido `ESPECIAL` y recuperación 2 pasos en `LoginPage.jsx`; soporte `VALIDADO` y reemplazo de archivos en `PortafolioPage.jsx`; anillo/progreso y sincronización anti-F5 en `ColaVirtualPage.jsx` + `CountdownTimer.jsx`; leyenda de condiciones, bloqueo de adelanto y validación real de pago en `MatriculaPage.jsx`; eliminación de fallbacks hardcodeados en `ConfirmacionPage.jsx`. | `e6934f5` | ✅ Completada |
| **Fase 5** | Sincronización total de `README.md`, `GUIA_DESPLIEGUE_NUBE.md`, `DOCUMENTACION_BD.md`, `INFORME_FINAL_Y_SUSTENTACION.md`, `ARQUITECTURA_Y_ESTRUCTURA.md`, `ESPECIFICACION_CASOS_DE_USO.md` y diagramas `.puml` de secuencia. | *(Fase 5)* | ✅ Completada |

### Único paso visual pendiente con herramienta GUI local (antes de empaquetar)
1. **Re-exportar `modelo_relacional.pdf` en MySQL Workbench:** Importar `database/database_completo.sql`, hacer *Database → Reverse Engineer*, ampliar las cajas para que no queden nombres/tipos cortados con `...` (incluyendo `auditoria_matricula` y las 8 vistas) y exportar a `modelo_relacional.pdf`.
2. *(Opcional)* **Regenerar PNGs de `diagramas/secuencia/imagenes/`:** Si deseas que las imágenes `.png` de secuencia reflejen los endpoints actualizados en los `.puml`, compílalas con PlantUML antes de generar el ZIP final.
