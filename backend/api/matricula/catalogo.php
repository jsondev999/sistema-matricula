<?php
// =============================================================================
// ENDPOINT: GET /api/matricula/catalogo.php
// Consulta asignaturas y secciones activas desde vw_catalogo_oferta_academica
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

$estudiante = verificar_token();
$pdo = Database::getConnection();

// 1. Consultar toda la oferta académica activa desde la vista consolidada
$stmtOferta = $pdo->query("
    SELECT id_seccion, id_curso, codigo_curso, nombre_curso, ciclo, creditos,
           horas_teoria, horas_practica, grupo, turno,
           vacantes_totales, vacantes_disponibles, estado_seccion, docente_nombre
    FROM vw_catalogo_oferta_academica
    ORDER BY ciclo ASC, codigo_curso ASC, grupo ASC
");
$filasOferta = $stmtOferta->fetchAll();

// 2. Consultar todos los horarios del periodo activo en una sola consulta (sin N+1)
$stmtHorarios = $pdo->query("
    SELECT hs.id_horario, hs.id_seccion, hs.dia_semana,
           TIME_FORMAT(hs.hora_inicio, '%H:%i') AS hora_inicio,
           TIME_FORMAT(hs.hora_fin, '%H:%i') AS hora_fin,
           hs.aula
    FROM horario_seccion hs
    INNER JOIN seccion s ON hs.id_seccion = s.id_seccion
    INNER JOIN periodo_academico p ON s.id_periodo = p.id_periodo
    WHERE p.estado = 'ACTIVO'
    ORDER BY FIELD(hs.dia_semana, 'LUNES', 'MARTES', 'MIERCOLES', 'JUEVES', 'VIERNES', 'SABADO'), hs.hora_inicio ASC
");
$todosHorarios = $stmtHorarios->fetchAll();

$horariosPorSeccion = [];
foreach ($todosHorarios as $h) {
    $idSec = (int)$h['id_seccion'];
    unset($h['id_seccion']);
    $horariosPorSeccion[$idSec][] = $h;
}

// 3. Agrupar secciones por asignatura manteniendo la estructura JSON esperada
$cursosMap = [];
foreach ($filasOferta as $row) {
    $idCurso = (int)$row['id_curso'];
    if (!isset($cursosMap[$idCurso])) {
        $cursosMap[$idCurso] = [
            'id_curso'       => $idCurso,
            'codigo'         => $row['codigo_curso'],
            'nombre'         => $row['nombre_curso'],
            'ciclo'          => (int)$row['ciclo'],
            'creditos'       => (int)$row['creditos'],
            'horas_teoria'   => (int)$row['horas_teoria'],
            'horas_practica' => (int)$row['horas_practica'],
            'es_adelanto'    => ((int)$row['ciclo'] >= 6),
            'secciones'      => []
        ];
    }

    $idSeccion = (int)$row['id_seccion'];
    $cursosMap[$idCurso]['secciones'][] = [
        'id_seccion'           => $idSeccion,
        'id_curso'             => $idCurso,
        'grupo'                => $row['grupo'],
        'turno'                => $row['turno'],
        'vacantes_totales'     => (int)$row['vacantes_totales'],
        'vacantes_disponibles' => (int)$row['vacantes_disponibles'],
        'estado'               => $row['estado_seccion'],
        'docente_nombre'       => $row['docente_nombre'],
        'horarios'             => $horariosPorSeccion[$idSeccion] ?? []
    ];
}

json_response(array_values($cursosMap));
