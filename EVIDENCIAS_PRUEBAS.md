# Evidencias de Pruebas de Funcionamiento — Sistema Web de Matrícula

### Test 1 — Inicio de Sesión y Recuperación de Contraseña en 2 Pasos

![Login y paso 1 de recuperación de contraseña](capturas/01_login_recuperacion.png)

**Explicación:**  
En la captura se observa la interfaz principal de inicio de sesión del *Sistema Web de Matrícula • Semestre 2026-II* junto con el modal **"Restablecer Contraseña"** abierto. El usuario ingresa su **Código Universitario** (`2023-119010`) y su **Correo Institucional** (`kmamanit@unjbg.edu.pe`) para presionar **"Enviar Enlace"**, lo cual valida en MySQL que ambos datos pertenezcan al mismo estudiante antes de emitir un token temporal.

![Paso 2 de recuperación de contraseña con token temporal](capturas/01_login_recuperacion-2.png)

**Explicación:**  
Tras verificar la identidad en la base de datos, el sistema avanza al segundo paso (**"Nueva Contraseña"**), mostrando el recuadro informativo azul con la confirmación (`"Se ha generado un token temporal de restablecimiento para kmamanit@unjbg.edu.pe."`) y el token temporal firmado con HMAC (`Token temporal: eyJpZCI6MywiY29kaWdvIjoiMjAyMy0x...`). Al ingresar una nueva contraseña válida (mínimo 6 caracteres) y presionar **"Actualizar Contraseña"**, el backend verifica la firma y vigencia del token y actualiza el hash `Bcrypt` en MySQL mediante `sp_estudiante_actualizar_password`.

---

### Test 2 — Módulo de Portafolio de Admisión Bloqueado para Ingresante

![Portafolio de admisión incompleto y acceso bloqueado](capturas/02_portafolio_bloqueado.png)

**Explicación:**  
Al iniciar sesión como ingresante (**Juan Carlos Pérez Condori**, código `2026-119001`), el sistema evalúa `fn_validar_requisitos_completos()` y redirige obligatoriamente al **"Módulo de Portafolio de Admisión (Ingresantes)"**. Se visualiza el indicador amarillo **`0 de 4 entregados`** y las 4 tarjetas de requisitos obligatorios con botón **"Adjuntar Archivo"**: *Constancia Oficial de Ingreso*, *DNI (Documento Nacional de Identidad)* (con la indicación de formato JPG o PNG de ambas caras, máx. 2 MB), *Fotografía para Carné Universitario* y *Constancia de Examen de Salud*. En la barra inferior se muestra el estado **"Expediente Incompleto"** y el botón **"Acceso Bloqueado"** deshabilitado, impidiendo el ingreso a la cola virtual hasta completar los 4 adjuntos.

---

### Test 3 — Carga Completa de Documentos y Desbloqueo del Portafolio

![Portafolio de admisión completo y desbloqueado](capturas/03_portafolio_completo.png)

**Explicación:**  
La captura confirma el registro de los 4 archivos (`148 KB`, `108 KB`, `335 KB` y `88 KB`) en el servidor y en la tabla `portafolio_documento`. El sistema presenta la alerta verde `"Documento registrado satisfactoriamente en el portafolio."`, actualiza el contador superior a **`4 de 4 entregados`**, marca cada tarjeta en verde con la etiqueta **`ENTREGADO`**, su peso en KB y el botón **"Reemplazar"**. Como resultado de la validación en MySQL, la barra inferior cambia a **"Expediente Completo (4/4)"** y habilita el botón verde **"Continuar a Cola Virtual →"**.

---

### Test 4 — Cola Virtual de Espera y Control de Concurrencia

![Cola virtual de espera en vivo para matrícula](capturas/04_cola_en_espera.png)

**Explicación:**  
Para controlar la concurrencia sobre las vacantes, al ingresar la estudiante **Andrea Sofía López Ramos** (`2022-119005`) mientras otro alumno está siendo atendido, el sistema le asigna la posición **`TU TURNO N.º 2`** dentro de la pantalla **"Cola de Espera para Matrícula"**. El panel muestra el mensaje `"Hay 1 estudiante antes que tú. Mantén esta ventana abierta."`, las tarjetas **`TIEMPO POR ESTUDIANTE: 05:00 min`** y **`POSICIÓN: 2 de 2 (Tu lugar permanece reservado)`**, y la actualización automática en vivo cada 5 segundos (`Sondeo #5`), evitando la saturación simultánea del catálogo de cursos.

---

### Test 5 — Habilitación de Turno Activo con Temporizador en Vivo

![Turno de matrícula habilitado con cuenta regresiva en vivo](capturas/05_cola_turno_activo.png)

**Explicación:**  
Cuando el estudiante **Kevin Arnold Mamani Ticona** (`2023-119010`) llega al primer lugar, la vista cambia al encabezado verde **"¡ES TU TURNO DE MATRÍCULA!"** mostrando el distintivo **`TURNO HABILITADO — TURNO ACTIVO #01`**, el temporizador sincronizado con el reloj del servidor (`04:01`) y el botón verde **"Ingresar a Selección de Cursos →"** para acceder al panel de matrícula.

---

### Test 6 — Panel de Matrícula (Estudiante Regular), Reserva de Vacantes y Restricción de Adelanto

![Panel de matrícula para estudiante regular con reserva y horario](capturas/06_matricula_regular_adelanto.png)

**Explicación:**  
Se verifica la tarjeta activa **`Tu clasificación` -> Regular** (*De 12 a 23 créditos, promedio entre 11.0 y 13.99*) y la bolsa en **`12 / 23 créditos máx.`** (`Mín: 12 cr.`). Al agregar `IS-501 Base de Datos II (Grupo A)`, el sistema muestra la confirmación verde `"Asignatura y sección agregadas exitosamente con cupo reservado."`, descuenta en vivo las vacantes de esa sección a **`33 vac.`**, habilita **`Retirar Curso`** y bloquea la otra sección de la misma asignatura (`+ Ya en Proforma`). A la derecha se dibuja el **`Horario Semanal Tentativo`** con los 6 bloques programados sin solapamientos, y en la barra inferior se muestran `DERECHO DE MATRÍCULA: S/. 120.00`, `ESTADO DE PAGO: ✓ PAGADO`, `CRÉDITOS SELECCIONADOS: 12 cr. ✓ (Válido)` y el botón **`Confirmar Matrícula →`** habilitado.

![Restricción de adelanto para estudiante regular y alerta de tiempo](capturas/06_matricula_regular_adelanto-2.png)

**Explicación:**  
Al desplazarse por el catálogo, se comprueba que los cursos regulares como `IS-505 Estadística y Probabilidades` permiten agregarse (`+ Agregar a Proforma`), mientras que **`IS-601 Inteligencia Artificial` (Ciclo 6)** aparece marcado con la etiqueta **`Adelanto • Solo Destacados`** y su botón deshabilitado con el texto **`+ Solo Destacados`**, aplicando la regla académica para estudiantes `REGULAR`. Además, se aprecia el cambio de color del temporizador superior a alerta roja (**`⚠ TIEMPO RESTANTE: 00:36`**) al aproximarse el vencimiento del turno.

---

### Test 7 — Estudiante Destacado, Adelanto de Ciclo Superior y Detección de Cruce Horario

![Detección de cruce de horario en estudiante destacado con adelanto de curso](capturas/07_destacado_cruce_horario.png)

**Explicación:**  
Al tener la estudiante **Andrea Sofía López Ramos** (`2022-119005`) la condición **`DESTACADO`**, el sistema habilita el adelanto del curso de sexto ciclo `IS-601 Inteligencia Artificial`. Al coincidir el horario del día lunes de `08:00` a `10:00` con `IS-501 Base de Datos II (Grupo A)`, la interfaz despliega la alerta roja **`¡Cruce de horarios detectado!`** (*"Conflicto el LUNES entre Base de Datos II (A) y Inteligencia Artificial (A) (08:00-10:00 / 08:00-10:00)."*) y resalta en rojo las celdas en conflicto dentro de la grilla `Horario Semanal Tentativo`. En la barra inferior se muestran las validaciones **`8 cr. (Requiere mín. 12)`** y **`⚠ Cruces detectados`**, manteniendo bloqueado el botón **`Confirmar Matrícula →`** hasta resolver ambos requisitos.

---

### Test 8 — Estudiante Especial (Rango < 12 créditos), Cupo Agotado y Bloqueo por Pago Pendiente

![Validación de estudiante especial, cero vacantes y bloqueo por pago pendiente](capturas/08_especial_pago_pendiente.png)

**Explicación:**  
La captura valida tres reglas simultáneamente en la sesión de **Christian David Huanca Calizaya** (`2021-119099`, condición `ESPECIAL`):  
1. **Rango de créditos Especial:** Con 4 créditos (`IS-504 Sistemas Operativos`), la barra inferior marca **`4 cr. ✓ (Válido)`** porque la condición `ESPECIAL` permite matricularse con menos de 12 créditos (1 a 11 créditos).  
2. **Control de vacantes en tiempo real:** En la tarjeta inferior de `IS-601 Inteligencia Artificial (Grupo A)` se muestra **`0 vacantes`** en rojo al haberse agotado los cupos.  
3. **Bloqueo por deuda:** Aunque los créditos son válidos, el indicador **`ESTADO DE PAGO: ⚠ PENDIENTE`** (`S/. 120.00`) activa la alerta **`⚠ Pago pendiente`** y mantiene deshabilitado el botón **`Confirmar Matrícula →`**, impidiendo consolidar la matrícula sin pago registrado.

---

### Test 9 — Confirmación Transaccional Definitiva e Inmutabilidad de Matrícula

![Confirmación exitosa de matrícula e inmutabilidad](capturas/09_confirmacion_exitosa.png)

**Explicación:**  
Al ejecutar la confirmación de **Kevin Arnold Mamani Ticona** (`2023-119010`) mediante `sp_confirmar_matricula` en MySQL, el sistema consolida las vacantes de forma permanente y presenta la pantalla verde **`¡MATRÍCULA CONFIRMADA EXITOSAMENTE!`**. Se muestran los indicadores `ESTADO ACTUAL: CONFIRMADA`, `TOTAL CRÉDITOS: 12 créditos`, `EDICIÓN DE CURSOS: BLOQUEADA` (respaldado por el trigger de inmutabilidad en BD), el **`Código de Verificación Oficial: 32CB305C3390BAE4`**, el listado de las **3 asignaturas consolidadas** (`IS-501`, `IS-502`, `IS-503` — 4 cr. c/u), la garantía de reserva definitiva y el botón **`Descargar Ficha Oficial en PDF`**.

---

### Test 10 — Generación de Ficha Oficial de Matrícula con Código QR y Hash SHA-256

![Ficha oficial de matrícula con código QR y hash de verificación](capturas/10_ficha_oficial_qr.png)

**Explicación:**  
La captura evidencia la generación del comprobante oficial **`FICHA OFICIAL DE MATRÍCULA - 2026-II`** de la *Universidad Nacional Jorge Basadre Grohmann (Facultad de Ingeniería — Ingeniería en Informática y Sistemas)* con el botón superior **`Imprimir / Guardar en PDF`**. Incluye la cabecera completa del estudiante (`2023-119010`, DNI `71000003`, `Mamani Ticona, Kevin Arnold`, condición `REGULAR`, `Sede Central Capanique`, estado `CONFIRMADA`, fecha `2026-12-17 15:15:39` y promedio `13.50`), el detalle de las 3 asignaturas con docentes, horarios y aulas, los totales (`Total Asignaturas: 3`, `Total Créditos: 12`, `Derecho de Matrícula: S/. 120.00`), el hash criptográfico SHA-256 (`32cb305c3390bae4645ee1f31ce3338ae509f01b9c023d3a89e8abf1039c6046`) y el **código QR vectorial SVG** determinista (`VERIFICACIÓN: 32CB305C3390`).

---

### Test 11 — Panel Administrativo de Reportes Estadísticos

![Panel administrativo de reportes estadísticos con vistas MySQL](capturas/11_reportes_estadisticos.png)

**Explicación:**  
La captura muestra el acceso exclusivo de Dirección Académica (**`Panel Administrativo de Reportes • UNJBG - ESIS`**) consultando vistas SQL en tiempo real. En la cabecera se visualizan 4 tarjetas de resumen gerencial (**`73`** estudiantes activos con 2 ingresantes y 1 bloqueado, **`2`** matrículas confirmadas con 1 proforma activa, **`S/. 720.00`** de recaudación confirmada con 1 pago pendiente y **`344 / 351`** vacantes disponibles con 1 sección crítica/agotada), las 6 pestañas analíticas (*Matriculados por Curso*, *Vacantes y Alertas*, *Pagos y Recaudación*, *Condición y Créditos*, *Portafolio Ingresantes* y *Carga Docente*) y la tabla detallada obtenida directamente de `vw_reporte_matriculados_curso` con confirmados, proformas, porcentaje de ocupación y estado (`ABIERTA`) por asignatura y grupo.
