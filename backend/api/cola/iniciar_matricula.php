<?php
// =============================================================================
// ENDPOINT: POST /api/cola/iniciar_matricula.php
// Convierte TURNO_HABILITADO (ventana de 1 min) en EN_MATRICULA (5 min / 300s)
// cuando el estudiante ingresa al panel de selección de cursos.
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error("Método no permitido. Utilice POST.", 405);
}

$estudiante = verificar_token();
$pdo = Database::getConnection();

$stmt = $pdo->prepare("
    SELECT id_cola, estado_turno, fecha_expiracion,
           TIMESTAMPDIFF(SECOND, NOW(), fecha_expiracion) AS segundos_restantes
    FROM cola_virtual
    WHERE id_estudiante = ?
");
$stmt->execute([$estudiante['id_estudiante']]);
$cola = $stmt->fetch();

if (!$cola || $cola['estado_turno'] === 'EN_ESPERA') {
    json_error("Aún no cuenta con un turno habilitado para ingresar a matrícula.", 403, [
        'redirect' => '/cola-virtual'
    ]);
}

if ($cola['estado_turno'] === 'FINALIZADO') {
    json_response([
        'estado_turno' => 'FINALIZADO',
        'redirect'     => '/confirmacion'
    ]);
}

if ($cola['estado_turno'] === 'EXPIRADO' || ($cola['fecha_expiracion'] !== null && (int)$cola['segundos_restantes'] <= 0)) {
    $stmtCancel = $pdo->prepare("CALL sp_cancelar_reserva_timeout(:id_est, @cod, @msj)");
    $stmtCancel->execute([':id_est' => $estudiante['id_estudiante']]);
    $stmtCancel->closeCursor();

    json_error("Su tiempo para ingresar al portal ha expirado. Debe reingresar a la cola virtual.", 408, [
        'expirado' => true,
        'redirect' => '/cola-virtual'
    ]);
}

if ($cola['estado_turno'] === 'TURNO_HABILITADO') {
    $stmtUpd = $pdo->prepare("
        UPDATE cola_virtual
        SET estado_turno = 'EN_MATRICULA',
            fecha_inicio_turno = NOW(),
            fecha_expiracion = DATE_ADD(NOW(), INTERVAL 300 SECOND)
        WHERE id_cola = ?
    ");
    $stmtUpd->execute([$cola['id_cola']]);

    json_response([
        'estado_turno'       => 'EN_MATRICULA',
        'segundos_restantes' => 300,
        'mensaje'            => 'Sesión de matrícula iniciada. Dispone de 5 minutos.'
    ]);
}

// Si ya estaba en EN_MATRICULA, conservar el tiempo restante real (sin reiniciar el reloj)
json_response([
    'estado_turno'       => 'EN_MATRICULA',
    'segundos_restantes' => max(1, (int)$cola['segundos_restantes']),
    'mensaje'            => 'Sesión de matrícula en curso.'
]);
