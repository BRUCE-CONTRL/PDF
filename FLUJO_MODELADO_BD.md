# Flujo del Modelado de Base de Datos - Cátedra de Familia

## 🎯 Objetivo del Sistema
Gestionar **tareas familiares semanales/quincenales** que los acudientes completan con sus hijos, los docentes califican, y las notas se incluyen en el **boletín escolar**.

---

## 📊 Flujo Completo (5 Pasos)

```
┌─────────────┐      ┌─────────────┐      ┌─────────────┐      ┌─────────────┐      ┌─────────────┐
│   SETUP     │  →   │ ASIGNACIÓN  │  →   │   ENTREGA   │  →   │ CALIFICACIÓN│  →   │  BOLETÍN    │
│  Instituc.  │      │   Docente   │      │  Acudiente  │      │   Docente   │      │   Periodo   │
└─────────────┘      └─────────────┘      └─────────────┘      └─────────────┘      └─────────────┘
```

---

## 1️⃣ SETUP INSTITUCIONAL

**Tablas:** `instituciones` → `grados` → `cursos` → `periodos`

```
Institución Educativa
  └─ Tiene Grados (1°, 2°, ... 11°)
      └─ Cada grado tiene Cursos (5° A, 5° B)
          └─ Cada curso pertenece a un Periodo académico
```

**Ejemplo:**
- Institución: "IE Rural Occidente"
- Grado: "5°"
- Curso: "5° A - Jornada Diurna"
- Periodo: "Periodo 1 - 2025" (01/Feb - 30/Abr)

---

## 2️⃣ ACTORES Y RELACIONES

### 👨‍🏫 Docentes
```
Usuario (login) → Docente → Many-to-Many → Cursos
```
- Un docente puede tener **múltiples cursos**
- Un curso puede tener **múltiples docentes** (matemáticas, español, etc)
- Uno es **director de curso** (`es_director = true`)

### 👨‍👩‍👧 Estudiantes + Acudientes
```
Usuario (login) → Acudiente → Many-to-Many → Estudiantes → Curso
```
- Un estudiante puede tener **múltiples acudientes** (mamá, papá, cuidador)
- Un acudiente puede tener **múltiples hijos estudiantes**
- Uno es **acudiente principal** (`es_principal = true`) para notificaciones

**¿Por qué many-to-many?**
- Familias monoparentales: 1 acudiente, varios hijos
- Familias extendidas: 1 estudiante con mamá, papá y abuela registrados
- Familias ensambladas: 2 acudientes, hijos de ambos

---

## 3️⃣ ASIGNACIÓN DE TAREAS

**Flujo:** Docente crea tarea → Se asigna a todo el curso

```sql
-- Tablas: banco_tareas → asignaciones
Docente (5° A)
  └─ Crea asignación: "Lectura en familia"
      ├─ Descripción: "Lean 20 minutos juntos"
      ├─ Frecuencia: Semanal
      ├─ Vencimiento: 2025-12-05
      ├─ Incluir en boletín: Sí
      └─ Categoría: "Lectura Familiar"
```

**Opciones:**
- Crear tarea desde cero
- Usar template del **banco_tareas** (reutilizable)

**Resultado:** Todos los estudiantes de "5° A" tienen la tarea pendiente

---

## 4️⃣ ENTREGA DE EVIDENCIAS

**Flujo:** Acudiente envía evidencia desde app móvil

```sql
-- Tabla: entregas
Acudiente (María Pérez)
  └─ Para estudiante: Juan Pérez
      └─ Asignación: "Lectura en familia"
          ├─ Evidencia texto: "Leímos El Principito..."
          ├─ Archivos: [foto1.jpg, foto2.jpg] → S3
          ├─ Estado: "enviada"
          └─ Fecha: 2025-12-03 18:30
```

**Estados posibles:**
- `pendiente` - No iniciada
- `enviada` - Acudiente la envió
- `en_revision` - Docente revisando
- `aprobada` - Docente aceptó
- `rechazada` - Necesita corrección

---

## 5️⃣ CALIFICACIÓN

**Flujo:** Docente revisa entregas y califica

```sql
-- Tabla: calificaciones
Docente (Profe Claudia)
  └─ Revisa entrega de: Juan Pérez
      └─ Asignación: "Lectura en familia"
          ├─ Escala: "cualitativa"
          ├─ Nota: "Alto"
          ├─ Feedback: "Excelente reflexión familiar"
          └─ Periodo: "Periodo 1 - 2025"
```

**Escalas disponibles:**
- **Numérica:** 0.0 - 5.0
- **Cualitativa:** Superior / Alto / Básico / Bajo

**Constraint importante:** `chk_nota_escala`
- Si es numérica → `nota` tiene valor, `nota_cualitativa` es NULL
- Si es cualitativa → `nota_cualitativa` tiene valor, `nota` es NULL

---

## 6️⃣ GENERACIÓN DE BOLETÍN

**Vista:** `v_calificaciones_boletin`

```sql
SELECT * FROM v_calificaciones_boletin 
WHERE estudiante_id = 123 AND periodo = 'Periodo 1 - 2025';
```

**Resultado:**
| Estudiante | Curso | Periodo | Tarea | Nota | Feedback | Docente |
|---|---|---|---|---|---|---|
| Juan Pérez | 5° A | Periodo 1 | Lectura en familia | Alto | Excelente reflexión | Profe Claudia |
| Juan Pérez | 5° A | Periodo 1 | Juego de roles | 4.5 | Muy creativo | Profe Claudia |

**Nota:** Solo incluye tareas con `incluir_en_boletin = true`

---

## 🔔 NOTIFICACIONES (Transversal)

```sql
-- Tabla: notificaciones
Eventos que generan notificaciones:
  ├─ Nueva tarea asignada → Push a acudientes del curso
  ├─ Tarea próxima a vencer (3 días antes) → Push + Email
  ├─ Tarea vencida sin entregar → SMS + Push
  ├─ Tarea calificada → Push a acudiente
  └─ Anuncio general → Todos los usuarios
```

**Tipos:** `push` (FCM), `email`, `sms`, `sistema` (in-app)

---

## 📈 REPORTES Y ANALYTICS

### Dashboard Acudiente (App Móvil)
```sql
GET /api/acudientes/{id}/dashboard
→ Retorna para cada hijo:
  - Tareas pendientes
  - Tareas completadas
  - Tareas calificadas
  - Próximo vencimiento
```

### Dashboard Docente (Admin)
```sql
-- Vista: v_asignaciones_resumen
→ Por cada asignación:
  - Total estudiantes en el curso
  - Entregas recibidas
  - % de cumplimiento
  - Promedio de notas
```

### Reporte por Periodo
```sql
SELECT estudiante, COUNT(*) as total_tareas, AVG(nota) as promedio
FROM v_calificaciones_boletin
WHERE periodo = 'Periodo 1 - 2025'
GROUP BY estudiante;
```

---

## 🔐 AUDITORÍA

**Tabla:** `auditoria`

```sql
-- Se registra automáticamente (triggers):
  ├─ Creación de usuarios
  ├─ Cambios de rol
  ├─ Activación/desactivación
  ├─ Soft deletes
  └─ Login/Logout
```

**Campos:** `usuario_id`, `accion` (create/update/delete), `entidad` (tabla), `cambios_json` (antes/después), `ip`, `user_agent`

---

## 🎯 CASOS DE USO CLAVE

### Caso 1: Acudiente con múltiples hijos
```sql
-- María Pérez es acudiente de Juan (5° A) y Ana (3° B)
SELECT hijo.nombres, COUNT(a.id) as tareas_pendientes
FROM estudiante_acudiente ea
JOIN estudiantes hijo ON ea.estudiante_id = hijo.id
JOIN cursos c ON hijo.curso_id = c.id
JOIN asignaciones a ON c.id = a.curso_id
WHERE ea.acudiente_id = 123 
  AND NOT EXISTS (
    SELECT 1 FROM entregas e 
    WHERE e.asignacion_id = a.id AND e.estudiante_id = hijo.id
  )
GROUP BY hijo.id;
```

### Caso 2: Docente director de grado
```sql
-- Profe Claudia es directora de 5° A y enseña Español en 5° B
SELECT c.nombre, dc.es_director
FROM docente_curso dc
JOIN cursos c ON dc.curso_id = c.id
WHERE dc.docente_id = 456;
```

### Caso 3: Estudiante con padre y madre registrados
```sql
-- Juan tiene a María (madre, principal) y Pedro (padre)
SELECT a.nombres, a.telefono, ea.relacion, ea.es_principal
FROM estudiante_acudiente ea
JOIN acudientes a ON ea.acudiente_id = a.id
WHERE ea.estudiante_id = 789;
```

---

## 🚀 Optimizaciones Implementadas

✅ **Índices:**
- Búsquedas frecuentes: `usuario_id`, `curso_id`, `estudiante_id`, `fecha_vencimiento`
- Búsqueda de texto: `pg_trgm` (PostgreSQL) o `FULLTEXT` (MySQL)

✅ **Soft Deletes:** `deleted_at` en usuarios, estudiantes, acudientes, docentes

✅ **Triggers:** `updated_at` se actualiza automáticamente

✅ **Constraints:** Validaciones a nivel BD (ej: `escala` vs `nota`)

✅ **JSON/JSONB:** Archivos URL array, metadata de notificaciones

---

## 📱 Integración Móvil

**Stack:** Android (Kotlin) + Retrofit + AdonisJS + PostgreSQL/MySQL

```
App Móvil (Offline-first)
  ├─ Room Database (caché local)
  ├─ Retrofit (consume API REST)
  └─ WorkManager (sync en background)
      ↓
Backend AdonisJS
  ├─ Lucid ORM (mapeo de tablas)
  ├─ JWT Auth (seguridad)
  └─ S3 Drive (almacenamiento archivos)
      ↓
Base de Datos (PostgreSQL/MySQL)
```

---

**Versión:** 2.0  
**Proyecto:** PARCHANDO JUNTOS - Cátedra de Familia  
**Contacto:** parchandojuntos2025@gmail.com | 310 739 2818
