<?php
// =============================================================================
// ENDPOINT: POST /api/portafolio/subir.php
// Carga de archivo JPG/PNG (máx 2MB), validación MIME real y registro vía SP
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error("Método no permitido. Utilice POST con multipart/form-data.", 405);
}

$estudiante = verificar_token();

$id_tipo_documento = isset($_POST['id_tipo_documento']) ? (int)$_POST['id_tipo_documento'] : 0;
if ($id_tipo_documento <= 0) {
    json_error("Debe especificar el id_tipo_documento a adjuntar.", 400);
}

if (!isset($_FILES['archivo']) || $_FILES['archivo']['error'] !== UPLOAD_ERR_OK) {
    json_error("No se ha enviado ningún archivo o hubo un error en la carga.", 400);
}

$file = $_FILES['archivo'];

// 1. Validar tamaño (máximo 2 MB = 2 * 1024 * 1024 bytes)
$maxBytes = 2 * 1024 * 1024;
if ($file['size'] <= 0 || $file['size'] > $maxBytes) {
    json_error("El archivo debe ser válido y no exceder el tamaño máximo de 2 MB.", 422);
}

// 2. Validar extensión y MIME real del archivo en servidor
$extension = strtolower(pathinfo($file['name'], PATHINFO_EXTENSION));
if (!in_array($extension, ['jpg', 'jpeg', 'png'], true)) {
    json_error("Formato no permitido. Solo se aceptan archivos en formato JPG o PNG.", 422);
}

$finfo = finfo_open(FILEINFO_MIME_TYPE);
$mimeType = $finfo ? finfo_file($finfo, $file['tmp_name']) : '';
if ($finfo) {
    finfo_close($finfo);
}

if (!in_array($mimeType, ['image/jpeg', 'image/png'], true) || @getimagesize($file['tmp_name']) === false) {
    json_error("El contenido del archivo no corresponde a una imagen JPG o PNG válida.", 422);
}

// 3. Crear directorio de destino con permisos seguros
$uploadDir = __DIR__ . '/../../uploads/portafolio';
if (!is_dir($uploadDir)) {
    mkdir($uploadDir, 0755, true);
}

// 4. Nombre seguro para el archivo en disco
$extNormalizada = $mimeType === 'image/png' ? 'png' : 'jpg';
$nuevoNombre = "doc_{$estudiante['id_estudiante']}_tipo_{$id_tipo_documento}_" . time() . ".{$extNormalizada}";
$rutaFisica = $uploadDir . '/' . $nuevoNombre;
$rutaRelativa = '/uploads/portafolio/' . $nuevoNombre;

if (!move_uploaded_file($file['tmp_name'], $rutaFisica)) {
    json_error("Error al guardar el archivo en el servidor de almacenamiento.", 500);
}

$formato = strtoupper($extNormalizada);
$pesoKb = max(1, (int)round($file['size'] / 1024));

// 5. Registrar documento en BD invocando sp_registrar_documento_portafolio
$pdo = Database::getConnection();
$stmt = $pdo->prepare("CALL sp_registrar_documento_portafolio(:id_est, :id_tipo, :ruta, :fmt, :peso, @cod, @msj, @comp)");
$stmt->execute([
    ':id_est'  => $estudiante['id_estudiante'],
    ':id_tipo' => $id_tipo_documento,
    ':ruta'    => $rutaRelativa,
    ':fmt'     => $formato,
    ':peso'    => $pesoKb
]);
$stmt->closeCursor();

$res = $pdo->query("SELECT @cod AS codigo, @msj AS mensaje, @comp AS completos")->fetch();
$codigoRes = (int)($res['codigo'] ?? 500);
$mensajeRes = $res['mensaje'] ?? 'Error al registrar el documento.';
$completos = (bool)($res['completos'] ?? false);

if ($codigoRes !== 200) {
    if (is_file($rutaFisica)) {
        @unlink($rutaFisica);
    }
    json_error($mensajeRes, $codigoRes);
}

json_response([
    'mensaje'           => $mensajeRes,
    'ruta_archivo'      => $rutaRelativa,
    'requisitos_listos' => $completos,
    'redirect'          => $completos ? '/cola-virtual' : null
]);
