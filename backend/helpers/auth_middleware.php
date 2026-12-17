<?php
// =============================================================================
// MIDDLEWARE DE AUTENTICACIÓN, EXPIRACIÓN Y REVOCACIÓN DE TOKENS EN PHP 8
// =============================================================================

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/response.php';

const SECRET_KEY = 'UNJBG_ESIS_SISTEMA_MATRICULA_2026_SECRET_KEY';
const TOKEN_TTL_SECONDS = 7200; // 2 horas de vigencia por sesión

function generar_token(int $id_estudiante, string $codigo): string {
    $payload = [
        'id'        => $id_estudiante,
        'codigo'    => $codigo,
        'role'      => 'estudiante',
        'timestamp' => time()
    ];
    $json = json_encode($payload);
    $b64 = base64_encode($json);
    $firma = hash_hmac('sha256', $b64, SECRET_KEY);
    return $b64 . '.' . $firma;
}

function generar_token_admin(): string {
    $payload = [
        'id'        => 0,
        'codigo'    => 'ADMIN',
        'role'      => 'admin',
        'timestamp' => time()
    ];
    $json = json_encode($payload);
    $b64 = base64_encode($json);
    $firma = hash_hmac('sha256', $b64, SECRET_KEY);
    return $b64 . '.' . $firma;
}

function extraer_token_request(bool $allowQueryToken = false): string {
    $headers = function_exists('getallheaders') ? getallheaders() : [];
    $authHeader = $headers['Authorization']
        ?? $headers['authorization']
        ?? $_SERVER['HTTP_AUTHORIZATION']
        ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
        ?? '';

    if (!empty($authHeader) && preg_match('/Bearer\s(\S+)/', $authHeader, $matches)) {
        return trim($matches[1]);
    }

    if ($allowQueryToken && !empty($_GET['token'])) {
        return trim((string)$_GET['token']);
    }

    return '';
}

function ruta_tokens_revocados(): string {
    return sys_get_temp_dir() . DIRECTORY_SEPARATOR . 'unjbg_revoked_tokens.json';
}

function obtener_tokens_revocados(): array {
    $ruta = ruta_tokens_revocados();
    if (!is_file($ruta)) {
        return [];
    }

    $raw = @file_get_contents($ruta);
    $data = $raw ? json_decode($raw, true) : [];
    if (!is_array($data)) {
        return [];
    }

    $ahora = time();
    return array_filter($data, static fn($exp) => is_int($exp) && $exp > $ahora);
}

function es_token_revocado(string $token): bool {
    $hash = hash('sha256', $token);
    $revocados = obtener_tokens_revocados();
    return isset($revocados[$hash]);
}

function revocar_token_actual(): bool {
    $token = extraer_token_request(false);
    if ($token === '') {
        return false;
    }

    $revocados = obtener_tokens_revocados();
    $expiracion = time() + TOKEN_TTL_SECONDS;

    $partes = explode('.', $token);
    if (count($partes) === 2) {
        $payload = json_decode(base64_decode($partes[0]), true);
        if (isset($payload['timestamp'])) {
            $expiracion = (int)$payload['timestamp'] + TOKEN_TTL_SECONDS;
        }
    }

    $revocados[hash('sha256', $token)] = $expiracion;
    @file_put_contents(ruta_tokens_revocados(), json_encode($revocados), LOCK_EX);
    return true;
}

function validar_payload_token(bool $allowQueryToken = false): array {
    $token = extraer_token_request($allowQueryToken);
    if ($token === '') {
        json_error("Token de autorización no proporcionado o inválido.", 401);
    }

    $partes = explode('.', $token);
    if (count($partes) !== 2) {
        json_error("Formato de token inválido.", 401);
    }

    list($b64, $firma) = $partes;
    $firmaEsperada = hash_hmac('sha256', $b64, SECRET_KEY);

    if (!hash_equals($firmaEsperada, $firma)) {
        json_error("Firma de autenticación no válida.", 401);
    }

    $payload = json_decode(base64_decode($b64), true);
    if (!isset($payload['id'], $payload['timestamp'])) {
        json_error("Contenido de sesión corrupto.", 401);
    }

    if ((time() - (int)$payload['timestamp']) > TOKEN_TTL_SECONDS) {
        json_error("Su sesión ha expirado. Inicie sesión nuevamente.", 401);
    }

    if (es_token_revocado($token)) {
        json_error("La sesión fue cerrada. Inicie sesión nuevamente.", 401);
    }

    return $payload;
}

function verificar_token(bool $allowQueryToken = false): array {
    $payload = validar_payload_token($allowQueryToken);
    if (($payload['role'] ?? 'estudiante') !== 'estudiante') {
        json_error("Token inválido para operaciones de estudiante.", 403);
    }

    // Verificar en BD que el estudiante siga activo
    $pdo = Database::getConnection();
    $stmt = $pdo->prepare("SELECT id_estudiante, codigo, nombres, apellidos, id_escuela, es_ingresante, condicion_academica, promedio_ponderado, creditos_permitidos, estado FROM estudiante WHERE id_estudiante = ? AND estado = 'ACTIVO'");
    $stmt->execute([$payload['id']]);
    $estudiante = $stmt->fetch();

    if (!$estudiante) {
        json_error("Usuario no encontrado o inactivo.", 401);
    }

    return $estudiante;
}

function verificar_token_admin(): array {
    $payload = validar_payload_token(false);
    if (($payload['role'] ?? 'estudiante') !== 'admin') {
        json_error("Acceso restringido únicamente a Dirección Académica / Administrador.", 403);
    }

    return [
        'id_estudiante'       => 0,
        'codigo'              => 'ADMIN',
        'role'                => 'admin',
        'nombres'             => 'Dirección Académica',
        'apellidos'           => '(Administrador)',
        'condicion_academica' => 'ADMIN'
    ];
}
