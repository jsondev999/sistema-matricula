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
