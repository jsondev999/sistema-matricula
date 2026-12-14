import React, { useState, useEffect } from "react";
import { api } from "../services/api";
import {
  BarChart3, RefreshCw, X, Users, CheckCircle2,
  CreditCard, BookOpen, FileCheck, Briefcase, AlertCircle, Database
} from "lucide-react";

const TABS = [
  { id: "matriculados", label: "Matriculados por Curso", view: "vw_reporte_matriculados_curso", icon: BookOpen },
  { id: "vacantes", label: "Vacantes y Alertas", view: "vw_reporte_vacantes_disponibles", icon: AlertCircle },
  { id: "pagos", label: "Pagos y Recaudación", view: "vw_reporte_pagos_recaudacion", icon: CreditCard },
  { id: "condicion", label: "Condición y Créditos", view: "vw_reporte_condicion_academica", icon: Users },
  { id: "portafolio", label: "Portafolio Ingresantes", view: "vw_reporte_portafolio_ingresantes", icon: FileCheck },
  { id: "docentes", label: "Carga Docente", view: "vw_reporte_carga_docente", icon: Briefcase },
];

const badgeStyle = (bg, color) => ({
  background: bg,
  color,
  padding: "3px 9px",
  borderRadius: "12px",
  fontSize: "11px",
  fontWeight: "700",
  display: "inline-block",
  whiteSpace: "nowrap",
});

function renderAlertaBadge(alerta) {
  switch (alerta) {
    case "AGOTADA":
      return <span style={badgeStyle("#fee2e2", "#b91c1c")}>AGOTADA</span>;
    case "CRITICA":
      return <span style={badgeStyle("#ffedd5", "#c2410c")}>CRÍTICA</span>;
    case "MEDIA":
      return <span style={badgeStyle("#fef9c3", "#a16207")}>MEDIA</span>;
    default:
      return <span style={badgeStyle("#dcfce7", "#15803d")}>DISPONIBLE</span>;
  }
}

function renderPagoBadge(estado) {
  switch (estado) {
    case "PAGADO":
      return <span style={badgeStyle("#dcfce7", "#15803d")}>PAGADO</span>;
    case "EXONERADO":
      return <span style={badgeStyle("#dbeafe", "#1d4ed8")}>EXONERADO</span>;
    case "RECHAZADO":
      return <span style={badgeStyle("#fee2e2", "#b91c1c")}>RECHAZADO</span>;
    default:
      return <span style={badgeStyle("#fef3c7", "#b45309")}>PENDIENTE</span>;
  }
}

function renderCondicionBadge(cond) {
  switch (cond) {
    case "DESTACADO":
      return <span style={badgeStyle("#fef3c7", "#b45309")}>DESTACADO</span>;
    case "ESPECIAL":
      return <span style={badgeStyle("#fee2e2", "#b91c1c")}>ESPECIAL</span>;
    default:
      return <span style={badgeStyle("#e0f2fe", "#0369a1")}>REGULAR</span>;
  }
}

function renderMatriculaEstadoBadge(estado) {
  switch (estado) {
    case "CONFIRMADA":
      return <span style={badgeStyle("#dcfce7", "#15803d")}>CONFIRMADA</span>;
    case "PROFORMA":
      return <span style={badgeStyle("#dbeafe", "#1d4ed8")}>PROFORMA</span>;
    case "CANCELADA":
      return <span style={badgeStyle("#fee2e2", "#b91c1c")}>CANCELADA</span>;
    default:
      return <span style={badgeStyle("#f1f5f9", "#475569")}>{estado || "NO_INICIADA"}</span>;
  }
}

export default function ReportesModal({ isOpen, onClose }) {
  const [activeTab, setActiveTab] = useState("matriculados");
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  const cargarReportes = async () => {
    try {
      setLoading(true);
      setError("");
      const res = await api.getReportesEstadisticas("todos");
      setData(res);
    } catch (err) {
      setError(err.message || "No se pudieron cargar los reportes académicos.");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (isOpen) {
      cargarReportes();
    }
  }, [isOpen]);

  if (!isOpen) return null;

  const kpi = data?.resumen_kpi || {};
  const tabActual = TABS.find((t) => t.id === activeTab);

  const thStyle = {
    background: "#f1f5f9",
    color: "#334155",
    fontSize: "11px",
    fontWeight: "700",
    textTransform: "uppercase",
    padding: "10px 12px",
    textAlign: "left",
    borderBottom: "2px solid #cbd5e1",
    whiteSpace: "nowrap",
  };

  const tdStyle = {
    padding: "9px 12px",
    fontSize: "12px",
    color: "#1e293b",
    borderBottom: "1px solid #e2e8f0",
  };

  return (
    <div
      onClick={onClose}
      style={{
        position: "fixed",
        top: 0,
        left: 0,
        right: 0,
        bottom: 0,
        background: "rgba(15, 23, 42, 0.75)",
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
        padding: "16px",
        zIndex: 1100,
      }}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        style={{
          background: "#ffffff",
          borderRadius: "16px",
          width: "100%",
          maxWidth: "1180px",
          maxHeight: "90vh",
          display: "flex",
          flexDirection: "column",
          overflow: "hidden",
          boxShadow: "0 25px 50px -12px rgba(0, 0, 0, 0.45)",
        }}
      >
        {/* Header */}
        <div
          style={{
            background: "linear-gradient(90deg, #0f172a 0%, #1e3a8a 100%)",
            color: "#ffffff",
            padding: "16px 24px",
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
            gap: "12px",
          }}
        >
          <div style={{ display: "flex", alignItems: "center", gap: "10px" }}>
            <BarChart3 size={24} color="#60a5fa" />
            <div>
              <h3 style={{ margin: 0, fontSize: "17px", color: "#ffffff" }}>
                Reportes Académicos y Estadísticos (Vistas MySQL)
              </h3>
              <div style={{ fontSize: "11px", color: "#bfdbfe" }}>
                Consultas consolidadas en tiempo real {data?.generado_en ? `• Actualizado: ${data.generado_en}` : ""}
              </div>
            </div>
          </div>

          <div style={{ display: "flex", alignItems: "center", gap: "10px" }}>
            <button
              type="button"
              onClick={cargarReportes}
              disabled={loading}
              style={{
                background: "rgba(255,255,255,0.15)",
                border: "1px solid rgba(255,255,255,0.3)",
                color: "#ffffff",
                padding: "7px 14px",
                borderRadius: "8px",
                fontSize: "12px",
                fontWeight: "600",
                cursor: loading ? "not-allowed" : "pointer",
                display: "inline-flex",
                alignItems: "center",
                gap: "6px",
              }}
            >
              <RefreshCw size={14} />
              <span>{loading ? "Actualizando..." : "Actualizar"}</span>
            </button>
            <button
              type="button"
              onClick={onClose}
              title="Cerrar"
              style={{
                background: "rgba(239,68,68,0.2)",
                border: "1px solid rgba(239,68,68,0.4)",
                color: "#fecaca",
                padding: "7px 10px",
                borderRadius: "8px",
                cursor: "pointer",
                display: "inline-flex",
                alignItems: "center",
              }}
            >
              <X size={16} />
            </button>
          </div>
        </div>

        {/* Body */}
        <div style={{ padding: "20px 24px", overflowY: "auto", flex: 1, background: "#f8fafc" }}>
          {error && (
            <div
              style={{
                background: "#fee2e2",
                borderLeft: "4px solid #ef4444",
                color: "#991b1b",
                padding: "12px 14px",
                borderRadius: "8px",
                marginBottom: "16px",
                fontSize: "13px",
              }}
            >
              {error}
            </div>
          )}

          {/* KPI Strip */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "repeat(auto-fit, minmax(210px, 1fr))",
              gap: "12px",
              marginBottom: "18px",
            }}
          >
            <div style={{ background: "#ffffff", border: "1px solid #e2e8f0", borderRadius: "10px", padding: "14px" }}>
              <div style={{ fontSize: "11px", color: "#64748b", fontWeight: "700" }}>ESTUDIANTES ACTIVOS</div>
              <div style={{ fontSize: "24px", fontWeight: "800", color: "#1e3a8a", marginTop: "4px" }}>
                {kpi.total_estudiantes_activos ?? "--"}
              </div>
              <div style={{ fontSize: "11px", color: "#64748b" }}>
                Ingresantes: {(kpi.ingresantes_habilitados ?? 0) + (kpi.ingresantes_bloqueados ?? 0)} ({kpi.ingresantes_bloqueados ?? 0} bloqueados)
              </div>
            </div>

            <div style={{ background: "#ffffff", border: "1px solid #e2e8f0", borderRadius: "10px", padding: "14px" }}>
              <div style={{ fontSize: "11px", color: "#64748b", fontWeight: "700" }}>MATRÍCULAS CONFIRMADAS</div>
              <div style={{ fontSize: "24px", fontWeight: "800", color: "#16a34a", marginTop: "4px" }}>
                {kpi.matriculas_confirmadas ?? "--"}
              </div>
              <div style={{ fontSize: "11px", color: "#64748b" }}>
                Proformas activas: {kpi.proformas_activas ?? 0}
              </div>
            </div>

            <div style={{ background: "#ffffff", border: "1px solid #e2e8f0", borderRadius: "10px", padding: "14px" }}>
              <div style={{ fontSize: "11px", color: "#64748b", fontWeight: "700" }}>RECAUDACIÓN CONFIRMADA</div>
              <div style={{ fontSize: "24px", fontWeight: "800", color: "#0369a1", marginTop: "4px" }}>
                S/. {Number(kpi.recaudacion_total || 0).toFixed(2)}
              </div>
              <div style={{ fontSize: "11px", color: "#b45309" }}>
                Pagos pendientes: {kpi.pagos_pendientes ?? 0}
              </div>
            </div>

            <div style={{ background: "#ffffff", border: "1px solid #e2e8f0", borderRadius: "10px", padding: "14px" }}>
              <div style={{ fontSize: "11px", color: "#64748b", fontWeight: "700" }}>VACANTES DISPONIBLES</div>
              <div style={{ fontSize: "24px", fontWeight: "800", color: "#1e293b", marginTop: "4px" }}>
                {kpi.vacantes_disponibles ?? "--"}{" "}
                <span style={{ fontSize: "13px", color: "#64748b", fontWeight: "500" }}>
                  / {kpi.vacantes_totales ?? "--"}
                </span>
              </div>
              <div style={{ fontSize: "11px", color: "#dc2626" }}>
                Secciones críticas/agotadas: {kpi.secciones_criticas_o_agotadas ?? 0}
              </div>
            </div>
          </div>

          {/* Tabs */}
          <div style={{ display: "flex", flexWrap: "wrap", gap: "8px", marginBottom: "14px" }}>
            {TABS.map((tab) => {
              const Icon = tab.icon;
              const isActive = activeTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setActiveTab(tab.id)}
                  style={{
                    background: isActive ? "#1e3a8a" : "#ffffff",
                    color: isActive ? "#ffffff" : "#334155",
                    border: `1px solid ${isActive ? "#1e3a8a" : "#cbd5e1"}`,
                    padding: "8px 14px",
                    borderRadius: "8px",
                    fontSize: "12px",
                    fontWeight: "600",
                    cursor: "pointer",
                    display: "inline-flex",
                    alignItems: "center",
                    gap: "6px",
                  }}
                >
                  <Icon size={14} />
                  <span>{tab.label}</span>
                </button>
              );
            })}
          </div>

          {/* Active View Pill */}
          {tabActual && (
            <div
              style={{
                display: "flex",
                alignItems: "center",
                gap: "8px",
                marginBottom: "12px",
                fontSize: "12px",
                color: "#475569",
              }}
            >
              <Database size={14} color="#2563eb" />
              <span>Origen MySQL:</span>
              <code style={{ background: "#e0f2fe", color: "#0369a1", padding: "2px 8px", borderRadius: "4px", fontWeight: "700" }}>
                SELECT * FROM {tabActual.view}
              </code>
            </div>
          )}

          {/* Table Content */}
          <div style={{ background: "#ffffff", borderRadius: "12px", border: "1px solid #e2e8f0", overflowX: "auto" }}>
            {loading && !data ? (
              <div style={{ padding: "40px", textAlign: "center", color: "#64748b", fontSize: "14px" }}>
                Consultando vistas consolidadas en MySQL...
              </div>
            ) : (
              <>
                {activeTab === "matriculados" && (
                  <table style={{ width: "100%", borderCollapse: "collapse" }}>
                    <thead>
                      <tr>
                        <th style={thStyle}>Código</th>
                        <th style={thStyle}>Asignatura</th>
                        <th style={thStyle}>Ciclo</th>
                        <th style={thStyle}>Grupo / Turno</th>
                        <th style={thStyle}>Docente</th>
                        <th style={thStyle}>Confirmados</th>
                        <th style={thStyle}>En Proforma</th>
                        <th style={thStyle}>Ocupación</th>
                        <th style={thStyle}>Estado</th>
                      </tr>
                    </thead>
                    <tbody>
                      {(data?.matriculados_curso || []).map((r) => (
                        <tr key={r.id_seccion}>
                          <td style={{ ...tdStyle, fontWeight: "700" }}>{r.codigo_curso}</td>
                          <td style={tdStyle}>{r.nombre_curso}</td>
                          <td style={tdStyle}>{r.ciclo}</td>
                          <td style={tdStyle}>{r.grupo} ({r.turno})</td>
                          <td style={tdStyle}>{r.docente_nombre}</td>
                          <td style={{ ...tdStyle, fontWeight: "700", color: "#15803d" }}>{r.matriculados_confirmados}</td>
                          <td style={{ ...tdStyle, color: "#1d4ed8" }}>{r.reservas_en_proforma}</td>
                          <td style={tdStyle}>{r.porcentaje_ocupacion}% ({r.vacantes_totales - r.vacantes_disponibles}/{r.vacantes_totales})</td>
                          <td style={tdStyle}>
                            <span style={badgeStyle(r.estado_seccion === "ABIERTA" ? "#dcfce7" : "#fee2e2", r.estado_seccion === "ABIERTA" ? "#15803d" : "#b91c1c")}>
                              {r.estado_seccion}
                            </span>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                )}

                {activeTab === "vacantes" && (
                  <table style={{ width: "100%", borderCollapse: "collapse" }}>
                    <thead>
                      <tr>
                        <th style={thStyle}>Código</th>
                        <th style={thStyle}>Asignatura</th>
                        <th style={thStyle}>Grupo</th>
                        <th style={thStyle}>Docente</th>
                        <th style={thStyle}>Totales</th>
                        <th style={thStyle}>Ocupadas</th>
                        <th style={thStyle}>Disponibles</th>
                        <th style={thStyle}>% Disp.</th>
                        <th style={thStyle}>Alerta</th>
                      </tr>
                    </thead>
                    <tbody>
                      {(data?.vacantes_disponibles || []).map((r) => (
                        <tr key={r.id_seccion}>
                          <td style={{ ...tdStyle, fontWeight: "700" }}>{r.codigo_curso}</td>
                          <td style={tdStyle}>{r.nombre_curso}</td>
                          <td style={tdStyle}>{r.grupo} ({r.turno})</td>
                          <td style={tdStyle}>{r.docente_nombre}</td>
                          <td style={tdStyle}>{r.vacantes_totales}</td>
                          <td style={tdStyle}>{r.vacantes_ocupadas}</td>
                          <td style={{ ...tdStyle, fontWeight: "800" }}>{r.vacantes_disponibles}</td>
                          <td style={tdStyle}>{r.porcentaje_disponible}%</td>
                          <td style={tdStyle}>{renderAlertaBadge(r.nivel_alerta)}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                )}

                {activeTab === "pagos" && (
                  <div>
                    <div style={{ display: "flex", flexWrap: "wrap", gap: "10px", padding: "12px", background: "#f8fafc", borderBottom: "1px solid #e2e8f0" }}>
                      {(data?.pagos_resumen || []).map((pr) => (
                        <div key={pr.estado_pago} style={{ background: "#ffffff", border: "1px solid #e2e8f0", borderRadius: "8px", padding: "8px 14px", fontSize: "12px" }}>
                          {renderPagoBadge(pr.estado_pago)}{" "}
                          <strong style={{ marginLeft: "6px" }}>{pr.cantidad} reg.</strong> • S/. {Number(pr.monto_total).toFixed(2)}
                        </div>
                      ))}
                    </div>
                    <table style={{ width: "100%", borderCollapse: "collapse" }}>
                      <thead>
                        <tr>
                          <th style={thStyle}>Nro. Operación</th>
                          <th style={thStyle}>Código</th>
                          <th style={thStyle}>Estudiante</th>
                          <th style={thStyle}>Monto</th>
                          <th style={thStyle}>Estado Pago</th>
                          <th style={thStyle}>Estado Matrícula</th>
                          <th style={thStyle}>Créditos</th>
                        </tr>
                      </thead>
                      <tbody>
                        {(data?.pagos_recaudacion || []).map((r) => (
                          <tr key={r.id_pago}>
                            <td style={{ ...tdStyle, fontFamily: "monospace", fontWeight: "700" }}>{r.nro_operacion}</td>
                            <td style={tdStyle}>{r.codigo_estudiante}</td>
                            <td style={tdStyle}>{r.nombre_estudiante}</td>
                            <td style={{ ...tdStyle, fontWeight: "700" }}>S/. {Number(r.monto).toFixed(2)}</td>
                            <td style={tdStyle}>{renderPagoBadge(r.estado_pago)}</td>
                            <td style={tdStyle}>{renderMatriculaEstadoBadge(r.estado_matricula)}</td>
                            <td style={tdStyle}>{r.total_creditos}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}

                {activeTab === "condicion" && (
                  <div>
                    <div style={{ display: "flex", flexWrap: "wrap", gap: "10px", padding: "12px", background: "#f8fafc", borderBottom: "1px solid #e2e8f0" }}>
                      {(data?.condicion_resumen || []).map((cr) => (
                        <div key={cr.condicion_academica} style={{ background: "#ffffff", border: "1px solid #e2e8f0", borderRadius: "8px", padding: "8px 14px", fontSize: "12px" }}>
                          {renderCondicionBadge(cr.condicion_academica)}{" "}
                          <strong style={{ marginLeft: "6px" }}>{cr.total_estudiantes} est.</strong> • Prom: {cr.promedio_general} • Confirmados: {cr.confirmados}
                        </div>
                      ))}
                    </div>
                    <table style={{ width: "100%", borderCollapse: "collapse" }}>
                      <thead>
                        <tr>
                          <th style={thStyle}>Código</th>
                          <th style={thStyle}>Estudiante</th>
                          <th style={thStyle}>Condición</th>
                          <th style={thStyle}>PPA</th>
                          <th style={thStyle}>Créd. Permitidos</th>
                          <th style={thStyle}>Créd. Matriculados</th>
                          <th style={thStyle}>Estado Matrícula</th>
                        </tr>
                      </thead>
                      <tbody>
                        {(data?.condicion_detalle || []).map((r) => (
                          <tr key={r.id_estudiante}>
                            <td style={{ ...tdStyle, fontWeight: "700" }}>{r.codigo_estudiante}</td>
                            <td style={tdStyle}>{r.nombre_estudiante}</td>
                            <td style={tdStyle}>{renderCondicionBadge(r.condicion_academica)}</td>
                            <td style={tdStyle}>{Number(r.promedio_ponderado).toFixed(2)}</td>
                            <td style={tdStyle}>{r.creditos_permitidos}</td>
                            <td style={{ ...tdStyle, fontWeight: "700" }}>{r.creditos_matriculados}</td>
                            <td style={tdStyle}>{renderMatriculaEstadoBadge(r.estado_matricula)}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}

                {activeTab === "portafolio" && (
                  <table style={{ width: "100%", borderCollapse: "collapse" }}>
                    <thead>
                      <tr>
                        <th style={thStyle}>Código</th>
                        <th style={thStyle}>DNI</th>
                        <th style={thStyle}>Ingresante</th>
                        <th style={thStyle}>Correo</th>
                        <th style={thStyle}>Entregados</th>
                        <th style={thStyle}>Pendientes</th>
                        <th style={thStyle}>Estado</th>
                      </tr>
                    </thead>
                    <tbody>
                      {(data?.portafolio_ingresantes || []).map((r) => (
                        <tr key={r.id_estudiante}>
                          <td style={{ ...tdStyle, fontWeight: "700" }}>{r.codigo_estudiante}</td>
                          <td style={tdStyle}>{r.dni}</td>
                          <td style={tdStyle}>{r.nombre_estudiante}</td>
                          <td style={tdStyle}>{r.correo_institucional}</td>
                          <td style={tdStyle}>{r.documentos_entregados} / {r.requisitos_obligatorios}</td>
                          <td style={tdStyle}>{r.documentos_pendientes}</td>
                          <td style={tdStyle}>
                            <span style={badgeStyle(r.estado_portafolio === "HABILITADO" ? "#dcfce7" : "#fee2e2", r.estado_portafolio === "HABILITADO" ? "#15803d" : "#b91c1c")}>
                              {r.estado_portafolio}
                            </span>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                )}

                {activeTab === "docentes" && (
                  <table style={{ width: "100%", borderCollapse: "collapse" }}>
                    <thead>
                      <tr>
                        <th style={thStyle}>Código</th>
                        <th style={thStyle}>Docente</th>
                        <th style={thStyle}>Correo Institucional</th>
                        <th style={thStyle}>Secciones</th>
                        <th style={thStyle}>Cursos</th>
                        <th style={thStyle}>Alumnos Confirmados</th>
                        <th style={thStyle}>En Proforma</th>
                        <th style={thStyle}>Horas / Semana</th>
                      </tr>
                    </thead>
                    <tbody>
                      {(data?.carga_docente || []).map((r) => (
                        <tr key={r.id_docente}>
                          <td style={{ ...tdStyle, fontWeight: "700" }}>{r.codigo_docente}</td>
                          <td style={tdStyle}>{r.docente_nombre}</td>
                          <td style={tdStyle}>{r.correo_institucional}</td>
                          <td style={tdStyle}>{r.total_secciones}</td>
                          <td style={tdStyle}>{r.cursos_distintos}</td>
                          <td style={{ ...tdStyle, fontWeight: "700", color: "#15803d" }}>{r.alumnos_confirmados}</td>
                          <td style={{ ...tdStyle, color: "#1d4ed8" }}>{r.alumnos_en_proforma}</td>
                          <td style={tdStyle}>{r.horas_semanales_programadas} hrs</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                )}
              </>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
