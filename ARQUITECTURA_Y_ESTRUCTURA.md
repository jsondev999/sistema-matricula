# ARQUITECTURA DEL SISTEMA Y DISTRIBUCIÓN DEL CÓDIGO
## SISTEMA WEB DE MATRÍCULA UNIVERSITARIA - UNJBG

**Documentos de Referencia:**
* Requerimientos del Sistema: [REQUERIMIENTOS.md](REQUERIMIENTOS.md)
* Documentación Técnica de BD: [DOCUMENTACION_BD.md](DOCUMENTACION_BD.md)
* Casos de Uso: [diagramas/casos-de-uso/ESPECIFICACION_CASOS_DE_USO.md](diagramas/casos-de-uso/ESPECIFICACION_CASOS_DE_USO.md)

---

## 1. VISIÓN GENERAL DE LA ARQUITECTURA

El sistema implementa una **Arquitectura Cliente-Servidor Desacoplada (Decoupled SPA / REST API)**:

```text
[ Cliente Web (Navegador) ]
          │
          ▼
   React 19 SPA (Vite)  ──(HTTP / JSON Fetch con CORS)──►  Backend PHP 8 puro (Apache / XAMPP)
                                                                  │
                                                        (Conexión PDO Singleton / SQL)
                                                                  ▼
                                                         MySQL 8.0 (InnoDB)
                                                  (19 Tablas 3FN + SPs + Func + Triggers + Vistas)
```

### Principios de Diseño:
1. **Frontend (React 19 + Vite):** Single Page Application (SPA) modular con enrutamiento por estado (`view`) gestionado en `AuthContext.jsx`, temporizador sincronizado de 5 minutos, sala de espera asíncrona, grilla de horarios interactiva y modal de reportes estadísticos.
2. **Backend (PHP 8 puro con PDO, sin ORM):** Arquitectura modular basada en micro-controladores REST atómicos que validan sesiones HMAC-SHA256 y delegan la lógica transaccional crítica a los Procedimientos Almacenados, Funciones y Vistas de MySQL.
3. **Capa de Persistencia (MySQL 8.0 InnoDB):** Base de datos normalizada en 3FN que garantiza consistencia ACID, bloqueos pesimistas a nivel de fila (`SELECT ... FOR UPDATE`), triggers de inmutabilidad/auditoría y vistas de reporte.

---

## 2. ÁRBOL COMPLETO DE DIRECTORIOS DEL PROYECTO

```text
sistema-matricula/
│
├── database/                          # Scripts SQL ejecutables en orden para entrega al docente
│   ├── 01_schema.sql                  # Estructura DDL de 19 tablas (InnoDB, 3FN)
│   ├── 02_functions.sql               # 3 funciones almacenadas (cronograma, cruces, requisitos)
│   ├── 03_stored_procedures.sql       # 19 SPs (transaccionales FOR UPDATE, operativos y CRUD)
│   ├── 04_triggers.sql                # 9 triggers (inmutabilidad, vacantes, horarios, auditoría)
│   ├── 05_views.sql                   # 8 vistas (2 operativas + 6 vistas de reportes)
│   ├── 06_seeds.sql                   # Datos iniciales de prueba (cursos, horarios, 5 perfiles, pagos)
│   ├── 07_estudiantes_reales.sql      # 67 estudiantes reales + 2 matrículas confirmadas de muestra
│   ├── database_completo.sql          # Script consolidado todo-en-uno listo para importar en MySQL
│   └── pruebas_mysql.txt              # [EXIGIDO POR DOCENTE] 13 casos de prueba ejecutables en MySQL
│
├── backend/                           # Backend en PHP 8 puro (Sin ORM / Sin Frameworks)
│   ├── config/
│   │   ├── database.php               # Conexión PDO Singleton a MySQL
│   │   └── cors.php                   # Cabeceras CORS (Allow-Origin) y Content-Type JSON
│   ├── helpers/
│   │   ├── response.php               # Funciones json_response(), json_error(), get_json_input()
│   │   └── auth_middleware.php        # Verificación HMAC-SHA256, expiración y revocación de tokens
│   ├── api/                           # Endpoints RESTful (Controladores de acción única)
│   │   ├── auth/
│   │   │   ├── login.php              # RF-01 y RF-04: Autenticación Bcrypt y cronograma
│   │   │   ├── logout.php             # RF-02: Cierre de sesión y revocación de token en servidor
│   │   │   └── recuperar.php          # RF-03: Token temporal y actualización de contraseña
│   │   ├── portafolio/
│   │   │   ├── subir.php              # RF-05: Validación MIME/extensión y registro vía SP
│   │   │   └── estado.php             # RF-06: Verificación de los 4 documentos obligatorios
│   │   ├── cola/
│   │   │   ├── ingresar.php           # RF-07: Registro en cola y proforma vía SP
│   │   │   └── posicion.php           # RF-08 y RF-09: Polling, avance y limpieza por timeout
│   │   ├── matricula/
│   │   │   ├── perfil.php             # RF-10: Datos académicos y proforma vía SP
│   │   │   ├── creditos.php           # RF-11 y RF-12: SP para clasificar y tope de créditos
│   │   │   ├── catalogo.php           # RF-13: Lectura desde vista vw_catalogo_oferta_academica
│   │   │   ├── agregar_curso.php      # RF-14: SP con SELECT ... FOR UPDATE (Bloqueo pesimista)
│   │   │   ├── retirar_curso.php      # RF-15: SP de retiro y restitución de vacante
│   │   │   ├── proforma.php           # RF-16, RF-17 y RF-18: Horario, cruces y estado de pago
│   │   │   ├── confirmar.php          # RF-19 y RF-20: SP transaccional PROFORMA -> CONFIRMADA
│   │   │   └── timeout.php            # RF-09: Liberación de cupos por expiración de 5 minutos
│   │   └── reportes/
│   │       ├── generar_ficha.php      # RF-21: Ficha Oficial autenticada con QR SVG
│   │       └── estadisticas.php       # Consultas a las 6 vistas de reporte (vw_reporte_*)
│   └── uploads/
│       └── portafolio/                # Imágenes digitalizadas de ingresantes (.jpg, .png)
│
├── frontend/                          # Frontend SPA en React 19 + Vite
│   ├── public/
│   │   ├── favicon.svg
│   │   └── icons.svg
│   ├── src/
│   │   ├── assets/
│   │   ├── components/
│   │   │   ├── Navbar.jsx             # Barra superior con datos, botón Reportes y logout
│   │   │   ├── CountdownTimer.jsx     # Temporizador de 5 minutos sincronizado con servidor
│   │   │   ├── ScheduleGrid.jsx       # Grilla semanal interactiva de horarios (08:00 a 18:00)
│   │   │   └── ReportesModal.jsx      # Modal estadístico conectado a estadisticas.php
│   │   ├── pages/
│   │   │   ├── LoginPage.jsx          # Inicio de sesión + recuperación en 2 pasos
│   │   │   ├── PortafolioPage.jsx     # Carga y reemplazo de 4 documentos para ingresantes
│   │   │   ├── ColaVirtualPage.jsx    # Sala de espera virtual con anillo y progreso en vivo
│   │   │   ├── MatriculaPage.jsx      # Panel maestro: catálogo, leyenda, proforma y grilla
│   │   │   └── ConfirmacionPage.jsx   # Confirmación definitiva y descarga de Ficha Oficial
│   │   ├── services/
│   │   │   └── api.js                 # Cliente Fetch unificado hacia PHP REST API
│   │   ├── context/
│   │   │   └── AuthContext.jsx        # Estado global de usuario, token y enrutamiento por vista
│   │   ├── App.jsx                    # Selector de pantalla según estado autenticado
│   │   ├── main.jsx
│   │   ├── App.css
│   │   └── index.css
│   ├── index.html
│   ├── package.json
│   └── vite.config.js
│
├── diagramas/                         # Modelado del sistema
│   ├── casos-de-uso/                  # CU-01 al CU-06 (PUML, PNG y especificación)
│   └── secuencia/                     # Autenticación, Portafolio, Cola Virtual y Validación
│
├── mockups/                           # Mockups de diseño de pantallas
├── modelo_relacional.pdf              <-- Diagrama relacional de MySQL Workbench
├── REQUERIMIENTOS.md                  # 21 requerimientos funcionales formales
├── DOCUMENTACION_BD.md                # Diccionario de datos (19 tablas) y diagrama ER
├── INFORME_FINAL_Y_SUSTENTACION.md    # Guía de sustentación y rúbrica
├── GUIA_DESPLIEGUE_NUBE.md            # Despliegue en Railway + Vercel
└── AUDITORIA.md                       # Informe de auditoría técnica y cierre de mejoras
```

---

## 3. DETALLE DE RESPONSABILIDADES: BACKEND (PHP 8 + PDO)

Cada archivo en `backend/api/` sigue el principio de **Responsabilidad Única (SRP)** en PHP 8 puro sin frameworks ni ORMs:

### 3.1. `backend/config/database.php`
* Implementa una clase `Database` con patrón **Singleton**.
* Configura `PDO` hacia MySQL con:
  * `PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION`
  * `PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC`
  * `PDO::ATTR_EMULATE_PREPARES => false`

### 3.2. `backend/config/cors.php`
* Configura cabeceras `Access-Control-Allow-Origin: *`, métodos `GET, POST, PUT, DELETE, OPTIONS`, `Authorization` y responde `200 OK` en pre-flight `OPTIONS`.

### 3.3. `backend/api/matricula/agregar_curso.php` (Bloqueo Pesimista)
* Recibe `{ id_proforma, id_seccion }` vía `POST` y llama a:
  ```php
  $stmt = $pdo->prepare("CALL sp_matricular_curso(:proforma, :seccion, @codigo, @mensaje)");
  $stmt->execute([':proforma' => $id_proforma, ':seccion' => $id_seccion]);
  $stmt->closeCursor();
  $res = $pdo->query("SELECT @codigo AS codigo, @mensaje AS mensaje")->fetch();
  ```

### 3.4. `backend/api/matricula/confirmar.php` (Transacción Atómica)
* Invoca `CALL sp_confirmar_matricula(:proforma, @codigo, @mensaje)`.
* El procedimiento almacenado valida en BD:
  1. Que no existan cruces (`fn_validar_cruces_horario == FALSE`).
  2. Que los créditos cumplan mínimo y máximo según condición.
  3. Que el estudiante cuente con pago validado (`PAGADO` o `EXONERADO`) en `pago_matricula`.
* Cambia el estado a `CONFIRMADA`, fija `es_editable = FALSE` (protegido por triggers) y genera `codigo_verificacion` SHA-256.

---

## 4. DETALLE DE RESPONSABILIDADES: FRONTEND (REACT 19 + VITE)

### 4.1. Servicios de Comunicación (`src/services/api.js`)
Centraliza las llamadas `fetch` autenticadas con `Bearer <token>` hacia `${API_BASE_URL}` para `auth/`, `portafolio/`, `cola/`, `matricula/` y `reportes/` (`generar_ficha.php` y `estadisticas.php`).

### 4.2. Componentes Clave
* **`CountdownTimer.jsx`:** Al montar consulta `api.getPosicionCola()` para sincronizar los segundos reales del servidor, persiste cada tick en `localStorage` y dispara `api.timeoutMatricula()` al llegar a cero.
* **`ScheduleGrid.jsx`:** Matriz semanal de Lunes a Sábado (`08:00` a `18:00`). Pinta las materias agregadas y resalta en rojo parpadeante (`conflict-pulse`) las celdas con cruce detectado.
* **`ReportesModal.jsx`:** Modal consultable desde `Navbar.jsx` que consume `GET /api/reportes/estadisticas.php` para mostrar KPIs y las 6 vistas de reporte SQL.

---

## 5. CAPA DE BASE DE DATOS Y ENTREGABLES PARA EL DOCENTE (`database/`)

1. **`01_schema.sql`:** 19 tablas en 3FN con `ENGINE=InnoDB` y `utf8mb4_unicode_ci`.
2. **`02_functions.sql`:** 3 funciones (`fn_validar_cronograma`, `fn_validar_cruces_horario`, `fn_validar_requisitos_completos`).
3. **`03_stored_procedures.sql`:** 19 procedimientos almacenados (5 transaccionales con `FOR UPDATE`, 3 operativos y 11 CRUD maestros).
4. **`04_triggers.sql`:** 9 triggers de integridad, validación de horarios/vacantes y auditoría automática.
5. **`05_views.sql`:** 8 vistas (2 operativas + 6 reportes de sustentación).
6. **`06_seeds.sql` y `07_estudiantes_reales.sql`:** Datos iniciales, 72 estudiantes con hash Bcrypt real y 2 matrículas confirmadas de muestra.
7. **`database_completo.sql`:** Script consolidado ejecutable de principio a fin.
8. **`pruebas_mysql.txt`:** 13 casos de prueba en texto plano listos para ejecutar en MySQL Workbench o phpMyAdmin.

---

## 6. GUÍA RÁPIDA DE PUESTA EN MARCHA LOCAL

### Paso 1: Configurar la Base de Datos
1. Inicia **Apache** y **MySQL** desde XAMPP.
2. Importa `database/database_completo.sql` desde phpMyAdmin, MySQL Workbench o CLI (`mysql -u root -p < database/database_completo.sql`).

### Paso 2: Configurar el Backend (PHP 8)
1. Copia o enlaza el proyecto en `C:\xampp\htdocs\sistema-matricula\` (o usa `php -S localhost:8000` dentro de `backend/`).
2. Verifica en `backend/config/database.php` las credenciales locales (`127.0.0.1`, `root`, `""`, `sistema_matricula`).

### Paso 3: Iniciar el Frontend (React + Vite)
```bash
cd frontend
npm install
npm run dev
```
Abre `http://localhost:5173`.
