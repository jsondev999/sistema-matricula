-- =============================================================================
-- SISTEMA WEB DE MATRÍCULA UNIVERSITARIA - UNJBG
-- SCRIPT DE DISPARADORES (9 TRIGGERS EN MYSQL)
-- Garantizan inmutabilidad, integridad de vacantes, horarios válidos y auditoría
-- =============================================================================

USE sistema_matricula;

DELIMITER $$

-- -----------------------------------------------------------------------------
-- 1. TRIGGER: trg_matricula_bloquear_edicion
-- Bloquea cualquier UPDATE directo sobre una matrícula CONFIRMADA o ANULADA.
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_matricula_bloquear_edicion$$
CREATE TRIGGER trg_matricula_bloquear_edicion
BEFORE UPDATE ON matricula
FOR EACH ROW
BEGIN
    IF OLD.estado IN ('CONFIRMADA', 'ANULADA') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operación denegada: una matrícula CONFIRMADA o ANULADA es inmutable y no admite modificaciones.';
    END IF;
END$$

-- -----------------------------------------------------------------------------
-- 2. TRIGGER: trg_detalle_proteger_confirmada_ins
-- Impide insertar cursos en detalle_matricula si la matrícula no es editable.
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_detalle_proteger_confirmada_ins$$
CREATE TRIGGER trg_detalle_proteger_confirmada_ins
BEFORE INSERT ON detalle_matricula
FOR EACH ROW
BEGIN
    DECLARE v_estado VARCHAR(20);
    DECLARE v_editable BOOLEAN;

    SELECT estado, es_editable
    INTO v_estado, v_editable
    FROM matricula
    WHERE id_matricula = NEW.id_matricula;

    IF v_estado IS NULL OR v_estado <> 'PROFORMA' OR v_editable = FALSE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operación denegada: no se pueden agregar asignaturas a una matrícula confirmada o cerrada.';
    END IF;
END$$

-- -----------------------------------------------------------------------------
-- 3. TRIGGER: trg_detalle_proteger_confirmada_del
-- Impide eliminar cursos de detalle_matricula si la matrícula no es editable.
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_detalle_proteger_confirmada_del$$
CREATE TRIGGER trg_detalle_proteger_confirmada_del
BEFORE DELETE ON detalle_matricula
FOR EACH ROW
BEGIN
    DECLARE v_estado VARCHAR(20);
    DECLARE v_editable BOOLEAN;

    SELECT estado, es_editable
    INTO v_estado, v_editable
    FROM matricula
    WHERE id_matricula = OLD.id_matricula;

    IF v_estado IS NULL OR v_estado <> 'PROFORMA' OR v_editable = FALSE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operación denegada: no se pueden retirar asignaturas de una matrícula confirmada o cerrada.';
    END IF;
END$$

-- -----------------------------------------------------------------------------
-- 4. TRIGGER: trg_seccion_validar_vacantes_ins
-- Valida rangos de vacantes al crear una sección y ajusta estado si inicia en 0.
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_seccion_validar_vacantes_ins$$
CREATE TRIGGER trg_seccion_validar_vacantes_ins
BEFORE INSERT ON seccion
FOR EACH ROW
BEGIN
    IF NEW.vacantes_totales <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error de integridad: vacantes_totales debe ser mayor a cero.';
    END IF;

    IF NEW.vacantes_disponibles < 0 OR NEW.vacantes_disponibles > NEW.vacantes_totales THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error de integridad: vacantes_disponibles debe estar entre 0 y vacantes_totales.';
    END IF;

    IF NEW.vacantes_disponibles = 0 THEN
        SET NEW.estado = 'CERRADA';
    END IF;
END$$

-- -----------------------------------------------------------------------------
-- 5. TRIGGER: trg_seccion_validar_vacantes_upd
-- Impide vacantes negativas o superiores al total y sincroniza estado ABIERTA/CERRADA.
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_seccion_validar_vacantes_upd$$
CREATE TRIGGER trg_seccion_validar_vacantes_upd
BEFORE UPDATE ON seccion
FOR EACH ROW
BEGIN
    IF NEW.vacantes_totales <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error de integridad: vacantes_totales debe ser mayor a cero.';
    END IF;

    IF NEW.vacantes_disponibles < 0 OR NEW.vacantes_disponibles > NEW.vacantes_totales THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error de integridad: vacantes_disponibles no puede ser menor a 0 ni mayor a vacantes_totales.';
    END IF;

    IF NEW.vacantes_disponibles = 0 THEN
        SET NEW.estado = 'CERRADA';
    ELSEIF OLD.vacantes_disponibles = 0 AND NEW.vacantes_disponibles > 0 THEN
        SET NEW.estado = 'ABIERTA';
    END IF;
END$$

-- -----------------------------------------------------------------------------
-- 6. TRIGGER: trg_horario_validar_horas_ins
-- Valida que la hora de fin sea estrictamente mayor a la de inicio al insertar.
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_horario_validar_horas_ins$$
CREATE TRIGGER trg_horario_validar_horas_ins
BEFORE INSERT ON horario_seccion
FOR EACH ROW
BEGIN
    IF NEW.hora_fin <= NEW.hora_inicio THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error de horario: hora_fin debe ser estrictamente mayor a hora_inicio.';
    END IF;
END$$

-- -----------------------------------------------------------------------------
-- 7. TRIGGER: trg_horario_validar_horas_upd
-- Valida que la hora de fin sea estrictamente mayor a la de inicio al actualizar.
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_horario_validar_horas_upd$$
CREATE TRIGGER trg_horario_validar_horas_upd
BEFORE UPDATE ON horario_seccion
FOR EACH ROW
BEGIN
    IF NEW.hora_fin <= NEW.hora_inicio THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Error de horario: hora_fin debe ser estrictamente mayor a hora_inicio.';
    END IF;
END$$

-- -----------------------------------------------------------------------------
-- 8. TRIGGER: trg_matricula_auditoria_ins
-- Registra automáticamente en auditoria_matricula la apertura de toda proforma.
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_matricula_auditoria_ins$$
CREATE TRIGGER trg_matricula_auditoria_ins
AFTER INSERT ON matricula
FOR EACH ROW
BEGIN
    INSERT INTO auditoria_matricula (
        id_matricula, id_estudiante, accion, estado_anterior, estado_nuevo, total_creditos, detalle
    ) VALUES (
        NEW.id_matricula,
        NEW.id_estudiante,
        'CREACION_PROFORMA',
        NULL,
        NEW.estado,
        NEW.total_creditos,
        CONCAT('Apertura inicial de matrícula en estado ', NEW.estado)
    );
END$$

-- -----------------------------------------------------------------------------
-- 9. TRIGGER: trg_matricula_auditoria_upd
-- Registra cambios de estado y variaciones de créditos en auditoria_matricula.
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_matricula_auditoria_upd$$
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
        ELSEIF NEW.estado = 'PROFORMA' AND OLD.estado = 'CANCELADA' THEN
            SET v_accion = 'REACTIVACION_PROFORMA';
            SET v_detalle = 'Proforma reactivada para nuevo intento de matrícula.';
        ELSEIF NEW.estado = 'ANULADA' THEN
            SET v_accion = 'ANULACION';
            SET v_detalle = 'Matrícula anulada administrativamente.';
        ELSE
            SET v_accion = 'ACTUALIZACION_CREDITOS';
            SET v_detalle = CONCAT('Cambio de estado de ', OLD.estado, ' a ', NEW.estado);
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
            NEW.id_matricula,
            NEW.id_estudiante,
            'ACTUALIZACION_CREDITOS',
            OLD.estado,
            NEW.estado,
            NEW.total_creditos,
            CONCAT('Créditos modificados de ', OLD.total_creditos, ' a ', NEW.total_creditos)
        );
    END IF;
END$$

DELIMITER ;
