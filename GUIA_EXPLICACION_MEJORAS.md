# Guía Técnica y de Sustentación — Mejoras Implementadas

Este documento resume **de qué trata cada módulo implementado recientemente**, **por qué se construyó**, **cómo funciona internamente** y los **fragmentos de código clave** para que puedas explicarlo con seguridad durante la sustentación.

---

## Panorama General de la Arquitectura

El sistema sigue una **arquitectura cliente-servidor desacoplada en 3 capas**, **sin ningún ORM** (todo en PHP 8 puro con PDO + MySQL 8 InnoDB):

```text
[ Frontend: React 19 + Vite ]
          │  Peticiones REST (JSON / Multipart + Bearer Token HMAC)
          ▼
[ Backend: PHP 8.2 Puro + PDO Singleton ]
          │  CALL sp_*(), SELECT vw_*, funciones fn_*()
          ▼
[ Base de Datos: MySQL 8.0 InnoDB (3FN) ]
   ├── 19 Tablas (incluye auditoria_matricula)
   ├──  3 Funciones Almacenadas (fn_*)
   ├── 19 Procedimientos Almacenados (sp_*)
   ├──  9 Triggers (trg_*)
   └──  8 Vistas (vw_*)
```

**¿Por qué así?**
- **PHP puro con PDO** evita la sobrecarga de un framework/ORM y demuestra conexión directa segura mediante *Prepared Statements* nativos (`PDO::ATTR_EMULATE_PREPARES => false`).
- **La lógica crítica vive en MySQL** (procedimientos con transacciones ACID, funciones y triggers), por lo que aunque lleguen varias peticiones al mismo tiempo, la base de datos garantiza integridad total.

---

## 1. Tabla `auditoria_matricula` y los 9 Triggers en MySQL

**Archivos:** [01_schema.sql](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/01_schema.sql), [04_triggers.sql](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/04_triggers.sql)

### ¿De qué trata y por qué se implementó?
1. En un sistema universitario real es obligatorio demostrar **inmutabilidad** (nadie puede alterar una matrícula confirmada) e **integridad automática** (no puede haber vacantes negativas ni horarios invertidos) a nivel de motor de base de datos, no solo en el frontend.
2. Además, faltaba trazabilidad: la tabla **`auditoria_matricula`** guarda automáticamente cada cambio relevante de la matrícula (`CREACION_PROFORMA`, `ACTUALIZACION_CREDITOS`, `CONFIRMACION`, `CANCELACION_TIMEOUT`, `REACTIVACION_PROFORMA`, `ANULACION`) sin que PHP tenga que insertar nada manualmente.

### Los 9 Triggers implementados
- **Inmutabilidad (3):** `trg_matricula_bloquear_edicion` (`BEFORE UPDATE` en `matricula`), `trg_detalle_proteger_confirmada_ins` (`BEFORE INSERT` en `detalle_matricula`), `trg_detalle_proteger_confirmada_del` (`BEFORE DELETE` en `detalle_matricula`).
- **Integridad de vacantes (2):** `trg_seccion_validar_vacantes_ins` y `trg_seccion_validar_vacantes_upd` (impiden vacantes < 0 o > total y cierran/abren la sección automáticamente).
- **Horarios válidos (2):** `trg_horario_validar_horas_ins` y `trg_horario_validar_horas_upd` (`hora_fin > hora_inicio`).
- **Auditoría automática (2):** `trg_matricula_auditoria_ins` (`AFTER INSERT`) y `trg_matricula_auditoria_upd` (`AFTER UPDATE`).

### Código clave (`database/04_triggers.sql`)
```sql
-- Bloquea cualquier edición directa si la matrícula ya está CONFIRMADA o ANULADA
CREATE TRIGGER trg_matricula_bloquear_edicion
BEFORE UPDATE ON matricula
FOR EACH ROW
BEGIN
    IF OLD.estado IN ('CONFIRMADA', 'ANULADA') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operación denegada: una matrícula CONFIRMADA o ANULADA es inmutable y no admite modificaciones.';
    END IF;
END$$
```

```sql
-- Alimenta automáticamente la tabla auditoria_matricula al confirmar, cancelar o cambiar créditos
CREATE TRIGGER trg_matricula_auditoria_upd
AFTER UPDATE ON matricula
FOR EACH ROW
BEGIN
    DECLARE v_accion VARCHAR(30);
    DECLARE v_detalle VARCHAR(255);

    IF NEW.estado <> OLD.estado THEN
        IF NEW.estado = 'CONFIRMADA' THEN
            SET v_accion = 'CONFIRMACION';
            SET v_detalle = CONCAT('Matrícula confirmada con ', NEW.total_creditos, ' créditos. Pago ID: ', IFNULL(NEW.id_pago, 'N/A'));
        ELSEIF NEW.estado = 'CANCELADA' THEN
            SET v_accion = 'CANCELACION_TIMEOUT';
            SET v_detalle = 'Proforma cancelada por expiración de turno o timeout.';
        -- ... otros estados ...
        END IF;

        INSERT INTO auditoria_matricula (
            id_matricula, id_estudiante, accion, estado_anterior, estado_nuevo, total_creditos, detalle
        ) VALUES (
            NEW.id_matricula, NEW.id_estudiante, v_accion, OLD.estado, NEW.estado, NEW.total_creditos, v_detalle
        );
    ELSEIF NEW.total_creditos <> OLD.total_creditos THEN
        INSERT INTO auditoria_matricula (
            id_matricula, id_estudiante, accion, estado_anterior, estado_nuevo, total_creditos, detalle
        ) VALUES (
            NEW.id_matricula, NEW.id_estudiante, 'ACTUALIZACION_CREDITOS', OLD.estado, NEW.estado, NEW.total_creditos,
            CONCAT('Créditos modificados de ', OLD.total_creditos, ' a ', NEW.total_creditos)
        );
    END IF;
END$$
```

---

## 2. 19 Procedimientos Almacenados (Transaccionales, Operativos y CRUD)

**Archivos:** [03_stored_procedures.sql](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/03_stored_procedures.sql), [agregar_curso.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/matricula/agregar_curso.php)

### ¿De qué trata y por qué se implementó?
Originalmente el backend hacía varios `INSERT`/`UPDATE` sueltos y faltaban CRUDs almacenados en MySQL. Se completó una suite de **19 Stored Procedures** divididos en 3 bloques, y se migró el PHP para que llame a los SPs usando parámetros `OUT` (`@codigo`, `@mensaje`):

1. **5 Transaccionales de negocio:**
   - `sp_determinar_limite_creditos`: clasifica en `ESPECIAL` (1-11 cr.), `REGULAR` (12-23 cr.) o `DESTACADO` ($\ge 14.0$: hasta 28 cr. y adelanto).
   - `sp_matricular_curso`: reserva cupo con **bloqueo pesimista (`SELECT ... FOR UPDATE`)**, valida adelanto de ciclo $\ge 6$, evita duplicado de curso y controla el tope de créditos.
   - `sp_desmatricular_curso`: retira el curso y restituye la vacante con `FOR UPDATE`.
   - `sp_confirmar_matricula`: valida mínimo de créditos, ejecuta `fn_validar_cruces_horario`, verifica pago `PAGADO`/`EXONERADO`, genera hash **SHA-256** único y consolida la matrícula como inmutable.
   - `sp_cancelar_reserva_timeout`: si vence el tiempo, libera las vacantes reservadas, pasa la proforma a `CANCELADA` y marca el turno como `EXPIRADO`.
2. **3 Operativos (nuevos):**
   - `sp_registrar_documento_portafolio`: inserta/reemplaza documento del ingresante y evalúa si completó los 4 requisitos.
   - `sp_obtener_o_crear_proforma`: obtiene la matrícula activa o reactiva una proforma cancelada.
   - `sp_ingresar_cola_virtual`: valida portafolio de ingresante o voucher pagado de estudiante regular/especial/destacado y asigna turno en cola con `FOR UPDATE`.
3. **11 CRUD de entidades maestras (nuevos):**
   - **Estudiante:** `sp_estudiante_crear`, `sp_estudiante_obtener`, `sp_estudiante_actualizar`, `sp_estudiante_eliminar` (baja lógica a `INACTIVO`).
   - **Curso:** `sp_curso_crear`, `sp_curso_listar`, `sp_curso_actualizar`, `sp_curso_eliminar`.
   - **Sección:** `sp_seccion_crear`, `sp_seccion_actualizar_vacantes` (recalcula vacantes respetando cupos ya ocupados).
   - **Pago:** `sp_pago_registrar`.

### ¿Cómo evita sobrecupos cuando dos alumnos eligen la última vacante a la vez?
Con `START TRANSACTION` + `SELECT ... FOR UPDATE`: MySQL **bloquea exclusivamente la fila de esa sección** hasta que termine el primer alumno (`COMMIT`). El segundo alumno espera milisegundos, lee `vacantes_disponibles = 0` y recibe código `409` ("Vacantes agotadas").

### Código clave (`03_stored_procedures.sql` y `agregar_curso.php`)
```sql
START TRANSACTION;

-- Bloqueo pesimista a nivel de fila sobre la sección solicitada
SELECT s.id_curso, s.vacantes_disponibles, s.estado, c.creditos, c.ciclo
INTO v_id_curso, v_vacantes_disponibles, v_estado_seccion, v_creditos_curso, v_ciclo_curso
FROM seccion s
INNER JOIN curso c ON s.id_curso = c.id_curso
WHERE s.id_seccion = p_id_seccion
FOR UPDATE;

IF v_ciclo_curso >= 6 AND v_condicion_academica <> 'DESTACADO' THEN
    ROLLBACK;
    SET p_codigo_error = 403;
    SET p_mensaje = 'Solo estudiantes con condición DESTACADO (promedio >= 14.0) pueden adelantar cursos de ciclos superiores.';
    LEAVE proc_label;
END IF;

IF v_vacantes_disponibles <= 0 OR v_estado_seccion = 'CERRADA' THEN
    ROLLBACK;
    SET p_codigo_error = 409;
    SET p_mensaje = 'Vacantes agotadas para la sección seleccionada.';
    LEAVE proc_label;
END IF;
```

```php
// Así invoca PHP al Stored Procedure y lee sus variables de salida (sin ORM)
$stmt = $pdo->prepare("CALL sp_matricular_curso(:proforma, :seccion, @codigo, @mensaje)");
$stmt->execute([
    ':proforma' => $id_proforma,
    ':seccion'  => $id_seccion
]);
$stmt->closeCursor();

$res = $pdo->query("SELECT @codigo AS codigo, @mensaje AS mensaje")->fetch();
```

---

## 3. Las 8 Vistas SQL y el Panel Exclusivo de Administrador

**Archivos:** [05_views.sql](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/database/05_views.sql), [estadisticas.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/reportes/estadisticas.php), [AdminReportesPage.jsx](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/AdminReportesPage.jsx)

### ¿De qué trata y por qué se implementó?
- **2 Vistas Operativas:**
  1. `vw_ficha_matricula`: consolida datos del alumno, facultad, escuela, cursos, docentes y horarios (`GROUP_CONCAT`) en una sola vista para emitir la Ficha Oficial.
  2. `vw_catalogo_oferta_academica`: expone la oferta académica del periodo activo para que `catalogo.php` no repita JOINs complejos.
- **6 Vistas de Reportes Gerenciales (`vw_reporte_*`):**
  1. `vw_reporte_matriculados_curso`: confirmados, reservas en proforma y porcentaje de ocupación por sección.
  2. `vw_reporte_vacantes_disponibles`: monitoreo con alertas automáticas (`AGOTADA`, `CRITICA`, `DISPONIBLE`).
  3. `vw_reporte_pagos_recaudacion`: recaudación efectiva y pagos pendientes.
  4. `vw_reporte_condicion_academica`: clasificación de estudiantes (`ESPECIAL`, `REGULAR`, `DESTACADO`), promedio y créditos.
  5. `vw_reporte_portafolio_ingresantes`: control de ingresantes habilitados vs. bloqueados.
  6. `vw_reporte_carga_docente`: secciones, horas semanales y total de alumnos por docente.

**¿Por qué se movieron los reportes al usuario `ADMIN`?**  
Un estudiante no debe ver recaudación económica ni datos globales de otros alumnos. Por eso se retiró el botón "Reportes" del panel del estudiante y se creó el rol exclusivo **`ADMIN` (`admin123`)** en `login.php`, protegido en el servidor con `verificar_token_admin()`, que abre `AdminReportesPage.jsx`.

**¿Cómo se corrigió el Error 1270 (`Illegal mix of collations`)?**  
En MariaDB/XAMPP, comparar literales de texto dentro de vistas con distinto *collation* (`utf8mb4_general_ci` vs `utf8mb4_unicode_ci`) generaba el error `1270`. Se resolvió agregando `SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;` al script SQL y normalizando las comparaciones en `estadisticas.php` con `CONVERT(... USING utf8mb4) COLLATE utf8mb4_unicode_ci`.

### Código clave (`05_views.sql` y `estadisticas.php`)
```sql
CREATE VIEW vw_reporte_matriculados_curso AS
SELECT
    sec.id_seccion, p.codigo AS codigo_periodo, c.codigo AS codigo_curso,
    c.nombre AS nombre_curso, c.ciclo, c.creditos, sec.grupo, sec.turno,
    CONCAT(d.apellidos, ', ', d.nombres) AS docente_nombre,
    sec.vacantes_totales, sec.vacantes_disponibles,
    SUM(CASE WHEN m.estado = 'CONFIRMADA' AND dm.estado = 'CONFIRMADO' THEN 1 ELSE 0 END) AS matriculados_confirmados,
    SUM(CASE WHEN m.estado = 'PROFORMA' AND dm.estado = 'RESERVADO_TEMPORAL' THEN 1 ELSE 0 END) AS reservas_en_proforma,
    ROUND(((sec.vacantes_totales - sec.vacantes_disponibles) / sec.vacantes_totales) * 100, 2) AS porcentaje_ocupacion,
    sec.estado AS estado_seccion
FROM seccion sec
INNER JOIN curso c ON sec.id_curso = c.id_curso
INNER JOIN periodo_academico p ON sec.id_periodo = p.id_periodo
INNER JOIN docente d ON sec.id_docente = d.id_docente
LEFT JOIN detalle_matricula dm ON sec.id_seccion = dm.id_seccion
LEFT JOIN matricula m ON dm.id_matricula = m.id_matricula
WHERE p.estado = 'ACTIVO'
GROUP BY sec.id_seccion, p.codigo, c.codigo, c.nombre, c.ciclo, c.creditos,
         sec.grupo, sec.turno, d.apellidos, d.nombres, sec.vacantes_totales,
         sec.vacantes_disponibles, sec.estado;
```

```php
// Solo accesible con token de rol 'admin'
$admin = verificar_token_admin();

$kpiCond = $pdo->query("
    SELECT
        COUNT(*) AS total_estudiantes_activos,
        SUM(CASE WHEN CONVERT(estado_matricula USING utf8mb4) COLLATE utf8mb4_unicode_ci = 'CONFIRMADA' THEN 1 ELSE 0 END) AS matriculas_confirmadas,
        SUM(CASE WHEN CONVERT(estado_matricula USING utf8mb4) COLLATE utf8mb4_unicode_ci = 'PROFORMA' THEN 1 ELSE 0 END) AS proformas_activas
    FROM vw_reporte_condicion_academica
")->fetch() ?: [];
```

---

## 4. Seguridad, Tokens HMAC y Ficha Oficial con QR SVG

**Archivos:** [auth_middleware.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/helpers/auth_middleware.php), [recuperar.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/auth/recuperar.php), [generar_ficha.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/reportes/generar_ficha.php)

### ¿De qué trata y por qué se implementó?
1. **Hash Bcrypt real y sin puerta trasera:** se reemplazó cualquier clave genérica por `password_verify()` contra el hash Bcrypt real de `'123456'`.
2. **Tokens HMAC-SHA256 con expiración y revocación:** cada token dura 2 horas (`TOKEN_TTL_SECONDS = 7200`), distingue `role` (`estudiante` o `admin`) y al cerrar sesión se guarda su SHA-256 en una lista de revocados para invalidarlo de inmediato.
3. **Recuperación de contraseña en 2 pasos (`recuperar.php`):**
   - *Paso 1:* valida `codigo` + `correo_institucional` en BD y emite un token temporal firmado válido 15 minutos (`purpose = 'password_reset'`).
   - *Paso 2:* verifica firma, vigencia y pertenencia del token, y guarda el nuevo hash `PASSWORD_BCRYPT`.
4. **Ficha Oficial protegida y QR propio (`generar_ficha.php`):** exige token válido, comprueba que la matrícula pertenezca al estudiante autenticado y esté en estado `CONFIRMADA`, y genera un **código QR vectorial `<svg>` determinista en PHP puro** a partir del hash SHA-256 (sin depender de APIs externas que puedan caerse en la sustentación).

---

## 5. Requisito Obligatorio de Voucher de Pago previo a la Cola

**Archivos:** [VoucherPagoPage.jsx](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/VoucherPagoPage.jsx), [estado.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/pago/estado.php), [subir_voucher.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/pago/subir_voucher.php), [login.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/auth/login.php)

### ¿De qué trata y por qué se implementó?
Para evitar que un alumno con deuda ocupe turnos en la cola virtual sin haber regularizado su pago, se agregó la validación de **voucher previo a la cola**:

- **Caso de prueba principal:** **`2021-119099`** (Especial) inicia con pago `PENDIENTE`. Al hacer login, el backend detecta que no tiene pago `PAGADO`/`EXONERADO` y lo redirige a `/voucher` ([VoucherPagoPage.jsx](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/VoucherPagoPage.jsx)). Tampoco puede saltarse la ruta porque `sp_ingresar_cola_virtual` y `ingresar.php` responden `402` si no tiene pago validado.
- **Ingresantes (`2026-119001`, `2026-119002`):** ya figuran con pago validado en los seeds para que su flujo evalúe únicamente su **Portafolio de Admisión (4 documentos)**.
- **Validación en servidor (`subir_voucher.php`):** verifica tamaño $\le 2\text{ MB}$, extensión `jpg`/`png` y tipo MIME real con `finfo_file()` + `getimagesize()`, guarda la imagen en `backend/uploads/vouchers/`, registra el pago como `PAGADO` (invocando `sp_pago_registrar` si no existía fila previa) y habilita el botón **"Continuar a Cola Virtual →"**.

### Código clave (`backend/api/auth/login.php`)
```php
if ($estudiante['es_ingresante']) {
    $rutaRedirect = '/portafolio';
} elseif (!$pagoValidado) {
    $rutaRedirect = '/voucher';
} else {
    $rutaRedirect = '/cola-virtual';
}
```

---

## 6. Cola Virtual, Temporizador en 2 Etapas (`1 min -> 5 min`) y Control de Concurrencia

**Archivos:** [ColaVirtualPage.jsx](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/pages/ColaVirtualPage.jsx), [CountdownTimer.jsx](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/frontend/src/components/CountdownTimer.jsx), [iniciar_matricula.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/iniciar_matricula.php), [ingresar.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/ingresar.php), [posicion.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/cola/posicion.php), [logout.php](file:///c:/Users/USUARIO/Desktop/PROYECTOS/sistema-matricula/backend/api/auth/logout.php)

### ¿Qué se mejoró y por qué?
1. **Interfaz limpia:** se quitaron elementos repetitivos (*"Turno en atención"*, *"Espera estimada"* y la barra duplicada), dejando únicamente el círculo **`TU TURNO N.º X • En vivo`**.
2. **Temporizador en 2 etapas:**
   - **Etapa 1 — `TURNO_HABILITADO` (1 minuto / `60 s`):** cuando llega el turno del alumno, tiene 60 segundos para hacer clic en *"Ingresar a Selección de Cursos"*. Si no entra a tiempo, libera el puesto para el siguiente.
   - **Etapa 2 — `EN_MATRICULA` (5 minutos / `300 s`):** al hacer clic, el endpoint `iniciar_matricula.php` bloquea la fila con `FOR UPDATE` y cambia el estado a `EN_MATRICULA` con `fecha_expiracion = NOW() + 300s`.
3. **Liberación al salir (`logout.php`):** si el estudiante presiona **"Salir"**, PHP llama a `sp_cancelar_reserva_timeout` (devuelve vacantes temporales) y lo elimina de `cola_virtual` (si no había finalizado), haciendo avanzar automáticamente al siguiente en espera.
4. **Corrección de condición de carrera (*race condition*):** se aseguró en React que el sondeo cada 5 s no corra en paralelo antes de registrar al usuario (`registrado = true` + `ingresandoRef`), y en PHP la limpieza de vencidos marca `EXPIRADO` de forma **atómica** (`rowCount() > 0`) solo si la fila sigue expirada, evitando que dos peticiones simultáneas anulen un turno recién asignado.

### Código clave (`backend/api/cola/iniciar_matricula.php` y `posicion.php`)
```php
// iniciar_matricula.php: transición atómica 1 min -> 5 min al entrar al panel de cursos
$pdo->beginTransaction();

$stmt = $pdo->prepare("
    SELECT id_cola, estado_turno, fecha_expiracion,
           TIMESTAMPDIFF(SECOND, NOW(), fecha_expiracion) AS segundos_restantes
    FROM cola_virtual
    WHERE id_estudiante = ?
    FOR UPDATE
");
$stmt->execute([$estudiante['id_estudiante']]);
$cola = $stmt->fetch();

if ($cola['estado_turno'] === 'TURNO_HABILITADO' || $cola['fecha_expiracion'] === null) {
    $stmtUpd = $pdo->prepare("
        UPDATE cola_virtual
        SET estado_turno = 'EN_MATRICULA',
            fecha_inicio_turno = NOW(),
            fecha_expiracion = DATE_ADD(NOW(), INTERVAL 300 SECOND)
        WHERE id_cola = ?
    ");
    $stmtUpd->execute([$cola['id_cola']]);
    $pdo->commit();
}
```

```php
// posicion.php / ingresar.php: expiración atómica para evitar race condition
$stmtMarkExp = $pdo->prepare("
    UPDATE cola_virtual
    SET estado_turno = 'EXPIRADO'
    WHERE id_cola = ?
      AND estado_turno IN ('TURNO_HABILITADO', 'EN_MATRICULA')
      AND fecha_expiracion IS NOT NULL
      AND fecha_expiracion <= NOW()
");
$stmtMarkExp->execute([(int)$row['id_cola']]);
if ($stmtMarkExp->rowCount() > 0) {
    $stmtCancel->execute([':id_est' => (int)$row['id_estudiante']]);
    $stmtCancel->closeCursor();
}
```

---

## 7. Preguntas Clave de Sustentación (Respuestas Rápidas)

1. **"¿Cómo garantizas que no usaste un ORM?"**  
   *Respuesta:* En `backend/config/database.php` usamos una única clase `Database` con **PDO nativo en PHP 8**, `PDO::ATTR_EMULATE_PREPARES => false` y llamadas directas `CALL sp_...()` y `SELECT ... FROM vw_...`, sin Composer, Laravel, Eloquent ni Doctrine.

2. **"¿Qué pasa si dos alumnos hacen clic a la vez en la última vacante de un curso?"**  
   *Respuesta:* El procedimiento `sp_matricular_curso` abre una transacción y ejecuta `SELECT ... FROM seccion WHERE id_seccion = ? FOR UPDATE`. Eso crea un **bloqueo pesimista a nivel de fila** en InnoDB: el primero descuenta la vacante y cierra la sección (`vacantes_disponibles = 0`), y el segundo al leer ve `0` y recibe error `409` sin generar sobrecupo.

3. **"¿Para qué sirve la tabla `auditoria_matricula` si nadie hace INSERT desde PHP?"**  
   *Respuesta:* Se alimenta automáticamente mediante los **2 triggers `AFTER INSERT` y `AFTER UPDATE`** sobre `matricula`. Registra apertura de proforma, cambios de créditos, confirmaciones, cancelaciones por timeout y anulaciones, dando trazabilidad completa sin recargar el backend.

4. **"¿Cómo aseguras que un alumno no altere su matrícula después de confirmar?"**  
   *Respuesta:* En dos capas: `sp_confirmar_matricula` cambia `es_editable = FALSE` y `estado = 'CONFIRMADA'`, y los **3 triggers de inmutabilidad** (`trg_matricula_bloquear_edicion`, `trg_detalle_proteger_confirmada_ins`, `trg_detalle_proteger_confirmada_del`) lanzan `SIGNAL SQLSTATE '45000'` si alguien intenta hacer `UPDATE`, `INSERT` o `DELETE` incluso directamente desde MySQL.

5. **"¿Por qué los reportes estadísticos solo los ve el administrador?"**  
   *Respuesta:* Porque las **6 vistas `vw_reporte_*`** consolidan recaudación económica, ocupación global y estado académico de todos los estudiantes; por privacidad y separación de roles, `estadisticas.php` valida `verificar_token_admin()` y solo el usuario `ADMIN` puede consultarlos.

6. **"¿Cómo funciona la cola virtual y el doble temporizador?"**  
   *Respuesta:* Solo entra a seleccionar cursos quien está en el puesto 1. Al activarse su turno tiene **1 minuto (`TURNO_HABILITADO`)** para ingresar al portal; al hacer clic pasa a **`EN_MATRICULA` con 5 minutos (`300 s`)**. Si vence cualquiera de los dos tiempos o cierra sesión, `sp_cancelar_reserva_timeout` devuelve sus vacantes reservadas y libera el lugar para el siguiente en espera.
