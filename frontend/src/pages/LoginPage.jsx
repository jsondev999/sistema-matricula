import React, { useState } from "react";
import { useAuth } from "../context/AuthContext";
import { api } from "../services/api";
import {
  GraduationCap, Lock, User, AlertCircle, ArrowRight,
  KeyRound, CheckCircle2, Eye, EyeOff
} from "lucide-react";

export default function LoginPage() {
  const { login } = useAuth();
  const [codigo, setCodigo] = useState("2023-119010"); // Alumno regular por defecto
  const [password, setPassword] = useState("123456");
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  // Modal de recuperación en 2 pasos (RF-03)
  const [modalRecuperar, setModalRecuperar] = useState(false);
  const [recupCodigo, setRecupCodigo] = useState("");
  const [recupCorreo, setRecupCorreo] = useState("");
  const [recupToken, setRecupToken] = useState("");
  const [nuevaPassword, setNuevaPassword] = useState("");
  const [recupMensaje, setRecupMensaje] = useState("");
  const [recupError, setRecupError] = useState("");
  const [recupCompletado, setRecupCompletado] = useState(false);
  const [recupLoading, setRecupLoading] = useState(false);

  const abrirModalRecuperar = () => {
    setModalRecuperar(true);
    setRecupToken("");
    setNuevaPassword("");
    setRecupMensaje("");
    setRecupError("");
    setRecupCompletado(false);
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError("");
    setLoading(true);

    try {
      await login(codigo, password);
    } catch (err) {
      setError(err.message || "Error al iniciar sesión.");
    } finally {
      setLoading(false);
    }
  };

  const handleSolicitarToken = async (e) => {
    e.preventDefault();
    setRecupError("");
    setRecupMensaje("");
    setRecupLoading(true);
    try {
      const res = await api.recuperar(recupCodigo, recupCorreo);
      setRecupToken(res.token_recuperacion || "");
      setRecupMensaje(res.mensaje || "Token temporal generado.");
    } catch (err) {
      setRecupError(err.message || "Error al validar código y correo.");
    } finally {
      setRecupLoading(false);
    }
  };

  const handleActualizarPassword = async (e) => {
    e.preventDefault();
    setRecupError("");
    setRecupLoading(true);
    try {
      const res = await api.restablecerPassword(recupCodigo, recupToken, nuevaPassword);
      setRecupMensaje(res.mensaje || "Contraseña actualizada correctamente.");
      setRecupCompletado(true);
    } catch (err) {
      setRecupError(err.message || "No se pudo actualizar la contraseña.");
    } finally {
      setRecupLoading(false);
    }
  };

  const seleccionarCuentaPrueba = (cod, pass = "123456") => {
    setCodigo(cod);
    setPassword(pass);
    setError("");
  };

  return (
    <div style={{
      minHeight: "100vh",
      display: "flex",
      alignItems: "center",
      justifyContent: "center",
      background: "radial-gradient(circle at top left, #1e3a8a 0%, #0f172a 100%)",
      padding: "20px"
    }}>
      <div style={{
        width: "100%",
        maxWidth: "460px",
        background: "#ffffff",
        borderRadius: "16px",
        boxShadow: "0 25px 50px -12px rgba(0, 0, 0, 0.35)",
        overflow: "hidden"
      }} className="fade-in">

        {/* Cabecera institucional */}
        <div style={{
          background: "linear-gradient(135deg, #1e3a8a 0%, #1e40af 100%)",
          color: "#ffffff",
          padding: "36px 30px 28px",
          textAlign: "center"
        }}>
          <div style={{
            display: "inline-flex",
            background: "rgba(255, 255, 255, 0.15)",
            padding: "12px",
            borderRadius: "16px",
            marginBottom: "14px"
          }}>
            <GraduationCap size={40} color="#93c5fd" />
          </div>
          <h2 style={{ fontSize: "20px", color: "#ffffff", margin: 0, letterSpacing: "0.5px" }}>
            UNIVERSIDAD NACIONAL JORGE BASADRE GROHMANN
          </h2>
          <p style={{ margin: "6px 0 0", color: "#bfdbfe", fontSize: "13px" }}>
            Sistema Web de Matrícula • Semestre 2026-II
          </p>
        </div>

        {/* Formulario */}
        <div style={{ padding: "30px" }}>
          {error && (
            <div style={{
              background: "#fee2e2",
              borderLeft: "4px solid #ef4444",
              color: "#991b1b",
              padding: "12px 14px",
              borderRadius: "6px",
              marginBottom: "20px",
              fontSize: "13px",
              display: "flex",
              alignItems: "flex-start",
              gap: "8px"
            }}>
              <AlertCircle size={18} color="#ef4444" style={{ flexShrink: 0, marginTop: "2px" }} />
              <span>{error}</span>
            </div>
          )}

          <form onSubmit={handleSubmit}>
            <div style={{ marginBottom: "18px" }}>
              <label style={{ display: "block", fontSize: "13px", fontWeight: "600", color: "#334155", marginBottom: "6px" }}>
                Código Universitario
              </label>
              <div style={{ position: "relative" }}>
                <User size={18} color="#94a3b8" style={{ position: "absolute", left: "12px", top: "12px" }} />
                <input
                  type="text"
                  required
                  placeholder="Ej: 2023-119010"
                  value={codigo}
                  onChange={(e) => setCodigo(e.target.value)}
                  style={{
                    width: "100%",
                    padding: "10px 14px 10px 38px",
                    borderRadius: "8px",
                    border: "1px solid #cbd5e1",
                    fontSize: "14px",
                    outline: "none",
                    fontFamily: "inherit"
                  }}
                  onFocus={(e) => { e.target.style.borderColor = "#2563eb"; }}
                  onBlur={(e) => { e.target.style.borderColor = "#cbd5e1"; }}
                />
              </div>
            </div>

            <div style={{ marginBottom: "22px" }}>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "6px" }}>
                <label style={{ fontSize: "13px", fontWeight: "600", color: "#334155" }}>
                  Contraseña Institucional
                </label>
                <button
                  type="button"
                  onClick={abrirModalRecuperar}
                  style={{
                    background: "none",
                    border: "none",
                    color: "#2563eb",
                    fontSize: "12px",
                    cursor: "pointer",
                    fontWeight: "500"
                  }}
                >
                  ¿Olvidó su contraseña?
                </button>
              </div>
              <div style={{ position: "relative" }}>
                <Lock size={18} color="#94a3b8" style={{ position: "absolute", left: "12px", top: "12px" }} />
                <input
                  type={showPassword ? "text" : "password"}
                  required
                  placeholder="••••••••"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  style={{
                    width: "100%",
                    padding: "10px 40px 10px 38px",
                    borderRadius: "8px",
                    border: "1px solid #cbd5e1",
                    fontSize: "14px",
                    outline: "none",
                    fontFamily: "inherit"
                  }}
                  onFocus={(e) => { e.target.style.borderColor = "#2563eb"; }}
                  onBlur={(e) => { e.target.style.borderColor = "#cbd5e1"; }}
                />
                <button
                  type="button"
                  onClick={() => setShowPassword((prev) => !prev)}
                  title={showPassword ? "Ocultar contraseña" : "Mostrar contraseña"}
                  aria-label={showPassword ? "Ocultar contraseña" : "Mostrar contraseña"}
                  style={{
                    position: "absolute",
                    right: "10px",
                    top: "50%",
                    transform: "translateY(-50%)",
                    background: "none",
                    border: "none",
                    color: "#64748b",
                    cursor: "pointer",
                    display: "flex",
                    padding: "4px"
                  }}
                >
                  {showPassword ? <EyeOff size={18} /> : <Eye size={18} />}
                </button>
              </div>
            </div>

            <button
              type="submit"
              disabled={loading}
              style={{
                width: "100%",
                background: "linear-gradient(135deg, #1e3a8a 0%, #2563eb 100%)",
                color: "#ffffff",
                padding: "12px",
                border: "none",
                borderRadius: "8px",
                fontSize: "15px",
                fontWeight: "700",
                cursor: loading ? "not-allowed" : "pointer",
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                gap: "8px",
                boxShadow: "0 4px 12px rgba(37,99,235,0.3)"
              }}
            >
              {loading ? "Validando credenciales..." : "Ingresar a Matrícula"}
              {!loading && <ArrowRight size={18} />}
            </button>
          </form>

          {/* Selector Rápido de Cuentas para la Exposición */}
          <div style={{ marginTop: "24px", paddingTop: "18px", borderTop: "1px solid #e2e8f0" }}>
            <span style={{ fontSize: "11px", fontWeight: "700", color: "#64748b", textTransform: "uppercase", letterSpacing: "0.5px", display: "block", marginBottom: "8px" }}>
              Cuentas de Prueba para Demostración:
            </span>
            <div style={{ display: "grid", gridTemplateColumns: "repeat(2, 1fr)", gap: "6px" }}>
              <button
                type="button"
                onClick={() => seleccionarCuentaPrueba("2023-119010")}
                style={{ background: "#f1f5f9", border: "1px solid #cbd5e1", borderRadius: "6px", padding: "6px 8px", fontSize: "11px", textAlign: "left", cursor: "pointer" }}
              >
                👤 <strong>2023-119010</strong><br /><span style={{ color: "#0369a1" }}>Regular (23 cr.)</span>
              </button>
              <button
                type="button"
                onClick={() => seleccionarCuentaPrueba("2022-119005")}
                style={{ background: "#fef3c7", border: "1px solid #fde68a", borderRadius: "6px", padding: "6px 8px", fontSize: "11px", textAlign: "left", cursor: "pointer" }}
              >
                ⭐ <strong>2022-119005</strong><br /><span style={{ color: "#b45309" }}>Destacado (28 cr.)</span>
              </button>
              <button
                type="button"
                onClick={() => seleccionarCuentaPrueba("2026-119001")}
                style={{ background: "#fee2e2", border: "1px solid #fecaca", borderRadius: "6px", padding: "6px 8px", fontSize: "11px", textAlign: "left", cursor: "pointer" }}
              >
                📄 <strong>2026-119001</strong><br /><span style={{ color: "#b91c1c" }}>Ingresante (Sin docs)</span>
              </button>
              <button
                type="button"
                onClick={() => seleccionarCuentaPrueba("2026-119002")}
                style={{ background: "#ecfdf5", border: "1px solid #a7f3d0", borderRadius: "6px", padding: "6px 8px", fontSize: "11px", textAlign: "left", cursor: "pointer" }}
              >
                ✅ <strong>2026-119002</strong><br /><span style={{ color: "#047857" }}>Ingresante (Con docs)</span>
              </button>
              <button
                type="button"
                onClick={() => seleccionarCuentaPrueba("2021-119099")}
                style={{ gridColumn: "1 / -1", background: "#fff7ed", border: "1px solid #fed7aa", borderRadius: "6px", padding: "6px 10px", fontSize: "11px", textAlign: "left", cursor: "pointer" }}
              >
                ⚠️ <strong>2021-119099</strong> — <span style={{ color: "#c2410c", fontWeight: "600" }}>Especial (11 cr. máx. • Subir voucher / Pago pendiente)</span>
              </button>
              <button
                type="button"
                onClick={() => seleccionarCuentaPrueba("ADMIN", "admin123")}
                style={{ gridColumn: "1 / -1", background: "#eef2ff", border: "1px solid #c7d2fe", borderRadius: "6px", padding: "7px 10px", fontSize: "11px", textAlign: "left", cursor: "pointer" }}
              >
                🛡️ <strong>ADMIN</strong> — <span style={{ color: "#3730a3", fontWeight: "700" }}>Dirección Académica (Panel de Reportes • Clave: admin123)</span>
              </button>
            </div>
          </div>
        </div>
      </div>

      {/* Modal de Recuperación de Contraseña en 2 pasos */}
      {modalRecuperar && (
        <div style={{
          position: "fixed",
          top: 0, left: 0, right: 0, bottom: 0,
          background: "rgba(15, 23, 42, 0.75)",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          padding: "20px",
          zIndex: 1000
        }}>
          <div style={{
            background: "#ffffff",
            padding: "26px",
            borderRadius: "14px",
            maxWidth: "420px",
            width: "100%",
            boxShadow: "0 20px 25px -5px rgba(0,0,0,0.3)"
          }}>
            <div style={{ display: "flex", alignItems: "center", gap: "8px", marginBottom: "14px" }}>
              <KeyRound size={22} color="#2563eb" />
              <h3 style={{ margin: 0, fontSize: "17px", color: "#1e3a8a" }}>
                {recupToken ? "Nueva Contraseña" : "Restablecer Contraseña"}
              </h3>
            </div>

            {recupError && (
              <div style={{ background: "#fee2e2", borderLeft: "4px solid #ef4444", color: "#991b1b", padding: "10px 12px", borderRadius: "6px", fontSize: "12px", marginBottom: "12px", display: "flex", gap: "8px" }}>
                <AlertCircle size={16} color="#dc2626" style={{ flexShrink: 0, marginTop: "1px" }} />
                <span>{recupError}</span>
              </div>
            )}

            {recupCompletado ? (
              <div>
                <div style={{ background: "#ecfdf5", color: "#065f46", padding: "14px", borderRadius: "8px", fontSize: "13px", display: "flex", gap: "8px" }}>
                  <CheckCircle2 size={18} color="#10b981" style={{ flexShrink: 0 }} />
                  <span>{recupMensaje}</span>
                </div>
                <button
                  type="button"
                  onClick={() => setModalRecuperar(false)}
                  style={{ width: "100%", marginTop: "14px", background: "#1e3a8a", color: "#ffffff", border: "none", padding: "10px", borderRadius: "6px", cursor: "pointer", fontWeight: "600" }}
                >
                  Volver al Login
                </button>
              </div>
            ) : recupToken ? (
              <form onSubmit={handleActualizarPassword}>
                <div style={{ background: "#eff6ff", border: "1px solid #bfdbfe", color: "#1e40af", padding: "10px 12px", borderRadius: "8px", fontSize: "12px", marginBottom: "14px" }}>
                  <div>{recupMensaje}</div>
                  <div style={{ marginTop: "6px", fontSize: "11px", color: "#475569", wordBreak: "break-all" }}>
                    <strong>Token temporal:</strong> <code>{recupToken.slice(0, 32)}...</code>
                  </div>
                </div>
                <div style={{ marginBottom: "16px" }}>
                  <label style={{ fontSize: "12px", fontWeight: "600", color: "#475569" }}>Nueva Contraseña (mín. 6 caracteres)</label>
                  <input
                    type="password"
                    required
                    minLength={6}
                    value={nuevaPassword}
                    onChange={(e) => setNuevaPassword(e.target.value)}
                    placeholder="Ingrese su nueva contraseña"
                    style={{ width: "100%", padding: "8px 10px", borderRadius: "6px", border: "1px solid #cbd5e1", marginTop: "4px" }}
                  />
                </div>
                <div style={{ display: "flex", justifyContent: "flex-end", gap: "10px" }}>
                  <button
                    type="button"
                    onClick={() => setModalRecuperar(false)}
                    style={{ background: "#f1f5f9", border: "1px solid #cbd5e1", padding: "8px 16px", borderRadius: "6px", cursor: "pointer", fontSize: "13px" }}
                  >
                    Cancelar
                  </button>
                  <button
                    type="submit"
                    disabled={recupLoading}
                    style={{ background: "#10b981", color: "#ffffff", border: "none", padding: "8px 16px", borderRadius: "6px", cursor: "pointer", fontSize: "13px", fontWeight: "600" }}
                  >
                    {recupLoading ? "Actualizando..." : "Actualizar Contraseña"}
                  </button>
                </div>
              </form>
            ) : (
              <form onSubmit={handleSolicitarToken}>
                <div style={{ marginBottom: "12px" }}>
                  <label style={{ fontSize: "12px", fontWeight: "600", color: "#475569" }}>Código Universitario</label>
                  <input
                    type="text"
                    required
                    value={recupCodigo}
                    onChange={(e) => setRecupCodigo(e.target.value)}
                    placeholder="Ej: 2023-119010"
                    style={{ width: "100%", padding: "8px 10px", borderRadius: "6px", border: "1px solid #cbd5e1", marginTop: "4px" }}
                  />
                </div>
                <div style={{ marginBottom: "18px" }}>
                  <label style={{ fontSize: "12px", fontWeight: "600", color: "#475569" }}>Correo Institucional</label>
                  <input
                    type="email"
                    required
                    value={recupCorreo}
                    onChange={(e) => setRecupCorreo(e.target.value)}
                    placeholder="usuario@unjbg.edu.pe"
                    style={{ width: "100%", padding: "8px 10px", borderRadius: "6px", border: "1px solid #cbd5e1", marginTop: "4px" }}
                  />
                </div>
                <div style={{ display: "flex", justifyContent: "flex-end", gap: "10px" }}>
                  <button
                    type="button"
                    onClick={() => setModalRecuperar(false)}
                    style={{ background: "#f1f5f9", border: "1px solid #cbd5e1", padding: "8px 16px", borderRadius: "6px", cursor: "pointer", fontSize: "13px" }}
                  >
                    Cerrar
                  </button>
                  <button
                    type="submit"
                    disabled={recupLoading}
                    style={{ background: "#2563eb", color: "#ffffff", border: "none", padding: "8px 16px", borderRadius: "6px", cursor: "pointer", fontSize: "13px", fontWeight: "600" }}
                  >
                    {recupLoading ? "Validando..." : "Enviar Enlace"}
                  </button>
                </div>
              </form>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
