<?php
// =============================================================================
// ENDPOINT: POST /api/auth/logout.php
// Cierre de sesión del estudiante e invalidación del token en el servidor
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

$tokenRevocado = revocar_token_actual();

json_response([
    'mensaje'        => 'Sesión cerrada satisfactoriamente.',
    'token_revocado' => $tokenRevocado
]);
