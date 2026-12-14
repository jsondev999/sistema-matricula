# Sistema Web de Matrícula Universitaria - UNJBG (ESIS)

> Sistema web transaccional desarrollado bajo arquitectura desacoplada para la Escuela Profesional de Ingeniería en Informática y Sistemas (**ESIS**) de la **Universidad Nacional Jorge Basadre Grohmann (UNJBG)**.

---

## 🚀 Arquitectura y Tecnologías

| Capa | Tecnología | Justificación y Cumplimiento de Rúbrica |
| :--- | :--- | :--- |
| **Frontend** | React 19 + Vite + Lucide Icons | Interfaz tipo Single Page Application (SPA), cuadrícula semanal de horarios interactiva, temporizador sincronizado de 5 minutos, sala de espera virtual con sondeo en tiempo real y modal de reportes académicos. |
| **Backend** | PHP 8.2 puro + PDO | Arquitectura modular basada en micro-controladores REST atómicos sin ORM, patrón Singleton para PDO, validación de sesiones con tokens HMAC-SHA256 (expiración y revocación) y respuestas JSON normalizadas. |
| **Base de Datos** | MySQL 8.0+ (Motor InnoDB) | Normalización en Tercera Forma Normal (**3FN**) en 19 tablas, integridad referencial estricta, bloqueo pesimista con `SELECT ... FOR UPDATE`, 3 funciones, 19 procedimientos almacenados (transaccionales, operativos y CRUD), 9 triggers y 8 vistas (2 operativas + 6 reportes). |

---

## 📁 Estructura del Repositorio

```text
sistema-matricula/
├── backend/                         # Backend en PHP 8 puro (PDO Singleton, sin ORM)
│   ├── api/
│   │   ├── auth/                    # login.php, logout.php, recuperar.php
│   │   ├── portafolio/              # estado.php, subir.php (JPG/PNG máx 2MB + MIME real)
│   │   ├── cola/                    # ingresar.php, posicion.php (polling cada 5s)
│   │   ├── matricula/               # perfil.php, creditos.php, catalogo.php, proforma.php,
│   │   │                            # agregar_curso.php, retirar_curso.php, confirmar.php, timeout.php
│   │   └── reportes/                # generar_ficha.php (Ficha + QR SVG), estadisticas.php (6 vistas)
│   ├── config/                      # database.php (PDO Singleton), cors.php
│   ├── helpers/                     # response.php, auth_middleware.php (HMAC + expiración + revocación)
│   └── uploads/portafolio/          # Almacenamiento seguro de documentos de ingresantes
│
├── database/                        # Scripts SQL ejecutables en orden y pruebas
│   ├── 01_schema.sql                # 19 tablas normalizadas en 3FN (18 dominio + auditoria_matricula)
│   ├── 02_functions.sql             # fn_validar_cronograma, fn_validar_cruces_horario, fn_validar_requisitos_completos
│   ├── 03_stored_procedures.sql     # 19 SPs (FOR UPDATE, confirmación, timeout, portafolio, cola, CRUD)
│   ├── 04_triggers.sql              # 9 triggers (inmutabilidad, vacantes, horarios, auditoría)
│   ├── 05_views.sql                 # 8 vistas (2 operativas + 6 reportes académicos/gerenciales)
│   ├── 06_seeds.sql                 # Datos iniciales de prueba (cursos, horarios, 5 perfiles, pagos)
│   ├── 07_estudiantes_reales.sql    # 67 estudiantes reales + 2 matrículas confirmadas de muestra
│   ├── database_completo.sql        # Script unificado completo listo para importar en MySQL
│   └── pruebas_mysql.txt            # 13 casos de prueba documentados (SPs, funciones, triggers, CRUD, reportes)
│
├── diagramas/                       # Diagramas de Casos de Uso y Secuencia
│   ├── casos-de-uso/                # CU-01 al CU-06 en PlantUML y PNGs
│   │   └── ESPECIFICACION_CASOS_DE_USO.md
│   └── secuencia/                   # Autenticación, Portafolio, Cola Virtual, Validación y Ficha
│
├── frontend/                        # SPA en React 19 + Vite
│   ├── src/
│   │   ├── components/              # Navbar, CountdownTimer, ScheduleGrid, ReportesModal
│   │   ├── context/                 # AuthContext.jsx (Estado global y enrutamiento por vista)
│   │   ├── pages/                   # LoginPage, PortafolioPage, ColaVirtualPage,
│   │   │                            # MatriculaPage, ConfirmacionPage
│   │   └── services/                # api.js (Cliente HTTP REST)
│
├── DOCUMENTACION_BD.md              # Diccionario de datos (19 tablas), relaciones y diagrama ER Mermaid
├── REQUERIMIENTOS.md                # 21 requerimientos funcionales y matriz de trazabilidad
├── ARQUITECTURA_Y_ESTRUCTURA.md     # Especificación de arquitectura y protocolos
├── INFORME_FINAL_Y_SUSTENTACION.md  # Guía de sustentación y cumplimiento de rúbrica
└── AUDITORIA.md                     # Informe de auditoría técnica y plan de cierre
```

---

## ⚡ Guía de Instalación y Ejecución Local

### 1. Base de Datos (MySQL en XAMPP)
1. Inicie el módulo **MySQL** desde el Panel de Control de XAMPP.
2. Abra su cliente de base de datos preferido (phpMyAdmin o MySQL Workbench) e importe el archivo unificado:
   ```bash
   mysql -u root -p < database/database_completo.sql
   ```
   *Esto creará la base de datos `sistema_matricula` con las 19 tablas, 3 funciones, 19 procedimientos almacenados, 9 triggers, 8 vistas y datos iniciales de prueba (72 estudiantes en total).*

### 2. Backend (PHP 8)
Puede ejecutarse de dos maneras:
- **Opción A (Recomendada con servidor embebido de PHP)**:
  ```bash
  cd backend
  C:\xampp\php\php.exe -S localhost:8000
  ```
  *(En este caso, configure `VITE_API_URL=http://localhost:8000/api` en el frontend).*
- **Opción B (Vía Apache de XAMPP)**:
  Copie o enlace simbólicamente la carpeta del proyecto a `C:\xampp\htdocs\sistema-matricula`.
  La API responderá por defecto en `http://localhost/sistema-matricula/backend/api`.

### 3. Frontend (React + Vite)
1. Abra una terminal en la carpeta `frontend`:
   ```bash
   cd frontend
   npm install
   npm run dev
   ```
2. Abra su navegador en `http://localhost:5173`.

---

## 👥 Cuentas de Prueba Pre-cargadas (`database/06_seeds.sql`)

Para facilitar la evaluación del docente y las pruebas, la pantalla de Login incluye botones de acceso directo para los siguientes escenarios (contraseña para todas: `123456`):

| Estudiante | Código | Contraseña | Condición | Escenario que Demuestra |
| :--- | :--- | :--- | :--- | :--- |
| **Juan Carlos Pérez Condori** | `2026-119001` | `123456` | REGULAR (Ingresante) | **Ingresante sin portafolio**: Bloqueado en el módulo de Portafolio hasta subir los 4 documentos requeridos (Constancia de Ingreso, DNI, Foto, Salud). |
| **María Fernanda Gómez Quispe** | `2026-119002` | `123456` | REGULAR (Ingresante) | **Ingresante con portafolio completo**: Cumple 4/4 documentos y pasa directo a la Sala de Espera Virtual. |
| **Kevin Arnold Mamani Ticona** | `2023-119010` | `123456` | REGULAR (PPA `13.50`) | **Alumno Regular**: Turno inicial activo en cola, límite de 12 a 23 créditos, pago `PAGADO`, restricción de adelanto en `IS-601`. |
| **Andrea Sofía López Ramos** | `2022-119005` | `123456` | DESTACADO (PPA `16.80`) | **Alumno Destacado (PPA >= 14.00)**: Límite ampliado de 12 a **28 créditos** y habilitación de adelanto de asignaturas (`IS-601 Inteligencia Artificial`). |
| **Christian David Huanca Calizaya** | `2021-119099` | `123456` | ESPECIAL (PPA `10.20`) | **Alumno Especial**: Límite restringido de 1 a **11 créditos** y pago en estado `PENDIENTE` (demuestra el bloqueo al confirmar). |

---

## 📋 Cumplimiento de la Rúbrica de Evaluación

- **Punto 1 (Base de Datos MySQL):**
  - 19 tablas normalizadas en 3FN con motor `InnoDB` (`database/01_schema.sql`).
  - 3 funciones almacenadas (`database/02_functions.sql`).
  - 19 procedimientos almacenados: bloqueo pesimista con `SELECT ... FOR UPDATE`, confirmación con pago obligatorio, timeout, operativos y CRUD (`database/03_stored_procedures.sql`).
  - 9 triggers de integridad, validación de horarios/vacantes y bitácora de auditoría (`database/04_triggers.sql`).
  - 8 vistas consolidadas: 2 operativas + 6 vistas de reportes académicos y gerenciales (`database/05_views.sql`).
  - Script SQL unificado (`database/database_completo.sql`).
- **Punto 2 (Pruebas en archivo de texto plano):**
  - Documentado con **13 casos de prueba ejecutables** (funciones, SPs transaccionales, pago obligatorio, triggers, CRUD y 6 reportes) en `database/pruebas_mysql.txt`.
- **Diccionario de Datos y Modelo Relacional:**
  - En `DOCUMENTACION_BD.md` (19 tablas, matriz de 25 relaciones foráneas y diagrama ER Mermaid) y `modelo_relacional.pdf`.
- **Diagramas de Casos de Uso y Secuencia:**
  - Casos de uso `CU-01` a `CU-06` y diagramas de secuencia en `diagramas/`.
