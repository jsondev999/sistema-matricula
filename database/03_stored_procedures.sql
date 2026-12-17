-- =============================================================================
-- SISTEMA WEB DE MATRÍCULA UNIVERSITARIA - UNJBG
-- SCRIPT DE PROCEDIMIENTOS ALMACENADOS (19 STORED PROCEDURES EN MYSQL)
-- Incluye:
--   A. 5 SPs Transaccionales de Negocio (Bloqueo Pesimista FOR UPDATE)
--   B. 3 SPs Operativos (Portafolio, Cola Virtual, Proforma)
--   C. 11 SPs CRUD de Entidades Maestras (Estudiante, Curso, Sección, Pago)
-- =============================================================================

USE sistema_matricula;

DELIMITER $$

-- =============================================================================
-- BLOQUE A: PROCEDIMIENTOS TRANSACCIONALES DEL PROCESO DE MATRÍCULA
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. SP: sp_determinar_limite_creditos
-- Clasifica al estudiante y establece los topes mínimo y máximo de créditos
-- según el Reglamento Académico (Especial, Regular, Destacado >= 14.0).
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_determinar_limite_creditos$$
CREATE PROCEDURE sp_determinar_limite_creditos(
    IN p_id_estudiante INT,
    OUT p_condicion VARCHAR(20),
    OUT p_limite_min INT,
    OUT p_limite_max INT,
    OUT p_puede_adelantar BOOLEAN
)
BEGIN
    DECLARE v_promedio DECIMAL(4,2);
    DECLARE v_es_ingresante BOOLEAN;

    SELECT promedio_ponderado, es_ingresante
    INTO v_promedio, v_es_ingresante
    FROM estudiante
    WHERE id_estudiante = p_id_estudiante;

    -- Los ingresantes ingresan como Regulares con créditos preestablecidos
    IF v_es_ingresante = TRUE THEN
        SET p_condicion = 'REGULAR';
        SET p_limite_min = 12;
        SET p_limite_max = 23;
        SET p_puede_adelantar = FALSE;
    ELSEIF v_promedio >= 14.00 THEN
        SET p_condicion = 'DESTACADO';
        SET p_limite_min = 12;
        SET p_limite_max = 28;
        SET p_puede_adelantar = TRUE;
    ELSEIF v_promedio < 11.00 THEN
        SET p_condicion = 'ESPECIAL';
        SET p_limite_min = 1;
        SET p_limite_max = 11;
        SET p_puede_adelantar = FALSE;
    ELSE
        SET p_condicion = 'REGULAR';
        SET p_limite_min = 12;
        SET p_limite_max = 23;
        SET p_puede_adelantar = FALSE;
    END IF;

    -- Actualizar la condición y tope en la tabla estudiante
    UPDATE estudiante
    SET condicion_academica = p_condicion,
        creditos_permitidos = p_limite_max
    WHERE id_estudiante = p_id_estudiante;
END$$

-- -----------------------------------------------------------------------------
-- 2. SP: sp_matricular_curso (BLOQUEO PESIMISTA CON SELECT ... FOR UPDATE)
-- Reserva cupo en tiempo real evitando sobrecupos y validando adelanto de ciclo.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_matricular_curso$$
CREATE PROCEDURE sp_matricular_curso(
    IN p_id_matricula INT,
    IN p_id_seccion INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_id_estudiante INT;
    DECLARE v_estado_matricula VARCHAR(20);
    DECLARE v_es_editable BOOLEAN;
    DECLARE v_total_creditos INT;
    DECLARE v_creditos_permitidos INT;
    DECLARE v_condicion_academica VARCHAR(20);

    DECLARE v_id_curso INT;
    DECLARE v_creditos_curso INT;
    DECLARE v_ciclo_curso INT;
    DECLARE v_vacantes_disponibles INT;
    DECLARE v_estado_seccion VARCHAR(20);
    DECLARE v_existe_curso_en_proforma INT;

    -- Manejo de excepciones SQL
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error interno en la base de datos al intentar reservar el cupo.';
    END;

    -- Validar existencia y estado de la matrícula
    SELECT id_estudiante, estado, es_editable, total_creditos
    INTO v_id_estudiante, v_estado_matricula, v_es_editable, v_total_creditos
    FROM matricula
    WHERE id_matricula = p_id_matricula;

    IF v_id_estudiante IS NULL THEN
        SET p_codigo_error = 404;
        SET p_mensaje = 'La proforma de matrícula especificada no existe.';
        LEAVE proc_label;
    END IF;

    IF v_estado_matricula <> 'PROFORMA' OR v_es_editable = FALSE THEN
        SET p_codigo_error = 403;
        SET p_mensaje = 'La matrícula ya está confirmada o cerrada. No se admiten modificaciones.';
        LEAVE proc_label;
    END IF;

    -- Obtener tope de créditos y condición académica del estudiante
    SELECT creditos_permitidos, condicion_academica
    INTO v_creditos_permitidos, v_condicion_academica
    FROM estudiante
    WHERE id_estudiante = v_id_estudiante;

    -- =========================================================================
    -- INICIO DE TRANSACCIÓN ATÓMICA CON BLOQUEO PESIMISTA
    -- =========================================================================
    START TRANSACTION;

    -- Bloqueo pesimista a nivel de fila sobre la sección solicitada
    SELECT s.id_curso, s.vacantes_disponibles, s.estado, c.creditos, c.ciclo
    INTO v_id_curso, v_vacantes_disponibles, v_estado_seccion, v_creditos_curso, v_ciclo_curso
    FROM seccion s
    INNER JOIN curso c ON s.id_curso = c.id_curso
    WHERE s.id_seccion = p_id_seccion
    FOR UPDATE;

    -- Validar que la sección exista
    IF v_id_curso IS NULL THEN
        ROLLBACK;
        SET p_codigo_error = 404;
        SET p_mensaje = 'La sección solicitada no existe.';
        LEAVE proc_label;
    END IF;

    -- Validar restricción de adelanto de cursos superiores (ciclo >= 6 solo DESTACADO)
    IF v_ciclo_curso >= 6 AND v_condicion_academica <> 'DESTACADO' THEN
        ROLLBACK;
        SET p_codigo_error = 403;
        SET p_mensaje = 'Solo estudiantes con condición DESTACADO (promedio >= 14.0) pueden adelantar cursos de ciclos superiores.';
        LEAVE proc_label;
    END IF;

    -- Validar que haya cupo disponible
    IF v_vacantes_disponibles <= 0 OR v_estado_seccion = 'CERRADA' THEN
        ROLLBACK;
        SET p_codigo_error = 409;
        SET p_mensaje = 'Vacantes agotadas para la sección seleccionada.';
        LEAVE proc_label;
    END IF;

    -- Validar que el estudiante no tenga ya matriculado este curso (no liberado)
    SELECT COUNT(*) INTO v_existe_curso_en_proforma
    FROM detalle_matricula dm
    INNER JOIN seccion sec ON dm.id_seccion = sec.id_seccion
    WHERE dm.id_matricula = p_id_matricula
      AND sec.id_curso = v_id_curso
      AND dm.estado <> 'LIBERADO';

    IF v_existe_curso_en_proforma > 0 THEN
        ROLLBACK;
        SET p_codigo_error = 400;
        SET p_mensaje = 'Ya tiene una sección seleccionada para esta asignatura en su proforma.';
        LEAVE proc_label;
    END IF;

    -- Validar que no se exceda el límite de créditos permitido
    IF (v_total_creditos + v_creditos_curso) > v_creditos_permitidos THEN
        ROLLBACK;
        SET p_codigo_error = 400;
        SET p_mensaje = CONCAT('Supera su límite de créditos permitido. Máximo: ', v_creditos_permitidos, ' créditos.');
        LEAVE proc_label;
    END IF;

    -- Limpiar si existiera un registro previo liberado para esa misma sección
    DELETE FROM detalle_matricula
    WHERE id_matricula = p_id_matricula AND id_seccion = p_id_seccion AND estado = 'LIBERADO';

    -- 1. Insertar en detalle de matrícula
    INSERT INTO detalle_matricula (id_matricula, id_seccion, creditos, estado)
    VALUES (p_id_matricula, p_id_seccion, v_creditos_curso, 'RESERVADO_TEMPORAL');

    -- 2. Descontar la vacante y actualizar estado si se agota
    UPDATE seccion
    SET vacantes_disponibles = vacantes_disponibles - 1,
        estado = IF(vacantes_disponibles - 1 = 0, 'CERRADA', 'ABIERTA')
    WHERE id_seccion = p_id_seccion;

    -- 3. Actualizar créditos acumulados en cabecera
    UPDATE matricula
    SET total_creditos = total_creditos + v_creditos_curso
    WHERE id_matricula = p_id_matricula;

    COMMIT;

    SET p_codigo_error = 200;
    SET p_mensaje = 'Asignatura y sección agregadas exitosamente con cupo reservado.';
END$$

-- -----------------------------------------------------------------------------
-- 3. SP: sp_desmatricular_curso
-- Retira una asignatura de la proforma y restituye la vacante con FOR UPDATE.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_desmatricular_curso$$
CREATE PROCEDURE sp_desmatricular_curso(
    IN p_id_matricula INT,
    IN p_id_seccion INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_es_editable BOOLEAN;
    DECLARE v_estado_matricula VARCHAR(20);
    DECLARE v_creditos_curso INT;
    DECLARE v_vac_disp INT;
    DECLARE v_vac_tot INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error interno al intentar retirar la asignatura de la proforma.';
    END;

    -- Validar que la matrícula sea editable
    SELECT estado, es_editable INTO v_estado_matricula, v_es_editable
    FROM matricula
    WHERE id_matricula = p_id_matricula;

    IF v_es_editable IS NULL OR v_estado_matricula <> 'PROFORMA' OR v_es_editable = FALSE THEN
        SET p_codigo_error = 403;
        SET p_mensaje = 'No se puede modificar una matrícula confirmada o inexistente.';
        LEAVE proc_label;
    END IF;

    -- Verificar que la sección esté activa en la proforma
    SELECT creditos INTO v_creditos_curso
    FROM detalle_matricula
    WHERE id_matricula = p_id_matricula
      AND id_seccion = p_id_seccion
      AND estado <> 'LIBERADO';

    IF v_creditos_curso IS NULL THEN
        SET p_codigo_error = 404;
        SET p_mensaje = 'La sección indicada no figura en la proforma del estudiante.';
        LEAVE proc_label;
    END IF;

    START TRANSACTION;

    -- Bloqueo pesimista sobre la sección antes de restituir vacante
    SELECT vacantes_disponibles, vacantes_totales
    INTO v_vac_disp, v_vac_tot
    FROM seccion
    WHERE id_seccion = p_id_seccion
    FOR UPDATE;

    -- 1. Eliminar de detalle_matricula
    DELETE FROM detalle_matricula
    WHERE id_matricula = p_id_matricula AND id_seccion = p_id_seccion;

    -- 2. Restituir vacante respetando el tope máximo de vacantes_totales
    UPDATE seccion
    SET vacantes_disponibles = LEAST(v_vac_tot, vacantes_disponibles + 1),
        estado = 'ABIERTA'
    WHERE id_seccion = p_id_seccion;

    -- 3. Restar créditos en cabecera
    UPDATE matricula
    SET total_creditos = GREATEST(0, total_creditos - v_creditos_curso)
    WHERE id_matricula = p_id_matricula;

    COMMIT;

    SET p_codigo_error = 200;
    SET p_mensaje = 'Asignatura retirada de la proforma y vacante liberada satisfactoriamente.';
END$$

-- -----------------------------------------------------------------------------
-- 4. SP: sp_confirmar_matricula
-- Cierre transaccional definitivo: valida créditos, cruces y pago obligatorio,
-- pasa de PROFORMA a CONFIRMADA e inscribe inmutabilidad.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_confirmar_matricula$$
CREATE PROCEDURE sp_confirmar_matricula(
    IN p_id_matricula INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_id_estudiante INT;
    DECLARE v_id_periodo INT;
    DECLARE v_total_creditos INT;
    DECLARE v_condicion VARCHAR(20);
    DECLARE v_cruces_detectados BOOLEAN;
    DECLARE v_id_pago INT;
    DECLARE v_pago_valido INT DEFAULT 0;
    DECLARE v_hash_pdf VARCHAR(64);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error transaccional al confirmar la matrícula.';
    END;

    -- Validar proforma
    SELECT m.id_estudiante, m.id_periodo, m.total_creditos, e.condicion_academica, m.id_pago
    INTO v_id_estudiante, v_id_periodo, v_total_creditos, v_condicion, v_id_pago
    FROM matricula m
    INNER JOIN estudiante e ON m.id_estudiante = e.id_estudiante
    WHERE m.id_matricula = p_id_matricula AND m.estado = 'PROFORMA';

    IF v_id_estudiante IS NULL THEN
        SET p_codigo_error = 404;
        SET p_mensaje = 'Proforma no encontrada o ya confirmada previamente.';
        LEAVE proc_label;
    END IF;

    -- Validar que tenga cursos seleccionados
    IF v_total_creditos <= 0 THEN
        SET p_codigo_error = 400;
        SET p_mensaje = 'Debe seleccionar al menos una asignatura antes de confirmar.';
        LEAVE proc_label;
    END IF;

    -- Validar mínimo de créditos para condición Regular / Destacado
    IF v_condicion IN ('REGULAR', 'DESTACADO') AND v_total_creditos < 12 THEN
        SET p_codigo_error = 400;
        SET p_mensaje = 'No cumple con el mínimo de 12 créditos exigidos para su condición.';
        LEAVE proc_label;
    END IF;

    -- Validar que no existan cruces de horario
    SELECT fn_validar_cruces_horario(p_id_matricula) INTO v_cruces_detectados;
    IF v_cruces_detectados = TRUE THEN
        SET p_codigo_error = 400;
        SET p_mensaje = 'Tiene asignaturas con cruce de horario. Resuelva los conflictos antes de confirmar.';
        LEAVE proc_label;
    END IF;

    -- Validar pago obligatorio (PAGADO o EXONERADO) para el estudiante y periodo
    IF v_id_pago IS NOT NULL THEN
        SELECT COUNT(*) INTO v_pago_valido
        FROM pago_matricula
        WHERE id_pago = v_id_pago
          AND id_estudiante = v_id_estudiante
          AND id_periodo = v_id_periodo
          AND estado IN ('PAGADO', 'EXONERADO');
    END IF;

    IF v_pago_valido = 0 THEN
        SET v_id_pago = NULL;
        SELECT id_pago INTO v_id_pago
        FROM pago_matricula
        WHERE id_estudiante = v_id_estudiante
          AND id_periodo = v_id_periodo
          AND estado IN ('PAGADO', 'EXONERADO')
        ORDER BY id_pago DESC
        LIMIT 1;

        IF v_id_pago IS NOT NULL THEN
            SET v_pago_valido = 1;
        END IF;
    END IF;

    IF v_id_pago IS NULL OR v_pago_valido = 0 THEN
        SET p_codigo_error = 402;
        SET p_mensaje = 'No se puede confirmar la matrícula: no cuenta con un pago validado (PAGADO o EXONERADO) para este periodo.';
        LEAVE proc_label;
    END IF;

    START TRANSACTION;

    -- Generar código hash único para validación de la Ficha en PDF
    SET v_hash_pdf = SHA2(CONCAT(p_id_matricula, '-', v_id_estudiante, '-', NOW(), '-', UUID()), 256);

    -- 1. Actualizar cabecera a CONFIRMADA e inmutable vinculando el pago validado
    UPDATE matricula
    SET id_pago = v_id_pago,
        estado = 'CONFIRMADA',
        es_editable = FALSE,
        fecha_confirmacion = NOW(),
        codigo_verificacion = v_hash_pdf
    WHERE id_matricula = p_id_matricula;

    -- 2. Consolidar el detalle de la matrícula a CONFIRMADO
    UPDATE detalle_matricula
    SET estado = 'CONFIRMADO'
    WHERE id_matricula = p_id_matricula AND estado <> 'LIBERADO';

    -- 3. Marcar turno como finalizado en la cola virtual
    UPDATE cola_virtual
    SET estado_turno = 'FINALIZADO'
    WHERE id_estudiante = v_id_estudiante;

    COMMIT;

    SET p_codigo_error = 200;
    SET p_mensaje = 'Matrícula confirmada exitosamente. Ficha oficial disponible para descarga.';
END$$

-- -----------------------------------------------------------------------------
-- 5. SP: sp_cancelar_reserva_timeout
-- Cancela la proforma y restituye todas las vacantes si expiran los 5 minutos.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_cancelar_reserva_timeout$$
CREATE PROCEDURE sp_cancelar_reserva_timeout(
    IN p_id_estudiante INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
BEGIN
    DECLARE v_id_matricula INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error interno al cancelar reservas por timeout.';
    END;

    SELECT id_matricula INTO v_id_matricula
    FROM matricula
    WHERE id_estudiante = p_id_estudiante AND estado = 'PROFORMA'
    LIMIT 1;

    IF v_id_matricula IS NOT NULL THEN
        START TRANSACTION;

        -- Restituir vacantes de todos los cursos que estaban reservados
        UPDATE seccion s
        INNER JOIN detalle_matricula dm ON s.id_seccion = dm.id_seccion
        SET s.vacantes_disponibles = LEAST(s.vacantes_totales, s.vacantes_disponibles + 1),
            s.estado = 'ABIERTA'
        WHERE dm.id_matricula = v_id_matricula AND dm.estado = 'RESERVADO_TEMPORAL';

        -- Marcar estado de detalle como LIBERADO
        UPDATE detalle_matricula
        SET estado = 'LIBERADO'
        WHERE id_matricula = v_id_matricula;

        -- Cancelar la proforma
        UPDATE matricula
        SET estado = 'CANCELADA',
            es_editable = FALSE,
            total_creditos = 0
        WHERE id_matricula = v_id_matricula;

        -- Marcar turno expirado en cola
        UPDATE cola_virtual
        SET estado_turno = 'EXPIRADO'
        WHERE id_estudiante = p_id_estudiante;

        COMMIT;
        SET p_codigo_error = 200;
        SET p_mensaje = 'Tiempo de 5 minutos expirado. Reservas temporales liberadas.';
    ELSE
        -- Asegurar estado expirado en cola si corresponde
        UPDATE cola_virtual
        SET estado_turno = 'EXPIRADO'
        WHERE id_estudiante = p_id_estudiante
          AND estado_turno IN ('TURNO_HABILITADO', 'EN_MATRICULA');

        SET p_codigo_error = 404;
        SET p_mensaje = 'No hay proforma activa pendiente para el estudiante.';
    END IF;
END$$


-- =============================================================================
-- BLOQUE B: PROCEDIMIENTOS OPERATIVOS (PORTAFOLIO, PROFORMA Y COLA VIRTUAL)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 6. SP: sp_registrar_documento_portafolio
-- Registra o reemplaza un documento del portafolio de admisión y evalúa si
-- los 4 requisitos obligatorios quedaron completos.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_registrar_documento_portafolio$$
CREATE PROCEDURE sp_registrar_documento_portafolio(
    IN p_id_estudiante INT,
    IN p_id_tipo_documento INT,
    IN p_ruta_archivo VARCHAR(255),
    IN p_formato VARCHAR(10),
    IN p_peso_kb INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255),
    OUT p_completos BOOLEAN
)
proc_label: BEGIN
    DECLARE v_existe_est INT DEFAULT 0;
    DECLARE v_existe_tipo INT DEFAULT 0;
    DECLARE v_formato_norm VARCHAR(10);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error interno al registrar el documento en el portafolio.';
        SET p_completos = FALSE;
    END;

    SET v_formato_norm = UPPER(TRIM(p_formato));
    IF v_formato_norm = 'JPEG' THEN
        SET v_formato_norm = 'JPG';
    END IF;

    IF v_formato_norm NOT IN ('JPG', 'PNG') THEN
        SET p_codigo_error = 422;
        SET p_mensaje = 'Formato no permitido. Solo se aceptan imágenes JPG o PNG.';
        SET p_completos = FALSE;
        LEAVE proc_label;
    END IF;

    IF p_peso_kb <= 0 OR p_peso_kb > 2048 THEN
        SET p_codigo_error = 422;
        SET p_mensaje = 'El tamaño del archivo debe ser mayor a 0 KB y no exceder 2048 KB (2 MB).';
        SET p_completos = FALSE;
        LEAVE proc_label;
    END IF;

    SELECT COUNT(*) INTO v_existe_est FROM estudiante WHERE id_estudiante = p_id_estudiante;
    SELECT COUNT(*) INTO v_existe_tipo FROM tipo_documento_requisito WHERE id_tipo_documento = p_id_tipo_documento;

    IF v_existe_est = 0 OR v_existe_tipo = 0 THEN
        SET p_codigo_error = 404;
        SET p_mensaje = 'Estudiante o tipo de documento no encontrado.';
        SET p_completos = FALSE;
        LEAVE proc_label;
    END IF;

    START TRANSACTION;

    INSERT INTO portafolio_documento (id_estudiante, id_tipo_documento, ruta_archivo, formato, peso_kb, estado, fecha_subida)
    VALUES (p_id_estudiante, p_id_tipo_documento, p_ruta_archivo, v_formato_norm, p_peso_kb, 'ENTREGADO', NOW())
    ON DUPLICATE KEY UPDATE
        ruta_archivo = VALUES(ruta_archivo),
        formato      = VALUES(formato),
        peso_kb      = VALUES(peso_kb),
        estado       = 'ENTREGADO',
        fecha_subida = NOW();

    COMMIT;

    SELECT fn_validar_requisitos_completos(p_id_estudiante) INTO p_completos;
    SET p_codigo_error = 200;
    SET p_mensaje = 'Documento registrado satisfactoriamente en el portafolio.';
END$$

-- -----------------------------------------------------------------------------
-- 7. SP: sp_obtener_o_crear_proforma
-- Obtiene la matrícula del estudiante para el periodo, crea una PROFORMA nueva
-- si no existe o reactiva una proforma previamente CANCELADA.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_obtener_o_crear_proforma$$
CREATE PROCEDURE sp_obtener_o_crear_proforma(
    IN p_id_estudiante INT,
    IN p_id_periodo INT,
    OUT p_id_matricula INT,
    OUT p_estado VARCHAR(20),
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_id_mat INT DEFAULT NULL;
    DECLARE v_estado_actual VARCHAR(20) DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error interno al obtener o crear la proforma.';
    END;

    SELECT id_matricula, estado
    INTO v_id_mat, v_estado_actual
    FROM matricula
    WHERE id_estudiante = p_id_estudiante AND id_periodo = p_id_periodo
    LIMIT 1;

    START TRANSACTION;

    IF v_id_mat IS NULL THEN
        INSERT INTO matricula (id_estudiante, id_periodo, total_creditos, monto_total, estado, es_editable, fecha_creacion_proforma)
        VALUES (p_id_estudiante, p_id_periodo, 0, 120.00, 'PROFORMA', TRUE, NOW());

        SET p_id_matricula = LAST_INSERT_ID();
        SET p_estado = 'PROFORMA';
        SET p_codigo_error = 200;
        SET p_mensaje = 'Proforma creada correctamente.';
    ELSEIF v_estado_actual = 'CANCELADA' THEN
        UPDATE matricula
        SET estado = 'PROFORMA',
            es_editable = TRUE,
            total_creditos = 0,
            id_pago = NULL,
            fecha_confirmacion = NULL,
            codigo_verificacion = NULL,
            fecha_creacion_proforma = NOW()
        WHERE id_matricula = v_id_mat;

        DELETE FROM detalle_matricula WHERE id_matricula = v_id_mat;

        SET p_id_matricula = v_id_mat;
        SET p_estado = 'PROFORMA';
        SET p_codigo_error = 200;
        SET p_mensaje = 'Proforma reactivada correctamente.';
    ELSE
        -- PROFORMA, CONFIRMADA o ANULADA: devolver estado sin alterar
        SET p_id_matricula = v_id_mat;
        SET p_estado = v_estado_actual;
        SET p_codigo_error = 200;
        SET p_mensaje = 'Matrícula existente recuperada.';
    END IF;

    COMMIT;
END$$

-- -----------------------------------------------------------------------------
-- 8. SP: sp_ingresar_cola_virtual
-- Valida requisitos de ingresante, registra ticket correlativo en cola_virtual
-- con bloqueo de concurrencia y asegura la proforma del periodo activo.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_ingresar_cola_virtual$$
CREATE PROCEDURE sp_ingresar_cola_virtual(
    IN p_id_estudiante INT,
    OUT p_posicion INT,
    OUT p_estado_turno VARCHAR(20),
    OUT p_segundos_restantes INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_es_ingresante BOOLEAN DEFAULT FALSE;
    DECLARE v_req_completos BOOLEAN DEFAULT FALSE;
    DECLARE v_pago_validado INT DEFAULT 0;
    DECLARE v_id_cola INT DEFAULT NULL;
    DECLARE v_pos_actual INT DEFAULT NULL;
    DECLARE v_est_actual VARCHAR(20) DEFAULT NULL;
    DECLARE v_fecha_exp DATETIME DEFAULT NULL;
    DECLARE v_siguiente INT DEFAULT 1;
    DECLARE v_id_periodo INT DEFAULT 1;
    DECLARE v_dummy_id INT;
    DECLARE v_dummy_est VARCHAR(20);
    DECLARE v_dummy_cod INT;
    DECLARE v_dummy_msj VARCHAR(255);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error interno al ingresar a la cola virtual.';
    END;

    SELECT es_ingresante INTO v_es_ingresante
    FROM estudiante
    WHERE id_estudiante = p_id_estudiante;

    IF v_es_ingresante IS NULL THEN
        SET p_codigo_error = 404;
        SET p_mensaje = 'Estudiante no encontrado.';
        LEAVE proc_label;
    END IF;

    SELECT id_periodo INTO v_id_periodo FROM periodo_academico WHERE estado = 'ACTIVO' LIMIT 1;
    SET v_id_periodo = IFNULL(v_id_periodo, 1);

    IF v_es_ingresante = TRUE THEN
        SELECT fn_validar_requisitos_completos(p_id_estudiante) INTO v_req_completos;
        IF v_req_completos = FALSE THEN
            SET p_codigo_error = 403;
            SET p_mensaje = 'No puede ingresar a la cola virtual: tiene documentos pendientes en su portafolio.';
            LEAVE proc_label;
        END IF;
    ELSE
        SELECT COUNT(*) INTO v_pago_validado
        FROM pago_matricula
        WHERE id_estudiante = p_id_estudiante
          AND id_periodo = v_id_periodo
          AND estado IN ('PAGADO', 'EXONERADO');

        IF v_pago_validado = 0 THEN
            SET p_codigo_error = 402;
            SET p_mensaje = 'Debe subir su voucher de pago de matrícula antes de ingresar a la cola virtual.';
            LEAVE proc_label;
        END IF;
    END IF;

    START TRANSACTION;

    SELECT id_cola, posicion, estado_turno, fecha_expiracion
    INTO v_id_cola, v_pos_actual, v_est_actual, v_fecha_exp
    FROM cola_virtual
    WHERE id_estudiante = p_id_estudiante
    FOR UPDATE;

    IF v_id_cola IS NOT NULL AND v_est_actual = 'EXPIRADO' THEN
        DELETE FROM cola_virtual WHERE id_cola = v_id_cola;
        SET v_id_cola = NULL;
    END IF;

    IF v_id_cola IS NULL THEN
        SELECT IFNULL(MAX(posicion), 0) + 1 INTO v_siguiente
        FROM cola_virtual
        WHERE estado_turno IN ('EN_ESPERA', 'TURNO_HABILITADO', 'EN_MATRICULA')
        FOR UPDATE;

        IF v_siguiente = 1 THEN
            INSERT INTO cola_virtual (id_estudiante, posicion, estado_turno, fecha_ingreso_cola, fecha_inicio_turno, fecha_expiracion)
            VALUES (p_id_estudiante, 1, 'TURNO_HABILITADO', NOW(), NOW(), DATE_ADD(NOW(), INTERVAL 60 SECOND));
            SET p_posicion = 1;
            SET p_estado_turno = 'TURNO_HABILITADO';
            SET p_segundos_restantes = 60;
        ELSE
            INSERT INTO cola_virtual (id_estudiante, posicion, estado_turno, fecha_ingreso_cola)
            VALUES (p_id_estudiante, v_siguiente, 'EN_ESPERA', NOW());
            SET p_posicion = v_siguiente;
            SET p_estado_turno = 'EN_ESPERA';
            SET p_segundos_restantes = NULL;
        END IF;
    ELSE
        SET p_posicion = v_pos_actual;
        SET p_estado_turno = v_est_actual;
        IF v_est_actual IN ('TURNO_HABILITADO', 'EN_MATRICULA') AND v_fecha_exp IS NOT NULL THEN
            SET p_segundos_restantes = GREATEST(0, TIMESTAMPDIFF(SECOND, NOW(), v_fecha_exp));
        ELSE
            SET p_segundos_restantes = NULL;
        END IF;
    END IF;

    COMMIT;

    -- Asegurar proforma activa para el periodo en curso
    CALL sp_obtener_o_crear_proforma(p_id_estudiante, v_id_periodo, v_dummy_id, v_dummy_est, v_dummy_cod, v_dummy_msj);

    SET p_codigo_error = 200;
    SET p_mensaje = 'Registrado en sala de espera.';
END$$


-- =============================================================================
-- BLOQUE C: PROCEDIMIENTOS CRUD DE ENTIDADES MAESTRAS
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 9. SP CRUD (CREATE): sp_estudiante_crear
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_estudiante_crear$$
CREATE PROCEDURE sp_estudiante_crear(
    IN p_codigo VARCHAR(20),
    IN p_dni CHAR(8),
    IN p_nombres VARCHAR(100),
    IN p_apellidos VARCHAR(100),
    IN p_correo VARCHAR(150),
    IN p_password_hash VARCHAR(255),
    IN p_id_escuela INT,
    IN p_id_sede INT,
    IN p_es_ingresante BOOLEAN,
    IN p_promedio DECIMAL(4,2),
    OUT p_id_estudiante INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_dup INT DEFAULT 0;
    DECLARE v_cond VARCHAR(20);
    DECLARE v_min INT;
    DECLARE v_max INT;
    DECLARE v_adel BOOLEAN;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_id_estudiante = NULL;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error al crear estudiante (verifique escuela, sede o datos duplicados).';
    END;

    SELECT COUNT(*) INTO v_dup
    FROM estudiante
    WHERE codigo = p_codigo OR dni = p_dni OR correo_institucional = p_correo;

    IF v_dup > 0 THEN
        SET p_id_estudiante = NULL;
        SET p_codigo_error = 409;
        SET p_mensaje = 'Ya existe un estudiante con ese código, DNI o correo institucional.';
        LEAVE proc_label;
    END IF;

    START TRANSACTION;
    INSERT INTO estudiante (
        codigo, dni, nombres, apellidos, correo_institucional, password_hash,
        id_escuela, id_sede, es_ingresante, promedio_ponderado, estado
    ) VALUES (
        p_codigo, p_dni, p_nombres, p_apellidos, p_correo, p_password_hash,
        p_id_escuela, p_id_sede, p_es_ingresante, p_promedio, 'ACTIVO'
    );
    SET p_id_estudiante = LAST_INSERT_ID();
    COMMIT;

    -- Calcular y persistir condición académica y límite de créditos
    CALL sp_determinar_limite_creditos(p_id_estudiante, v_cond, v_min, v_max, v_adel);

    SET p_codigo_error = 201;
    SET p_mensaje = 'Estudiante registrado y clasificado exitosamente.';
END$$

-- -----------------------------------------------------------------------------
-- 10. SP CRUD (READ): sp_estudiante_obtener
-- Si p_id_estudiante es NULL o 0 lista todos; si > 0 devuelve ese estudiante.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_estudiante_obtener$$
CREATE PROCEDURE sp_estudiante_obtener(
    IN p_id_estudiante INT
)
BEGIN
    SELECT
        e.id_estudiante,
        e.codigo,
        e.dni,
        e.nombres,
        e.apellidos,
        e.correo_institucional,
        e.es_ingresante,
        e.condicion_academica,
        e.promedio_ponderado,
        e.creditos_permitidos,
        e.estado,
        ep.nombre AS escuela_profesional,
        s.nombre AS sede
    FROM estudiante e
    INNER JOIN escuela_profesional ep ON e.id_escuela = ep.id_escuela
    INNER JOIN sede s ON e.id_sede = s.id_sede
    WHERE (p_id_estudiante IS NULL OR p_id_estudiante = 0 OR e.id_estudiante = p_id_estudiante)
    ORDER BY e.id_estudiante ASC;
END$$

-- -----------------------------------------------------------------------------
-- 11. SP CRUD (UPDATE): sp_estudiante_actualizar
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_estudiante_actualizar$$
CREATE PROCEDURE sp_estudiante_actualizar(
    IN p_id_estudiante INT,
    IN p_nombres VARCHAR(100),
    IN p_apellidos VARCHAR(100),
    IN p_correo VARCHAR(150),
    IN p_promedio DECIMAL(4,2),
    IN p_estado ENUM('ACTIVO', 'INACTIVO', 'EGRESADO'),
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_existe INT DEFAULT 0;
    DECLARE v_cond VARCHAR(20);
    DECLARE v_min INT;
    DECLARE v_max INT;
    DECLARE v_adel BOOLEAN;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error al actualizar los datos del estudiante.';
    END;

    SELECT COUNT(*) INTO v_existe FROM estudiante WHERE id_estudiante = p_id_estudiante;
    IF v_existe = 0 THEN
        SET p_codigo_error = 404;
        SET p_mensaje = 'Estudiante no encontrado.';
        LEAVE proc_label;
    END IF;

    START TRANSACTION;
    UPDATE estudiante
    SET nombres = p_nombres,
        apellidos = p_apellidos,
        correo_institucional = p_correo,
        promedio_ponderado = p_promedio,
        estado = p_estado
    WHERE id_estudiante = p_id_estudiante;
    COMMIT;

    CALL sp_determinar_limite_creditos(p_id_estudiante, v_cond, v_min, v_max, v_adel);

    SET p_codigo_error = 200;
    SET p_mensaje = 'Estudiante actualizado y condición académica recalculada.';
END$$

-- -----------------------------------------------------------------------------
-- 12. SP CRUD (DELETE lógico): sp_estudiante_eliminar
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_estudiante_eliminar$$
CREATE PROCEDURE sp_estudiante_eliminar(
    IN p_id_estudiante INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_existe INT DEFAULT 0;

    SELECT COUNT(*) INTO v_existe FROM estudiante WHERE id_estudiante = p_id_estudiante;
    IF v_existe = 0 THEN
        SET p_codigo_error = 404;
        SET p_mensaje = 'Estudiante no encontrado.';
        LEAVE proc_label;
    END IF;

    UPDATE estudiante SET estado = 'INACTIVO' WHERE id_estudiante = p_id_estudiante;
    SET p_codigo_error = 200;
    SET p_mensaje = 'Estudiante desactivado (baja lógica) correctamente.';
END$$

-- -----------------------------------------------------------------------------
-- 13. SP CRUD (CREATE): sp_curso_crear
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_curso_crear$$
CREATE PROCEDURE sp_curso_crear(
    IN p_id_plan INT,
    IN p_codigo VARCHAR(15),
    IN p_nombre VARCHAR(120),
    IN p_ciclo INT,
    IN p_creditos INT,
    IN p_horas_teoria INT,
    IN p_horas_practica INT,
    OUT p_id_curso INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_dup INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_id_curso = NULL;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error al crear la asignatura.';
    END;

    SELECT COUNT(*) INTO v_dup FROM curso WHERE codigo = p_codigo;
    IF v_dup > 0 THEN
        SET p_id_curso = NULL;
        SET p_codigo_error = 409;
        SET p_mensaje = 'Ya existe una asignatura con ese código.';
        LEAVE proc_label;
    END IF;

    START TRANSACTION;
    INSERT INTO curso (id_plan, codigo, nombre, ciclo, creditos, horas_teoria, horas_practica)
    VALUES (p_id_plan, p_codigo, p_nombre, p_ciclo, p_creditos, p_horas_teoria, p_horas_practica);
    SET p_id_curso = LAST_INSERT_ID();
    COMMIT;

    SET p_codigo_error = 201;
    SET p_mensaje = 'Asignatura creada exitosamente.';
END$$

-- -----------------------------------------------------------------------------
-- 14. SP CRUD (READ): sp_curso_listar
-- Si p_ciclo es NULL o 0 lista todos; si > 0 filtra por ciclo.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_curso_listar$$
CREATE PROCEDURE sp_curso_listar(
    IN p_ciclo INT
)
BEGIN
    SELECT
        c.id_curso,
        c.id_plan,
        pe.codigo AS codigo_plan,
        c.codigo,
        c.nombre,
        c.ciclo,
        c.creditos,
        c.horas_teoria,
        c.horas_practica
    FROM curso c
    INNER JOIN plan_estudios pe ON c.id_plan = pe.id_plan
    WHERE (p_ciclo IS NULL OR p_ciclo = 0 OR c.ciclo = p_ciclo)
    ORDER BY c.ciclo ASC, c.codigo ASC;
END$$

-- -----------------------------------------------------------------------------
-- 15. SP CRUD (UPDATE): sp_curso_actualizar
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_curso_actualizar$$
CREATE PROCEDURE sp_curso_actualizar(
    IN p_id_curso INT,
    IN p_nombre VARCHAR(120),
    IN p_ciclo INT,
    IN p_creditos INT,
    IN p_horas_teoria INT,
    IN p_horas_practica INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_existe INT DEFAULT 0;

    SELECT COUNT(*) INTO v_existe FROM curso WHERE id_curso = p_id_curso;
    IF v_existe = 0 THEN
        SET p_codigo_error = 404;
        SET p_mensaje = 'Asignatura no encontrada.';
        LEAVE proc_label;
    END IF;

    UPDATE curso
    SET nombre = p_nombre,
        ciclo = p_ciclo,
        creditos = p_creditos,
        horas_teoria = p_horas_teoria,
        horas_practica = p_horas_practica
    WHERE id_curso = p_id_curso;

    SET p_codigo_error = 200;
    SET p_mensaje = 'Asignatura actualizada exitosamente.';
END$$

-- -----------------------------------------------------------------------------
-- 16. SP CRUD (DELETE): sp_curso_eliminar
-- Valida que no tenga secciones asociadas antes de eliminar.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_curso_eliminar$$
CREATE PROCEDURE sp_curso_eliminar(
    IN p_id_curso INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_existe INT DEFAULT 0;
    DECLARE v_tiene_secciones INT DEFAULT 0;

    SELECT COUNT(*) INTO v_existe FROM curso WHERE id_curso = p_id_curso;
    IF v_existe = 0 THEN
        SET p_codigo_error = 404;
        SET p_mensaje = 'Asignatura no encontrada.';
        LEAVE proc_label;
    END IF;

    SELECT COUNT(*) INTO v_tiene_secciones FROM seccion WHERE id_curso = p_id_curso;
    IF v_tiene_secciones > 0 THEN
        SET p_codigo_error = 409;
        SET p_mensaje = 'No se puede eliminar la asignatura porque tiene secciones programadas.';
        LEAVE proc_label;
    END IF;

    DELETE FROM curso WHERE id_curso = p_id_curso;
    SET p_codigo_error = 200;
    SET p_mensaje = 'Asignatura eliminada correctamente.';
END$$

-- -----------------------------------------------------------------------------
-- 17. SP CRUD (CREATE): sp_seccion_crear
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_seccion_crear$$
CREATE PROCEDURE sp_seccion_crear(
    IN p_id_curso INT,
    IN p_id_periodo INT,
    IN p_id_docente INT,
    IN p_grupo ENUM('A', 'B'),
    IN p_turno ENUM('MAÑANA', 'TARDE'),
    IN p_vacantes_totales INT,
    OUT p_id_seccion INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_dup INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_id_seccion = NULL;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error al crear la sección (verifique curso, periodo o docente).';
    END;

    IF p_vacantes_totales <= 0 THEN
        SET p_id_seccion = NULL;
        SET p_codigo_error = 400;
        SET p_mensaje = 'Las vacantes totales deben ser mayores a cero.';
        LEAVE proc_label;
    END IF;

    SELECT COUNT(*) INTO v_dup
    FROM seccion
    WHERE id_curso = p_id_curso AND id_periodo = p_id_periodo AND grupo = p_grupo;

    IF v_dup > 0 THEN
        SET p_id_seccion = NULL;
        SET p_codigo_error = 409;
        SET p_mensaje = 'Ya existe una sección para ese curso, periodo y grupo.';
        LEAVE proc_label;
    END IF;

    START TRANSACTION;
    INSERT INTO seccion (id_curso, id_periodo, id_docente, grupo, turno, vacantes_totales, vacantes_disponibles, estado)
    VALUES (p_id_curso, p_id_periodo, p_id_docente, p_grupo, p_turno, p_vacantes_totales, p_vacantes_totales, 'ABIERTA');
    SET p_id_seccion = LAST_INSERT_ID();
    COMMIT;

    SET p_codigo_error = 201;
    SET p_mensaje = 'Sección creada exitosamente.';
END$$

-- -----------------------------------------------------------------------------
-- 18. SP CRUD (UPDATE): sp_seccion_actualizar_vacantes
-- Recalcula vacantes_disponibles respetando ocupadas y valida no negativas.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_seccion_actualizar_vacantes$$
CREATE PROCEDURE sp_seccion_actualizar_vacantes(
    IN p_id_seccion INT,
    IN p_vacantes_totales INT,
    IN p_estado ENUM('ABIERTA', 'CERRADA'),
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_tot_actual INT;
    DECLARE v_disp_actual INT;
    DECLARE v_ocupadas INT;
    DECLARE v_nuevo_disp INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error al actualizar vacantes de la sección.';
    END;

    START TRANSACTION;

    SELECT vacantes_totales, vacantes_disponibles
    INTO v_tot_actual, v_disp_actual
    FROM seccion
    WHERE id_seccion = p_id_seccion
    FOR UPDATE;

    IF v_tot_actual IS NULL THEN
        ROLLBACK;
        SET p_codigo_error = 404;
        SET p_mensaje = 'Sección no encontrada.';
        LEAVE proc_label;
    END IF;

    SET v_ocupadas = v_tot_actual - v_disp_actual;
    SET v_nuevo_disp = p_vacantes_totales - v_ocupadas;

    IF v_nuevo_disp < 0 THEN
        ROLLBACK;
        SET p_codigo_error = 400;
        SET p_mensaje = CONCAT('No se puede reducir por debajo de los cupos ya ocupados (', v_ocupadas, ').');
        LEAVE proc_label;
    END IF;

    UPDATE seccion
    SET vacantes_totales = p_vacantes_totales,
        vacantes_disponibles = v_nuevo_disp,
        estado = IF(v_nuevo_disp = 0, 'CERRADA', p_estado)
    WHERE id_seccion = p_id_seccion;

    COMMIT;

    SET p_codigo_error = 200;
    SET p_mensaje = 'Vacantes y estado de la sección actualizados correctamente.';
END$$

-- -----------------------------------------------------------------------------
-- 19. SP CRUD (CREATE): sp_pago_registrar
-- Registra un comprobante de pago de matrícula para un estudiante y periodo.
-- -----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_pago_registrar$$
CREATE PROCEDURE sp_pago_registrar(
    IN p_id_estudiante INT,
    IN p_id_periodo INT,
    IN p_nro_operacion VARCHAR(50),
    IN p_monto DECIMAL(8,2),
    IN p_estado ENUM('PENDIENTE', 'PAGADO', 'EXONERADO', 'RECHAZADO'),
    OUT p_id_pago INT,
    OUT p_codigo_error INT,
    OUT p_mensaje VARCHAR(255)
)
proc_label: BEGIN
    DECLARE v_dup INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_id_pago = NULL;
        SET p_codigo_error = 500;
        SET p_mensaje = 'Error al registrar el comprobante de pago.';
    END;

    SELECT COUNT(*) INTO v_dup FROM pago_matricula WHERE nro_operacion = p_nro_operacion;
    IF v_dup > 0 THEN
        SET p_id_pago = NULL;
        SET p_codigo_error = 409;
        SET p_mensaje = 'El número de operación ya se encuentra registrado.';
        LEAVE proc_label;
    END IF;

    START TRANSACTION;
    INSERT INTO pago_matricula (id_estudiante, id_periodo, nro_operacion, monto, estado, fecha_pago)
    VALUES (p_id_estudiante, p_id_periodo, p_nro_operacion, p_monto, p_estado, NOW());
    SET p_id_pago = LAST_INSERT_ID();
    COMMIT;

    SET p_codigo_error = 201;
    SET p_mensaje = 'Pago registrado exitosamente.';
END$$

DELIMITER ;
