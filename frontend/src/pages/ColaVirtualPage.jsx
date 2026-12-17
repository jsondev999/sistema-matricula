import React, { useState, useEffect, useRef } from "react";
import { useAuth } from "../context/AuthContext";
import { api } from "../services/api";
import Navbar from "../components/Navbar";
import {
  Users, Clock, ArrowRight, ShieldCheck,
  RefreshCw, AlertCircle, Sparkles, ListOrdered
} from "lucide-react";

export default function ColaVirtualPage() {
  const { setView } = useAuth();
  const [posicion, setPosicion] = useState(null);
  const [personasDelante, setPersonasDelante] = useState(0);
  const [totalEnCola, setTotalEnCola] = useState(1);
  const [estadoTurno, setEstadoTurno] = useState("EN_ESPERA");
  const [turnoActivo, setTurnoActivo] = useState(false);
  const [registrado, setRegistrado] = useState(false);
  const [segundosRestantes, setSegundosRestantes] = useState(60);
  const [ingresandoMatricula, setIngresandoMatricula] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [pollingCount, setPollingCount] = useState(0);
  const [turnoExpirado, setTurnoExpirado] = useState(false);
  const [isMobile, setIsMobile] = useState(window.innerWidth < 640);

  const mountedRef = useRef(true);
  const ingresandoRef = useRef(false);

  useEffect(() => {
    mountedRef.current = true;
    return () => {
      mountedRef.current = false;
    };
  }, []);

  useEffect(() => {
    const handleResize = () => setIsMobile(window.innerWidth < 640);
    window.addEventListener("resize", handleResize);
    return () => window.removeEventListener("resize", handleResize);
  }, []);

  const registrarEnCola = async () => {
    if (!mountedRef.current || ingresandoRef.current) return;
    try {
      setLoading(true);
      setRegistrado(false);
      setError("");
      setTurnoExpirado(false);
      setTurnoActivo(false);
      setEstadoTurno("EN_ESPERA");
      const res = await api.ingresarCola();
      if (!mountedRef.current || ingresandoRef.current) return;
      const pos = Number(res.posicion || 1);
      setPosicion(pos);
      setPersonasDelante(Math.max(0, pos - 1));
      setTotalEnCola(Math.max(pos, 1));
      if (res.turno_activo) {
        const est = res.estado_turno || "TURNO_HABILITADO";
        const defaultSeg = est === "EN_MATRICULA" ? 300 : 60;
        const seg = res.segundos_restantes ?? defaultSeg;
        setEstadoTurno(est);
        setSegundosRestantes(seg);
        localStorage.setItem("turno_segundos", String(seg));
        setTurnoActivo(true);
      }
      setRegistrado(true);
    } catch (err) {
      if (!mountedRef.current || ingresandoRef.current) return;
      if (err.data?.redirect === "/portafolio") {
        setView("portafolio");
        return;
      }
      if (err.data?.redirect === "/voucher" || err.status === 402) {
        setView("voucher");
        return;
      }
      setError(err.message || "Error al acceder a la sala de espera.");
    } finally {
      if (mountedRef.current) {
        setLoading(false);
      }
    }
  };

  useEffect(() => {
    registrarEnCola();
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // Polling periódico cada 5 segundos cuando ya fue registrado y está en espera
  useEffect(() => {
    if (!registrado || turnoActivo) return;

    let cancelled = false;

    const consultarPosicion = async () => {
      if (cancelled || !mountedRef.current || ingresandoRef.current) return;
      try {
        const res = await api.getPosicionCola();
        if (cancelled || !mountedRef.current || ingresandoRef.current) return;
        const pos = res.numero_turno ?? res.posicion;
        setPosicion(pos);
        if (res.personas_delante !== undefined) setPersonasDelante(res.personas_delante);
        if (res.total_en_cola !== undefined) setTotalEnCola(res.total_en_cola);
        setPollingCount((prev) => prev + 1);

        if (res.turno_activo) {
          setError("");
          const est = res.estado_turno || "TURNO_HABILITADO";
          const defaultSeg = est === "EN_MATRICULA" ? 300 : 60;
          const seg = res.segundos_restantes ?? defaultSeg;
          setEstadoTurno(est);
          setSegundosRestantes(seg);
          localStorage.setItem("turno_segundos", String(seg));
          setTurnoActivo(true);
        }

        if (res.estado_turno === "FINALIZADO" || res.redirect === "/confirmacion") {
          setView("confirmacion");
        }
      } catch (err) {
        if (cancelled || !mountedRef.current || ingresandoRef.current) return;
        const redirect = err.data?.redirect;
        if (redirect === "/portafolio") {
          setView("portafolio");
        } else if (redirect === "/voucher" || err.status === 402) {
          setView("voucher");
        } else if (redirect === "/confirmacion") {
          setView("confirmacion");
        } else if (redirect === "/cola-virtual" || err.data?.expirado || err.status === 404) {
          registrarEnCola();
        } else {
          setError(err.message);
        }
      }
    };

    const intervalo = setInterval(consultarPosicion, 5000);
    return () => {
      cancelled = true;
      clearInterval(intervalo);
    };
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [registrado, turnoActivo, setView]);

  // Cronómetro regresivo cuando el turno está activo
  useEffect(() => {
    if (!turnoActivo) return;

    const tick = setInterval(() => {
      if (ingresandoRef.current || !mountedRef.current) {
        return;
      }
      setSegundosRestantes((prev) => {
        if (ingresandoRef.current) return prev;
        const next = prev - 1;
        localStorage.setItem("turno_segundos", String(Math.max(0, next)));
        if (next <= 0) {
          clearInterval(tick);
          api.timeoutMatricula()
            .catch(() => {})
            .finally(() => {
              if (mountedRef.current && !ingresandoRef.current) {
                registrarEnCola();
              }
            });
        }
        return Math.max(0, next);
      });
    }, 1000);

    return () => clearInterval(tick);
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [turnoActivo]);

  const handleIngresarMatricula = async () => {
    ingresandoRef.current = true;
    try {
      setIngresandoMatricula(true);
      setError("");
      const res = await api.iniciarMatricula();
      if (res.redirect === "/confirmacion") {
        setView("confirmacion");
        return;
      }
      const seg = res.segundos_restantes ?? 300;
      localStorage.setItem("turno_segundos", String(seg));
      setView("matricula");
    } catch (err) {
      ingresandoRef.current = false;
      if (err.data?.expirado || err.status === 408) {
        registrarEnCola();
      } else {
        setError(err.message || "No se pudo iniciar la sesión de matrícula.");
      }
    } finally {
      if (mountedRef.current) {
        setIngresandoMatricula(false);
      }
    }
  };

  const formatTime = (secs) => {
    const m = Math.floor(Math.max(0, secs) / 60);
    const s = Math.max(0, secs) % 60;
    return `${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}`;
  };

  const isPhaseIngreso = estadoTurno === "TURNO_HABILITADO";
  const isUrgent = turnoActivo && (isPhaseIngreso ? segundosRestantes <= 20 : segundosRestantes <= 60);
  const isMedium = turnoActivo && !isUrgent && (isPhaseIngreso ? segundosRestantes <= 35 : segundosRestantes <= 120);
  const timerColor = isUrgent ? "#ef4444" : isMedium ? "#f59e0b" : "#10b981";
  const timerBg = isUrgent ? "rgba(239,68,68,0.15)" : isMedium ? "rgba(245,158,11,0.15)" : "rgba(16,185,129,0.15)";

  // Progreso visual para el anillo circular y barra horizontal (fiel a mockups/cola.png)
  const totalSafe = Math.max(1, totalEnCola || posicion || 1);
  const posSafe = Math.max(1, posicion || 1);
  const avanceRatio = Math.min(1, Math.max(0.12, (totalSafe - posSafe + 1) / totalSafe));
  const progresoPct = Math.round(avanceRatio * 100);
  const radio = 58;
  const circunferencia = 2 * Math.PI * radio;
  const strokeOffset = circunferencia * (1 - avanceRatio);

  return (
    <div style={{ minHeight: "100vh", background: "#f8fafc" }}>
      <Navbar />

      <main style={{
        maxWidth: "740px",
        margin: isMobile ? "16px auto" : "36px auto",
        padding: isMobile ? "0 12px" : "0 20px"
      }} className="fade-in">

        {(error || turnoExpirado) && (
          <div style={{
            background: "#fee2e2",
            borderLeft: "4px solid #ef4444",
            color: "#991b1b",
            padding: isMobile ? "10px 12px" : "14px",
            borderRadius: "8px",
            marginBottom: "16px",
            display: "flex",
            gap: "8px",
            fontSize: isMobile ? "13px" : "14px",
            lineHeight: "1.5"
          }}>
            <AlertCircle size={18} color="#dc2626" style={{ flexShrink: 0, marginTop: "2px" }} />
            <span>
              {turnoExpirado
                ? "⏰ Tu tiempo expiró. Tus reservas fueron liberadas. Recarga para volver a la cola."
                : error}
            </span>
          </div>
        )}

        <div style={{
          background: "#ffffff",
          borderRadius: isMobile ? "16px" : "20px",
          border: "1px solid #e2e8f0",
          boxShadow: "0 20px 25px -5px rgba(0, 0, 0, 0.05)",
          overflow: "hidden",
          textAlign: "center"
        }}>
          {/* Header Banner */}
          <div style={{
            background: turnoExpirado
              ? "linear-gradient(135deg, #dc2626 0%, #b91c1c 100%)"
              : turnoActivo
              ? "linear-gradient(135deg, #10b981 0%, #059669 100%)"
              : "linear-gradient(135deg, #1e3a8a 0%, #2563eb 100%)",
            color: "#ffffff",
            padding: isMobile ? "22px 16px" : "32px 24px",
            transition: "all 0.5s ease"
          }}>
            <div style={{
              display: "inline-flex",
              background: "rgba(255, 255, 255, 0.2)",
              padding: isMobile ? "12px" : "14px",
              borderRadius: "50%",
              marginBottom: "10px"
            }}>
              {turnoActivo
                ? <Sparkles size={isMobile ? 32 : 42} color="#ffffff" />
                : <Users size={isMobile ? 32 : 42} color="#ffffff" />}
            </div>
            <h2 style={{
              fontSize: isMobile ? "18px" : "24px",
              color: "#ffffff",
              margin: 0,
              lineHeight: "1.3"
            }}>
              {turnoExpirado
                ? "TURNO EXPIRADO"
                : turnoActivo
                ? "¡ES TU TURNO DE MATRÍCULA!"
                : "Cola de Espera para Matrícula"}
            </h2>
            <p style={{
              margin: "6px 0 0",
              color: "rgba(255,255,255,0.88)",
              fontSize: isMobile ? "12px" : "14px",
              lineHeight: "1.5"
            }}>
              {turnoExpirado
                ? "Su tiempo se agotó. Puede reingresar a la cola recargando la página."
                : turnoActivo
                ? isPhaseIngreso
                  ? "El servidor ha habilitado su acceso. Tiene 1 minuto para ingresar al portal de matrícula."
                  : "Su sesión de matrícula está activa."
                : "Estamos regulando el ingreso para mantener el portal estable. Tu lugar está reservado."}
            </p>
          </div>

          {/* Cuerpo Central */}
          <div style={{ padding: isMobile ? "22px 16px" : "36px 30px" }}>
            {loading ? (
              <div style={{ padding: "24px", color: "#64748b", fontSize: isMobile ? "14px" : "16px" }}>
                Ingresando a la cola virtual...
              </div>
            ) : turnoActivo ? (
              <div className="fade-in">
                <div style={{
                  background: "#ecfdf5",
                  border: `2px solid ${timerColor}`,
                  borderRadius: "16px",
                  padding: isMobile ? "18px 14px" : "24px",
                  marginBottom: isMobile ? "18px" : "24px",
                  transition: "border-color 0.5s"
                }}>
                  <div style={{
                    fontSize: isMobile ? "12px" : "15px",
                    color: "#065f46",
                    fontWeight: "600",
                    marginBottom: "4px",
                    letterSpacing: "0.5px"
                  }}>
                    TURNO HABILITADO
                  </div>
                  <div style={{
                    fontSize: isMobile ? "28px" : "40px",
                    fontWeight: "800",
                    color: "#047857",
                    letterSpacing: "1px"
                  }}>
                    TURNO ACTIVO #01
                  </div>

                  <div style={{
                    display: "inline-flex",
                    alignItems: "center",
                    gap: "6px",
                    background: timerBg,
                    border: `1px solid ${timerColor}`,
                    color: timerColor,
                    padding: isMobile ? "6px 16px" : "8px 24px",
                    borderRadius: "30px",
                    marginTop: "12px",
                    fontWeight: "800",
                    fontSize: isMobile ? "24px" : "28px",
                    fontFamily: "monospace",
                    animation: isUrgent ? "pulseRed 1s infinite" : "none"
                  }}>
                    <Clock size={isMobile ? 18 : 22} />
                    {formatTime(segundosRestantes)}
                  </div>
                  <div style={{ fontSize: "12px", color: "#6b7280", marginTop: "6px", lineHeight: "1.4" }}>
                    {isUrgent
                      ? "⚠️ ¡Tiempo casi agotado! Ingresa ya para no perder tu turno."
                      : isPhaseIngreso
                      ? "Al ingresar al portal de matrícula iniciará tu contador de 5 minutos"
                      : "Este reloj continúa corriendo durante su selección de cursos"}
                  </div>
                </div>

                <button
                  onClick={handleIngresarMatricula}
                  disabled={segundosRestantes <= 0 || ingresandoMatricula}
                  style={{
                    background: segundosRestantes <= 0 || ingresandoMatricula
                      ? "#9ca3af"
                      : "linear-gradient(135deg, #10b981 0%, #059669 100%)",
                    color: "#ffffff",
                    border: "none",
                    padding: isMobile ? "14px 20px" : "16px 36px",
                    borderRadius: "10px",
                    fontSize: isMobile ? "14px" : "16px",
                    fontWeight: "700",
                    cursor: segundosRestantes <= 0 || ingresandoMatricula ? "not-allowed" : "pointer",
                    display: isMobile ? "flex" : "inline-flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: "10px",
                    width: isMobile ? "100%" : "auto",
                    boxShadow: segundosRestantes > 0 && !ingresandoMatricula ? "0 10px 15px -3px rgba(16,185,129,0.4)" : "none"
                  }}
                >
                  <span>
                    {ingresandoMatricula
                      ? "Iniciando sesión..."
                      : isMobile
                      ? "Ingresar a Matricularme"
                      : "Ingresar a Selección de Cursos"}
                  </span>
                  <ArrowRight size={isMobile ? 18 : 20} />
                </button>
              </div>
            ) : !turnoExpirado ? (
              <div>
                {/* Anillo circular único (sin barra horizontal repetitiva) */}
                <div style={{
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  gap: "16px",
                  marginBottom: "24px"
                }}>
                  <div style={{ position: "relative", width: "152px", height: "152px", margin: "0 auto" }}>
                    <svg width="152" height="152" viewBox="0 0 152 152" style={{ transform: "rotate(-90deg)" }}>
                      <circle cx="76" cy="76" r={radio} fill="none" stroke="#e2e8f0" strokeWidth="10" />
                      <circle
                        cx="76"
                        cy="76"
                        r={radio}
                        fill="none"
                        stroke="#2563eb"
                        strokeWidth="10"
                        strokeLinecap="round"
                        strokeDasharray={circunferencia}
                        strokeDashoffset={strokeOffset}
                        style={{ transition: "stroke-dashoffset 0.6s ease" }}
                      />
                    </svg>
                    <div style={{
                      position: "absolute",
                      inset: 0,
                      display: "flex",
                      flexDirection: "column",
                      alignItems: "center",
                      justifyContent: "center"
                    }}>
                      <span style={{ fontSize: "10px", fontWeight: "700", color: "#64748b", letterSpacing: "0.8px" }}>
                        TU TURNO
                      </span>
                      <span style={{ fontSize: "26px", fontWeight: "900", color: "#0f172a", lineHeight: "1.15" }}>
                        N.º {posicion ?? "--"}
                      </span>
                      <span style={{ fontSize: "10px", fontWeight: "700", color: "#16a34a", marginTop: "2px" }}>
                        ● En vivo
                      </span>
                    </div>
                  </div>

                  <div style={{
                    display: "inline-flex",
                    alignItems: "center",
                    justifyContent: "center",
                    gap: "8px",
                    fontSize: "14px",
                    color: "#475569"
                  }}>
                    <Users size={16} color="#2563eb" style={{ flexShrink: 0 }} />
                    <span>
                      Hay <strong>{personasDelante}</strong> {personasDelante === 1 ? "estudiante" : "estudiantes"} antes que tú. Mantén esta ventana abierta.
                    </span>
                  </div>
                </div>

                {/* Dos tarjetas inferiores alineadas con mockups/cola.png */}
                <div style={{
                  display: "grid",
                  gridTemplateColumns: isMobile ? "1fr" : "1fr 1fr",
                  gap: "12px",
                  marginBottom: "18px",
                  textAlign: "left"
                }}>
                  <div style={{
                    background: "#eff6ff",
                    border: "1px solid #bfdbfe",
                    borderRadius: "12px",
                    padding: "14px 16px"
                  }}>
                    <div style={{ fontSize: "11px", fontWeight: "700", color: "#1d4ed8", display: "flex", alignItems: "center", gap: "6px" }}>
                      <Clock size={14} />
                      <span>TIEMPO POR ESTUDIANTE</span>
                    </div>
                    <div style={{ fontSize: "20px", fontWeight: "800", color: "#1e3a8a", marginTop: "4px" }}>
                      05:00 min
                    </div>
                  </div>

                  <div style={{
                    background: "#f8fafc",
                    border: "1px solid #e2e8f0",
                    borderRadius: "12px",
                    padding: "14px 16px"
                  }}>
                    <div style={{ fontSize: "11px", fontWeight: "700", color: "#475569", display: "flex", alignItems: "center", gap: "6px" }}>
                      <ListOrdered size={14} />
                      <span>POSICIÓN</span>
                    </div>
                    <div style={{ fontSize: "20px", fontWeight: "800", color: "#0f172a", marginTop: "4px" }}>
                      {posicion ?? "--"} de {totalEnCola}
                    </div>
                    <div style={{ fontSize: "11px", color: "#64748b" }}>
                      Tu lugar permanece reservado
                    </div>
                  </div>
                </div>

                {/* Indicador de sondeo */}
                <div style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  gap: "6px",
                  fontSize: "12px",
                  color: "#94a3b8"
                }}>
                  <RefreshCw size={13} style={{ animation: "spin 2s linear infinite", flexShrink: 0 }} />
                  <span>
                    Actualizando automáticamente cada 5 segundos (Sondeo #{pollingCount})...
                  </span>
                </div>
              </div>
            ) : null}

            {!turnoExpirado && (
              <div style={{
                marginTop: "22px",
                paddingTop: "16px",
                borderTop: "1px solid #f1f5f9",
                display: "flex",
                alignItems: "flex-start",
                justifyContent: "center",
                gap: "8px",
                fontSize: "12px",
                color: "#64748b",
                lineHeight: "1.5"
              }}>
                <ShieldCheck size={15} color="#10b981" style={{ flexShrink: 0, marginTop: "1px" }} />
                <span>
                  Por favor, mantenga abierta esta ventana. El sistema habilitará el acceso en cuanto llegue su turno.
                </span>
              </div>
            )}
          </div>
        </div>
      </main>
    </div>
  );
}
