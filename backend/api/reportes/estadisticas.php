<?php
// =============================================================================
// ENDPOINT: GET /api/reportes/estadisticas.php?tipo={todos|resumen|matriculados|vacantes|pagos|condicion|portafolio|docentes}
// Reportes Académicos y Gerenciales para Sustentación (PHP 8 Puro + PDO)
// Consume directamente las 6 vistas consolidadas en MySQL (vw_reporte_*)
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    json_error("Método no permitido. Utilice GET.", 405);
}

$admin = verificar_token_admin();
$pdo = Database::getConnection();

$tipo = strtolower(trim($_GET['tipo'] ?? 'todos'));
$tiposValidos = ['todos', 'resumen', 'matriculados', 'vacantes', 'pagos', 'condicion', 'portafolio', 'docentes'];

if (!in_array($tipo, $tiposValidos, true)) {
    json_error("Parámetro 'tipo' inválido. Valores permitidos: " . implode(', ', $tiposValidos), 400);
}

try {
    $resultado = [
        'generado_en' => date('Y-m-d H:i:s'),
        'tipo'        => $tipo
    ];

    // 1. Resumen KPI consolidado desde las vistas de reporte
    if ($tipo === 'todos' || $tipo === 'resumen') {
        $kpiCond = $pdo->query("
            SELECT
                COUNT(*) AS total_estudiantes_activos,
                SUM(CASE WHEN CONVERT(estado_matricula USING utf8mb4) COLLATE utf8mb4_unicode_ci = 'CONFIRMADA' THEN 1 ELSE 0 END) AS matriculas_confirmadas,
                SUM(CASE WHEN CONVERT(estado_matricula USING utf8mb4) COLLATE utf8mb4_unicode_ci = 'PROFORMA' THEN 1 ELSE 0 END) AS proformas_activas
            FROM vw_reporte_condicion_academica
        ")->fetch() ?: [];

        $kpiPagos = $pdo->query("
            SELECT
                IFNULL(SUM(monto_recaudado_efectivo), 0) AS recaudacion_total,
                SUM(CASE WHEN CONVERT(estado_pago USING utf8mb4) COLLATE utf8mb4_unicode_ci = 'PENDIENTE' THEN 1 ELSE 0 END) AS pagos_pendientes
            FROM vw_reporte_pagos_recaudacion
        ")->fetch() ?: [];

        $kpiVac = $pdo->query("
            SELECT
                IFNULL(SUM(vacantes_totales), 0) AS vacantes_totales,
                IFNULL(SUM(vacantes_disponibles), 0) AS vacantes_disponibles,
                SUM(CASE WHEN vacantes_disponibles <= 5 THEN 1 ELSE 0 END) AS secciones_criticas_o_agotadas
            FROM vw_reporte_vacantes_disponibles
        ")->fetch() ?: [];

        $kpiPort = $pdo->query("
            SELECT
                SUM(CASE WHEN documentos_pendientes = 0 THEN 1 ELSE 0 END) AS ingresantes_habilitados,
                SUM(CASE WHEN documentos_pendientes > 0 THEN 1 ELSE 0 END) AS ingresantes_bloqueados
            FROM vw_reporte_portafolio_ingresantes
        ")->fetch() ?: [];

        $resultado['resumen_kpi'] = [
            'total_estudiantes_activos'     => (int)($kpiCond['total_estudiantes_activos'] ?? 0),
            'matriculas_confirmadas'        => (int)($kpiCond['matriculas_confirmadas'] ?? 0),
            'proformas_activas'             => (int)($kpiCond['proformas_activas'] ?? 0),
            'recaudacion_total'             => (float)($kpiPagos['recaudacion_total'] ?? 0),
            'pagos_pendientes'              => (int)($kpiPagos['pagos_pendientes'] ?? 0),
            'vacantes_totales'              => (int)($kpiVac['vacantes_totales'] ?? 0),
            'vacantes_disponibles'          => (int)($kpiVac['vacantes_disponibles'] ?? 0),
            'secciones_criticas_o_agotadas' => (int)($kpiVac['secciones_criticas_o_agotadas'] ?? 0),
            'ingresantes_habilitados'       => (int)($kpiPort['ingresantes_habilitados'] ?? 0),
            'ingresantes_bloqueados'        => (int)($kpiPort['ingresantes_bloqueados'] ?? 0)
        ];
    }

    // 2. Matriculados por curso y sección
    if ($tipo === 'todos' || $tipo === 'matriculados') {
        $resultado['matriculados_curso'] = $pdo->query("
            SELECT * FROM vw_reporte_matriculados_curso
            ORDER BY ciclo ASC, codigo_curso ASC, grupo ASC
        ")->fetchAll();
    }

    // 3. Vacantes disponibles y alertas
    if ($tipo === 'todos' || $tipo === 'vacantes') {
        $resultado['vacantes_disponibles'] = $pdo->query("
            SELECT * FROM vw_reporte_vacantes_disponibles
            ORDER BY vacantes_disponibles ASC, codigo_curso ASC
        ")->fetchAll();
    }

    // 4. Pagos y recaudación
    if ($tipo === 'todos' || $tipo === 'pagos') {
        $resultado['pagos_resumen'] = $pdo->query("
            SELECT
                estado_pago,
                COUNT(*) AS cantidad,
                IFNULL(SUM(monto), 0) AS monto_total
            FROM vw_reporte_pagos_recaudacion
            GROUP BY estado_pago
            ORDER BY FIELD(estado_pago, 'PAGADO', 'EXONERADO', 'PENDIENTE', 'RECHAZADO')
        ")->fetchAll();

        $resultado['pagos_recaudacion'] = $pdo->query("
            SELECT * FROM vw_reporte_pagos_recaudacion
            ORDER BY FIELD(estado_pago, 'PAGADO', 'PENDIENTE', 'EXONERADO', 'RECHAZADO'), fecha_pago DESC
        ")->fetchAll();
    }

    // 5. Condición académica y créditos
    if ($tipo === 'todos' || $tipo === 'condicion') {
        $resultado['condicion_resumen'] = $pdo->query("
            SELECT
                condicion_academica,
                COUNT(*) AS total_estudiantes,
                ROUND(AVG(promedio_ponderado), 2) AS promedio_general,
                SUM(CASE WHEN CONVERT(estado_matricula USING utf8mb4) COLLATE utf8mb4_unicode_ci = 'CONFIRMADA' THEN 1 ELSE 0 END) AS confirmados
            FROM vw_reporte_condicion_academica
            GROUP BY condicion_academica
            ORDER BY FIELD(condicion_academica, 'DESTACADO', 'REGULAR', 'ESPECIAL')
        ")->fetchAll();

        $resultado['condicion_detalle'] = $pdo->query("
            SELECT * FROM vw_reporte_condicion_academica
            ORDER BY FIELD(CONVERT(estado_matricula USING utf8mb4) COLLATE utf8mb4_unicode_ci, 'CONFIRMADA', 'PROFORMA', 'CANCELADA', 'NO_INICIADA'), promedio_ponderado DESC
            LIMIT 50
        ")->fetchAll();
    }

    // 6. Portafolio de ingresantes
    if ($tipo === 'todos' || $tipo === 'portafolio') {
        $resultado['portafolio_ingresantes'] = $pdo->query("
            SELECT * FROM vw_reporte_portafolio_ingresantes
            ORDER BY estado_portafolio ASC, codigo_estudiante ASC
        ")->fetchAll();
    }

    // 7. Carga académica por docente
    if ($tipo === 'todos' || $tipo === 'docentes') {
        $resultado['carga_docente'] = $pdo->query("
            SELECT * FROM vw_reporte_carga_docente
            ORDER BY alumnos_confirmados DESC, total_secciones DESC
        ")->fetchAll();
    }

    json_response($resultado);
} catch (PDOException $e) {
    json_error("Error al consultar los reportes en la base de datos: " . $e->getMessage(), 500);
}
