<?php
// =============================================================================
// ENDPOINT: POST /api/auth/logout.php
// Cierre de sesión: revoca el token, libera reservas temporales y retira de la cola
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

$salioDeCola = false;
$token = extraer_token_request(false);

if ($token !== '') {
    $partes = explode('.', $token);
    if (count($partes) === 2) {
        list($b64, $firma) = $partes;
        $firmaEsperada = hash_hmac('sha256', $b64, SECRET_KEY);

        if (hash_equals($firmaEsperada, $firma)) {
            $payload = json_decode(base64_decode($b64), true);
            $idEstudiante = (int)($payload['id'] ?? 0);
            $role = $payload['role'] ?? 'estudiante';

            if ($role === 'estudiante' && $idEstudiante > 0) {
                try {
                    $pdo = Database::getConnection();

                    // 1. Si tenía proforma temporal abierta, liberar vacantes reservadas
                    $stmtCancel = $pdo->prepare("CALL sp_cancelar_reserva_timeout(:id_est, @cod, @msj)");
                    $stmtCancel->execute([':id_est' => $idEstudiante]);
                    $stmtCancel->closeCursor();

                    // 2. Retirar de la cola virtual (si no finalizó matrícula) para que avancen los siguientes
                    $stmtDelCola = $pdo->prepare("DELETE FROM cola_virtual WHERE id_estudiante = ? AND estado_turno <> 'FINALIZADO'");
                    $stmtDelCola->execute([$idEstudiante]);

                    $salioDeCola = true;
                } catch (Throwable $e) {
                    // Nunca bloquear el cierre de sesión si ocurre un fallo transitorio de BD
                }
            }
        }
    }
}

$tokenRevocado = revocar_token_actual();

json_response([
    'mensaje'        => 'Sesión cerrada satisfactoriamente.',
    'token_revocado' => $tokenRevocado,
    'salio_de_cola'  => $salioDeCola
]);
