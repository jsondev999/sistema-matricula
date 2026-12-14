import React, { useState, useEffect } from "react";
import { useAuth } from "../context/AuthContext";
import { api } from "../services/api";
import Navbar from "../components/Navbar";
import { CheckCircle2, FileDown, ShieldCheck, LogOut } from "lucide-react";

export default function ConfirmacionPage() {
  const { activeMatriculaId, logout } = useAuth();
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const cargarFicha = async () => {
      try {
        const [perfilRes, proformaRes] = await Promise.all([
          api.getPerfil(),
          api.getProforma().catch(() => null),
        ]);
        setData({ matricula: perfilRes?.matricula || null, proforma: proformaRes });
      } catch (err) {
        console.error(err);
      } finally {
        setLoading(false);
      }
    };

    cargarFicha();
  }, [activeMatriculaId]);

  const matId =
    activeMatriculaId ||
    data?.matricula?.id_matricula ||
    data?.proforma?.matricula?.id_matricula ||
    null;

  const totalCreditos =
    data?.proforma?.total_creditos ??
    data?.matricula?.total_creditos ??
    null;

  const codigoVerif =
    data?.matricula?.codigo_verificacion ||
    data?.proforma?.matricula?.codigo_verificacion ||
    "";

  const cursosConfirmados = data?.proforma?.cursos || [];
  const pdfUrl = matId ? api.getPdfUrl(matId) : "#";

  return (
    <div style={{ minHeight: "100vh", background: "#f8fafc" }}>
      <Navbar />

      <main style={{ maxWidth: "780px", margin: "40px auto", padding: "0 20px" }} className="fade-in">
        <div style={{
          background: "#ffffff",
          borderRadius: "20px",
          border: "1px solid #e2e8f0",
          boxShadow: "0 20px 25px -5px rgba(0, 0, 0, 0.05)",
          overflow: "hidden",
          textAlign: "center"
        }}>
          {/* Header Celebración */}
          <div style={{
            background: "linear-gradient(135deg, #059669 0%, #10b981 100%)",
            color: "#ffffff",
            padding: "40px 20px"
          }}>
            <div style={{
              display: "inline-flex",
              background: "rgba(255, 255, 255, 0.2)",
              padding: "18px",
              borderRadius: "50%",
              marginBottom: "16px"
            }}>
              <CheckCircle2 size={54} color="#ffffff" />
            </div>
            <h2 style={{ fontSize: "26px", color: "#ffffff", margin: 0 }}>
              ¡MATRÍCULA CONFIRMADA EXITOSAMENTE!
            </h2>
            <p style={{ margin: "8px 0 0", color: "#d1fae5", fontSize: "15px" }}>
              Su registro ha sido procesado de manera oficial y permanente para el Semestre 2026-II.
            </p>
          </div>

          {/* Cuerpo Resumen */}
          <div style={{ padding: "36px 30px" }}>
            <div style={{
              background: "#f0fdf4",
              border: "1px solid #bbf7d0",
              borderRadius: "14px",
              padding: "20px",
              marginBottom: "22px",
              display: "grid",
              gridTemplateColumns: "repeat(3, 1fr)",
              gap: "14px",
              textAlign: "center"
            }}>
              <div>
                <div style={{ fontSize: "11px", color: "#166534", fontWeight: "700", textTransform: "uppercase" }}>
                  Estado Actual
                </div>
                <div style={{ fontSize: "16px", fontWeight: "800", color: "#15803d", marginTop: "2px" }}>
                  {data?.matricula?.estado || "CONFIRMADA"}
                </div>
              </div>

              <div>
                <div style={{ fontSize: "11px", color: "#166534", fontWeight: "700", textTransform: "uppercase" }}>
                  Total Créditos
                </div>
                <div style={{ fontSize: "16px", fontWeight: "800", color: "#15803d", marginTop: "2px" }}>
                  {loading
                    ? "Cargando..."
                    : totalCreditos !== null
                    ? `${totalCreditos} créditos`
                    : "--"}
                </div>
              </div>

              <div>
                <div style={{ fontSize: "11px", color: "#166534", fontWeight: "700", textTransform: "uppercase" }}>
                  Edición de Cursos
                </div>
                <div style={{ fontSize: "16px", fontWeight: "800", color: "#dc2626", marginTop: "2px" }}>
                  BLOQUEADA
                </div>
              </div>
            </div>

            {codigoVerif && (
              <div style={{
                background: "#eff6ff",
                border: "1px solid #bfdbfe",
                borderRadius: "10px",
                padding: "10px 14px",
                marginBottom: "20px",
                fontSize: "12px",
                color: "#1e40af"
              }}>
                Código de Verificación Oficial:{" "}
                <strong style={{ fontFamily: "monospace" }}>
                  {codigoVerif.slice(0, 16).toUpperCase()}
                </strong>
              </div>
            )}

            {cursosConfirmados.length > 0 && (
              <div style={{
                background: "#ffffff",
                border: "1px solid #e2e8f0",
                borderRadius: "10px",
                padding: "14px 16px",
                marginBottom: "22px",
                textAlign: "left"
              }}>
                <div style={{ fontSize: "12px", fontWeight: "700", color: "#1e3a8a", marginBottom: "8px" }}>
                  Asignaturas Consolidadas ({cursosConfirmados.length})
                </div>
                <div style={{ display: "flex", flexDirection: "column", gap: "6px", fontSize: "12px", color: "#334155" }}>
                  {cursosConfirmados.map((c) => (
                    <div key={c.id_detalle} style={{ display: "flex", justifyContent: "space-between", borderBottom: "1px solid #f1f5f9", paddingBottom: "4px" }}>
                      <span>
                        <strong>{c.curso_codigo}</strong> — {c.curso_nombre} (Grupo {c.grupo})
                      </span>
                      <span style={{ fontWeight: "700", color: "#15803d" }}>{c.creditos} cr.</span>
                    </div>
                  ))}
                </div>
              </div>
            )}

            {/* Aviso de Inmutabilidad */}
            <div style={{
              background: "#f8fafc",
              border: "1px solid #e2e8f0",
              borderRadius: "10px",
              padding: "16px",
              marginBottom: "28px",
              textAlign: "left",
              fontSize: "13px",
              color: "#475569",
              display: "flex",
              alignItems: "flex-start",
              gap: "12px"
            }}>
              <ShieldCheck size={22} color="#10b981" style={{ flexShrink: 0, marginTop: "2px" }} />
              <div>
                <strong>Garantía de Inmutabilidad y Reserva Definitiva:</strong>
                <p style={{ margin: "4px 0 0", lineHeight: "1.5" }}>
                  Sus vacantes han sido consolidadas de forma definitiva en la base de datos de la UNJBG.
                  Puede descargar e imprimir su Ficha Oficial de Matrícula para cualquier trámite universitario.
                </p>
              </div>
            </div>

            {/* Botones de Acción */}
            <div style={{ display: "flex", justifyContent: "center", gap: "16px", flexWrap: "wrap" }}>
              {matId ? (
                <a
                  href={pdfUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  style={{
                    background: "linear-gradient(135deg, #1e3a8a 0%, #2563eb 100%)",
                    color: "#ffffff",
                    textDecoration: "none",
                    padding: "14px 28px",
                    borderRadius: "10px",
                    fontSize: "15px",
                    fontWeight: "700",
                    display: "inline-flex",
                    alignItems: "center",
                    gap: "10px",
                    boxShadow: "0 10px 15px -3px rgba(37,99,235,0.35)",
                    cursor: "pointer"
                  }}
                >
                  <FileDown size={20} />
                  <span>Descargar Ficha Oficial en PDF</span>
                </a>
              ) : (
                <button
                  type="button"
                  disabled
                  style={{
                    background: "#cbd5e1",
                    color: "#ffffff",
                    border: "none",
                    padding: "14px 28px",
                    borderRadius: "10px",
                    fontSize: "15px",
                    fontWeight: "700",
                    display: "inline-flex",
                    alignItems: "center",
                    gap: "10px",
                    cursor: "not-allowed"
                  }}
                >
                  <FileDown size={20} />
                  <span>{loading ? "Cargando Ficha..." : "Ficha no disponible"}</span>
                </button>
              )}

              <button
                onClick={logout}
                style={{
                  background: "#f1f5f9",
                  border: "1px solid #cbd5e1",
                  color: "#334155",
                  padding: "14px 24px",
                  borderRadius: "10px",
                  fontSize: "15px",
                  fontWeight: "600",
                  display: "inline-flex",
                  alignItems: "center",
                  gap: "8px",
                  cursor: "pointer"
                }}
              >
                <LogOut size={18} />
                <span>Cerrar Sesión</span>
              </button>
            </div>
          </div>
        </div>
      </main>
    </div>
  );
}
