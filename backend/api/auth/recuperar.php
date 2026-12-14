<?php
// =============================================================================
// ENDPOINT: POST /api/auth/recuperar.php
// Solicitud de token temporal y actualización segura de contraseña (RF-03)
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error("Método no permitido. Utilice POST.", 405);
}

$input = get_json_input();
$codigo            = trim($input['codigo'] ?? '');
$correo            = trim($input['correo'] ?? '');
$tokenRecuperacion = trim($input['token_recuperacion'] ?? '');
$nuevaPassword     = trim($input['nueva_password'] ?? '');

$pdo = Database::getConnection();

// Flujo B: Confirmar restablecimiento con token temporal y nueva contraseña
if ($tokenRecuperacion !== '' || $nuevaPassword !== '') {
    if ($codigo === '' || $tokenRecuperacion === '' || $nuevaPassword === '') {
        json_error("Debe proporcionar código, token de recuperación y la nueva contraseña.", 400);
    }

    if (strlen($nuevaPassword) < 6) {
        json_error("La nueva contraseña debe tener al menos 6 caracteres.", 422);
    }

    $partes = explode('.', $tokenRecuperacion);
    if (count($partes) !== 2) {
        json_error("Token de recuperación inválido.", 401);
    }

    list($b64, $firma) = $partes;
    $firmaEsperada = hash_hmac('sha256', $b64, SECRET_KEY);
    if (!hash_equals($firmaEsperada, $firma)) {
        json_error("Firma de token de recuperación no válida.", 401);
    }

    $payload = json_decode(base64_decode($b64), true);
    if (
        !isset($payload['id'], $payload['codigo'], $payload['exp'], $payload['purpose']) ||
        $payload['purpose'] !== 'password_reset' ||
        $payload['codigo'] !== $codigo
    ) {
        json_error("El token no corresponde al estudiante solicitado.", 401);
    }

    if ((int)$payload['exp'] < time()) {
        json_error("El token de recuperación ha expirado. Solicite uno nuevo.", 401);
    }

    $nuevoHash = password_hash($nuevaPassword, PASSWORD_BCRYPT);
    $stmtUpd = $pdo->prepare("UPDATE estudiante SET password_hash = ? WHERE id_estudiante = ? AND codigo = ? AND estado = 'ACTIVO'");
    $stmtUpd->execute([$nuevoHash, (int)$payload['id'], $codigo]);

    if ($stmtUpd->rowCount() === 0) {
        json_error("No se pudo actualizar la contraseña del estudiante.", 404);
    }

    json_response([
        'mensaje' => 'Contraseña actualizada correctamente. Ya puede iniciar sesión con su nueva clave.'
    ]);
}

// Flujo A: Validar código + correo institucional y generar token temporal (15 min)
if ($codigo === '' || $correo === '') {
    json_error("Debe proporcionar su código universitario y correo institucional.", 400);
}

$stmt = $pdo->prepare("SELECT id_estudiante, codigo, nombres, correo_institucional FROM estudiante WHERE codigo = ? AND correo_institucional = ? AND estado = 'ACTIVO'");
$stmt->execute([$codigo, $correo]);
$estudiante = $stmt->fetch();

if (!$estudiante) {
    json_error("No se encontró coincidencia entre el código universitario y el correo proporcionado.", 404);
}

$payloadReset = [
    'id'      => (int)$estudiante['id_estudiante'],
    'codigo'  => $estudiante['codigo'],
    'purpose' => 'password_reset',
    'exp'     => time() + 900
];
$b64Reset = base64_encode(json_encode($payloadReset));
$tokenReset = $b64Reset . '.' . hash_hmac('sha256', $b64Reset, SECRET_KEY);

json_response([
    'mensaje'            => "Se ha generado un token temporal de restablecimiento para {$estudiante['correo_institucional']}.",
    'token_recuperacion' => $tokenReset,
    'expira_en_segundos' => 900
]);
