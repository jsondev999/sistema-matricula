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

// 0. Liberar automáticamente las reservas de turnos expirados de forma atómica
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

// Consultar total activo en la cola para la UI
$stmtStats = $pdo->query("
    SELECT COUNT(*) AS total_en_cola
    FROM cola_virtual
    WHERE estado_turno IN ('EN_ESPERA', 'TURNO_HABILITADO', 'EN_MATRICULA')
");
$statsCola = $stmtStats->fetch() ?: ['total_en_cola' => 0];
$totalEnCola = (int)($statsCola['total_en_cola'] ?? 0);

// 2a. Estados terminales
if ($cola['estado_turno'] === 'EXPIRADO') {
    json_error("Su turno expiró. Sus reservas temporales fueron liberadas y puede reingresar a la cola.", 410, [
        'expirado' => true,
        'redirect' => '/cola-virtual'
    ]);
}

if ($cola['estado_turno'] === 'FINALIZADO') {
    json_response([
        'posicion'         => 0,
        'numero_turno'     => 0,
        'estado_turno'     => 'FINALIZADO',
        'turno_activo'     => false,
        'espera_estimada'  => 'Matrícula completada',
        'personas_delante' => 0,
        'total_en_cola'    => $totalEnCola,
        'redirect'         => '/confirmacion'
    ]);
}

// 2b. Si el turno ya estaba habilitado, devolver tiempo restante real
if ($cola['estado_turno'] === 'TURNO_HABILITADO' || $cola['estado_turno'] === 'EN_MATRICULA') {
    $segundosRestantes = (int)($cola['segundos_restantes'] ?? 0);

    // Compatibilidad con BD previa: ventana TURNO_HABILITADO máximo 60 segundos
    if ($cola['estado_turno'] === 'TURNO_HABILITADO' && $segundosRestantes > 60) {
        $stmtAcotar = $pdo->prepare("
            UPDATE cola_virtual
            SET fecha_expiracion = DATE_ADD(NOW(), INTERVAL 60 SECOND)
            WHERE id_cola = ?
        ");
        $stmtAcotar->execute([$cola['id_cola']]);
        $segundosRestantes = 60;
    }

    if ($segundosRestantes <= 0) {
        $stmtMarkExp = $pdo->prepare("
            UPDATE cola_virtual
            SET estado_turno = 'EXPIRADO'
            WHERE id_cola = ?
              AND estado_turno IN ('TURNO_HABILITADO', 'EN_MATRICULA')
              AND fecha_expiracion IS NOT NULL
              AND fecha_expiracion <= NOW()
        ");
        $stmtMarkExp->execute([(int)$cola['id_cola']]);

        if ($stmtMarkExp->rowCount() > 0) {
            $stmtCancel = $pdo->prepare("CALL sp_cancelar_reserva_timeout(:id_est, @cod, @msj)");
            $stmtCancel->execute([':id_est' => $estudiante['id_estudiante']]);
            $stmtCancel->closeCursor();

            $msgExpiracion = $cola['estado_turno'] === 'TURNO_HABILITADO'
                ? "Su tiempo de 1 minuto para ingresar al portal ha expirado. Puede reingresar a la cola."
                : "Su tiempo de sesión de 5 minutos ha expirado. Sus reservas temporales han sido liberadas.";

            json_error($msgExpiracion, 408, [
                'expirado' => true,
                'redirect' => '/cola-virtual'
            ]);
        }

        // Si otra petición concurrente acaba de renovar/promover el turno, devolver el estado fresco
        $stmt->execute([$estudiante['id_estudiante']]);
        $colaFresca = $stmt->fetch();
        if ($colaFresca && in_array($colaFresca['estado_turno'], ['TURNO_HABILITADO', 'EN_MATRICULA'], true) && (int)$colaFresca['segundos_restantes'] > 0) {
            json_response([
                'posicion'           => 1,
                'numero_turno'       => 1,
                'estado_turno'       => $colaFresca['estado_turno'],
                'turno_activo'       => true,
                'segundos_restantes' => (int)$colaFresca['segundos_restantes'],
                'espera_estimada'    => '¡Es tu turno!',
                'personas_delante'   => 0,
                'total_en_cola'      => max(1, $totalEnCola)
            ]);
        }

        json_error("Su turno ha expirado. Puede reingresar a la cola.", 408, [
            'expirado' => true,
            'redirect' => '/cola-virtual'
        ]);
    }

    json_response([
        'posicion'           => 1,
        'numero_turno'       => 1,
        'estado_turno'       => $cola['estado_turno'],
        'turno_activo'       => true,
        'segundos_restantes' => $segundosRestantes,
        'espera_estimada'    => '¡Es tu turno!',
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

// Si llegó al puesto #1, activar el turno inmediatamente con ventana de 60 segundos para ingresar al portal
if ($posicion === 1 && $cola['estado_turno'] === 'EN_ESPERA') {
    $stmtActivar = $pdo->prepare("
        UPDATE cola_virtual
        SET estado_turno = 'TURNO_HABILITADO',
            fecha_inicio_turno = NOW(),
            fecha_expiracion = DATE_ADD(NOW(), INTERVAL 60 SECOND)
        WHERE id_cola = ?
    ");
    $stmtActivar->execute([$cola['id_cola']]);

    json_response([
        'posicion'           => 1,
        'numero_turno'       => 1,
        'estado_turno'       => 'TURNO_HABILITADO',
        'turno_activo'       => true,
        'segundos_restantes' => 60,
        'espera_estimada'    => '¡Es tu turno!',
        'personas_delante'   => 0,
        'total_en_cola'      => max(1, $totalEnCola)
    ]);
}

$esperaMinutos = ($posicion - 1) * 2;
$esperaEstimada = $esperaMinutos <= 0 ? "Menos de 1 min" : "Aprox. {$esperaMinutos} min";

json_response([
    'posicion'           => $posicion,
    'numero_turno'       => $posicion,
    'estado_turno'       => 'EN_ESPERA',
    'turno_activo'       => false,
    'segundos_restantes' => null,
    'espera_estimada'    => $esperaEstimada,
    'personas_delante'   => $delante,
    'total_en_cola'      => max($posicion, $totalEnCola)
]);
