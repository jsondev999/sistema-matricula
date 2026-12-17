import React, { useState, useEffect } from "react";
import { useAuth } from "../context/AuthContext";
import { api } from "../services/api";
import Navbar from "../components/Navbar";
import {
  CreditCard, UploadCloud, AlertCircle, CheckCircle2,
  ArrowRight, ShieldAlert, Receipt, RefreshCw
} from "lucide-react";

export default function VoucherPagoPage() {
  const { setView } = useAuth();
  const [estadoPago, setEstadoPago] = useState("PENDIENTE");
  const [pagoValidado, setPagoValidado] = useState(false);
  const [periodoCodigo, setPeriodoCodigo] = useState("2026-II");
  const [montoMatricula, setMontoMatricula] = useState(120);
  const [nroOperacion, setNroOperacion] = useState("");
  const [rutaVoucher, setRutaVoucher] = useState("");
  const [archivoInfo, setArchivoInfo] = useState(null);
  const [loading, setLoading] = useState(true);
  const [uploading, setUploading] = useState(false);
  const [mensaje, setMensaje] = useState("");
  const [error, setError] = useState("");

  const cargarEstadoPago = async () => {
    try {
      setLoading(true);
      const res = await api.getPagoEstado();
      setEstadoPago(res.estado_pago || "PENDIENTE");
      setPagoValidado(Boolean(res.pago_validado));
      if (res.periodo_codigo) setPeriodoCodigo(res.periodo_codigo);
      if (res.monto_matricula !== undefined) setMontoMatricula(Number(res.monto_matricula));
      if (res.nro_operacion) setNroOperacion(res.nro_operacion);
      if (res.ruta_voucher) setRutaVoucher(res.ruta_voucher);
    } catch (err) {
      setError(err.message || "Error al consultar el estado de su pago de matrícula.");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    cargarEstadoPago();
  }, []);

  const handleSubirVoucher = async (file) => {
    if (!file) return;
    setError("");
    setMensaje("");
    setUploading(true);

    try {
      const res = await api.subirVoucherPago(file, nroOperacion);
      setMensaje(res.mensaje || "Voucher verificado correctamente.");
      setPagoValidado(Boolean(res.pago_validado));
      setEstadoPago(res.estado_pago || "PAGADO");
      if (res.nro_operacion) setNroOperacion(res.nro_operacion);
      if (res.ruta_voucher) setRutaVoucher(res.ruta_voucher);
      if (res.formato && res.peso_kb) {
        setArchivoInfo({ formato: res.formato, pesoKb: res.peso_kb, nombre: file.name });
      }
    } catch (err) {
      setError(err.message || "No se pudo validar el voucher subido.");
    } finally {
      setUploading(false);
    }
  };

  return (
    <div style={{ minHeight: "100vh", background: "#f8fafc" }}>
      <Navbar />

      <main style={{ maxWidth: "820px", margin: "32px auto", padding: "0 20px" }} className="fade-in">
        {/* Banner Institucional */}
        <div style={{
          background: "linear-gradient(135deg, #1e3a8a 0%, #2563eb 100%)",
          color: "#ffffff",
          padding: "26px",
          borderRadius: "14px",
          marginBottom: "24px",
          boxShadow: "0 10px 15px -3px rgba(37,99,235,0.2)"
        }}>
          <div style={{ display: "flex", alignItems: "center", gap: "12px", marginBottom: "8px" }}>
            <CreditCard size={28} color="#93c5fd" />
            <h2 style={{ margin: 0, fontSize: "20px", color: "#ffffff" }}>
              Verificación de Pago de Matrícula (Voucher)
            </h2>
          </div>
          <p style={{ margin: 0, fontSize: "14px", color: "#dbeafe", lineHeight: "1.6" }}>
            Para acceder a la Cola Virtual y seleccionar asignaturas, debe adjuntar la fotografía o captura de su{" "}
            <strong>voucher de pago por derecho de matrícula (S/. {montoMatricula.toFixed(2)})</strong> en formato{" "}
            <strong>JPG o PNG</strong> (máx. 2 MB).
          </p>
        </div>

        {/* Alertas */}
        {error && (
          <div style={{ background: "#fee2e2", borderLeft: "4px solid #ef4444", color: "#991b1b", padding: "12px 16px", borderRadius: "8px", marginBottom: "20px", display: "flex", gap: "10px" }}>
            <AlertCircle size={20} color="#dc2626" style={{ flexShrink: 0 }} />
            <span>{error}</span>
          </div>
        )}

        {mensaje && (
          <div style={{ background: "#ecfdf5", borderLeft: "4px solid #10b981", color: "#065f46", padding: "12px 16px", borderRadius: "8px", marginBottom: "20px", display: "flex", gap: "10px" }}>
            <CheckCircle2 size={20} color="#10b981" style={{ flexShrink: 0 }} />
            <span>{mensaje}</span>
          </div>
        )}

        {/* Card Principal de Pago y Subida de Voucher */}
        <div style={{
          background: "#ffffff",
          borderRadius: "14px",
          border: "1px solid #e2e8f0",
          padding: "24px",
          boxShadow: "0 2px 4px rgba(0,0,0,0.04)",
          marginBottom: "24px"
        }}>
          <div style={{
            display: "flex",
            flexWrap: "wrap",
            justifyContent: "space-between",
            alignItems: "center",
            gap: "10px",
            marginBottom: "18px",
            borderBottom: "1px solid #f1f5f9",
            paddingBottom: "12px"
          }}>
            <div>
              <h3 style={{ margin: 0, fontSize: "16px", color: "#1e293b" }}>
                Comprobante de Derecho de Matrícula • Semestre {periodoCodigo}
              </h3>
              <span style={{ fontSize: "12px", color: "#64748b" }}>
                Monto requerido: <strong>S/. {montoMatricula.toFixed(2)}</strong>
              </span>
            </div>
            <span style={{
              fontSize: "12px",
              fontWeight: "700",
              color: pagoValidado ? "#15803d" : "#b45309",
              background: pagoValidado ? "#dcfce7" : "#fef3c7",
              padding: "5px 14px",
              borderRadius: "14px"
            }}>
              {pagoValidado ? `✓ ${estadoPago}` : `⚠ ${estadoPago}`}
            </span>
          </div>

          {loading ? (
            <div style={{ textAlign: "center", padding: "30px", color: "#64748b" }}>
              Verificando estado de pago...
            </div>
          ) : (
            <div style={{ display: "flex", flexDirection: "column", gap: "16px" }}>
              {/* Campo Opcional N.º de Operación */}
              <div>
                <label style={{ display: "block", fontSize: "13px", fontWeight: "600", color: "#334155", marginBottom: "6px" }}>
                  N.º de Operación del Banco (Opcional)
                </label>
                <input
                  type="text"
                  maxLength={50}
                  value={nroOperacion}
                  onChange={(e) => setNroOperacion(e.target.value)}
                  placeholder="Ej: BN-2026-981248 (si lo deja vacío se conserva o genera automáticamente)"
                  style={{
                    width: "100%",
                    padding: "10px 14px",
                    borderRadius: "8px",
                    border: "1px solid #cbd5e1",
                    fontSize: "14px",
                    outline: "none",
                    fontFamily: "inherit"
                  }}
                />
              </div>

              {/* Tarjeta de Archivo Voucher */}
              <div style={{
                display: "flex",
                flexWrap: "wrap",
                alignItems: "center",
                justifyContent: "space-between",
                gap: "12px",
                padding: "18px",
                borderRadius: "10px",
                border: `1px solid ${pagoValidado ? "#bbf7d0" : "#e2e8f0"}`,
                background: pagoValidado ? "#f0fdf4" : "#ffffff"
              }}>
                <div style={{ display: "flex", alignItems: "center", gap: "14px" }}>
                  <div style={{
                    background: pagoValidado ? "#dcfce7" : "#f1f5f9",
                    color: pagoValidado ? "#16a34a" : "#64748b",
                    padding: "10px",
                    borderRadius: "8px",
                    display: "flex"
                  }}>
                    <Receipt size={22} />
                  </div>
                  <div>
                    <div style={{ fontWeight: "600", fontSize: "14px", color: "#1e293b" }}>
                      Voucher de Pago de Matrícula (S/. {montoMatricula.toFixed(2)})
                    </div>
                    <div style={{ fontSize: "12px", color: "#64748b" }}>
                      {pagoValidado ? (
                        <span style={{ color: "#16a34a", fontWeight: "600" }}>
                          ✓ Voucher validado
                          {archivoInfo ? ` (${archivoInfo.formato}, ${archivoInfo.pesoKb} KB)` : rutaVoucher ? ` (${rutaVoucher})` : ""}
                          {nroOperacion ? ` • Op: ${nroOperacion}` : ""}
                        </span>
                      ) : (
                        <span>
                          Imagen legible del voucher bancario o Yape/BCP/BN • Formato JPG o PNG (máx. 2 MB)
                        </span>
                      )}
                    </div>
                  </div>
                </div>

                <div style={{ display: "flex", alignItems: "center", gap: "8px" }}>
                  {pagoValidado ? (
                    <>
                      <span style={{ background: "#dcfce7", color: "#15803d", padding: "6px 14px", borderRadius: "20px", fontSize: "12px", fontWeight: "700", display: "inline-flex", alignItems: "center", gap: "4px" }}>
                        <CheckCircle2 size={14} /> VALIDADO
                      </span>
                      <label style={{
                        background: uploading ? "#94a3b8" : "#ffffff",
                        border: "1px solid #cbd5e1",
                        color: "#334155",
                        padding: "6px 12px",
                        borderRadius: "8px",
                        fontSize: "12px",
                        fontWeight: "600",
                        cursor: uploading ? "not-allowed" : "pointer",
                        display: "inline-flex",
                        alignItems: "center",
                        gap: "5px"
                      }}>
                        <RefreshCw size={13} />
                        {uploading ? "Subiendo..." : "Reemplazar"}
                        <input
                          type="file"
                          accept=".jpg,.jpeg,.png"
                          disabled={uploading}
                          onChange={(e) => {
                            if (e.target.files?.[0]) {
                              handleSubirVoucher(e.target.files[0]);
                            }
                          }}
                          style={{ display: "none" }}
                        />
                      </label>
                    </>
                  ) : (
                    <label style={{
                      background: uploading ? "#94a3b8" : "#2563eb",
                      color: "#ffffff",
                      padding: "9px 18px",
                      borderRadius: "8px",
                      fontSize: "13px",
                      fontWeight: "600",
                      cursor: uploading ? "not-allowed" : "pointer",
                      display: "inline-flex",
                      alignItems: "center",
                      gap: "6px"
                    }}>
                      <UploadCloud size={16} />
                      {uploading ? "Validando..." : "Adjuntar Voucher"}
                      <input
                        type="file"
                        accept=".jpg,.jpeg,.png"
                        disabled={uploading}
                        onChange={(e) => {
                          if (e.target.files?.[0]) {
                            handleSubirVoucher(e.target.files[0]);
                          }
                        }}
                        style={{ display: "none" }}
                      />
                    </label>
                  )}
                </div>
              </div>
            </div>
          )}
        </div>

        {/* Barra Inferior de Acceso a Cola Virtual */}
        <div style={{
          background: "#ffffff",
          borderRadius: "14px",
          border: "1px solid #e2e8f0",
          padding: "20px",
          display: "flex",
          flexWrap: "wrap",
          gap: "12px",
          alignItems: "center",
          justifyContent: "space-between"
        }}>
          <div>
            <div style={{ fontWeight: "700", fontSize: "15px", color: "#1e293b" }}>
              {pagoValidado ? "Voucher Validado (Pago Confirmado)" : "Pago Pendiente de Validación"}
            </div>
            <div style={{ fontSize: "12px", color: "#64748b" }}>
              {pagoValidado
                ? "Su comprobante de matrícula ha sido verificado. Ya puede ingresar a la cola virtual."
                : "Debe adjuntar su voucher de pago de matrícula para habilitar el ingreso a la cola virtual."}
            </div>
          </div>

          <button
            disabled={!pagoValidado}
            onClick={() => setView("cola")}
            style={{
              background: pagoValidado ? "linear-gradient(135deg, #10b981 0%, #059669 100%)" : "#cbd5e1",
              color: "#ffffff",
              border: "none",
              padding: "12px 24px",
              borderRadius: "8px",
              fontSize: "14px",
              fontWeight: "700",
              cursor: pagoValidado ? "pointer" : "not-allowed",
              display: "flex",
              alignItems: "center",
              gap: "8px",
              boxShadow: pagoValidado ? "0 4px 12px rgba(16,185,129,0.3)" : "none"
            }}
          >
            {pagoValidado ? (
              <>
                <span>Continuar a Cola Virtual</span>
                <ArrowRight size={18} />
              </>
            ) : (
              <>
                <ShieldAlert size={18} />
                <span>Acceso Bloqueado</span>
              </>
            )}
          </button>
        </div>
      </main>
    </div>
  );
}
