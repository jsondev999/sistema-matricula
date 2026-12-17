<?php
// =============================================================================
// ENDPOINT: POST /api/auth/login.php
// Validar código y contraseña
// Validar fecha/hora de acceso con fn_validar_cronograma
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error("Método no permitido. Utilice POST.", 405);
}

$input = get_json_input();
$codigo   = trim($input['codigo'] ?? '');
$password = trim($input['password'] ?? '');

if (empty($codigo) || empty($password)) {
    json_error("Debe ingresar su código universitario y contraseña.", 400);
}

// Acceso exclusivo de Administrador / Dirección Académica (Panel de Reportes)
if (strtoupper($codigo) === 'ADMIN') {
    $adminHash = '$2y$10$q519I/28JIMJnI/vdRC0BeaFYy5Y6az9e9i.chEEEwQlhcP11sW6m'; // admin123
    if (!password_verify($password, $adminHash)) {
        json_error("Contraseña de administrador incorrecta.", 401);
    }

    $tokenAdmin = generar_token_admin();
    json_response([
        'mensaje'       => 'Inicio de sesión administrativo exitoso.',
        'token'         => $tokenAdmin,
        'es_admin'      => true,
        'es_ingresante' => false,
        'redirect'      => '/admin-reportes',
        'estudiante'    => [
            'id_estudiante'       => 0,
            'codigo'              => 'ADMIN',
            'nombres'             => 'Dirección Académica',
            'apellidos'           => '(Administrador)',
            'condicion_academica' => 'ADMIN',
            'es_admin'            => true
        ]
    ]);
}

$pdo = Database::getConnection();

// 1. Buscar estudiante por código
$stmt = $pdo->prepare("
    SELECT e.id_estudiante, e.codigo, e.dni, e.nombres, e.apellidos, e.password_hash,
           e.id_escuela, ep.nombre AS escuela_nombre, e.id_sede, s.nombre AS sede_nombre,
           e.es_ingresante, e.condicion_academica, e.promedio_ponderado, e.creditos_permitidos, e.estado
    FROM estudiante e
    INNER JOIN escuela_profesional ep ON e.id_escuela = ep.id_escuela
    INNER JOIN sede s ON e.id_sede = s.id_sede
    WHERE e.codigo = :codigo
");
$stmt->execute([':codigo' => $codigo]);
$estudiante = $stmt->fetch();

if (!$estudiante) {
    json_error("El código universitario no se encuentra registrado.", 401);
}

if ($estudiante['estado'] !== 'ACTIVO') {
    json_error("El estudiante no se encuentra en estado ACTIVO en este periodo.", 403);
}

// 2. Validar contraseña estrictamente contra el hash Bcrypt almacenado
$passwordValido = password_verify($password, $estudiante['password_hash']);
if (!$passwordValido) {
    json_error("Contraseña incorrecta. Intente nuevamente.", 401);
}

// 3. Evaluar cronograma con la función determinística en MySQL
$stmtCrono = $pdo->prepare("SELECT fn_validar_cronograma(:escuela, :ingresante) AS dentro_cronograma");
$stmtCrono->execute([
    ':escuela'    => $estudiante['id_escuela'],
    ':ingresante' => $estudiante['es_ingresante'] ? 1 : 0
]);
$cronoRes = $stmtCrono->fetch();
$dentroCronograma = (bool)($cronoRes['dentro_cronograma'] ?? false);

if (!$dentroCronograma) {
    // Consultar el horario asignado para mostrarlo en el mensaje
    $stmtH = $pdo->prepare("
        SELECT fecha_inicio, fecha_fin 
        FROM cronograma_matricula 
        WHERE id_escuela = :escuela 
          AND (condicion_estudiante = :condicion OR condicion_estudiante = 'TODOS')
          AND estado = 'ACTIVO'
        ORDER BY fecha_inicio ASC LIMIT 1
    ");
    $stmtH->execute([
        ':escuela'   => $estudiante['id_escuela'],
        ':condicion' => $estudiante['es_ingresante'] ? 'INGRESANTE' : 'REGULAR'
    ]);
    $horario = $stmtH->fetch();

    $msjTurno = $horario 
        ? "Su turno según cronograma es del {$horario['fecha_inicio']} al {$horario['fecha_fin']}." 
        : "No tiene un cronograma de matrícula activo asignado.";

    json_error("Acceso no permitido por cronograma. " . $msjTurno, 403, [
        'dentro_cronograma' => false,
        'horario'           => $horario
    ]);
}

// 4. Evaluar si tiene pago de matrícula validado en el periodo activo
$stmtPer = $pdo->query("SELECT id_periodo FROM periodo_academico WHERE estado = 'ACTIVO' LIMIT 1");
$periodo = $stmtPer->fetch();
$idPeriodo = (int)($periodo['id_periodo'] ?? 1);

$stmtPago = $pdo->prepare("
    SELECT COUNT(*) AS total
    FROM pago_matricula
    WHERE id_estudiante = :id_est
      AND id_periodo = :id_per
      AND estado IN ('PAGADO', 'EXONERADO')
");
$stmtPago->execute([
    ':id_est' => $estudiante['id_estudiante'],
    ':id_per' => $idPeriodo
]);
$pagoValidado = (int)($stmtPago->fetch()['total'] ?? 0) > 0;

// 5. Generar Token de sesión
$token = generar_token($estudiante['id_estudiante'], $estudiante['codigo']);

// Eliminar el hash de la respuesta
unset($estudiante['password_hash']);

// Determinar redirección inicial
if ($estudiante['es_ingresante']) {
    $rutaRedirect = '/portafolio';
} elseif (!$pagoValidado) {
    $rutaRedirect = '/voucher';
} else {
    $rutaRedirect = '/cola-virtual';
}

json_response([
    'mensaje'       => "Inicio de sesión exitoso. Bienvenido, {$estudiante['nombres']}.",
    'token'         => $token,
    'estudiante'    => $estudiante,
    'es_ingresante' => (bool)$estudiante['es_ingresante'],
    'pago_validado' => $pagoValidado,
    'redirect'      => $rutaRedirect
]);
