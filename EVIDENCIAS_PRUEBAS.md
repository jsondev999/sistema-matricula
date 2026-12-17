# Evidencias de Pruebas de Funcionamiento — Sistema Web de Matrícula (UNJBG)

**Institución:** Universidad Nacional Jorge Basadre Grohmann (UNJBG)  
**Facultad:** Facultad de Ingeniería  
**Escuela Profesional:** Ingeniería en Informática y Sistemas (ESIS)  
**Semestre Académico:** 2026-II  

Este documento reúne las evidencias visuales y el detalle técnico-funcional de los **10 tests de funcionamiento** (12 capturas de pantalla) ejecutados sobre el flujo completo del Sistema Web de Matrícula.

---

## Resumen de Pruebas Ejecutadas

| N.º | Módulo / Caso de Uso | Requerimientos | Escenario Probado | Captura(s) de Pantalla | Estado |
| :-: | :--- | :--- | :--- | :--- | :-: |
| 01 | Autenticación y Recuperación (`CU-01`) | `RF-01`, `RF-02` | Inicio de sesión y recuperación de contraseña en 2 pasos | `01_login_recuperacion.png`, `01_login_recuperacion-2.png` | ✅ Aprobado |
| 02 | Portafolio de Admisión (`CU-02`) | `RF-03` | Bloqueo de acceso a matrícula para ingresante sin expediente | `02_portafolio_bloqueado.png` | ✅ Aprobado |
| 03 | Portafolio de Admisión (`CU-02`) | `RF-03` | Carga de los 4 documentos obligatorios y desbloqueo | `03_portafolio_completo.png` | ✅ Aprobado |
| 04 | Cola Virtual (`CU-03`) | `RF-04` | Ingreso en espera con actualización automática en vivo | `04_cola_en_espera.png` | ✅ Aprobado |
| 05 | Cola Virtual (`CU-03`) | `RF-04`, `RF-05` | Habilitación de turno activo con temporizador de 5 minutos | `05_cola_turno_activo.png` | ✅ Aprobado |
| 06 | Matrícula Regular (`CU-04`) | `RF-06`, `RF-07`, `RF-08` | Reserva de vacantes, horario y bloqueo de adelanto | `06_matricula_regular_adelanto.png`, `06_matricula_regular_adelanto-2.png` | ✅ Aprobado |
| 07 | Matrícula Destacado (`CU-04`) | `RF-07`, `RF-08`, `RF-09` | Habilitación de adelanto y detección de cruce horario | `07_destacado_cruce_horario.png` | ✅ Aprobado |
| 08 | Matrícula Especial y Pago (`CU-04`) | `RF-06`, `RF-08`, `RF-10` | Rango de créditos < 12, cupo agotado y bloqueo por deuda | `08_especial_pago_pendiente.png` | ✅ Aprobado |
| 09 | Confirmación Definitiva (`CU-05`) | `RF-10`, `RF-11` | Consolidación transaccional, inmutabilidad y código oficial | `09_confirmacion_exitosa.png` | ✅ Aprobado |
| 10 | Ficha Oficial con QR (`CU-06`) | `RF-12` | Generación de ficha oficial imprimible con QR y hash SHA-256 | `10_ficha_oficial_qr.png` | ✅ Aprobado |

---

## Detalle de Pruebas y Capturas de Pantalla

### Test 1 — Inicio de Sesión y Recuperación de Contraseña en 2 Pasos (`CU-01`, `RF-01`, `RF-02`)

- **Endpoints / Objetos BD:** `backend/api/auth/login.php`, `backend/api/auth/recuperar.php`, procedimientos `sp_estudiante_obtener_por_codigo` y `sp_estudiante_actualizar_password`, validación con hash `Bcrypt`.
- **Datos de entrada / Escenario:** Pantalla de acceso del portal UNJBG (Semestre 2026-II) con cuentas de prueba disponibles y prueba de recuperación de contraseña para el estudiante con código universitario `2023-119010` y correo institucional `kmamanit@unjbg.edu.pe`.

#### Paso 1: Solicitud de recuperación de cuenta
![Login y paso 1 de recuperación de contraseña](capturas/01_login_recuperacion.png)

**Explicación y comentario técnico:**  
En la captura se observa la interfaz principal de inicio de sesión del *Sistema Web de Matrícula • Semestre 2026-II* junto con el modal **"Restablecer Contraseña"** abierto. El usuario ingresa su **Código Universitario** (`2023-119010`) y su **Correo Institucional** (`kmamanit@unjbg.edu.pe`) para presionar **"Enviar Enlace"**, lo cual valida en MySQL que ambos datos pertenezcan al mismo estudiante antes de emitir un token temporal.

#### Paso 2: Validación de token temporal y actualización de contraseña
![Paso 2 de recuperación de contraseña con token temporal](capturas/01_login_recuperacion-2.png)

**Explicación y comentario técnico:**  
Tras verificar la identidad en la base de datos, el sistema avanza al segundo paso (**"Nueva Contraseña"**), mostrando el recuadro informativo azul con la confirmación (`"Se ha generado un token temporal de restablecimiento para kmamanit@unjbg.edu.pe."`) y el token temporal firmado con HMAC (`Token temporal: eyJpZCI6MywiY29kaWdvIjoiMjAyMy0x...`). Al ingresar una nueva contraseña válida (mínimo 6 caracteres) y presionar **"Actualizar Contraseña"**, el backend verifica la firma y vigencia del token y actualiza el hash `Bcrypt` en MySQL mediante `sp_estudiante_actualizar_password`.

---

### Test 2 — Módulo de Portafolio de Admisión Bloqueado para Ingresante (`CU-02`, `RF-03`)

- **Endpoints / Objetos BD:** `backend/api/portafolio/estado.php`, función MySQL `fn_portafolio_completo()`, tabla `portafolio_documentos`.
- **Datos de entrada / Escenario:** Ingreso del estudiante ingresante **Juan Carlos Pérez Condori** (Código `2026-119001`, condición `✓ REGULAR`) sin documentos cargados (`0 de 4 entregados`).

![Portafolio de admisión incompleto y acceso bloqueado](capturas/02_portafolio_bloqueado.png)

**Explicación y comentario técnico:**  
Al iniciar sesión como ingresante, el sistema evalúa `fn_portafolio_completo()` y redirige obligatoriamente al **"Módulo de Portafolio de Admisión (Ingresantes)"**. Se visualiza el indicador amarillo **`0 de 4 entregados`** y las 4 tarjetas de requisitos obligatorios con botón **"Adjuntar Archivo"**: *Constancia Oficial de Ingreso*, *DNI (Documento Nacional de Identidad)* (con la indicación de formato JPG o PNG de ambas caras, máx. 2 MB), *Fotografía para Carné Universitario* y *Constancia de Examen de Salud*. En la barra inferior se muestra el estado **"Expediente Incompleto"** y el botón **"Acceso Bloqueado"** deshabilitado, impidiendo el ingreso a la cola virtual hasta completar los 4 adjuntos.

---

### Test 3 — Carga Completa de Documentos y Desbloqueo del Portafolio (`CU-02`, `RF-03`)

- **Endpoints / Objetos BD:** `backend/api/portafolio/subir.php`, procedimiento `sp_portafolio_registrar_documento`, trigger `trg_portafolio_verificar_completo`, función `fn_portafolio_completo()`.
- **Datos de entrada / Escenario:** Mismo estudiante **Juan Carlos Pérez Condori** (`2026-119001`) luego de adjuntar los 4 archivos en formato PNG (`148 KB`, `108 KB`, `335 KB` y `88 KB`).

![Portafolio de admisión completo y desbloqueado](capturas/03_portafolio_completo.png)

**Explicación y comentario técnico:**  
La captura confirma el registro de los 4 archivos en el servidor y en la tabla `portafolio_documentos`. El sistema presenta la alerta verde `"Documento registrado satisfactoriamente en el portafolio."`, actualiza el contador superior a **`4 de 4 entregados`**, marca cada tarjeta en verde con la etiqueta **`ENTREGADO`**, su peso en KB y el botón **"Reemplazar"**. Como resultado de la validación en MySQL, la barra inferior cambia a **"Expediente Completo (4/4)"** y habilita el botón verde **"Continuar a Cola Virtual →"**.

---

### Test 4 — Cola Virtual de Espera y Control de Concurrencia (`CU-03`, `RF-04`)

- **Endpoints / Objetos BD:** `backend/api/cola/ingresar.php`, `backend/api/cola/posicion.php`, procedimiento `sp_ingresar_cola_virtual`, tabla `cola_virtual`.
- **Datos de entrada / Escenario:** Ingreso de la estudiante **Andrea Sofía López Ramos** (Código `2022-119005`, condición `⭐ DESTACADO`) mientras otro estudiante se encuentra en turno de atención activo (`N.º 1`).

![Cola virtual de espera en vivo para matrícula](capturas/04_cola_en_espera.png)

**Explicación y comentario técnico:**  
Para controlar la concurrencia sobre las vacantes, el sistema asigna a la estudiante la posición **`TU TURNO N.º 2`** dentro de la pantalla **"Cola de Espera para Matrícula"**. El panel muestra en tiempo real la barra de progreso, el mensaje `"Hay 1 estudiante antes que tú. Mantén esta ventana abierta."`, las tarjetas **`TIEMPO POR ESTUDIANTE: 05:00 min`** y **`POSICIÓN: 2 de 2 (Tu lugar permanece reservado)`**, y el estado de actualización automática cada 5 segundos (`Sondeo #5`), evitando la saturación simultánea del catálogo de cursos.

---

### Test 5 — Habilitación de Turno Activo con Temporizador en Vivo (`CU-03`, `RF-04`, `RF-05`)

- **Endpoints / Objetos BD:** `backend/api/cola/posicion.php`, tabla `cola_virtual` (`estado_turno = 'EN_ATENCION'`, `fecha_expiracion_turno`).
- **Datos de entrada / Escenario:** Sesión del estudiante **Kevin Arnold Mamani Ticona** (Código `2023-119010`, condición `✓ REGULAR`) cuando su turno pasa al primer lugar de atención.

![Turno de matrícula habilitado con cuenta regresiva en vivo](capturas/05_cola_turno_activo.png)

**Explicación y comentario técnico:**  
Cuando el estudiante queda habilitado para matricularse, la vista cambia al encabezado verde **"¡ES TU TURNO DE MATRÍCULA!"** mostrando el distintivo **`TURNO HABILITADO — TURNO ACTIVO #01`**, el temporizador sincronizado con el reloj del servidor (**`04:01`** de los 5 minutos asignados) junto al aviso `"Este reloj continúa corriendo al ingresar a matricularte"`, y el botón verde **"Ingresar a Selección de Cursos →"** para acceder al panel de matrícula.

---

### Test 6 — Panel de Matrícula (Estudiante Regular), Reserva de Vacantes y Restricción de Adelanto (`CU-04`, `RF-06`, `RF-07`, `RF-08`)

- **Endpoints / Objetos BD:** `backend/api/cursos/oferta.php`, `backend/api/matricula/proforma.php`, `backend/api/matricula/agregar_curso.php`, vista `vw_catalogo_oferta_academica`, procedimiento `sp_reservar_curso_proforma`, función `fn_validar_rango_creditos()`.
- **Datos de entrada / Escenario:** Estudiante **Kevin Arnold Mamani Ticona** (`2023-119010`, condición `REGULAR`, promedio `13.50`, sede `Sede Central Capanique`, ciclo V) seleccionando 3 cursos de su ciclo (`IS-501`, `IS-502`, `IS-503` — 12 créditos totales) e inspeccionando la oferta del curso de ciclo superior `IS-601`.

#### Parte A: Selección de cursos regulares, descuento de vacante y horario semanal
![Panel de matrícula para estudiante regular con reserva y horario](capturas/06_matricula_regular_adelanto.png)

**Explicación y comentario técnico:**  
Se verifica la tarjeta activa **`Tu clasificación` -> Regular** (*De 12 a 23 créditos, promedio entre 11.0 y 13.99*) y la bolsa en **`12 / 23 créditos máx.`** (`Mín: 12 cr.`). Al agregar `IS-501 Base de Datos II (Grupo A)`, el sistema muestra la confirmación verde `"Asignatura y sección agregadas exitosamente con cupo reservado."`, descuenta en vivo las vacantes de esa sección a **`33 vac.`**, habilita **`Retirar Curso`** y bloquea la otra sección de la misma asignatura (`+ Ya en Proforma`). A la derecha se dibuja el **`Horario Semanal Tentativo`** con los 6 bloques programados sin solapamientos, y en la barra inferior se muestran `DERECHO DE MATRÍCULA: S/. 120.00`, `ESTADO DE PAGO: ✓ PAGADO`, `CRÉDITOS SELECCIONADOS: 12 cr. ✓ (Válido)` y el botón **`Confirmar Matrícula →`** habilitado.

#### Parte B: Bloqueo de adelanto de ciclo superior y alerta crítica de temporizador
![Restricción de adelanto para estudiante regular y alerta de tiempo](capturas/06_matricula_regular_adelanto-2.png)

**Explicación y comentario técnico:**  
Al desplazarse por el catálogo, se comprueba que los cursos regulares como `IS-505 Estadística y Probabilidades` permiten agregarse (`+ Agregar a Proforma`), mientras que **`IS-601 Inteligencia Artificial` (Ciclo 6)** aparece marcado con la etiqueta **`Adelanto • Solo Destacados`** y su botón deshabilitado con el texto **`+ Solo Destacados`**, aplicando la regla académica para estudiantes `REGULAR`. Además, se aprecia el cambio de color del temporizador superior a alerta roja (**`⚠ TIEMPO RESTANTE: 00:36`**) al aproximarse el vencimiento del turno.

---

### Test 7 — Estudiante Destacado, Adelanto de Ciclo Superior y Detección de Cruce Horario (`CU-04`, `RF-07`, `RF-08`, `RF-09`)

- **Endpoints / Objetos BD:** `backend/api/matricula/agregar_curso.php`, procedimiento `sp_reservar_curso_proforma`, función `fn_verificar_cruce_horario()`.
- **Datos de entrada / Escenario:** Estudiante **Andrea Sofía López Ramos** (`2022-119005`, condición `⭐ DESTACADO`) agregando `IS-501 Base de Datos II (Grupo A)` y adelantando `IS-601 Inteligencia Artificial (Grupo A)`, ambos programados los lunes de `08:00` a `10:00`.

![Detección de cruce de horario en estudiante destacado con adelanto de curso](capturas/07_destacado_cruce_horario.png)

**Explicación y comentario técnico:**  
Por tener condición **`DESTACADO`**, el sistema habilita el adelanto del curso de sexto ciclo `IS-601 Inteligencia Artificial`. Al coincidir el horario del día lunes de `08:00` a `10:00` con `IS-501 Base de Datos II (Grupo A)`, la interfaz despliega la alerta roja **`¡Cruce de horarios detectado!`** (*"Conflicto el LUNES entre Base de Datos II (A) y Inteligencia Artificial (A) (08:00-10:00 / 08:00-10:00)."*) y resalta en rojo las celdas en conflicto dentro de la grilla `Horario Semanal Tentativo`. En la barra inferior se muestran las validaciones **`8 cr. (Requiere mín. 12)`** y **`⚠ Cruces detectados`**, manteniendo bloqueado el botón **`Confirmar Matrícula →`** hasta resolver ambos requisitos.

---

### Test 8 — Estudiante Especial (Rango < 12 créditos), Cupo Agotado y Bloqueo por Pago Pendiente (`CU-04`, `RF-06`, `RF-08`, `RF-10`)

- **Endpoints / Objetos BD:** `backend/api/matricula/proforma.php`, `backend/api/matricula/confirmar.php`, procedimiento `sp_confirmar_matricula`, tabla `pagos`.
- **Datos de entrada / Escenario:** Estudiante **Christian David Huanca Calizaya** (`2021-119099`, condición `⚠ ESPECIAL`) con `IS-504 Sistemas Operativos (Grupo A, 4 créditos)` en proforma y comprobante de matrícula en estado `PENDIENTE`.

![Validación de estudiante especial, cero vacantes y bloqueo por pago pendiente](capturas/08_especial_pago_pendiente.png)

**Explicación y comentario técnico:**  
La captura valida tres reglas simultáneamente:  
1. **Rango de créditos Especial (`RF-06`):** Con apenas 4 créditos (`IS-504`), la barra inferior marca **`4 cr. ✓ (Válido)`** porque la condición `ESPECIAL` permite matricularse con menos de 12 créditos (1 a 11 créditos).  
2. **Control de vacantes en tiempo real (`RF-08`):** En la tarjeta inferior de `IS-601 Inteligencia Artificial (Grupo A)` se muestra **`0 vacantes`** en rojo al haberse agotado los cupos.  
3. **Bloqueo por deuda (`RF-10`):** Aunque los créditos son válidos, el indicador **`ESTADO DE PAGO: ⚠ PENDIENTE`** (`S/. 120.00`) activa la alerta **`⚠ Pago pendiente`** y mantiene deshabilitado el botón **`Confirmar Matrícula →`**, impidiendo consolidar la matrícula sin pago registrado.

---

### Test 9 — Confirmación Transaccional Definitiva e Inmutabilidad de Matrícula (`CU-05`, `RF-10`, `RF-11`)

- **Endpoints / Objetos BD:** `backend/api/matricula/confirmar.php`, procedimiento transaccional `sp_confirmar_matricula`, triggers `trg_matricula_bloquear_modificacion` y `trg_auditoria_matricula_confirmada`.
- **Datos de entrada / Escenario:** Confirmación final de matrícula de **Kevin Arnold Mamani Ticona** (`2023-119010`, `REGULAR`) con 3 asignaturas (12 créditos) y pago verificado.

![Confirmación exitosa de matrícula e inmutabilidad](capturas/09_confirmacion_exitosa.png)

**Explicación y comentario técnico:**  
Al ejecutar la confirmación mediante `sp_confirmar_matricula` en MySQL, el sistema consolida las vacantes de forma permanente y presenta la pantalla verde **`¡MATRÍCULA CONFIRMADA EXITOSAMENTE!`**. Se muestran los indicadores `ESTADO ACTUAL: CONFIRMADA`, `TOTAL CRÉDITOS: 12 créditos`, `EDICIÓN DE CURSOS: BLOQUEADA` (respaldado por el trigger de inmutabilidad en BD), el **`Código de Verificación Oficial: 32CB305C3390BAE4`**, el listado de las **3 asignaturas consolidadas** (`IS-501`, `IS-502`, `IS-503` — 4 cr. c/u), la garantía de reserva definitiva y el botón **`Descargar Ficha Oficial en PDF`**.

---

### Test 10 — Generación de Ficha Oficial de Matrícula con Código QR y Hash SHA-256 (`CU-06`, `RF-12`)

- **Endpoints / Objetos BD:** `backend/api/matricula/generar_ficha.php` (autenticado y restringido a `estado_matricula = 'CONFIRMADA'`), vista `vw_ficha_oficial_matricula`.
- **Datos de entrada / Escenario:** Emisión de la ficha oficial imprimible para el estudiante **Kevin Arnold Mamani Ticona** (`2023-119010`) tras confirmar su matrícula.

![Ficha oficial de matrícula con código QR y hash de verificación](capturas/10_ficha_oficial_qr.png)

**Explicación y comentario técnico:**  
La captura evidencia la generación del comprobante oficial **`FICHA OFICIAL DE MATRÍCULA - 2026-II`** de la *Universidad Nacional Jorge Basadre Grohmann (Facultad de Ingeniería — Ingeniería en Informática y Sistemas)* con el botón superior **`Imprimir / Guardar en PDF`**. Incluye la cabecera completa del estudiante (`2023-119010`, DNI `71000003`, `Mamani Ticona, Kevin Arnold`, condición `REGULAR`, `Sede Central Capanique`, estado `CONFIRMADA`, fecha `2026-12-17 15:15:39` y promedio `13.50`), el detalle de las 3 asignaturas con docentes, horarios y aulas, los totales (`Total Asignaturas: 3`, `Total Créditos: 12`, `Derecho de Matrícula: S/. 120.00`), el hash criptográfico SHA-256 (`32cb305c3390bae4645ee1f31ce3338ae509f01b9c023d3a89e8abf1039c6046`) y el **código QR vectorial SVG** determinista (`VERIFICACIÓN: 32CB305C3390`).

---

> **Nota:** Las 12 capturas anteriores documentan la suite completa del flujo de matrícula de estudiantes. Si deseas incluir también la evidencia del nuevo **Panel Administrativo de Reportes (6 vistas MySQL, cuenta `ADMIN`)** y de los últimos ajustes de la cola virtual, basta con guardar la captura en `capturas/` para anexarla como Test 11.
