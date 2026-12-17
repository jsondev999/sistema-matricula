<?php
// =============================================================================
// ENDPOINT: GET /api/pago/estado.php
// Consulta el estado del pago / voucher de matrícula del estudiante en el periodo activo
// =============================================================================

require_once __DIR__ . '/../../config/cors.php';
require_once __DIR__ . '/../../config/database.php';
require_once __DIR__ . '/../../helpers/response.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

$estudiante = verificar_token();
$pdo = Database::getConnection();

$stmtPer = $pdo->query("SELECT id_periodo, codigo, nombre FROM periodo_academico WHERE estado = 'ACTIVO' LIMIT 1");
$periodo = $stmtPer->fetch() ?: ['id_periodo' => 1, 'codigo' => '2026-II', 'nombre' => 'Semestre Académico 2026-II'];
$idPeriodo = (int)$periodo['id_periodo'];

// Compatibilidad con bases de datos creadas antes de agregar la columna ruta_voucher
$colCheck = $pdo->query("SHOW COLUMNS FROM pago_matricula LIKE 'ruta_voucher'")->fetch();
$tieneColRuta = (bool)$colCheck;
$selectRuta = $tieneColRuta ? ", ruta_voucher" : ", NULL AS ruta_voucher";

$stmtPago = $pdo->prepare("
    SELECT id_pago, nro_operacion, monto, fecha_pago, estado{$selectRuta}
    FROM pago_matricula
    WHERE id_estudiante = ?
      AND id_periodo = ?
    ORDER BY FIELD(estado, 'PAGADO', 'EXONERADO', 'PENDIENTE', 'RECHAZADO'), id_pago DESC
    LIMIT 1
");
$stmtPago->execute([$estudiante['id_estudiante'], $idPeriodo]);
$pago = $stmtPago->fetch();

$estadoPago = $pago['estado'] ?? 'PENDIENTE';
$pagoValidado = in_array($estadoPago, ['PAGADO', 'EXONERADO'], true);

json_response([
    'periodo_codigo'  => $periodo['codigo'],
    'monto_matricula' => isset($pago['monto']) ? (float)$pago['monto'] : 120.00,
    'pago_validado'   => $pagoValidado,
    'estado_pago'     => $estadoPago,
    'nro_operacion'   => $pago['nro_operacion'] ?? null,
    'fecha_pago'      => $pago['fecha_pago'] ?? null,
    'ruta_voucher'    => $pago['ruta_voucher'] ?? null
]);
