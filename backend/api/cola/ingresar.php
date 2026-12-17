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

// 0a. Limpiar turnos vencidos de forma atómica (evita race condition si corre en paralelo)
$stmtVencidos = $pdo->query("
    SELECT id_cola, id_estudiante
    FROM cola_virtual
    WHERE estado_turno IN ('TURNO_HABILITADO', 'EN_MATRICULA')
      AND fecha_expiracion IS NOT NULL
      AND fecha_expiracion <= NOW()
");
$vencidos = $stmtVencidos->fetchAll();

if (!empty($vencidos)) {
    $stmtMarkExp = $pdo->prepare("
        UPDATE cola_virtual
        SET estado_turno = 'EXPIRADO'
        WHERE id_cola = ?
          AND estado_turno IN ('TURNO_HABILITADO', 'EN_MATRICULA')
          AND fecha_expiracion IS NOT NULL
          AND fecha_expiracion <= NOW()
    ");
    $stmtCancel = $pdo->prepare("CALL sp_cancelar_reserva_timeout(:id_est, @cod, @msj)");
    foreach ($vencidos as $row) {
        $stmtMarkExp->execute([(int)$row['id_cola']]);
        if ($stmtMarkExp->rowCount() > 0) {
            $stmtCancel->execute([':id_est' => (int)$row['id_estudiante']]);
            $stmtCancel->closeCursor();
        }
    }
}

// 0b. Verificar pago/voucher obligatorio para no ingresantes (compatible incluso si SP no fue reimportado)
if (!(bool)$estudiante['es_ingresante']) {
    $stmtPer = $pdo->query("SELECT id_periodo FROM periodo_academico WHERE estado = 'ACTIVO' LIMIT 1");
    $periodo = $stmtPer->fetch();
    $idPeriodo = (int)($periodo['id_periodo'] ?? 1);

    $stmtPago = $pdo->prepare("
        SELECT COUNT(*) AS total
        FROM pago_matricula
        WHERE id_estudiante = ?
          AND id_periodo = ?
          AND estado IN ('PAGADO', 'EXONERADO')
    ");
    $stmtPago->execute([$estudiante['id_estudiante'], $idPeriodo]);
    $tienePago = (int)($stmtPago->fetch()['total'] ?? 0) > 0;

    if (!$tienePago) {
        json_error("Debe subir su voucher de pago de matrícula antes de ingresar a la cola virtual.", 402, [
            'redirect' => '/voucher'
        ]);
    }
}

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

if ($codigoRes === 402) {
    json_error($mensajeRes, 402, ['redirect' => '/voucher']);
}

if ($codigoRes === 403) {
    json_error($mensajeRes, 403, ['redirect' => '/portafolio']);
}

if ($codigoRes !== 200) {
    json_error($mensajeRes, $codigoRes);
}

// Compatibilidad con BD ya cargada previamente: acotar ventana inicial TURNO_HABILITADO a 60s
if ($estadoTurno === 'TURNO_HABILITADO' && $segundos !== null && $segundos > 60) {
    $stmtAcotar = $pdo->prepare("
        UPDATE cola_virtual
        SET fecha_expiracion = DATE_ADD(NOW(), INTERVAL 60 SECOND)
        WHERE id_estudiante = ? AND estado_turno = 'TURNO_HABILITADO'
    ");
    $stmtAcotar->execute([$estudiante['id_estudiante']]);
    $segundos = 60;
}

$turnoActivo = ($posicion === 1 && in_array($estadoTurno, ['TURNO_HABILITADO', 'EN_MATRICULA'], true));

json_response([
    'mensaje'            => $mensajeRes,
    'posicion'           => $posicion,
    'estado_turno'       => $estadoTurno,
    'turno_activo'       => $turnoActivo,
    'segundos_restantes' => $segundos
]);
