<?php
// =============================================================================
// ENDPOINT: POST /api/pago/subir_voucher.php
// Carga de voucher de pago de matrícula (JPG/PNG máx. 2 MB), validación MIME real
// y actualización/registro de pago como PAGADO al instante.
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_error("Método no permitido. Utilice POST con multipart/form-data.", 405);
}

$estudiante = verificar_token();

if (!isset($_FILES['archivo']) || $_FILES['archivo']['error'] !== UPLOAD_ERR_OK) {
    json_error("Debe adjuntar una imagen válida de su voucher de pago.", 400);
}

$file = $_FILES['archivo'];
$nroOperacionInput = substr(trim($_POST['nro_operacion'] ?? ''), 0, 50);

// 1. Validar tamaño (máximo 2 MB)
$maxBytes = 2 * 1024 * 1024;
if ($file['size'] <= 0 || $file['size'] > $maxBytes) {
    json_error("El archivo debe ser válido y no exceder el tamaño máximo de 2 MB.", 422);
}

// 2. Validar extensión y MIME real
$extension = strtolower(pathinfo($file['name'], PATHINFO_EXTENSION));
if (!in_array($extension, ['jpg', 'jpeg', 'png'], true)) {
    json_error("Formato no permitido. Solo se aceptan imágenes JPG o PNG.", 422);
}

$finfo = finfo_open(FILEINFO_MIME_TYPE);
$mimeType = $finfo ? finfo_file($finfo, $file['tmp_name']) : '';
if ($finfo) {
    finfo_close($finfo);
}

if (!in_array($mimeType, ['image/jpeg', 'image/png'], true) || @getimagesize($file['tmp_name']) === false) {
    json_error("El contenido del archivo no corresponde a una imagen JPG o PNG válida.", 422);
}

// 3. Guardar archivo en backend/uploads/vouchers/
$uploadDir = __DIR__ . '/../../uploads/vouchers';
if (!is_dir($uploadDir)) {
    mkdir($uploadDir, 0755, true);
}

$extNormalizada = $mimeType === 'image/png' ? 'png' : 'jpg';
$nuevoNombre = "voucher_{$estudiante['id_estudiante']}_" . time() . ".{$extNormalizada}";
$rutaFisica = $uploadDir . '/' . $nuevoNombre;
$rutaRelativa = '/uploads/vouchers/' . $nuevoNombre;

if (!move_uploaded_file($file['tmp_name'], $rutaFisica)) {
    json_error("Error al guardar la imagen del voucher en el servidor.", 500);
}

$formato = strtoupper($extNormalizada);
$pesoKb = max(1, (int)round($file['size'] / 1024));

$pdo = Database::getConnection();

// Verificar compatibilidad con columna ruta_voucher
$colCheck = $pdo->query("SHOW COLUMNS FROM pago_matricula LIKE 'ruta_voucher'")->fetch();
$tieneColRuta = (bool)$colCheck;

$stmtPer = $pdo->query("SELECT id_periodo FROM periodo_academico WHERE estado = 'ACTIVO' LIMIT 1");
$periodo = $stmtPer->fetch();
$idPeriodo = (int)($periodo['id_periodo'] ?? 1);

// Si el usuario ingresó un número de operación manual, verificar que no pertenezca a otro alumno
if ($nroOperacionInput !== '') {
    $stmtDup = $pdo->prepare("
        SELECT id_pago, id_estudiante
        FROM pago_matricula
        WHERE nro_operacion = ? AND id_estudiante <> ?
        LIMIT 1
    ");
    $stmtDup->execute([$nroOperacionInput, $estudiante['id_estudiante']]);
    if ($stmtDup->fetch()) {
        if (is_file($rutaFisica)) {
            @unlink($rutaFisica);
        }
        json_error("El número de operación ingresado ya está registrado en otro comprobante.", 409);
    }
}

// Consultar si ya existe un pago en este periodo para el estudiante
$stmtExistente = $pdo->prepare("
    SELECT id_pago, nro_operacion
    FROM pago_matricula
    WHERE id_estudiante = ? AND id_periodo = ?
    ORDER BY FIELD(estado, 'PAGADO', 'EXONERADO', 'PENDIENTE', 'RECHAZADO'), id_pago DESC
    LIMIT 1
");
$stmtExistente->execute([$estudiante['id_estudiante'], $idPeriodo]);
$pagoExistente = $stmtExistente->fetch();

if ($pagoExistente) {
    $nroOpFinal = $nroOperacionInput !== '' ? $nroOperacionInput : $pagoExistente['nro_operacion'];

    if ($tieneColRuta) {
        $stmtUpd = $pdo->prepare("
            UPDATE pago_matricula
            SET estado = 'PAGADO',
                nro_operacion = ?,
                fecha_pago = NOW(),
                ruta_voucher = ?
            WHERE id_pago = ?
        ");
        $stmtUpd->execute([$nroOpFinal, $rutaRelativa, $pagoExistente['id_pago']]);
    } else {
        $stmtUpd = $pdo->prepare("
            UPDATE pago_matricula
            SET estado = 'PAGADO',
                nro_operacion = ?,
                fecha_pago = NOW()
            WHERE id_pago = ?
        ");
        $stmtUpd->execute([$nroOpFinal, $pagoExistente['id_pago']]);
    }
} else {
    $nroOpFinal = $nroOperacionInput !== ''
        ? $nroOperacionInput
        : ('VCH-2026-' . $estudiante['id_estudiante'] . '-' . time());

    $stmtSp = $pdo->prepare("CALL sp_pago_registrar(:id_est, :id_per, :nro_op, 120.00, 'PAGADO', @id_pago, @cod, @msj)");
    $stmtSp->execute([
        ':id_est' => $estudiante['id_estudiante'],
        ':id_per' => $idPeriodo,
        ':nro_op' => $nroOpFinal
    ]);
    $stmtSp->closeCursor();

    $resSp = $pdo->query("SELECT @id_pago AS id_pago, @cod AS codigo, @msj AS mensaje")->fetch();
    $codSp = (int)($resSp['codigo'] ?? 500);
    $idPagoNuevo = (int)($resSp['id_pago'] ?? 0);

    if (!in_array($codSp, [200, 201], true) || $idPagoNuevo <= 0) {
        if (is_file($rutaFisica)) {
            @unlink($rutaFisica);
        }
        json_error($resSp['mensaje'] ?? 'No se pudo registrar el comprobante de pago.', $codSp >= 400 ? $codSp : 500);
    }

    if ($tieneColRuta) {
        $stmtRuta = $pdo->prepare("UPDATE pago_matricula SET ruta_voucher = ? WHERE id_pago = ?");
        $stmtRuta->execute([$rutaRelativa, $idPagoNuevo]);
    }
}

json_response([
    'mensaje'       => 'Voucher verificado y pago registrado correctamente. Ya puede ingresar a la cola virtual.',
    'pago_validado' => true,
    'estado_pago'   => 'PAGADO',
    'nro_operacion' => $nroOpFinal,
    'ruta_voucher'  => $rutaRelativa,
    'formato'       => $formato,
    'peso_kb'       => $pesoKb,
    'redirect'      => '/cola-virtual'
]);
