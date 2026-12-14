<?php
// =============================================================================
// ENDPOINT: POST /api/cola/ingresar.php
// Invoca sp_ingresar_cola_virtual para validar portafolio de ingresante,
// asignar ticket correlativo con bloqueo y asegurar proforma en MySQL.
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

$estudiante = verificar_token();
$pdo = Database::getConnection();

$stmt = $pdo->prepare("CALL sp_ingresar_cola_virtual(:id_est, @pos, @estado, @seg, @cod, @msj)");
$stmt->execute([':id_est' => $estudiante['id_estudiante']]);
$stmt->closeCursor();

$res = $pdo->query("
    SELECT @pos AS posicion, @estado AS estado_turno, @seg AS segundos_restantes,
           @cod AS codigo, @msj AS mensaje
")->fetch();

$codigoRes   = (int)($res['codigo'] ?? 500);
$mensajeRes  = $res['mensaje'] ?? 'Error al ingresar a la sala de espera.';
$posicion    = isset($res['posicion']) ? (int)$res['posicion'] : 0;
$estadoTurno = $res['estado_turno'] ?? 'EN_ESPERA';
$segundos    = $res['segundos_restantes'] !== null ? (int)$res['segundos_restantes'] : null;

if ($codigoRes === 403) {
    json_error($mensajeRes, 403, ['redirect' => '/portafolio']);
}

if ($codigoRes !== 200) {
    json_error($mensajeRes, $codigoRes);
}

$turnoActivo = ($posicion === 1 && in_array($estadoTurno, ['TURNO_HABILITADO', 'EN_MATRICULA'], true));

json_response([
    'mensaje'            => $mensajeRes,
    'posicion'           => $posicion,
    'estado_turno'       => $estadoTurno,
    'turno_activo'       => $turnoActivo,
    'segundos_restantes' => $segundos
]);
