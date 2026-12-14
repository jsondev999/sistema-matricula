# INFORME TÉCNICO FINAL Y GUÍA DE SUSTENTACIÓN
## SISTEMA WEB DE MATRÍCULA UNIVERSITARIA - UNJBG (ESIS)

> **Institución:** Universidad Nacional Jorge Basadre Grohmann (UNJBG)  
> **Escuela Profesional:** Ingeniería en Informática y Sistemas (ESIS)  
> **Semestre Académico:** 2026-II  
> **Arquitectura:** Desacoplada (Frontend React 19 SPA + Backend PHP 8 puro con PDO + Base de Datos MySQL 8.0 InnoDB)  
> **Estado del Proyecto:** Completo, Auditado y Verificado (Fases 1–5)

---

## 1. CUMPLIMIENTO RIGUROSO DE LA RÚBRICA DE EVALUACIÓN

El proyecto ha sido estructurado y auditado para satisfacer cada uno de los criterios exigidos en la rúbrica docente:

| Criterio / Ítem de Rúbrica | Puntuación | Estado | Evidencia y Justificación Técnica en el Repositorio |
| :--- | :---: | :---: | :--- |
| **Punto 1: Base de Datos Relacional en 3FN** | **15 pts** | **Cumplido** | [database/01_schema.sql](database/01_schema.sql) y [database/database_completo.sql](database/database_completo.sql).<br>• **19 tablas** normalizadas en 3FN (18 entidades de dominio + `auditoria_matricula`).<br>• Motor `InnoDB` con integridad referencial (`FOREIGN KEY ON DELETE RESTRICT/CASCADE/SET NULL`).<br>• Juego de caracteres `utf8mb4_unicode_ci` e índices optimizados. |
| **Manejo de Concurrencia y Bloqueo Pesimista** | *(Incluido en BD)* | **Cumplido** | [database/03_stored_procedures.sql](database/03_stored_procedures.sql) (`sp_matricular_curso`, `sp_desmatricular_curso`, `sp_ingresar_cola_virtual`).<br>• Implementación de `SELECT ... FOR UPDATE` dentro de transacciones ACID (`START TRANSACTION ... COMMIT / ROLLBACK`), garantizando que dos alumnos jamás tomen el último cupo simultáneamente. |
| **Procedimientos Almacenados (Transaccionales + CRUD), Funciones y Triggers** | *(Incluido en BD)* | **Cumplido** | • **3 Funciones:** `fn_validar_cronograma`, `fn_validar_cruces_horario`, `fn_validar_requisitos_completos` ([database/02_functions.sql](database/02_functions.sql)).<br>• **19 Stored Procedures:** 5 transaccionales, 3 operativos y 11 CRUD maestros ([database/03_stored_procedures.sql](database/03_stored_procedures.sql)).<br>• **9 Triggers:** inmutabilidad de matrícula confirmada, protección de `detalle_matricula`, validación de vacantes/horarios y bitácora en `auditoria_matricula` ([database/04_triggers.sql](database/04_triggers.sql)). |
| **Vistas Operativas y Reportes para Sustentación** | *(Incluido en BD)* | **Cumplido** | [database/05_views.sql](database/05_views.sql).<br>• **2 Vistas operativas:** `vw_ficha_matricula` y `vw_catalogo_oferta_academica`.<br>• **6 Vistas de reporte:** `vw_reporte_matriculados_curso`, `vw_reporte_vacantes_disponibles`, `vw_reporte_pagos_recaudacion`, `vw_reporte_condicion_academica`, `vw_reporte_portafolio_ingresantes` y `vw_reporte_carga_docente`. |
| **Punto 2: Archivo de Pruebas en Texto Plano (.txt)** | **Requisito Obligatorio** | **Cumplido** | [database/pruebas_mysql.txt](database/pruebas_mysql.txt).<br>• Archivo de texto plano con **13 casos de prueba ejecutables** paso a paso (funciones, SPs transaccionales, pago obligatorio, triggers, CRUD y 6 reportes). |
| **Diccionario de Datos y Modelo Relacional** | **Requisito Técnico** | **Cumplido** | [DOCUMENTACION_BD.md](DOCUMENTACION_BD.md) y [modelo_relacional.pdf](modelo_relacional.pdf).<br>• 19 tablas detalladas (*Atributo, Tipo, Claves, Nulabilidad, Propósito*), 25 relaciones foráneas, diagrama ER Mermaid y modelo relacional. |
| **Restricción Tecnológica (Sin Frameworks / Sin ORM)** | **Requisito Obligatorio** | **Cumplido** | Backend desarrollado en **PHP 8 puro con PDO** (cero Laravel, cero Symfony, cero Eloquent/Doctrine). Patrón Singleton en [backend/config/database.php](backend/config/database.php). |
| **Diagramas de Casos de Uso y Secuencia** | **Documentación UML** | **Cumplido** | Carpetas [diagramas/casos-de-uso/](diagramas/casos-de-uso/) y [diagramas/secuencia/](diagramas/secuencia/) con fuentes `.puml` e imágenes `.png`. |

---

## 2. LA APLICACIÓN WEB: QUÉ TIENE Y QUÉ PUEDE HACER

La solución es una plataforma web tipo **SPA (Single Page Application)** construida con **React 19 + Vite** en el frontend y **PHP 8 + PDO** en el backend.

### 2.1. Módulos y Capacidades del Sistema

1. **Módulo de Autenticación y Control de Acceso ([api/auth/](backend/api/auth/)):**
   * Validación estricta de credenciales mediante `password_verify()` contra hashes Bcrypt almacenados en MySQL.
   * Validación automática de **cronograma universitario** mediante la función MySQL `fn_validar_cronograma`.
   * Emisión de **Token de Sesión HMAC-SHA256** con expiración (2 horas) y revocación real en el servidor al cerrar sesión (`logout.php`).
   * Flujo de recuperación de contraseña en 2 pasos (`recuperar.php`): solicitud de token temporal HMAC (15 min) y actualización real de `password_hash`.

2. **Módulo de Portafolio de Requisitos de Admisión ([api/portafolio/](backend/api/portafolio/)):**
   * **Detección inteligente de condición:** Si el alumno autenticado es *ingresante*, el sistema lo desvía obligatoriamente al Portafolio de Admisión.
   * **Carga y reemplazo de 4 documentos obligatorios:** Constancia Oficial de Ingreso, DNI (*imagen visible de ambas caras*), Fotografía para Carné Universitario y Constancia de Examen de Salud.
   * **Validación de seguridad:** Verifica extensión (`jpg`, `jpeg`, `png`), MIME real (`finfo_file` + `getimagesize`), tamaño máximo de **2 MB** y registra vía `sp_registrar_documento_portafolio`.
   * **Bloqueo estricto:** El botón para continuar a la cola virtual permanece deshabilitado hasta completar los 4 documentos (`ENTREGADO` o `VALIDADO`).

3. **Módulo de Sala de Espera Virtual (Cola Concurrente) ([api/cola/](backend/api/cola/)):**
   * Regula el tráfico simultáneo asignando ticket correlativo mediante `sp_ingresar_cola_virtual`.
   * **Mecanismo de Polling (5 s):** Muestra anillo circular de turno, turno en atención actual, barra de progreso, personas delante y tarjeta de posición (`X de Y`).
   * **Temporizador sincronizado (5 minutos / 300 segundos):** `CountdownTimer.jsx` sincroniza el tiempo restante con el servidor al montar y persiste en `localStorage` para evitar reinicios al recargar.
   * **Cancelación automática por Timeout:** Al expirar los 5 minutos, `posicion.php` y `timeout.php` invocan `sp_cancelar_reserva_timeout` para liberar las vacantes reservadas.

4. **Módulo de Asignaturas y Cálculo Dinámico de Créditos ([api/matricula/](backend/api/matricula/)):**
   * Ejecuta `sp_determinar_limite_creditos`, clasificando al alumno según su promedio ponderado:
     * **Especial (`PPA < 11.00`):** de 1 a **11 créditos**.
     * **Regular (`11.00 <= PPA < 14.00`):** de 12 a **23 créditos**.
     * **Destacado (`PPA >= 14.00`):** de 12 a **28 créditos**, habilitando además el adelanto de cursos de ciclos superiores (`IS-601`).
   * Catálogo consultado directamente desde la vista `vw_catalogo_oferta_academica` con secciones **Grupo A (MAÑANA)** y **Grupo B (TARDE)** y vacantes en tiempo real.

5. **Módulo de Reserva Concurrente con Bloqueo Pesimista ([agregar_curso.php](backend/api/matricula/agregar_curso.php), [retirar_curso.php](backend/api/matricula/retirar_curso.php)):**
   * Invoca `sp_matricular_curso` (`SELECT ... FOR UPDATE` sobre `seccion`), verifica vacantes, valida restricción de adelanto y suma créditos.
   * El retiro de cursos invoca `sp_desmatricular_curso`, restituyendo inmediatamente la vacante.

6. **Módulo de Horario Semanal y Detección de Cruces ([ScheduleGrid.jsx](frontend/src/components/ScheduleGrid.jsx)):**
   * Matriz visual de Lunes a Sábado (`08:00` a `18:00`).
   * La función `fn_validar_cruces_horario` detecta solapamientos de horas; en caso de conflicto, resalta las celdas en rojo y bloquea el botón de confirmación.

7. **Módulo de Liquidación, Confirmación e Inmutabilidad ([confirmar.php](backend/api/matricula/confirmar.php)):**
   * `proforma.php` consulta el estado real del pago en `pago_matricula` (`PAGADO` / `EXONERADO` / `PENDIENTE`).
   * `sp_confirmar_matricula` valida créditos mínimos, cero cruces y pago obligatorio validado (`402` si está pendiente), transiciona a `CONFIRMADA`, establece `es_editable = FALSE` (reforzado por triggers) y registra el evento en `auditoria_matricula`.

8. **Módulo de Ficha Oficial y Reportes Académicos ([generar_ficha.php](backend/api/reportes/generar_ficha.php), [estadisticas.php](backend/api/reportes/estadisticas.php), [ReportesModal.jsx](frontend/src/components/ReportesModal.jsx)):**
   * `generar_ficha.php` exige token válido (`verificar_token(true)`), pertenencia del estudiante y estado `CONFIRMADA`, renderizando la Ficha Oficial imprimible a PDF con código **QR SVG** determinístico generado desde el hash SHA-256.
   * Desde el botón **Reportes** en el `Navbar`, `ReportesModal.jsx` consulta `estadisticas.php` y muestra en tiempo real las **6 vistas de reporte SQL** con KPIs globales.

---

## 3. GUÍA PASO A PASO PARA LA DEMOSTRACIÓN (SUSTENTACIÓN ANTE EL DOCENTE)

Secuencia recomendada con cuentas y asignaturas reales cargadas en `database/06_seeds.sql` (contraseña para todas: `123456`):

```text
[ PASO 1: Ingresante Bloqueado ] ➔ [ PASO 2: Regular y Adelanto ] ➔ [ PASO 3: Destacado y Cruce ] ➔ [ PASO 4: Especial y Pago ] ➔ [ PASO 5: Confirmación, Ficha QR y Reportes ]
```

### Escenario 1: Control de Ingresantes y Portafolio
1. En la pantalla de Login, selecciona el acceso rápido **2026-119001** (*Juan Carlos Pérez Condori* / `123456`).
2. Presiona **"Ingresar a Matrícula"**.
3. **Explicación al docente:** *«El sistema detecta `es_ingresante = TRUE` y lo desvía al Portafolio de Admisión. El acceso a cola está bloqueado porque tiene 0 de 4 documentos entregados».*
4. Adjunta 4 imágenes JPG/PNG (hasta 2 MB) en Constancia de Ingreso, DNI, Foto y Examen de Salud; el botón cambia a **"Continuar a Cola Virtual ➔"**.

### Escenario 2: Sala de Espera Virtual, Alumno Regular y Bloqueo de Adelanto
1. Cierra sesión e ingresa con **2023-119010** (*Kevin Arnold Mamani Ticona* / `123456`).
2. Observa la **Sala de Espera Virtual** (anillo de turno, turno en atención, personas delante y polling cada 5 s) y haz clic en **"Ingresar a Selección de Cursos"**.
3. **Explicación al docente:** *«Kevin tiene condición REGULAR (PPA 13.50, tope 23 créditos). Nótese que el curso de 6.º ciclo `IS-601 Inteligencia Artificial` aparece bloqueado con la etiqueta "Solo Destacados" tanto en React como en el SP `sp_matricular_curso`».*
4. Agrega `IS-501 Base de Datos II` (Grupo A), `IS-502 Ingeniería de Software I` (Grupo A) y `IS-503 Redes y Comunicaciones` (Grupo A) sumando 12 créditos.

### Escenario 3: Alumno Destacado (28 cr.), Adelanto y Cruce de Horarios
1. Cierra sesión e inicia sesión con **2022-119005** (*Andrea Sofía López Ramos* / `123456`).
2. **Explicación al docente:** *«Andrea tiene condición DESTACADO (PPA 16.80 >= 14.00); el SP le habilita 28 créditos y el adelanto de `IS-601 Inteligencia Artificial`».*
3. Agrega `IS-501 Base de Datos II` (Grupo A, Lunes 08:00–10:00) y luego `IS-601 Inteligencia Artificial` (Grupo A, Lunes 08:00–10:00).
4. Observa la alerta roja **¡Cruce de horarios detectado!** generada por `fn_validar_cruces_horario` y cómo se deshabilita **"Confirmar Matrícula"**. Retira `IS-601` para restituir la vacante.

### Escenario 4: Alumno Especial (11 cr.) y Bloqueo por Pago Pendiente
1. Inicia sesión con **2021-119099** (*Christian David Huanca Calizaya* / `123456`).
2. **Explicación al docente:** *«Christian tiene PPA 10.20 (ESPECIAL, máx. 11 créditos) y su comprobante `BN-2026-981248` está en estado `PENDIENTE`. Aunque agregue cursos, el sistema bloquea la confirmación hasta validar el pago».*

### Escenario 5: Confirmación Atómica, Ficha Oficial con QR y Reportes SQL
1. Con un alumno con pago `PAGADO` (`2023-119010`), selecciona al menos 12 créditos sin cruces y presiona **"Confirmar Matrícula"**.
2. Acepta el modal: `sp_confirmar_matricula` cambia a `CONFIRMADA`, bloquea edición (`es_editable = FALSE`), registra auditoría en `auditoria_matricula` y habilita **"Descargar Ficha Oficial en PDF"** (con código **QR SVG** y hash SHA-256).
3. Haz clic en el botón **Reportes** del `Navbar` para mostrar en vivo las **6 vistas SQL de reportes** (matriculados por curso, vacantes/alertas, recaudación, condición académica, portafolio de ingresantes y carga docente).

---

## 4. ACLARACIÓN: SUBIDA DE CONSTANCIAS Y DOCUMENTOS

### ✅ **SÍ, se pueden subir y reemplazar constancias reales en el sistema.**
El módulo de Portafolio ([api/portafolio/subir.php](backend/api/portafolio/subir.php)) valida en el servidor que el peso no supere **2 MB**, verifica extensión, MIME real (`finfo_file`) e imagen válida (`getimagesize`), guarda el archivo en `backend/uploads/portafolio/` y lo registra mediante `CALL sp_registrar_documento_portafolio(...)`.

---

## 5. LIMITACIONES DEL SISTEMA Y ALCANCE REAL

1. **No admite documentos PDF multipágina en el Portafolio:** Solo imágenes digitalizadas JPG/PNG de hasta 2 MB por requisito.
2. **Sin pasarela de pago bancaria en vivo:** La verificación de pago opera contra la tabla relacional `pago_matricula` (`PAGADO`, `EXONERADO`, `PENDIENTE`, `RECHAZADO`).
3. **Sin historial de notas de ciclos previos:** El esquema controla créditos por promedio acumulado y adelanto de ciclo; la tabla `prerrequisito_curso` modela la prelación curricular y queda lista para integrarse con un módulo externo de actas/notas.
4. **Ficha Oficial imprimible a PDF:** Se genera como documento HTML/CSS oficial con membrete, hash SHA-256, QR SVG y disparo de impresión/guardado PDF nativo del navegador.
5. **Autenticación local:** Credenciales validadas con Bcrypt y tokens HMAC-SHA256 sin dependencia de LDAP/OAuth externo.

---

## 6. SÍNTESIS DE ARCHIVOS CLAVE PARA LA EVALUACIÓN

```text
sistema-matricula/
├── database/
│   ├── 01_schema.sql              <-- 19 tablas en 3FN (18 dominio + auditoria_matricula)
│   ├── 02_functions.sql           <-- 3 funciones almacenadas
│   ├── 03_stored_procedures.sql   <-- 19 SPs (transaccionales, operativos y CRUD)
│   ├── 04_triggers.sql            <-- 9 triggers de integridad y auditoría
│   ├── 05_views.sql               <-- 8 vistas (2 operativas + 6 reportes)
│   ├── 06_seeds.sql               <-- Datos iniciales y 5 perfiles de prueba
│   ├── 07_estudiantes_reales.sql  <-- 67 estudiantes reales + 2 matrículas confirmadas
│   ├── database_completo.sql      <-- Script unificado listo para importar en MySQL
│   └── pruebas_mysql.txt          <-- 13 casos de prueba en texto plano
├── backend/                       <-- PHP 8 puro con PDO Singleton (sin ORM)
│   ├── api/auth/                  <-- login.php, logout.php, recuperar.php
│   ├── api/portafolio/            <-- estado.php, subir.php
│   ├── api/cola/                  <-- ingresar.php, posicion.php
│   ├── api/matricula/             <-- perfil.php, creditos.php, catalogo.php, proforma.php,
│   │                                  agregar_curso.php, retirar_curso.php, confirmar.php, timeout.php
│   └── api/reportes/              <-- generar_ficha.php, estadisticas.php
├── frontend/                      <-- React 19 + Vite SPA
│   ├── src/pages/                 <-- Login, Portafolio, ColaVirtual, Matricula, Confirmacion
│   └── src/components/            <-- Navbar, CountdownTimer, ScheduleGrid, ReportesModal
├── modelo_relacional.pdf          <-- Diagrama relacional exportado de MySQL Workbench
├── DOCUMENTACION_BD.md            <-- Diccionario de datos (19 tablas) y diagrama ER Mermaid
├── REQUERIMIENTOS.md              <-- 21 requerimientos funcionales formales
├── ARQUITECTURA_Y_ESTRUCTURA.md   <-- Especificación técnica de arquitectura
└── AUDITORIA.md                   <-- Informe de auditoría y seguimiento de mejoras
```
