<?php
// =============================================================================
// ENDPOINT: GET /api/matricula/perfil.php
// Consulta datos académicos del estudiante, periodo y proforma vía SP
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

$estudiante = verificar_token();
$pdo = Database::getConnection();

// 1. Consultar periodo activo
$stmtP = $pdo->query("SELECT id_periodo, codigo, nombre FROM periodo_academico WHERE estado = 'ACTIVO' LIMIT 1");
$periodo = $stmtP->fetch() ?: ['id_periodo' => 1, 'codigo' => '2026-II', 'nombre' => 'Semestre 2026-II'];

// 2. Obtener, crear o reactivar proforma mediante procedimiento almacenado
$stmtSp = $pdo->prepare("CALL sp_obtener_o_crear_proforma(:id_est, :id_per, @id_mat, @est_mat, @cod, @msj)");
$stmtSp->execute([
    ':id_est' => $estudiante['id_estudiante'],
    ':id_per' => (int)$periodo['id_periodo']
]);
$stmtSp->closeCursor();

$resSp = $pdo->query("SELECT @id_mat AS id_matricula, @cod AS codigo, @msj AS mensaje")->fetch();
$idMatricula = (int)($resSp['id_matricula'] ?? 0);

$stmtM = $pdo->prepare("
    SELECT id_matricula, total_creditos, monto_total, estado, es_editable, fecha_confirmacion, codigo_verificacion
    FROM matricula
    WHERE id_matricula = ?
");
$stmtM->execute([$idMatricula]);
$matricula = $stmtM->fetch();

// 3. Consultar datos institucionales completos
$stmtD = $pdo->prepare("
    SELECT e.id_estudiante, e.codigo, e.dni, e.nombres, e.apellidos, e.correo_institucional,
           e.condicion_academica, e.promedio_ponderado, e.creditos_permitidos, e.es_ingresante,
           ep.nombre AS escuela_profesional, f.nombre AS facultad, s.nombre AS sede
    FROM estudiante e
    INNER JOIN escuela_profesional ep ON e.id_escuela = ep.id_escuela
    INNER JOIN facultad f ON ep.id_facultad = f.id_facultad
    INNER JOIN sede s ON e.id_sede = s.id_sede
    WHERE e.id_estudiante = ?
");
$stmtD->execute([$estudiante['id_estudiante']]);
$perfil = $stmtD->fetch();

json_response([
    'estudiante' => $perfil,
    'periodo'    => $periodo,
    'matricula'  => $matricula
]);
