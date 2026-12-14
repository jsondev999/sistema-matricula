<?php
// =============================================================================
// ENDPOINT: GET /api/cola/posicion.php
// Visualizar en qué posición de la cola se encuentra (polling 5s)
// Limpia turnos vencidos ejecutando sp_cancelar_reserva_timeout en MySQL
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

$estudiante = verificar_token();
$pdo = Database::getConnection();

// 0. Liberar automáticamente las reservas de turnos expirados mediante SP
$stmtVencidos = $pdo->query("
    SELECT id_estudiante
    FROM cola_virtual
    WHERE estado_turno IN ('TURNO_HABILITADO', 'EN_MATRICULA')
      AND fecha_expiracion IS NOT NULL
      AND fecha_expiracion <= NOW()
");
$vencidos = $stmtVencidos->fetchAll();

if (!empty($vencidos)) {
    $stmtCancel = $pdo->prepare("CALL sp_cancelar_reserva_timeout(:id_est, @cod, @msj)");
    foreach ($vencidos as $row) {
        $stmtCancel->execute([':id_est' => (int)$row['id_estudiante']]);
        $stmtCancel->closeCursor();
    }
}

// 1. Consultar estado en cola del estudiante autenticado
$stmt = $pdo->prepare("
    SELECT id_cola, posicion, estado_turno, fecha_inicio_turno, fecha_expiracion,
           TIMESTAMPDIFF(SECOND, NOW(), fecha_expiracion) AS segundos_restantes
    FROM cola_virtual
    WHERE id_estudiante = ?
");
$stmt->execute([$estudiante['id_estudiante']]);
$cola = $stmt->fetch();

if (!$cola) {
    json_error("No se encuentra registrado en la cola virtual.", 404, ['redirect' => '/cola-virtual']);
}

// Consultar métricas globales de la cola para la UI
$stmtStats = $pdo->query("
    SELECT
        COUNT(*) AS total_en_cola,
        MIN(CASE WHEN estado_turno IN ('TURNO_HABILITADO', 'EN_MATRICULA') THEN id_cola END) AS id_cola_atencion
    FROM cola_virtual
    WHERE estado_turno IN ('EN_ESPERA', 'TURNO_HABILITADO', 'EN_MATRICULA')
");
$statsCola = $stmtStats->fetch() ?: ['total_en_cola' => 0, 'id_cola_atencion' => null];
$totalEnCola = (int)($statsCola['total_en_cola'] ?? 0);
$turnoEnAtencion = $statsCola['id_cola_atencion'] !== null ? (int)$statsCola['id_cola_atencion'] : (int)$cola['id_cola'];

// 2a. Estados terminales
if ($cola['estado_turno'] === 'EXPIRADO') {
    json_error("Su turno expiró. Sus reservas temporales fueron liberadas y puede reingresar a la cola.", 410, [
        'expirado' => true,
        'redirect' => '/cola-virtual'
    ]);
}

if ($cola['estado_turno'] === 'FINALIZADO') {
    json_response([
        'posicion'          => 0,
        'estado_turno'      => 'FINALIZADO',
        'turno_activo'      => false,
        'espera_estimada'   => 'Matrícula completada',
        'turno_en_atencion' => $turnoEnAtencion,
        'personas_delante'  => 0,
        'total_en_cola'     => $totalEnCola,
        'redirect'          => '/confirmacion'
    ]);
}

// 2b. Si el turno ya estaba habilitado, devolver tiempo restante real
if ($cola['estado_turno'] === 'TURNO_HABILITADO' || $cola['estado_turno'] === 'EN_MATRICULA') {
    $segundosRestantes = (int)($cola['segundos_restantes'] ?? 0);

    if ($segundosRestantes <= 0) {
        $stmtCancel = $pdo->prepare("CALL sp_cancelar_reserva_timeout(:id_est, @cod, @msj)");
        $stmtCancel->execute([':id_est' => $estudiante['id_estudiante']]);
        $stmtCancel->closeCursor();

        json_error("Su tiempo de sesión de 5 minutos ha expirado. Sus reservas temporales han sido liberadas.", 408, [
            'expirado' => true,
            'redirect' => '/cola-virtual'
        ]);
    }

    json_response([
        'posicion'           => 1,
        'estado_turno'       => $cola['estado_turno'],
        'turno_activo'       => true,
        'segundos_restantes' => $segundosRestantes,
        'espera_estimada'    => '¡Es tu turno!',
        'turno_en_atencion'  => (int)$cola['id_cola'],
        'personas_delante'   => 0,
        'total_en_cola'      => max(1, $totalEnCola)
    ]);
}

// 3. Si aún está en espera, recalcular cuántos activos hay delante
$posicion = (int)$cola['posicion'];

$stmtCount = $pdo->prepare("
    SELECT COUNT(*) AS delante
    FROM cola_virtual
    WHERE estado_turno IN ('EN_ESPERA', 'TURNO_HABILITADO', 'EN_MATRICULA')
      AND id_cola < ?
");
$stmtCount->execute([$cola['id_cola']]);
$delante = (int)$stmtCount->fetch()['delante'];
$posicionActual = $delante + 1;

if ($posicionActual !== $posicion) {
    $stmtUpd = $pdo->prepare("UPDATE cola_virtual SET posicion = ? WHERE id_cola = ?");
    $stmtUpd->execute([$posicionActual, $cola['id_cola']]);
    $posicion = $posicionActual;
}

// Si llegó al puesto #1, activar el turno inmediatamente con ventana de 300 segundos
if ($posicion === 1 && $cola['estado_turno'] === 'EN_ESPERA') {
    $stmtActivar = $pdo->prepare("
        UPDATE cola_virtual
        SET estado_turno = 'TURNO_HABILITADO',
            fecha_inicio_turno = NOW(),
            fecha_expiracion = DATE_ADD(NOW(), INTERVAL 300 SECOND)
        WHERE id_cola = ?
    ");
    $stmtActivar->execute([$cola['id_cola']]);

    json_response([
        'posicion'           => 1,
        'estado_turno'       => 'TURNO_HABILITADO',
        'turno_activo'       => true,
        'segundos_restantes' => 300,
        'espera_estimada'    => '¡Es tu turno!',
        'turno_en_atencion'  => (int)$cola['id_cola'],
        'personas_delante'   => 0,
        'total_en_cola'      => max(1, $totalEnCola)
    ]);
}

$esperaMinutos = ($posicion - 1) * 2;
$esperaEstimada = $esperaMinutos <= 0 ? "Menos de 1 min" : "Aprox. {$esperaMinutos} min";

json_response([
    'posicion'           => $posicion,
    'estado_turno'       => 'EN_ESPERA',
    'turno_activo'       => false,
    'segundos_restantes' => null,
    'espera_estimada'    => $esperaEstimada,
    'turno_en_atencion'  => $turnoEnAtencion,
    'personas_delante'   => $delante,
    'total_en_cola'      => max($posicion, $totalEnCola)
]);
