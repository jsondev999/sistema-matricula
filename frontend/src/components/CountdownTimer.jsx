import React, { useState, useEffect, useRef } from "react";
import { Clock, AlertTriangle } from "lucide-react";
import { api } from "../services/api";

export default function CountdownTimer({ onTimeout, initialSeconds }) {
  const realSeconds = initialSeconds ?? parseInt(localStorage.getItem("turno_segundos") || "300", 10);
  const initial = Number.isFinite(realSeconds) && realSeconds > 0 ? realSeconds : 300;
  const [seconds, setSeconds] = useState(initial);
  const onTimeoutRef = useRef(onTimeout);
  const timedOutRef = useRef(false);
  const syncingRef = useRef(true);

  useEffect(() => {
    onTimeoutRef.current = onTimeout;
  }, [onTimeout]);

  // Sincronizar con el tiempo real del servidor al montar (evita reinicio al pulsar F5)
  useEffect(() => {
    let mounted = true;
    timedOutRef.current = false;
    syncingRef.current = true;

    const sincronizarTiempo = async () => {
      try {
        const res = await api.getPosicionCola();
        if (!mounted) return;

        let segServidor = res?.segundos_restantes;
        if (res?.estado_turno === "TURNO_HABILITADO") {
          const initRes = await api.iniciarMatricula();
          if (!mounted) return;
          segServidor = initRes?.segundos_restantes ?? 300;
        }

        if (typeof segServidor === "number") {
          const seg = Math.max(0, segServidor);
          setSeconds(seg);
          localStorage.setItem("turno_segundos", String(seg));
          syncingRef.current = false;
          if (seg <= 0 && !timedOutRef.current) {
            timedOutRef.current = true;
            onTimeoutRef.current?.();
          }
        } else {
          syncingRef.current = false;
        }
      } catch (err) {
        if (!mounted) return;
        syncingRef.current = false;
        if ((err?.status === 408 || err?.status === 410 || err?.data?.expirado) && !timedOutRef.current) {
          timedOutRef.current = true;
          localStorage.setItem("turno_segundos", "0");
          setSeconds(0);
          onTimeoutRef.current?.();
        }
      }
    };

    sincronizarTiempo();

    return () => {
      mounted = false;
    };
  }, []);

  // Tick estable de 1 segundo que persiste en localStorage
  useEffect(() => {
    const timer = setInterval(() => {
      setSeconds((prev) => {
        if (syncingRef.current) return prev;
        const next = Math.max(0, prev - 1);
        localStorage.setItem("turno_segundos", String(next));
        if (next <= 0 && !timedOutRef.current) {
          timedOutRef.current = true;
          clearInterval(timer);
          setTimeout(() => onTimeoutRef.current?.(), 0);
        }
        return next;
      });
    }, 1000);

    return () => clearInterval(timer);
  }, []);

  const minutes = Math.floor(seconds / 60);
  const remainingSecs = seconds % 60;
  const formattedTime = `${String(minutes).padStart(2, "0")}:${String(remainingSecs).padStart(2, "0")}`;

  let bgStyle = "rgba(16, 185, 129, 0.2)";
  let textStyle = "#34d399";
  let borderStyle = "1px solid rgba(52, 211, 153, 0.4)";
  let isUrgent = false;

  if (seconds <= 60) {
    bgStyle = "rgba(239, 68, 68, 0.3)";
    textStyle = "#fca5a5";
    borderStyle = "1px solid #ef4444";
    isUrgent = true;
  } else if (seconds <= 120) {
    bgStyle = "rgba(245, 158, 11, 0.25)";
    textStyle = "#fcd34d";
    borderStyle = "1px solid #f59e0b";
  }

  return (
    <div
      style={{
        display: "flex",
        alignItems: "center",
        gap: "8px",
        background: bgStyle,
        border: borderStyle,
        color: textStyle,
        padding: "6px 16px",
        borderRadius: "20px",
        fontWeight: "700",
        fontSize: "14px",
        boxShadow: isUrgent ? "0 0 12px rgba(239,68,68,0.5)" : "none",
        animation: isUrgent ? "pulseRed 1s infinite" : "none",
      }}
    >
      {isUrgent ? <AlertTriangle size={18} /> : <Clock size={18} />}
      <span>TIEMPO RESTANTE: {formattedTime}</span>
    </div>
  );
}
