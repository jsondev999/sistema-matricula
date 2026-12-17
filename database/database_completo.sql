-- =============================================================================
-- SISTEMA WEB DE MATRÍCULA UNIVERSITARIA - UNJBG
-- SCRIPT DDL: CREACIÓN DE ESTRUCTURA DE BASE DE DATOS
-- (19 TABLAS EN 3FN: 18 de dominio + auditoria_matricula)
-- Motor: MySQL 8.0+ | Motor de Almacenamiento: InnoDB | Charset: utf8mb4
-- =============================================================================

DROP DATABASE IF EXISTS sistema_matricula;
CREATE DATABASE sistema_matricula CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE sistema_matricula;

-- -----------------------------------------------------------------------------
-- 1. TABLA: facultad
-- -----------------------------------------------------------------------------
CREATE TABLE facultad (
    id_facultad INT AUTO_INCREMENT PRIMARY KEY,
    codigo VARCHAR(10) NOT NULL UNIQUE,
    nombre VARCHAR(120) NOT NULL,
    estado ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 2. TABLA: escuela_profesional
-- -----------------------------------------------------------------------------
CREATE TABLE escuela_profesional (
    id_escuela INT AUTO_INCREMENT PRIMARY KEY,
    id_facultad INT NOT NULL,
    codigo VARCHAR(10) NOT NULL UNIQUE,
    nombre VARCHAR(120) NOT NULL,
    estado ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_escuela_facultad FOREIGN KEY (id_facultad)
        REFERENCES facultad(id_facultad) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 3. TABLA: sede
-- -----------------------------------------------------------------------------
CREATE TABLE sede (
    id_sede INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL UNIQUE,
    direccion VARCHAR(200) NOT NULL,
    ciudad VARCHAR(50) NOT NULL DEFAULT 'Tacna',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 4. TABLA: periodo_academico
-- -----------------------------------------------------------------------------
CREATE TABLE periodo_academico (
    id_periodo INT AUTO_INCREMENT PRIMARY KEY,
    codigo VARCHAR(10) NOT NULL UNIQUE, -- Ej: '2026-II'
    nombre VARCHAR(50) NOT NULL,
    fecha_inicio DATE NOT NULL,
    fecha_fin DATE NOT NULL,
    estado ENUM('PLANIFICACION', 'ACTIVO', 'CERRADO') NOT NULL DEFAULT 'PLANIFICACION',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 5. TABLA: cronograma_matricula
-- -----------------------------------------------------------------------------
CREATE TABLE cronograma_matricula (
    id_cronograma INT AUTO_INCREMENT PRIMARY KEY,
    id_periodo INT NOT NULL,
    id_escuela INT NOT NULL,
    condicion_estudiante ENUM('INGRESANTE', 'REGULAR', 'TODOS') NOT NULL DEFAULT 'TODOS',
    fecha_inicio DATETIME NOT NULL,
    fecha_fin DATETIME NOT NULL,
    estado ENUM('ACTIVO', 'INACTIVO') NOT NULL DEFAULT 'ACTIVO',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_cronograma_periodo FOREIGN KEY (id_periodo)
        REFERENCES periodo_academico(id_periodo) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cronograma_escuela FOREIGN KEY (id_escuela)
        REFERENCES escuela_profesional(id_escuela) ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_cronograma_rango (id_escuela, condicion_estudiante, fecha_inicio, fecha_fin)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 6. TABLA: tipo_documento_requisito (Portafolio de Admisión)
-- -----------------------------------------------------------------------------
CREATE TABLE tipo_documento_requisito (
    id_tipo_documento INT AUTO_INCREMENT PRIMARY KEY,
    codigo VARCHAR(30) NOT NULL UNIQUE, -- 'CONSTANCIA_INGRESO', 'DNI', 'FOTO_CARNE', 'EXAMEN_SALUD'
    nombre VARCHAR(100) NOT NULL,
    es_obligatorio BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 7. TABLA: estudiante
-- -----------------------------------------------------------------------------
CREATE TABLE estudiante (
    id_estudiante INT AUTO_INCREMENT PRIMARY KEY,
    codigo VARCHAR(20) NOT NULL UNIQUE, -- Ej: '2026-119001'
    dni CHAR(8) NOT NULL UNIQUE,
    nombres VARCHAR(100) NOT NULL,
    apellidos VARCHAR(100) NOT NULL,
    correo_institucional VARCHAR(150) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    id_escuela INT NOT NULL,
    id_sede INT NOT NULL,
    es_ingresante BOOLEAN NOT NULL DEFAULT FALSE,
    condicion_academica ENUM('ESPECIAL', 'REGULAR', 'DESTACADO') NOT NULL DEFAULT 'REGULAR',
    promedio_ponderado DECIMAL(4,2) NOT NULL DEFAULT 0.00,
    creditos_permitidos INT NOT NULL DEFAULT 23,
    estado ENUM('ACTIVO', 'INACTIVO', 'EGRESADO') NOT NULL DEFAULT 'ACTIVO',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_estudiante_escuela FOREIGN KEY (id_escuela)
        REFERENCES escuela_profesional(id_escuela) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_estudiante_sede FOREIGN KEY (id_sede)
        REFERENCES sede(id_sede) ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_estudiante_login (codigo, estado)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 8. TABLA: portafolio_documento
-- -----------------------------------------------------------------------------
CREATE TABLE portafolio_documento (
    id_documento INT AUTO_INCREMENT PRIMARY KEY,
    id_estudiante INT NOT NULL,
    id_tipo_documento INT NOT NULL,
    ruta_archivo VARCHAR(255) NOT NULL,
    formato VARCHAR(10) NOT NULL, -- 'JPG', 'PNG'
    peso_kb INT NOT NULL,
    estado ENUM('PENDIENTE', 'ENTREGADO', 'OBSERVADO', 'VALIDADO') NOT NULL DEFAULT 'ENTREGADO',
    fecha_subida DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_portafolio_estudiante FOREIGN KEY (id_estudiante)
        REFERENCES estudiante(id_estudiante) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_portafolio_tipo FOREIGN KEY (id_tipo_documento)
        REFERENCES tipo_documento_requisito(id_tipo_documento) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_estudiante_documento (id_estudiante, id_tipo_documento)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 9. TABLA: cola_virtual (Control de Concurrencia y Sala de Espera)
-- -----------------------------------------------------------------------------
CREATE TABLE cola_virtual (
    id_cola INT AUTO_INCREMENT PRIMARY KEY,
    id_estudiante INT NOT NULL UNIQUE,
    posicion INT NOT NULL,
    estado_turno ENUM('EN_ESPERA', 'TURNO_HABILITADO', 'EN_MATRICULA', 'EXPIRADO', 'FINALIZADO') NOT NULL DEFAULT 'EN_ESPERA',
    fecha_ingreso_cola DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_inicio_turno DATETIME NULL,
    fecha_expiracion DATETIME NULL, -- 60s en TURNO_HABILITADO, 300s en EN_MATRICULA
    CONSTRAINT fk_cola_estudiante FOREIGN KEY (id_estudiante)
        REFERENCES estudiante(id_estudiante) ON DELETE CASCADE ON UPDATE CASCADE,
    INDEX idx_cola_posicion (posicion, estado_turno)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 10. TABLA: plan_estudios
-- -----------------------------------------------------------------------------
CREATE TABLE plan_estudios (
    id_plan INT AUTO_INCREMENT PRIMARY KEY,
    id_escuela INT NOT NULL,
    codigo VARCHAR(10) NOT NULL, -- Ej: 'PLAN-2020'
    anio INT NOT NULL,
    estado ENUM('VIGENTE', 'OBSOLETO') NOT NULL DEFAULT 'VIGENTE',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_plan_escuela FOREIGN KEY (id_escuela)
        REFERENCES escuela_profesional(id_escuela) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 11. TABLA: curso
-- -----------------------------------------------------------------------------
CREATE TABLE curso (
    id_curso INT AUTO_INCREMENT PRIMARY KEY,
    id_plan INT NOT NULL,
    codigo VARCHAR(15) NOT NULL UNIQUE,
    nombre VARCHAR(120) NOT NULL,
    ciclo INT NOT NULL, -- Ciclo 1 al 10
    creditos INT NOT NULL,
    horas_teoria INT NOT NULL DEFAULT 2,
    horas_practica INT NOT NULL DEFAULT 2,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_curso_plan FOREIGN KEY (id_plan)
        REFERENCES plan_estudios(id_plan) ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_curso_ciclo (ciclo)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 12. TABLA: prerrequisito_curso (Relación Reflexiva)
-- -----------------------------------------------------------------------------
CREATE TABLE prerrequisito_curso (
    id_prerrequisito INT AUTO_INCREMENT PRIMARY KEY,
    id_curso INT NOT NULL,
    id_curso_requisito INT NOT NULL,
    CONSTRAINT fk_prerreq_curso FOREIGN KEY (id_curso)
        REFERENCES curso(id_curso) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_prerreq_requisito FOREIGN KEY (id_curso_requisito)
        REFERENCES curso(id_curso) ON DELETE CASCADE ON UPDATE CASCADE,
    UNIQUE KEY uk_curso_prerrequisito (id_curso, id_curso_requisito)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 13. TABLA: docente
-- -----------------------------------------------------------------------------
CREATE TABLE docente (
    id_docente INT AUTO_INCREMENT PRIMARY KEY,
    codigo VARCHAR(15) NOT NULL UNIQUE,
    dni CHAR(8) NOT NULL UNIQUE,
    nombres VARCHAR(100) NOT NULL,
    apellidos VARCHAR(100) NOT NULL,
    correo_institucional VARCHAR(150) NOT NULL UNIQUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 14. TABLA: seccion (Control de Cupos y Bloqueo Pesimista)
-- -----------------------------------------------------------------------------
CREATE TABLE seccion (
    id_seccion INT AUTO_INCREMENT PRIMARY KEY,
    id_curso INT NOT NULL,
    id_periodo INT NOT NULL,
    id_docente INT NOT NULL,
    grupo ENUM('A', 'B') NOT NULL, -- 'A': Mañana, 'B': Tarde
    turno ENUM('MAÑANA', 'TARDE') NOT NULL DEFAULT 'MAÑANA',
    vacantes_totales INT NOT NULL DEFAULT 40,
    vacantes_disponibles INT NOT NULL DEFAULT 40, -- SOBRE ESTE CAMPO SE HACE FOR UPDATE
    estado ENUM('ABIERTA', 'CERRADA') NOT NULL DEFAULT 'ABIERTA',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_seccion_curso FOREIGN KEY (id_curso)
        REFERENCES curso(id_curso) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_seccion_periodo FOREIGN KEY (id_periodo)
        REFERENCES periodo_academico(id_periodo) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_seccion_docente FOREIGN KEY (id_docente)
        REFERENCES docente(id_docente) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_curso_periodo_grupo (id_curso, id_periodo, grupo)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 15. TABLA: horario_seccion (Bloques de Día y Hora para Detección de Cruces)
-- -----------------------------------------------------------------------------
CREATE TABLE horario_seccion (
    id_horario INT AUTO_INCREMENT PRIMARY KEY,
    id_seccion INT NOT NULL,
    dia_semana ENUM('LUNES', 'MARTES', 'MIERCOLES', 'JUEVES', 'VIERNES', 'SABADO') NOT NULL,
    hora_inicio TIME NOT NULL,
    hora_fin TIME NOT NULL,
    aula VARCHAR(30) NOT NULL DEFAULT 'Aula Virtual / Lab',
    CONSTRAINT fk_horario_seccion FOREIGN KEY (id_seccion)
        REFERENCES seccion(id_seccion) ON DELETE CASCADE ON UPDATE CASCADE,
    INDEX idx_horario_dia_horas (dia_semana, hora_inicio, hora_fin)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 16. TABLA: pago_matricula
-- -----------------------------------------------------------------------------
CREATE TABLE pago_matricula (
    id_pago INT AUTO_INCREMENT PRIMARY KEY,
    id_estudiante INT NOT NULL,
    id_periodo INT NOT NULL,
    nro_operacion VARCHAR(50) NOT NULL UNIQUE,
    monto DECIMAL(8,2) NOT NULL DEFAULT 120.00,
    fecha_pago DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    estado ENUM('PENDIENTE', 'PAGADO', 'EXONERADO', 'RECHAZADO') NOT NULL DEFAULT 'PAGADO',
    ruta_voucher VARCHAR(255) NULL,
    CONSTRAINT fk_pago_estudiante FOREIGN KEY (id_estudiante)
        REFERENCES estudiante(id_estudiante) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pago_periodo FOREIGN KEY (id_periodo)
        REFERENCES periodo_academico(id_periodo) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 17. TABLA: matricula (Cabecera Transaccional)
-- -----------------------------------------------------------------------------
CREATE TABLE matricula (
    id_matricula INT AUTO_INCREMENT PRIMARY KEY,
    id_estudiante INT NOT NULL,
    id_periodo INT NOT NULL,
    id_pago INT NULL,
    total_creditos INT NOT NULL DEFAULT 0,
    monto_total DECIMAL(8,2) NOT NULL DEFAULT 120.00,
    estado ENUM('PROFORMA', 'CONFIRMADA', 'CANCELADA', 'ANULADA') NOT NULL DEFAULT 'PROFORMA',
    es_editable BOOLEAN NOT NULL DEFAULT TRUE, -- FALSE cuando pasa a CONFIRMADA
    fecha_creacion_proforma DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_confirmacion DATETIME NULL,
    codigo_verificacion VARCHAR(64) NULL UNIQUE, -- SHA-256 para validación de Ficha PDF
    CONSTRAINT fk_matricula_estudiante FOREIGN KEY (id_estudiante)
        REFERENCES estudiante(id_estudiante) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_matricula_periodo FOREIGN KEY (id_periodo)
        REFERENCES periodo_academico(id_periodo) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_matricula_pago FOREIGN KEY (id_pago)
        REFERENCES pago_matricula(id_pago) ON DELETE SET NULL ON UPDATE CASCADE,
    UNIQUE KEY uk_estudiante_periodo (id_estudiante, id_periodo)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 18. TABLA: detalle_matricula (Detalle de Cursos y Reservas de Vacante)
-- -----------------------------------------------------------------------------
CREATE TABLE detalle_matricula (
    id_detalle INT AUTO_INCREMENT PRIMARY KEY,
    id_matricula INT NOT NULL,
    id_seccion INT NOT NULL,
    creditos INT NOT NULL,
    fecha_reserva DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    estado ENUM('RESERVADO_TEMPORAL', 'CONFIRMADO', 'LIBERADO') NOT NULL DEFAULT 'RESERVADO_TEMPORAL',
    CONSTRAINT fk_detalle_matricula FOREIGN KEY (id_matricula)
        REFERENCES matricula(id_matricula) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_detalle_seccion FOREIGN KEY (id_seccion)
        REFERENCES seccion(id_seccion) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY uk_matricula_seccion (id_matricula, id_seccion)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 19. TABLA: auditoria_matricula (Bitácora Automática alimentada por Triggers)
-- -----------------------------------------------------------------------------
CREATE TABLE auditoria_matricula (
    id_auditoria INT AUTO_INCREMENT PRIMARY KEY,
    id_matricula INT NOT NULL,
    id_estudiante INT NOT NULL,
    accion ENUM(
        'CREACION_PROFORMA',
        'ACTUALIZACION_CREDITOS',
        'CONFIRMACION',
        'CANCELACION_TIMEOUT',
        'REACTIVACION_PROFORMA',
        'ANULACION'
    ) NOT NULL,
    estado_anterior VARCHAR(20) NULL,
    estado_nuevo VARCHAR(20) NOT NULL,
    total_creditos INT NOT NULL DEFAULT 0,
    detalle VARCHAR(255) NULL,
    fecha_evento DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_auditoria_matricula FOREIGN KEY (id_matricula)
        REFERENCES matricula(id_matricula) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_auditoria_estudiante FOREIGN KEY (id_estudiante)
        REFERENCES estudiante(id_estudiante) ON DELETE CASCADE ON UPDATE CASCADE,
    INDEX idx_auditoria_matricula (id_matricula, fecha_evento)
) ENGINE=InnoDB;

-- =============================================================================
-- SISTEMA WEB DE MATRÍCULA UNIVERSITARIA - UNJBG
-- SCRIPT DE FUNCIONES ALMACENADAS (FUNCTIONS EN MYSQL)
-- Nota: Se usa NOT DETERMINISTIC READS SQL DATA porque consultan tablas
-- y fn_validar_cronograma evalúa la fecha/hora actual del servidor (NOW()).
-- =============================================================================

USE sistema_matricula;

DELIMITER $$

-- -----------------------------------------------------------------------------
-- 1. FUNCIÓN: fn_validar_cronograma
-- Retorna TRUE si la fecha y hora actual (NOW()) se encuentra dentro del rango
-- autorizado para la escuela y condición del estudiante; FALSE en caso contrario.
-- -----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_validar_cronograma$$
CREATE FUNCTION fn_validar_cronograma(
    p_id_escuela INT,
    p_es_ingresante BOOLEAN
)
RETURNS BOOLEAN
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_permitido INT DEFAULT 0;
    DECLARE v_condicion_busqueda VARCHAR(20);

    IF p_es_ingresante = TRUE THEN
        SET v_condicion_busqueda = 'INGRESANTE';
    ELSE
        SET v_condicion_busqueda = 'REGULAR';
    END IF;

    SELECT COUNT(*) INTO v_permitido
    FROM cronograma_matricula
    WHERE id_escuela = p_id_escuela
      AND (condicion_estudiante = v_condicion_busqueda OR condicion_estudiante = 'TODOS')
      AND estado = 'ACTIVO'
      AND NOW() BETWEEN fecha_inicio AND fecha_fin;

    IF v_permitido > 0 THEN
        RETURN TRUE;
    ELSE
        RETURN FALSE;
    END IF;
END$$

-- -----------------------------------------------------------------------------
-- 2. FUNCIÓN: fn_validar_cruces_horario
-- Retorna TRUE si existe solapamiento en día y horas entre las secciones
-- activas (no liberadas) agregadas en la proforma; FALSE si está libre de cruces.
-- -----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_validar_cruces_horario$$
CREATE FUNCTION fn_validar_cruces_horario(
    p_id_matricula INT
)
RETURNS BOOLEAN
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_cantidad_cruces INT DEFAULT 0;

    -- Compara pares de bloques de horario de las secciones activas seleccionadas
    SELECT COUNT(*) INTO v_cantidad_cruces
    FROM detalle_matricula dm1
    INNER JOIN horario_seccion h1 ON dm1.id_seccion = h1.id_seccion
    INNER JOIN detalle_matricula dm2 ON dm1.id_matricula = dm2.id_matricula
    INNER JOIN horario_seccion h2 ON dm2.id_seccion = h2.id_seccion
    WHERE dm1.id_matricula = p_id_matricula
      AND dm1.estado <> 'LIBERADO'
      AND dm2.estado <> 'LIBERADO'
      AND dm1.id_seccion < dm2.id_seccion -- Evita comparar una sección consigo misma o duplicar pares
      AND h1.dia_semana = h2.dia_semana   -- Mismo día de la semana
      -- Condición de solapamiento de intervalos de tiempo: [Inicio1, Fin1) cruza con [Inicio2, Fin2)
      AND (h1.hora_inicio < h2.hora_fin AND h1.hora_fin > h2.hora_inicio);

    IF v_cantidad_cruces > 0 THEN
        RETURN TRUE;
    ELSE
        RETURN FALSE;
    END IF;
END$$

-- -----------------------------------------------------------------------------
-- 3. FUNCIÓN: fn_validar_requisitos_completos
-- Verifica si un estudiante ingresante ha subido los 4 documentos obligatorios
-- exigidos en el módulo de Portafolio de Admisión.
-- -----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_validar_requisitos_completos$$
CREATE FUNCTION fn_validar_requisitos_completos(
    p_id_estudiante INT
)
RETURNS BOOLEAN
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total_obligatorios INT DEFAULT 0;
    DECLARE v_total_entregados INT DEFAULT 0;

    -- Conteo total de requisitos obligatorios configurados
    SELECT COUNT(*) INTO v_total_obligatorios
    FROM tipo_documento_requisito
    WHERE es_obligatorio = TRUE;

    -- Conteo de requisitos entregados válidos por el alumno
    SELECT COUNT(DISTINCT pd.id_tipo_documento) INTO v_total_entregados
    FROM portafolio_documento pd
    INNER JOIN tipo_documento_requisito tdr ON pd.id_tipo_documento = tdr.id_tipo_documento
    WHERE pd.id_estudiante = p_id_estudiante
      AND tdr.es_obligatorio = TRUE
      AND pd.estado IN ('ENTREGADO', 'VALIDADO');

    IF v_total_entregados >= v_total_obligatorios AND v_total_obligatorios > 0 THEN
        RETURN TRUE;
    ELSE
        RETURN FALSE;
    END IF;
END$$

DELIMITER ;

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

-- =============================================================================
-- SISTEMA WEB DE MATRÍCULA UNIVERSITARIA - UNJBG
-- SCRIPT DE VISTAS CONSOLIDADAS Y REPORTES (8 VIEWS EN MYSQL)
-- Incluye:
--   - 2 Vistas Operativas (Ficha Oficial y Catálogo de Oferta Académica)
--   - 6 Vistas de Reportes Académicos y Gerenciales para Sustentación
-- =============================================================================

USE sistema_matricula;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

-- -----------------------------------------------------------------------------
-- 1. VISTA OPERATIVA: vw_ficha_matricula
-- Consolida toda la información académica y de asignaturas para generar
-- la Ficha Oficial de Matrícula en PDF (DomPDF / FPDF / Impresión Web).
-- -----------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_ficha_matricula;
CREATE VIEW vw_ficha_matricula AS
SELECT
    m.id_matricula,
    m.id_estudiante,
    m.estado AS estado_matricula,
    m.total_creditos,
    m.monto_total,
    m.fecha_confirmacion,
    m.codigo_verificacion,

    e.codigo AS codigo_estudiante,
    e.dni AS dni_estudiante,
    CONCAT(e.apellidos, ', ', e.nombres) AS nombre_completo_estudiante,
    e.correo_institucional,
    e.condicion_academica,
    e.promedio_ponderado,

    f.nombre AS nombre_facultad,
    ep.nombre AS nombre_escuela,
    s.nombre AS nombre_sede,
    p.codigo AS codigo_periodo,

    c.codigo AS codigo_curso,
    c.nombre AS nombre_curso,
    c.ciclo AS ciclo_curso,
    dm.creditos AS creditos_curso,
    sec.grupo,
    sec.turno,
    CONCAT(d.apellidos, ', ', d.nombres) AS docente_asignado,

    -- Agrupación consolidada de los bloques horarios de la sección
    (SELECT GROUP_CONCAT(CONCAT(hs.dia_semana, ' ', TIME_FORMAT(hs.hora_inicio, '%H:%i'), '-', TIME_FORMAT(hs.hora_fin, '%H:%i'), ' (', hs.aula, ')') SEPARATOR ' | ')
     FROM horario_seccion hs
     WHERE hs.id_seccion = sec.id_seccion) AS horario_completo
FROM matricula m
INNER JOIN estudiante e ON m.id_estudiante = e.id_estudiante
INNER JOIN escuela_profesional ep ON e.id_escuela = ep.id_escuela
INNER JOIN facultad f ON ep.id_facultad = f.id_facultad
INNER JOIN sede s ON e.id_sede = s.id_sede
INNER JOIN periodo_academico p ON m.id_periodo = p.id_periodo
INNER JOIN detalle_matricula dm ON m.id_matricula = dm.id_matricula
INNER JOIN seccion sec ON dm.id_seccion = sec.id_seccion
INNER JOIN curso c ON sec.id_curso = c.id_curso
INNER JOIN docente d ON sec.id_docente = d.id_docente;

-- -----------------------------------------------------------------------------
-- 2. VISTA OPERATIVA: vw_catalogo_oferta_academica
-- Expone los cursos activos con sus secciones disponibles, docentes y cupos
-- para la interfaz de selección del estudiante.
-- -----------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_catalogo_oferta_academica;
CREATE VIEW vw_catalogo_oferta_academica AS
SELECT
    sec.id_seccion,
    sec.id_periodo,
    p.codigo AS codigo_periodo,
    c.id_curso,
    c.codigo AS codigo_curso,
    c.nombre AS nombre_curso,
    c.ciclo,
    c.creditos,
    c.horas_teoria,
    c.horas_practica,
    sec.grupo, -- 'A' o 'B'
    sec.turno, -- 'MAÑANA' o 'TARDE'
    sec.vacantes_totales,
    sec.vacantes_disponibles,
    sec.estado AS estado_seccion,
    CONCAT(d.apellidos, ', ', d.nombres) AS docente_nombre,
    (SELECT GROUP_CONCAT(CONCAT(hs.dia_semana, ' ', TIME_FORMAT(hs.hora_inicio, '%H:%i'), '-', TIME_FORMAT(hs.hora_fin, '%H:%i')) SEPARATOR ', ')
     FROM horario_seccion hs
     WHERE hs.id_seccion = sec.id_seccion) AS horarios_resumen
FROM seccion sec
INNER JOIN curso c ON sec.id_curso = c.id_curso
INNER JOIN periodo_academico p ON sec.id_periodo = p.id_periodo
INNER JOIN docente d ON sec.id_docente = d.id_docente
WHERE p.estado = 'ACTIVO';

-- -----------------------------------------------------------------------------
-- 3. VISTA REPORTE 1: vw_reporte_matriculados_curso
-- Matriculados confirmados y reservas en proforma por curso, ciclo y sección.
-- -----------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_reporte_matriculados_curso;
CREATE VIEW vw_reporte_matriculados_curso AS
SELECT
    sec.id_seccion,
    p.codigo AS codigo_periodo,
    c.codigo AS codigo_curso,
    c.nombre AS nombre_curso,
    c.ciclo,
    c.creditos,
    sec.grupo,
    sec.turno,
    CONCAT(d.apellidos, ', ', d.nombres) AS docente_nombre,
    sec.vacantes_totales,
    sec.vacantes_disponibles,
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
GROUP BY
    sec.id_seccion,
    p.codigo,
    c.codigo,
    c.nombre,
    c.ciclo,
    c.creditos,
    sec.grupo,
    sec.turno,
    d.apellidos,
    d.nombres,
    sec.vacantes_totales,
    sec.vacantes_disponibles,
    sec.estado;

-- -----------------------------------------------------------------------------
-- 4. VISTA REPORTE 2: vw_reporte_vacantes_disponibles
-- Monitor de vacantes ocupadas, disponibles y alertas de saturación por sección.
-- -----------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_reporte_vacantes_disponibles;
CREATE VIEW vw_reporte_vacantes_disponibles AS
SELECT
    sec.id_seccion,
    p.codigo AS codigo_periodo,
    c.codigo AS codigo_curso,
    c.nombre AS nombre_curso,
    c.ciclo,
    sec.grupo,
    sec.turno,
    CONCAT(d.apellidos, ', ', d.nombres) AS docente_nombre,
    sec.vacantes_totales,
    (sec.vacantes_totales - sec.vacantes_disponibles) AS vacantes_ocupadas,
    sec.vacantes_disponibles,
    ROUND((sec.vacantes_disponibles / sec.vacantes_totales) * 100, 2) AS porcentaje_disponible,
    CASE
        WHEN sec.vacantes_disponibles = 0 THEN 'AGOTADA'
        WHEN sec.vacantes_disponibles <= 5 THEN 'CRITICA'
        WHEN (sec.vacantes_disponibles / sec.vacantes_totales) <= 0.30 THEN 'MEDIA'
        ELSE 'DISPONIBLE'
    END AS nivel_alerta,
    sec.estado AS estado_seccion
FROM seccion sec
INNER JOIN curso c ON sec.id_curso = c.id_curso
INNER JOIN periodo_academico p ON sec.id_periodo = p.id_periodo
INNER JOIN docente d ON sec.id_docente = d.id_docente
WHERE p.estado = 'ACTIVO';

-- -----------------------------------------------------------------------------
-- 5. VISTA REPORTE 3: vw_reporte_pagos_recaudacion
-- Estado de pagos por derecho de matrícula y recaudación efectiva por periodo.
-- -----------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_reporte_pagos_recaudacion;
CREATE VIEW vw_reporte_pagos_recaudacion AS
SELECT
    pm.id_pago,
    p.codigo AS codigo_periodo,
    e.codigo AS codigo_estudiante,
    CONCAT(e.apellidos, ', ', e.nombres) AS nombre_estudiante,
    ep.nombre AS escuela_profesional,
    pm.nro_operacion,
    pm.monto,
    pm.fecha_pago,
    pm.estado AS estado_pago,
    IFNULL(m.estado, 'SIN_MATRICULA') AS estado_matricula,
    IFNULL(m.total_creditos, 0) AS total_creditos,
    CASE
        WHEN pm.estado = 'PAGADO' THEN pm.monto
        ELSE 0.00
    END AS monto_recaudado_efectivo
FROM pago_matricula pm
INNER JOIN estudiante e ON pm.id_estudiante = e.id_estudiante
INNER JOIN escuela_profesional ep ON e.id_escuela = ep.id_escuela
INNER JOIN periodo_academico p ON pm.id_periodo = p.id_periodo
LEFT JOIN matricula m ON pm.id_pago = m.id_pago
WHERE p.estado = 'ACTIVO';

-- -----------------------------------------------------------------------------
-- 6. VISTA REPORTE 4: vw_reporte_condicion_academica
-- Distribución de estudiantes activos por condición, promedio, créditos y estado.
-- -----------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_reporte_condicion_academica;
CREATE VIEW vw_reporte_condicion_academica AS
SELECT
    e.id_estudiante,
    e.codigo AS codigo_estudiante,
    CONCAT(e.apellidos, ', ', e.nombres) AS nombre_estudiante,
    ep.nombre AS escuela_profesional,
    e.es_ingresante,
    e.condicion_academica,
    e.promedio_ponderado,
    e.creditos_permitidos,
    IFNULL(m.total_creditos, 0) AS creditos_matriculados,
    GREATEST(0, e.creditos_permitidos - IFNULL(m.total_creditos, 0)) AS creditos_disponibles,
    IFNULL(m.estado, 'NO_INICIADA') AS estado_matricula,
    m.fecha_confirmacion
FROM estudiante e
INNER JOIN escuela_profesional ep ON e.id_escuela = ep.id_escuela
INNER JOIN periodo_academico p ON p.estado = 'ACTIVO'
LEFT JOIN matricula m ON e.id_estudiante = m.id_estudiante AND m.id_periodo = p.id_periodo
WHERE e.estado = 'ACTIVO';

-- -----------------------------------------------------------------------------
-- 7. VISTA REPORTE 5: vw_reporte_portafolio_ingresantes
-- Avance de entrega de requisitos de admisión de estudiantes ingresantes.
-- -----------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_reporte_portafolio_ingresantes;
CREATE VIEW vw_reporte_portafolio_ingresantes AS
SELECT
    e.id_estudiante,
    e.codigo AS codigo_estudiante,
    e.dni,
    CONCAT(e.apellidos, ', ', e.nombres) AS nombre_estudiante,
    e.correo_institucional,
    ep.nombre AS escuela_profesional,
    (SELECT COUNT(*) FROM tipo_documento_requisito WHERE es_obligatorio = TRUE) AS requisitos_obligatorios,
    COUNT(DISTINCT tdr.id_tipo_documento) AS documentos_entregados,
    GREATEST(
        0,
        (SELECT COUNT(*) FROM tipo_documento_requisito WHERE es_obligatorio = TRUE) - COUNT(DISTINCT tdr.id_tipo_documento)
    ) AS documentos_pendientes,
    CASE
        WHEN fn_validar_requisitos_completos(e.id_estudiante) = TRUE THEN 'HABILITADO'
        ELSE 'BLOQUEADO'
    END AS estado_portafolio
FROM estudiante e
INNER JOIN escuela_profesional ep ON e.id_escuela = ep.id_escuela
LEFT JOIN portafolio_documento pd
    ON e.id_estudiante = pd.id_estudiante
   AND pd.estado IN ('ENTREGADO', 'VALIDADO')
LEFT JOIN tipo_documento_requisito tdr
    ON pd.id_tipo_documento = tdr.id_tipo_documento
   AND tdr.es_obligatorio = TRUE
WHERE e.es_ingresante = TRUE
  AND e.estado = 'ACTIVO'
GROUP BY
    e.id_estudiante,
    e.codigo,
    e.dni,
    e.apellidos,
    e.nombres,
    e.correo_institucional,
    ep.nombre;

-- -----------------------------------------------------------------------------
-- 8. VISTA REPORTE 6: vw_reporte_carga_docente
-- Carga académica de secciones, alumnos atendidos y horas semanales por docente.
-- -----------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_reporte_carga_docente;
CREATE VIEW vw_reporte_carga_docente AS
SELECT
    d.id_docente,
    d.codigo AS codigo_docente,
    CONCAT(d.apellidos, ', ', d.nombres) AS docente_nombre,
    d.correo_institucional,
    COUNT(DISTINCT sec.id_seccion) AS total_secciones,
    COUNT(DISTINCT sec.id_curso) AS cursos_distintos,
    SUM(CASE WHEN m.estado = 'CONFIRMADA' AND dm.estado = 'CONFIRMADO' THEN 1 ELSE 0 END) AS alumnos_confirmados,
    SUM(CASE WHEN m.estado = 'PROFORMA' AND dm.estado = 'RESERVADO_TEMPORAL' THEN 1 ELSE 0 END) AS alumnos_en_proforma,
    IFNULL(
        (SELECT ROUND(SUM(TIME_TO_SEC(TIMEDIFF(hs.hora_fin, hs.hora_inicio)) / 3600), 1)
         FROM horario_seccion hs
         INNER JOIN seccion s2 ON hs.id_seccion = s2.id_seccion
         WHERE s2.id_docente = d.id_docente
           AND s2.id_periodo = (SELECT id_periodo FROM periodo_academico WHERE estado = 'ACTIVO' LIMIT 1)),
        0.0
    ) AS horas_semanales_programadas
FROM docente d
LEFT JOIN seccion sec
    ON d.id_docente = sec.id_docente
   AND sec.id_periodo = (SELECT id_periodo FROM periodo_academico WHERE estado = 'ACTIVO' LIMIT 1)
LEFT JOIN detalle_matricula dm ON sec.id_seccion = dm.id_seccion
LEFT JOIN matricula m ON dm.id_matricula = m.id_matricula
GROUP BY
    d.id_docente,
    d.codigo,
    d.apellidos,
    d.nombres,
    d.correo_institucional;

-- =============================================================================
-- SISTEMA WEB DE MATRÍCULA UNIVERSITARIA - UNJBG
-- SCRIPT DE DATOS INICIALES DE PRUEBA (SEEDS EN MYSQL)
-- =============================================================================

USE sistema_matricula;

-- 1. FACULTAD
INSERT INTO facultad (id_facultad, codigo, nombre, estado) VALUES
(1, 'FAING', 'Facultad de Ingeniería', 'ACTIVO');

-- 2. ESCUELA PROFESIONAL
INSERT INTO escuela_profesional (id_escuela, id_facultad, codigo, nombre, estado) VALUES
(1, 1, 'ESIS', 'Ingeniería en Informática y Sistemas', 'ACTIVO');

-- 3. SEDE
INSERT INTO sede (id_sede, nombre, direccion, ciudad) VALUES
(1, 'Sede Central Capanique', 'Av. Miraflores S/N - Campus Capanique', 'Tacna');

-- 4. PERIODO ACADÉMICO
INSERT INTO periodo_academico (id_periodo, codigo, nombre, fecha_inicio, fecha_fin, estado) VALUES
(1, '2026-II', 'Semestre Académico 2026-II', '2026-08-01', '2027-12-31', 'ACTIVO');

-- 5. CRONOGRAMA DE MATRÍCULA (Vigente hasta fin de 2027 para pruebas y sustentación)
INSERT INTO cronograma_matricula (id_periodo, id_escuela, condicion_estudiante, fecha_inicio, fecha_fin, estado) VALUES
(1, 1, 'INGRESANTE', '2026-01-01 00:00:00', '2027-12-31 23:59:59', 'ACTIVO'),
(1, 1, 'REGULAR',    '2026-01-01 00:00:00', '2027-12-31 23:59:59', 'ACTIVO'),
(1, 1, 'TODOS',      '2026-01-01 00:00:00', '2027-12-31 23:59:59', 'ACTIVO');

-- 6. TIPOS DE DOCUMENTO (Portafolio de Admisión)
INSERT INTO tipo_documento_requisito (id_tipo_documento, codigo, nombre, es_obligatorio) VALUES
(1, 'CONSTANCIA_INGRESO', 'Constancia Oficial de Ingreso', TRUE),
(2, 'DNI', 'Documento Nacional de Identidad (DNI)', TRUE),
(3, 'FOTO_CARNE', 'Fotografía para Carné Universitario', TRUE),
(4, 'EXAMEN_SALUD', 'Constancia de Examen de Salud', TRUE);

-- 7. PLAN DE ESTUDIOS
INSERT INTO plan_estudios (id_plan, id_escuela, codigo, anio, estado) VALUES
(1, 1, 'PLAN-2020', 2020, 'VIGENTE');

-- 8. ASIGNATURAS (CURSOS)
INSERT INTO curso (id_curso, id_plan, codigo, nombre, ciclo, creditos, horas_teoria, horas_practica) VALUES
(1, 1, 'IS-501', 'Base de Datos II', 5, 4, 2, 2),
(2, 1, 'IS-502', 'Ingeniería de Software I', 5, 4, 2, 2),
(3, 1, 'IS-503', 'Redes y Comunicaciones', 5, 4, 2, 2),
(4, 1, 'IS-504', 'Sistemas Operativos', 5, 4, 2, 2),
(5, 1, 'IS-505', 'Estadística y Probabilidades', 5, 4, 2, 2),
(6, 1, 'IS-601', 'Inteligencia Artificial', 6, 4, 2, 2); -- Curso superior (Para adelanto de Destacados)

-- 9. PRERREQUISITOS DE ASIGNATURAS
INSERT INTO prerrequisito_curso (id_curso, id_curso_requisito) VALUES
(6, 1); -- Inteligencia Artificial exige Base de Datos II

-- 10. DOCENTES
INSERT INTO docente (id_docente, codigo, dni, nombres, apellidos, correo_institucional) VALUES
(1, 'DOC-101', '10203040', 'Carlos Alberto', 'Flores Mamani', 'cfloresm@unjbg.edu.pe'),
(2, 'DOC-102', '20304050', 'Rosa Elena', 'Vargas Quispe', 'rvargasq@unjbg.edu.pe'),
(3, 'DOC-103', '30405060', 'Manuel Jesús', 'Paredes Choque', 'mparedesc@unjbg.edu.pe'),
(4, 'DOC-104', '40506070', 'Jorge Luis', 'Medina Ticona', 'jmedinat@unjbg.edu.pe');

-- 11. SECCIONES (Grupo A Mañana / Grupo B Tarde)
INSERT INTO seccion (id_seccion, id_curso, id_periodo, id_docente, grupo, turno, vacantes_totales, vacantes_disponibles, estado) VALUES
-- IS-501: Base de Datos II
(1, 1, 1, 1, 'A', 'MAÑANA', 35, 35, 'ABIERTA'),
(2, 1, 1, 1, 'B', 'TARDE',  35, 35, 'ABIERTA'),
-- IS-502: Ingeniería de Software I
(3, 2, 1, 2, 'A', 'MAÑANA', 35, 35, 'ABIERTA'),
(4, 2, 1, 2, 'B', 'TARDE',  35, 35, 'ABIERTA'),
-- IS-503: Redes y Comunicaciones
(5, 3, 1, 3, 'A', 'MAÑANA', 35, 35, 'ABIERTA'),
(6, 3, 1, 3, 'B', 'TARDE',  35, 35, 'ABIERTA'),
-- IS-504: Sistemas Operativos
(7, 4, 1, 4, 'A', 'MAÑANA', 35, 35, 'ABIERTA'),
(8, 4, 1, 4, 'B', 'TARDE',  35, 35, 'ABIERTA'),
-- IS-505: Estadística y Probabilidades
(9, 5, 1, 2, 'A', 'MAÑANA', 35, 35, 'ABIERTA'),
(10, 5, 1, 2, 'B', 'TARDE', 35, 35, 'ABIERTA'),
-- IS-601: Inteligencia Artificial (Adelanto) - SECCIÓN CON 1 VACANTE (Para probar que se agota!)
(11, 6, 1, 1, 'A', 'MAÑANA', 1, 1, 'ABIERTA');

-- 12. HORARIOS DE LAS SECCIONES
-- Grupo A: Lunes a Viernes por la Mañana (08:00 a 12:00)
INSERT INTO horario_seccion (id_seccion, dia_semana, hora_inicio, hora_fin, aula) VALUES
-- BD II Grupo A
(1, 'LUNES',     '08:00:00', '10:00:00', 'Lab-Sistemas 1'),
(1, 'MIERCOLES', '08:00:00', '10:00:00', 'Lab-Sistemas 1'),
-- Ing. Software I Grupo A
(3, 'MARTES',    '08:00:00', '10:00:00', 'Aula 201'),
(3, 'JUEVES',    '08:00:00', '10:00:00', 'Aula 201'),
-- Redes Grupo A
(5, 'LUNES',     '10:00:00', '12:00:00', 'Lab-Redes'),
(5, 'MIERCOLES', '10:00:00', '12:00:00', 'Lab-Redes'),
-- Sistemas Operativos Grupo A
(7, 'MARTES',    '10:00:00', '12:00:00', 'Lab-Sistemas 2'),
(7, 'JUEVES',    '10:00:00', '12:00:00', 'Lab-Sistemas 2'),
-- Estadística Grupo A
(9, 'VIERNES',   '08:00:00', '12:00:00', 'Aula 202'),

-- Grupo B: Lunes a Viernes por la Tarde (14:00 a 18:00)
-- BD II Grupo B
(2, 'LUNES',     '14:00:00', '16:00:00', 'Lab-Sistemas 1'),
(2, 'MIERCOLES', '14:00:00', '16:00:00', 'Lab-Sistemas 1'),
-- Ing. Software I Grupo B
(4, 'MARTES',    '14:00:00', '16:00:00', 'Aula 201'),
(4, 'JUEVES',    '14:00:00', '16:00:00', 'Aula 201'),
-- Redes Grupo B
(6, 'LUNES',     '16:00:00', '18:00:00', 'Lab-Redes'),
(6, 'MIERCOLES', '16:00:00', '18:00:00', 'Lab-Redes'),
-- Sistemas Operativos Grupo B
(8, 'MARTES',    '16:00:00', '18:00:00', 'Lab-Sistemas 2'),
(8, 'JUEVES',    '16:00:00', '18:00:00', 'Lab-Sistemas 2'),
-- Estadística Grupo B
(10, 'VIERNES',  '14:00:00', '18:00:00', 'Aula 202'),

-- Inteligencia Artificial Grupo A (Sección 11 - Cruzará con BD II Grupo A los Lunes de 08:00 a 10:00 para probar la alerta de cruce!)
(11, 'LUNES',    '08:00:00', '10:00:00', 'Lab-Sistemas 3'),
(11, 'VIERNES',  '16:00:00', '18:00:00', 'Lab-Sistemas 3');

-- 13. ESTUDIANTES DE PRUEBA
-- Password para todos: '123456' (Hash Bcrypt estándar)
INSERT INTO estudiante (id_estudiante, codigo, dni, nombres, apellidos, correo_institucional, password_hash, id_escuela, id_sede, es_ingresante, condicion_academica, promedio_ponderado, creditos_permitidos, estado) VALUES
-- Estudiante 1: Ingresante SIN portafolio (Para probar bloqueo por documentos pendientes)
(1, '2026-119001', '71000001', 'Juan Carlos', 'Pérez Condori', 'jperezc@unjbg.edu.pe', '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2', 1, 1, TRUE, 'REGULAR', 0.00, 23, 'ACTIVO'),

-- Estudiante 2: Ingresante CON portafolio completo (Para probar que pasa a la cola)
(2, '2026-119002', '71000002', 'María Fernanda', 'Gómez Quispe', 'mgomezq@unjbg.edu.pe', '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2', 1, 1, TRUE, 'REGULAR', 0.00, 23, 'ACTIVO'),

-- Estudiante 3: Regular (Promedio 13.50, límite 23 créditos)
(3, '2023-119010', '71000003', 'Kevin Arnold', 'Mamani Ticona', 'kmamanit@unjbg.edu.pe', '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2', 1, 1, FALSE, 'REGULAR', 13.50, 23, 'ACTIVO'),

-- Estudiante 4: Destacado (Promedio 16.80, límite 28 créditos, opción de adelantar curso)
(4, '2022-119005', '71000004', 'Andrea Sofía', 'López Ramos', 'alopezr@unjbg.edu.pe', '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2', 1, 1, FALSE, 'DESTACADO', 16.80, 28, 'ACTIVO'),

-- Estudiante 5: Especial (Promedio 10.20, límite 11 créditos, pago PENDIENTE para probar bloqueo de pago)
(5, '2021-119099', '71000005', 'Christian David', 'Huanca Calizaya', 'chuancac@unjbg.edu.pe', '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2', 1, 1, FALSE, 'ESPECIAL', 10.20, 11, 'ACTIVO');

-- 14. DOCUMENTOS DE PORTAFOLIO (Para Estudiante 2 que ya tiene sus 4 requisitos)
INSERT INTO portafolio_documento (id_estudiante, id_tipo_documento, ruta_archivo, formato, peso_kb, estado) VALUES
(2, 1, '/uploads/portafolio/constancia_2026119002.png', 'PNG', 450, 'ENTREGADO'),
(2, 2, '/uploads/portafolio/dni_2026119002.jpg', 'JPG', 380, 'ENTREGADO'),
(2, 3, '/uploads/portafolio/foto_2026119002.jpg', 'JPG', 220, 'ENTREGADO'),
(2, 4, '/uploads/portafolio/salud_2026119002.png', 'PNG', 510, 'ENTREGADO');

-- 15. REGISTRO DE COLA VIRTUAL INICIAL
INSERT INTO cola_virtual (id_estudiante, posicion, estado_turno, fecha_ingreso_cola, fecha_inicio_turno, fecha_expiracion) VALUES
(3, 1, 'TURNO_HABILITADO', NOW(), NOW(), DATE_ADD(NOW(), INTERVAL 60 SECOND)), -- Turno activo (1 min para ingresar al portal)
(4, 2, 'EN_ESPERA', NOW(), NULL, NULL);

-- 16. REGISTRO DE PROFORMA INICIAL PARA ESTUDIANTE 3 (REGULAR)
INSERT INTO matricula (id_matricula, id_estudiante, id_periodo, id_pago, total_creditos, monto_total, estado, es_editable) VALUES
(1, 3, 1, NULL, 0, 120.00, 'PROFORMA', TRUE);

-- 17. PAGOS REGISTRADOS
INSERT INTO pago_matricula (id_pago, id_estudiante, id_periodo, nro_operacion, monto, estado, ruta_voucher) VALUES
(1, 3, 1, 'BN-2026-981245', 120.00, 'PAGADO', '/uploads/vouchers/voucher_2023119010.png'),
(2, 4, 1, 'BN-2026-981246', 120.00, 'PAGADO', '/uploads/vouchers/voucher_2022119005.png'),
(3, 2, 1, 'BN-2026-981247', 120.00, 'PAGADO', '/uploads/vouchers/voucher_2026119002.png'),
(4, 5, 1, 'BN-2026-981248', 120.00, 'PENDIENTE', NULL),
(5, 1, 1, 'BN-2026-981249', 120.00, 'PAGADO', '/uploads/vouchers/voucher_2026119001.png');

-- =============================================================================
-- SISTEMA WEB DE MATRÍCULA UNIVERSITARIA - UNJBG
-- INSERCIÓN DE ESTUDIANTES REALES (67 alumnos) Y MATRÍCULAS CONFIRMADAS DE MUESTRA
-- Password para todos: '123456'
-- Hash Bcrypt: '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2'
-- Reglas alineadas con sp_determinar_limite_creditos:
--   condicion_academica: ESPECIAL  (promedio < 11.00, 11 créditos)
--                        REGULAR   (promedio 11.00 - 13.99, 23 créditos)
--                        DESTACADO (promedio >= 14.00, 28 créditos)
-- =============================================================================

USE sistema_matricula;

INSERT INTO estudiante
  (codigo, dni, nombres, apellidos, correo_institucional, password_hash,
   id_escuela, id_sede, es_ingresante, condicion_academica,
   promedio_ponderado, creditos_permitidos, estado)
VALUES
-- ═══════════════ PROMOCIÓN 2024 (Ciclo 1-2) ═══════════════
('2024-119001','72001001','David','Avalos Mamani',             'davalosmam@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.30,23,'ACTIVO'),
('2024-119002','72001002','Piero Gabriel','García Mendoza',    'pgarciamen@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.75,23,'ACTIVO'),
('2024-119003','72001003','Cristhian Miguel','Mamani Quispe',  'cmamaniqu@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.90,23,'ACTIVO'),
('2024-119004','72001004','Jair Mark','Mendoza Flores',        'jmendozafl@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.10,28,'ACTIVO'),
('2024-119005','72001005','Fabricio Renato','Monroy Fuentes',  'fmonroyfu@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.20,23,'ACTIVO'),
('2024-119006','72001006','William Andre','Nina Estuco',       'wninaes@unjbg.edu.pe',     '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.60,23,'ACTIVO'),
('2024-119007','72001007','Pedro Pablo','Ninaja Medina',       'pninajame@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.45,23,'ACTIVO'),
('2024-119008','72001008','Gabriel Stefano','Peñaloza Gutierrez','gpenalozag@unjbg.edu.pe','$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.80,23,'ACTIVO'),
('2024-119009','72001009','Raul Farid Banchello','Pino Rojas', 'rpinoroj@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.05,23,'ACTIVO'),
('2024-119010','72001010','Carlos Daniel','Torres Valdez',     'ctorresval@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.50,28,'ACTIVO'),
('2024-119011','72001011','Aron Rene','Cachicatari Quito',     'acachicatq@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.70,23,'ACTIVO'),
('2024-119012','72001012','Alex Jeanpier','Chata Chino',       'achatachi@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.60,23,'ACTIVO'),
('2024-119013','72001013','Danny Yair','Luque Pari',           'dluquepari@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.40,23,'ACTIVO'),
('2024-119014','72001014','Angel Anibal','Mamani Casilla',     'amamanicas@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.90,23,'ACTIVO'),
('2024-119015','72001015','Diana Belinda','Mamani Ramos',      'dmamaniram@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.00,28,'ACTIVO'),
('2024-119016','72001016','Diego Jeancarlos','Ramos Marca',    'dramosmarc@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.20,23,'ACTIVO'),
('2024-119017','72001017','Jose Antonio','Vilcanqui Chambi',   'jvilcanqch@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.55,23,'ACTIVO'),
('2024-119018','72001018','Patricia Mireya','Aduvire Huanca',  'paduvirehu@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.20,28,'ACTIVO'),
('2024-119019','72001019','Ronald','Choquehuanca Rafael',      'rchoquera@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.10,23,'ACTIVO'),
('2024-119020','72001020','Alexander Bernabe','Flores Cutipa', 'aflorescut@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.00,23,'ACTIVO'),
('2024-119021','72001021','Johan Anibal','Mamani Catacora',    'jmamanicat@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.70,23,'ACTIVO'),
('2024-119022','72001022','Yhulian Nayeli','Maquera Flores',   'ymaqueflo@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.30,28,'ACTIVO'),
('2024-119023','72001023','Pedro Czar Paolo','Serrano Yanapa', 'pserranoyan@unjbg.edu.pe', '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.80,23,'ACTIVO'),
('2024-119024','72001024','Adrian Eliel','Socualaya Feliciano','asociuala@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.65,23,'ACTIVO'),
('2024-119025','72001025','Luciano Fabricio','Velez Miranda',  'lvelezmira@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.30,23,'ACTIVO'),
('2024-119026','72001026','Jhonel Gerson','Apaza Pacompia',    'japazapac@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.45,23,'ACTIVO'),
('2024-119027','72001027','Jhosep Rodrigo','Arocutipa Mamani', 'jarocutima@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.90,23,'ACTIVO'),
('2024-119028','72001028','Dennis Fidel','Aruhuanca Huanca',   'daruhuanhu@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.15,23,'ACTIVO'),
('2024-119029','72001029','Fernando Jesus','Briceño Pihuaycho','fbricenopi@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.30,23,'ACTIVO'),
('2024-119030','72001030','Luis Fernando','Chura Coaquira',    'lchuraco@unjbg.edu.pe',    '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.85,23,'ACTIVO'),
('2024-119031','72001031','Luis Fernando','Condori Caljaro',   'lcondoricalj@unjbg.edu.pe','$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.40,28,'ACTIVO'),
('2024-119032','72001032','Stip Leonel Yordy','Corimaya Chura','scorimayach@unjbg.edu.pe', '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.55,23,'ACTIVO'),
('2024-119033','72001033','Ronald Alexander','Huaman Huanca',  'rhuamanhu@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.15,23,'ACTIVO'),
('2024-119034','72001034','Arturo Willy','Montalico Llica',    'montallica@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.50,23,'ACTIVO'),
('2024-119035','72001035','Giorgini Disalvatore','Pacci Perez','gpacciperez@unjbg.edu.pe', '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.60,28,'ACTIVO'),
('2024-119036','72001036','Alejandra Del Rosario','Ramos Mamani','aramosma@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.10,23,'ACTIVO'),
('2024-119038','72001038','Alexander Jesus','Tellez Mesa',     'atellezme@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.35,23,'ACTIVO'),
('2024-119039','72001039','Dante Vicente','Alvarez Tapia',     'dalvarezta@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.95,23,'ACTIVO'),
('2024-119040','72001040','River','Calizaya Pariguana',        'rcalizayap@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.40,23,'ACTIVO'),
('2024-119041','72001041','Cesar Jimmy','Chambe Mamani',       'cchambema@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.75,23,'ACTIVO'),
('2024-119042','72001042','Alexander Fermin Dario','Chicalla Garcia','achicallaga@unjbg.edu.pe','$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.05,28,'ACTIVO'),
('2024-119043','72001043','Brayan','Chino Valeriano',          'bchinoval@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.95,23,'ACTIVO'),
('2024-119044','72001044','Alexandra Valeria','Choque Onofre', 'achoqueon@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.50,23,'ACTIVO'),
('2024-119046','72001046','Wesley Rivaldo','Laura Choquejahua','wlaurachoq@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.20,23,'ACTIVO'),
('2024-119047','72001047','Ivan','Maquera Cabrera',            'imaquecab@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.70,28,'ACTIVO'),
('2024-119048','72001048','Dany Ronaldo','Muriel Herencia',    'dmurielhe@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.65,23,'ACTIVO'),
('2024-119049','72001049','Hugo Antonio','Ordono Quispe',      'hordono@unjbg.edu.pe',     '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.85,23,'ACTIVO'),
('2024-119050','72001050','Brayhan Deyvid','Quispe Cama',      'bquispeca@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.50,23,'ACTIVO'),
('2024-119051','72001051','Anette Matiel','Quispe Huillca',    'aquispehu@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.25,23,'ACTIVO'),
('2024-119052','72001052','Willian Arturo','Salazar Quispe',   'wsalazarq@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.10,23,'ACTIVO'),
('2024-119053','72001053','Renzo Julian','Vicente Ticona',     'rvicenteti@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.15,28,'ACTIVO'),
('2024-119054','72001054','Jairo Brayan','Zegarra Gutierrez',  'jzegarrag@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.65,23,'ACTIVO'),
('2024-119055','72001055','Franklin Cristofier','Anahua Cahuachia','fanauacha@unjbg.edu.pe','$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.70,23,'ACTIVO'),
('2024-119056','72001056','Elvis Ronald','Arocutipa Quispe',   'earocutiq@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.25,23,'ACTIVO'),
('2024-119057','72001057','Angel David','Catari Paccoricuna',  'acataripac@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.85,23,'ACTIVO'),
('2024-119059','72001059','Matias Fabricio','Copaja Segura',   'mcopajase@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.45,28,'ACTIVO'),
('2024-119060','72001060','Luis David','Cruz Llica',           'lcruzlli@unjbg.edu.pe',    '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.75,23,'ACTIVO'),
('2024-119061','72001061','Cristian Rene','Fernandez Condori', 'cfernandco@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.45,23,'ACTIVO'),
('2024-119062','72001062','Alison Khiara','Flores Hallasi',    'afloreshal@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',15.10,28,'ACTIVO'),
('2024-119063','72001063','Frank Edson','Mamani Cruz',         'fmamamicru@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',12.00,23,'ACTIVO'),
('2024-119064','72001064','Oscar Alejandro','Ticona Fernandez','oticona@unjbg.edu.pe',     '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',13.60,23,'ACTIVO'),
('2024-119065','72001065','Sebastian Andre','Valdez Condori',  'svaldezco@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR',11.55,23,'ACTIVO'),
('2024-119066','72001066','Jhon Andrioly','Zenteno Sosa',      'jzentenos@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',14.80,28,'ACTIVO'),

-- ═══════════════ PROMOCIÓN 2022 (Ciclo 5-6, DESTACADO) ═══════════════
('2022-119047','72002047','Anthony Zenon','Jimenez Cani',      'ajimenezca@unjbg.edu.pe',  '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',16.20,28,'ACTIVO'),

-- ═══════════════ PROMOCIÓN 2021 (Ciclo 7-8) ═══════════════
('2021-121027','72003027','Pierrette Ahmed Raksel','Chavez Alvarado','pchavezalv@unjbg.edu.pe','$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'DESTACADO',17.40,28,'ACTIVO'),
('2021-119119','72003119','Helber Junior','Lope Apomayta',     'hlopeapo@unjbg.edu.pe',    '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR', 13.90,23,'ACTIVO'),
('2021-119030','72003030','Maryori Areli','Tito Aparicio',     'mtitoapar@unjbg.edu.pe',   '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'ESPECIAL', 9.80,11,'ACTIVO'),

-- ═══════════════ PROMOCIÓN 2020 (Ciclo 9-10, REGULAR) ═══════════════
('2020-119006','72004006','Jose Luis','Pino Condori',          'jpinocon@unjbg.edu.pe',    '$2y$10$yM07j.YYM1pOJOb8UfUj/uuDd5RD1VGDpBxDTdY.H9f9UOcGtSKZ2',1,1,FALSE,'REGULAR', 12.70,23,'ACTIVO');

-- ═════════════════════════════════════════════════════════════════════════════
-- MATRÍCULAS CONFIRMADAS DE MUESTRA (Para que vw_ficha_matricula y reportes
-- devuelvan registros reales inmediatamente después de importar el script)
-- ═════════════════════════════════════════════════════════════════════════════

SELECT id_estudiante INTO @est_demo_1 FROM estudiante WHERE codigo = '2024-119001' LIMIT 1;
SELECT id_estudiante INTO @est_demo_2 FROM estudiante WHERE codigo = '2024-119002' LIMIT 1;

-- Pagos validados para ambos estudiantes
CALL sp_pago_registrar(@est_demo_1, 1, 'BN-2026-982001', 120.00, 'PAGADO', @pago_demo_1, @c, @m);
CALL sp_pago_registrar(@est_demo_2, 1, 'BN-2026-982002', 120.00, 'PAGADO', @pago_demo_2, @c, @m);

-- Apertura de proformas (id_matricula = 2 y 3)
INSERT INTO matricula (id_matricula, id_estudiante, id_periodo, id_pago, total_creditos, monto_total, estado, es_editable) VALUES
(2, @est_demo_1, 1, @pago_demo_1, 0, 120.00, 'PROFORMA', TRUE),
(3, @est_demo_2, 1, @pago_demo_2, 0, 120.00, 'PROFORMA', TRUE);

-- Estudiante 2024-119001: 4 asignaturas del Grupo A (Mañana) = 16 créditos
CALL sp_matricular_curso(2, 1, @c, @m); -- IS-501 Base de Datos II (A)
CALL sp_matricular_curso(2, 3, @c, @m); -- IS-502 Ingeniería de Software I (A)
CALL sp_matricular_curso(2, 5, @c, @m); -- IS-503 Redes y Comunicaciones (A)
CALL sp_matricular_curso(2, 7, @c, @m); -- IS-504 Sistemas Operativos (A)
CALL sp_confirmar_matricula(2, @c, @m);

-- Estudiante 2024-119002: 3 asignaturas del Grupo B (Tarde) = 12 créditos
CALL sp_matricular_curso(3, 2, @c, @m); -- IS-501 Base de Datos II (B)
CALL sp_matricular_curso(3, 4, @c, @m); -- IS-502 Ingeniería de Software I (B)
CALL sp_matricular_curso(3, 6, @c, @m); -- IS-503 Redes y Comunicaciones (B)
CALL sp_confirmar_matricula(3, @c, @m);

-- ═════════════════════════════════════════════════════════════════════════════
-- RESUMEN:
--  Total: 67 estudiantes reales (+ 5 cuentas de prueba en 06_seeds.sql = 72)
--  REGULAR:   51 alumnos (23 créditos, promedio 11.00 - 13.99)
--  DESTACADO: 15 alumnos (28 créditos, promedio >= 14.00)
--  ESPECIAL:   1 alumno  (11 créditos, promedio < 11.00)
--  Matrículas confirmadas de muestra: 2 (id_matricula = 2 y 3)
-- ═════════════════════════════════════════════════════════════════════════════
