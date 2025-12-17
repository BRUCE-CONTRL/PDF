# Vistas Móviles - Padres de Familia | Cátedra de Familia

## 📱 Contexto de Uso

### Usuarios objetivo
- **Familias en zona rural y urbana** del Occidente de Popayán, Cauca
- **Conectividad limitada o intermitente** en áreas rurales
- **Dispositivos de gama media-baja** (Android principalmente)
- **Alfabetización digital variable**

### Principios de diseño
1. ✅ **Funcionalidad offline-first** — caché local con sincronización diferida
2. ✅ **Peso mínimo de datos** — imágenes comprimidas, peticiones optimizadas
3. ✅ **UI intuitiva y clara** — iconografía universal, textos concisos
4. ✅ **Accesibilidad** — contraste alto, textos legibles, botones grandes
5. ✅ **Resiliencia** — manejo de errores de red sin pérdida de datos

---

## 🎨 Paleta de Colores (consistente con Landing)

```css
/* Colores principales */
--primary: #2563EB       /* Azul profundo - acciones principales */
--primary-dark: #1E40AF  /* Azul oscuro - hover/estados activos */
--secondary: #10B981     /* Verde esmeralda - éxitos/confirmaciones */
--accent: #F59E0B        /* Ámbar - alertas/pendientes */

/* Colores de estado */
--success: #10B981       /* Verde - tareas completadas */
--warning: #F59E0B       /* Ámbar - tareas próximas a vencer */
--danger: #EF4444        /* Rojo - tareas vencidas */
--info: #3B82F6          /* Azul claro - información */

/* Neutrales */
--gray-50: #F9FAFB       /* Fondos claros */
--gray-100: #F3F4F6      /* Fondos de cards */
--gray-300: #D1D5DB      /* Bordes */
--gray-600: #4B5563      /* Textos secundarios */
--gray-900: #111827      /* Textos principales */

/* Específicos offline */
--offline-bg: #FEF3C7    /* Amarillo suave - banner offline */
--offline-text: #92400E  /* Marrón - texto banner */
```

---

## 📊 Arquitectura de Datos (Modelo DB relevante)

### Entidades principales para padres

```sql
-- Acudientes (tabla usuarios)
acudientes {
  id, nombres, apellidos, telefono, correo,
  parentesco, ocupacion, nivel_educativo
}

-- Estudiantes vinculados
estudiantes {
  id, nombres, apellidos, curso_id,
  fecha_nacimiento, sexo, grupo_sanguineo
}

-- Asignaciones (tareas)
asignaciones {
  id, titulo, descripcion, frecuencia,
  fecha_inicio, fecha_vencimiento,
  incluir_en_boletin, curso_id, periodo_id
}

-- Entregas (submissions)
entregas {
  id, asignacion_id, estudiante_id, acudiente_id,
  evidencia_texto, archivos_url (JSON),
  fecha_entrega, estado (pendiente|enviada|en_revision|aprobada|rechazada)
}

-- Calificaciones
calificaciones {
  id, entrega_id, nota, escala (numerica|cualitativa),
  nota_cualitativa (superior|alto|basico|bajo),
  feedback, calificado_en, periodo_id
}

-- Notificaciones
notificaciones {
  id, destinatario_id, tipo (email|sms|push|sistema),
  mensaje, estado (pendiente|enviada|leida),
  asignacion_id, created_at
}
```

---

## 📱 Vistas Principales (6 pantallas core)

### 1️⃣ **Login / Autenticación**

**Ruta:** `/login`

**Componente:** `LoginScreen.jsx`

**Funcionalidad:**
- Login con correo + contraseña
- Validación offline con credenciales cacheadas (último login exitoso)
- Opción "Recordar sesión" (30 días)
- Recuperación de contraseña (requiere conexión)

**UI:**
```
┌─────────────────────────────────┐
│      [Logo Cátedra Familia]     │
│                                 │
│  Ingresa con tu correo          │
│  ┌───────────────────────────┐  │
│  │ correo@ejemplo.com        │  │
│  └───────────────────────────┘  │
│                                 │
│  Contraseña                     │
│  ┌───────────────────────────┐  │
│  │ ••••••••                  │  │
│  └───────────────────────────┘  │
│                                 │
│  ☐ Recordar sesión              │
│                                 │
│  ┌───────────────────────────┐  │
│  │      INGRESAR             │  │ ← Azul primario
│  └───────────────────────────┘  │
│                                 │
│  ¿Olvidaste tu contraseña?      │ ← Link secundario
│                                 │
│  [!] Sin conexión - Modo offline│ ← Banner ámbar (si aplica)
└─────────────────────────────────┘
```

**API (Backend AdonisJS):**
```typescript
// Backend: start/routes.ts
Route.post('/api/auth/login', 'AuthController.login')

// Backend: app/Controllers/Http/AuthController.ts
export default class AuthController {
  public async login({ request, auth, response }: HttpContextContract) {
    const { correo, contrasena } = request.only(['correo', 'contrasena'])
    
    try {
      const token = await auth.use('api').attempt(correo, contrasena, {
        expiresIn: '15mins'
      })
      
      const usuario = await User.findBy('correo', correo)
      
      return response.ok({
        token: token.token,
        refresh_token: token.refreshToken,
        usuario: {
          id: usuario.id,
          rol: usuario.rol,
          nombres: usuario.nombres
        }
      })
    } catch {
      return response.unauthorized({ message: 'Credenciales inválidas' })
    }
  }
}
```

**Cliente Android (Retrofit):**
```kotlin
// data/remote/ApiService.kt
interface ApiService {
    @POST("api/auth/login")
    suspend fun login(@Body credentials: LoginRequest): LoginResponse
}

data class LoginRequest(
    val correo: String,
    val contrasena: String
)

data class LoginResponse(
    val token: String,
    val refresh_token: String,
    val usuario: Usuario
)

// Almacenar token con DataStore:
// data/local/PreferencesManager.kt
class PreferencesManager(context: Context) {
    private val dataStore = context.dataStore
    
    suspend fun saveAuthToken(token: String) {
        dataStore.edit { prefs ->
            prefs[AUTH_TOKEN_KEY] = token
        }
    }
    
    val authToken: Flow<String?> = dataStore.data
        .map { prefs -> prefs[AUTH_TOKEN_KEY] }
    
    companion object {
        private val AUTH_TOKEN_KEY = stringPreferencesKey("auth_token")
    }
}
```

**Offline:**
- Verificar hash local de contraseña (SHA-256 del último login exitoso)
- Mostrar banner amarillo: "Sin conexión - Acceso con última sesión guardada"

---

### 2️⃣ **Home / Dashboard**

**Ruta:** `/home`

**Componente:** `HomeScreen.jsx`

**Funcionalidad:**
- Resumen de hijos y sus tareas pendientes
- Accesos rápidos (Nueva evidencia, Notificaciones, Calificaciones)
- Estado de conectividad
- Sincronización automática al detectar conexión

**UI:**
```
┌─────────────────────────────────┐
│ ☰  Bienvenido, María           │ ← Header con menú
│                                 │
│ [!] 3 tareas pendientes hoy     │ ← Alerta ámbar (si hay vencimientos)
│                                 │
│ ┌─ Mis Hijos ─────────────────┐ │
│ │                             │ │
│ │ 👦 Juan Pérez (5° A)        │ │
│ │    ⚠ 2 tareas pendientes    │ │ ← Indicador visual
│ │    ✓ 1 calificada           │ │
│ │                             │ │
│ │ 👧 Ana Pérez (3° B)         │ │
│ │    ✓ Todas al día           │ │ ← Verde si OK
│ │                             │ │
│ └─────────────────────────────┘ │
│                                 │
│ ┌─ Accesos Rápidos ───────────┐ │
│ │                             │ │
│ │ [📤] Nueva     [🔔] Notif   │ │
│ │   Evidencia     (2)         │ │
│ │                             │ │
│ │ [📊] Califi-   [📅] Historial│
│ │   caciones                  │ │
│ │                             │ │
│ └─────────────────────────────┘ │
│                                 │
│ 🌐 Sincronizando...             │ ← Footer offline/online
└─────────────────────────────────┘
```

**API (Backend AdonisJS):**
```typescript
// Backend: start/routes.ts
Route.get('/api/acudientes/:id/dashboard', 'AcudientesController.dashboard')
  .middleware('auth:api')

// Backend: app/Controllers/Http/AcudientesController.ts
export default class AcudientesController {
  public async dashboard({ params, auth }: HttpContextContract) {
    const acudiente = await Acudiente.findOrFail(params.id)
    
    // Verificar que el usuario autenticado es el acudiente
    if (acudiente.usuario_id !== auth.user!.id) {
      throw new UnauthorizedException('No autorizado')
    }
    
    const hijos = await acudiente.related('estudiantes')
      .query()
      .preload('curso')
      .preload('asignaciones', (query) => {
        query.where('incluir_en_boletin', true)
      })
    
    const dashboard = hijos.map(hijo => ({
      id: hijo.id,
      nombres: hijo.nombres,
      apellidos: hijo.apellidos,
      curso: hijo.curso.nombre,
      tareas_pendientes: hijo.asignacionesPendientes().length,
      tareas_completadas: hijo.asignacionesCompletadas().length,
      tareas_calificadas: hijo.asignacionesCalificadas().length,
      proximo_vencimiento: hijo.proximoVencimiento()
    }))
    
    const notificaciones = await Notificacion
      .query()
      .where('destinatario_id', auth.user!.id)
      .where('estado', 'enviada')
      .whereNull('leido_en')
      .count('* as total')
    
    return {
      hijos: dashboard,
      notificaciones_no_leidas: notificaciones[0].$extras.total,
      ultima_actualizacion: new Date().toISOString()
    }
  }
}
```

**Cliente Android (Retrofit):**
```kotlin
// data/remote/ApiService.kt
@GET("api/acudientes/{id}/dashboard")
suspend fun getDashboard(
    @Path("id") acudienteId: Int,
    @Header("Authorization") token: String
): DashboardResponse

data class DashboardResponse(
    val hijos: List<HijoDashboard>,
    val notificaciones_no_leidas: Int,
    val ultima_actualizacion: String
)
```

**Offline:**
- Cargar datos del último sync (IndexedDB)
- Mostrar banner: "Datos actualizados: hace 2 horas"
- Al recuperar conexión: sincronizar automáticamente

---

### 3️⃣ **Tareas / Asignaciones**

**Ruta:** `/tareas/:hijo_id`

**Componente:** `TareasScreen.jsx`

**Funcionalidad:**
- Lista de asignaciones del hijo seleccionado
- Filtros: Todas / Pendientes / Completadas / Calificadas
- Ordenar por: Fecha vencimiento / Recientes
- Indicadores visuales de estado (colores)

**UI:**
```
┌─────────────────────────────────┐
│ ← Tareas de Juan Pérez          │
│   5° A - Periodo 1              │
│                                 │
│ ┌─ Filtros ───────────────────┐ │
│ │ [Todas] Pendientes Completas│ │
│ └─────────────────────────────┘ │
│                                 │
│ ┌─────────────────────────────┐ │
│ │ ⚠ Lectura en familia        │ │ ← Amarillo (próximo)
│ │   Vence: 29 Nov             │ │
│ │   Semanal | Sin entregar    │ │
│ │                 [VER DETALLE]│
│ └─────────────────────────────┘ │
│                                 │
│ ┌─────────────────────────────┐ │
│ │ 🔴 Juego de mesa familiar   │ │ ← Rojo (vencida)
│ │   Venció: 25 Nov            │ │
│ │   Quincenal | VENCIDA       │ │
│ │                 [ENTREGAR YA]│
│ └─────────────────────────────┘ │
│                                 │
│ ┌─────────────────────────────┐ │
│ │ ✅ Conversación sobre valores│ ← Verde (completada)
│ │   Entregada: 20 Nov         │ │
│ │   Calificada: Alto (4.5)    │ │
│ │                   [VER NOTA]│
│ └─────────────────────────────┘ │
│                                 │
│ [➕] Mostrar anteriores (12)    │
└─────────────────────────────────┘
```

**API:**
```javascript
GET /api/asignaciones?estudiante_id={id}&periodo_activo=true
Response: {
  asignaciones: [
    {
      id, titulo, descripcion, frecuencia,
      fecha_vencimiento, estado_entrega,
      incluir_en_boletin, categoria
    }
  ]
}
```

**Estados de tarea:**
- 🔴 **Roja:** Vencida sin entregar (`fecha_vencimiento < hoy && !entrega`)
- ⚠️ **Amarilla:** Próxima a vencer (`fecha_vencimiento - hoy <= 3 días`)
- 🔵 **Azul:** Pendiente normal
- 🟣 **Morada:** En revisión (`entrega.estado === 'en_revision'`)
- ✅ **Verde:** Completada y calificada

**Offline:**
- Todas las tareas visibles desde caché
- Botón [ENTREGAR] deshabilitado (requiere conexión)
- Banner: "Conecta para enviar evidencias"

---

### 4️⃣ **Detalle de Tarea + Envío de Evidencia**

**Ruta:** `/tareas/:id/detalle`

**Componente:** `TareaDetalleScreen.jsx`

**Funcionalidad:**
- Ver descripción completa de la asignación
- Campo de texto para evidencia escrita
- Subir fotos/videos (compresión automática)
- Preview de archivos antes de enviar
- Envío en cola si está offline

**UI:**
```
┌─────────────────────────────────┐
│ ← Lectura en familia            │
│                                 │
│ ┌─ Detalles ──────────────────┐ │
│ │ Frecuencia: Semanal         │ │
│ │ Vence: 29 Nov 2025          │ │
│ │ Periodo: 1 (2025)           │ │
│ │ Para el boletín: Sí         │ │
│ └─────────────────────────────┘ │
│                                 │
│ Descripción:                    │
│ ┌─────────────────────────────┐ │
│ │ Lean juntos un libro o      │ │
│ │ cuento. Pueden ser 15-20    │ │
│ │ minutos. Conversen sobre    │ │
│ │ qué aprendieron.            │ │
│ │                             │ │
│ │ 📎 Ver guía (PDF)           │ │ ← Link si hay enlace
│ └─────────────────────────────┘ │
│                                 │
│ ─── Tu Evidencia ───            │
│                                 │
│ ┌─────────────────────────────┐ │
│ │ Leímos "El Principito".     │ │
│ │ A Juan le gustó mucho la    │ │
│ │ parte del zorro...          │ │ ← Textarea 500 chars
│ └─────────────────────────────┘ │
│                                 │
│ ┌─ Fotos/Videos ──────────────┐ │
│ │ [📷]  [🎥]  [📁]            │ │ ← Botones grandes
│ │                             │ │
│ │ ┌─────┐ ┌─────┐             │ │
│ │ │🖼️IMG│ │🖼️IMG│  [❌]       │ │ ← Preview thumbs
│ │ └─────┘ └─────┘             │ │
│ └─────────────────────────────┘ │
│                                 │
│ ┌───────────────────────────┐   │
│ │   ENVIAR EVIDENCIA        │   │ ← Botón azul grande
│ └───────────────────────────┘   │
│                                 │
│ [i] Se comprimirán las imágenes │ ← Hint
└─────────────────────────────────┘
```

**API (Backend AdonisJS con Upload a S3):**
```typescript
// Backend: start/routes.ts
Route.post('/api/entregas', 'EntregasController.store')
  .middleware('auth:api')

// Backend: app/Controllers/Http/EntregasController.ts
import Drive from '@ioc:Adonis/Core/Drive'

export default class EntregasController {
  public async store({ request, auth, response }: HttpContextContract) {
    const { asignacion_id, estudiante_id, evidencia_texto } = request.only([
      'asignacion_id',
      'estudiante_id',
      'evidencia_texto'
    ])
    
    // Validar que el acudiente tiene acceso al estudiante
    const acudiente = await Acudiente.findByOrFail('usuario_id', auth.user!.id)
    const estudiante = await acudiente.related('estudiantes')
      .query()
      .where('id', estudiante_id)
      .firstOrFail()
    
    // Procesar archivos (máx 3)
    const archivos = request.files('archivos', {
      size: '2mb',
      extnames: ['jpg', 'jpeg', 'png', 'webp', 'mp4']
    })
    
    const archivos_url: string[] = []
    
    if (archivos) {
      for (const archivo of archivos.slice(0, 3)) {
        // Subir a S3 con Drive
        const fileName = `entregas/${estudiante_id}/${Date.now()}_${archivo.clientName}`
        await archivo.moveToDisk(fileName, {}, 's3')
        
        // Obtener URL firmada (expires en 90 días)
        const url = await Drive.use('s3').getSignedUrl(fileName, {
          expiresIn: '90 days'
        })
        
        archivos_url.push(url)
      }
    }
    
    // Crear entrega
    const entrega = await Entrega.create({
      asignacion_id,
      estudiante_id,
      acudiente_id: acudiente.id,
      evidencia_texto,
      archivos_url: JSON.stringify(archivos_url),
      estado: 'enviada'
    })
    
    // Notificar al docente
    await NotificationService.notifyTeacher(asignacion_id, estudiante_id)
    
    return response.created({
      entrega_id: entrega.id,
      estado: entrega.estado,
      fecha_entrega: entrega.createdAt,
      archivos_url
    })
  }
}
```

**Cliente Android (Retrofit con Multipart):**
```kotlin
// data/remote/ApiService.kt
@Multipart
@POST("api/entregas")
suspend fun submitEntrega(
    @Header("Authorization") token: String,
    @Part("asignacion_id") asignacionId: RequestBody,
    @Part("estudiante_id") estudianteId: RequestBody,
    @Part("evidencia_texto") evidenciaTexto: RequestBody,
    @Part archivos: List<MultipartBody.Part>
): EntregaResponse

// Uso en Repository:
suspend fun submitEntrega(
    asignacionId: Int,
    estudianteId: Int,
    evidenciaTexto: String,
    imageUris: List<Uri>
): Result<EntregaResponse> {
    return try {
        val token = "Bearer ${preferencesManager.getAuthToken()}"
        
        // Comprimir imágenes
        val archivos = ImageCompressor.compressMultiple(
            context, imageUris, maxFiles = 3
        )
        
        val response = apiService.submitEntrega(
            token = token,
            asignacionId = asignacionId.toString().toRequestBody(),
            estudianteId = estudianteId.toString().toRequestBody(),
            evidenciaTexto = evidenciaTexto.toRequestBody(),
            archivos = archivos
        )
        
        Result.success(response)
    } catch (e: Exception) {
        Result.failure(e)
    }
}
```

**Optimización para rural:**
- **Compresión de imágenes:** 800px máx, 70% quality, formato WebP
- **Límite de archivos:** 3 máx, 2MB cada uno
- **Videos:** 30 segundos máx, 720p, compresión H.264
- **Cola offline:** 
  ```javascript
  // Si no hay conexión:
  localStorage.setItem('pending_submission_' + Date.now(), JSON.stringify({
    asignacion_id, estudiante_id, evidencia_texto, archivos_base64
  }))
  // Al detectar conexión: enviar en background
  ```

**Offline:**
- Permitir escribir evidencia y adjuntar archivos
- Botón cambia a: [GUARDAR PARA ENVIAR DESPUÉS]
- Banner: "Sin conexión - Se enviará automáticamente al conectarte"
- Indicador en home: "1 evidencia pendiente de sincronizar"

---

### 5️⃣ **Historial / Entregas Enviadas**

**Ruta:** `/historial/:hijo_id`

**Componente:** `HistorialScreen.jsx`

**Funcionalidad:**
- Ver todas las entregas pasadas
- Filtrar por periodo
- Ver retroalimentación de docentes
- Ver calificaciones recibidas

**UI:**
```
┌─────────────────────────────────┐
│ ← Historial de Juan Pérez       │
│                                 │
│ ┌─ Periodo ───────────────────┐ │
│ │ [Periodo 1 - 2025 ▼]        │ │ ← Dropdown
│ └─────────────────────────────┘ │
│                                 │
│ ┌─────────────────────────────┐ │
│ │ ✅ Lectura en familia       │ │
│ │    Entregada: 20 Nov        │ │
│ │    Calificación: Alto (4.5) │ │
│ │                             │ │
│ │    Retroalimentación:       │ │
│ │    "Excelente reflexión     │ │
│ │    familiar. Sigan así."    │ │
│ │    - Profe Claudia          │ │
│ │                             │ │
│ │         [VER EVIDENCIA]     │ │
│ └─────────────────────────────┘ │
│                                 │
│ ┌─────────────────────────────┐ │
│ │ 🟣 Juego de roles           │ │
│ │    Entregada: 18 Nov        │ │
│ │    Estado: En revisión      │ │
│ │                             │ │
│ │    [VER EVIDENCIA]          │ │
│ └─────────────────────────────┘ │
│                                 │
│ ┌─────────────────────────────┐ │
│ │ 📊 Resumen del periodo      │ │
│ │    Completadas: 8/10        │ │
│ │    Promedio: 4.3 (Alto)     │ │
│ │    En boletín: Sí           │ │
│ └─────────────────────────────┘ │
└─────────────────────────────────┘
```

**API:**
```javascript
GET /api/entregas?estudiante_id={id}&periodo_id={periodo}
Response: {
  entregas: [
    {
      id, asignacion_titulo, fecha_entrega,
      estado, evidencia_texto, archivos_url,
      calificacion: {
        nota, escala, nota_cualitativa, feedback,
        calificado_por_nombre, calificado_en
      }
    }
  ],
  resumen: {
    completadas: 8, total: 10, promedio: 4.3
  }
}
```

**Offline:**
- Mostrar entregas cacheadas del último sync
- Botón [VER EVIDENCIA] solo lectura (archivos en caché)
- Calificaciones nuevas se marcan con 🔴 hasta que se sincronice

---

### 6️⃣ **Notificaciones**

**Ruta:** `/notificaciones`

**Componente:** `NotificacionesScreen.jsx`

**Funcionalidad:**
- Lista de notificaciones ordenadas por fecha
- Marcar como leídas
- Tipos: Nuevas tareas, Recordatorios, Calificaciones, Anuncios
- Deeplinks a la tarea/calificación relacionada

**UI:**
```
┌─────────────────────────────────┐
│ ← Notificaciones                │
│                                 │
│ ┌─ No leídas (2) ─────────────┐ │
│ │                             │ │
│ │ 🔔 Nueva tarea asignada     │ │
│ │    "Receta familiar"        │ │
│ │    Para: Ana Pérez (3° B)   │ │
│ │    Hace 2 horas             │ │
│ │                   [VER TAREA]│
│ │                             │ │
│ │ ⚠️ Recordatorio             │ │
│ │    "Lectura en familia"     │ │
│ │    vence mañana             │ │
│ │    Hace 5 horas             │ │
│ │                   [ENTREGAR]│
│ └─────────────────────────────┘ │
│                                 │
│ ┌─ Anteriores ────────────────┐ │
│ │                             │ │
│ │ ✅ Tarea calificada         │ │
│ │    "Juego de roles" - Alto  │ │
│ │    27 Nov, 10:30am          │ │
│ │                 [VER NOTA]  │ │
│ │                             │ │
│ │ 📢 Anuncio                  │ │
│ │    Reunión de padres        │ │
│ │    30 Nov a las 2pm         │ │
│ │    26 Nov, 8:00am           │ │
│ └─────────────────────────────┘ │
│                                 │
│ [🗑️] Eliminar todas leídas     │
└─────────────────────────────────┘
```

**API:**
```javascript
GET /api/notificaciones?usuario_id={id}&limit=20
Response: {
  notificaciones: [
    {
      id, tipo, asunto, mensaje,
      estado, asignacion_id,
      created_at, leido_en
    }
  ],
  no_leidas: 2
}

PATCH /api/notificaciones/{id}/leer
Response: { success: true }
```

**Offline:**
- Mostrar notificaciones cacheadas
- Marcar como leída se guarda localmente
- Al sincronizar: enviar marcadas como leídas al servidor

---

## 🔧 Arquitectura y Stack Tecnológico

### 📐 Arquitectura Cliente-Servidor

```
┌─────────────────────────────────────────────────────────┐
│                   APP MÓVIL (Cliente)                   │
│                  Android Native (Kotlin)                 │
│                                                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │   UI Layer   │  │ ViewModel    │  │ Repository   │  │
│  │  (Jetpack    │→ │   (LiveData/ │→ │   Pattern    │  │
│  │  Compose)    │  │   StateFlow) │  │              │  │
│  └──────────────┘  └──────────────┘  └──────┬───────┘  │
│                                              │          │
│                                              ↓          │
│                                    ┌──────────────────┐ │
│                                    │   Retrofit 2     │ │
│                                    │   (HTTP Client)  │ │
│                                    └─────────┬────────┘ │
│                                              │          │
│  ┌─────────────────────────────────────────┴─────────┐ │
│  │          Offline Storage (Room Database)          │ │
│  │          + DataStore (Preferences)                │ │
│  └───────────────────────────────────────────────────┘ │
└──────────────────────────┬──────────────────────────────┘
                           │ HTTPS/TLS
                           │ REST API
                           ↓
┌──────────────────────────────────────────────────────────┐
│              BACKEND (Servidor en la Nube)               │
│                    AdonisJS 6 (Node.js)                  │
│                                                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │  Routes      │→ │ Controllers  │→ │  Services    │  │
│  │  (API REST)  │  │ (Validación) │  │  (Lógica)    │  │
│  └──────────────┘  └──────────────┘  └──────┬───────┘  │
│                                              │          │
│                                              ↓          │
│  ┌─────────────────────────────────────────────────────┐ │
│  │              Lucid ORM (AdonisJS)                   │ │
│  └─────────────────────────┬───────────────────────────┘ │
│                            │                            │
└────────────────────────────┼────────────────────────────┘
                             │
                             ↓
┌──────────────────────────────────────────────────────────┐
│           BASE DE DATOS (MySQL en la Nube)               │
│              AWS RDS / DigitalOcean / Azure              │
│                                                          │
│  ┌───────────────────────────────────────────────────┐  │
│  │  Tablas: usuarios, acudientes, estudiantes,       │  │
│  │  asignaciones, entregas, calificaciones, etc.     │  │
│  └───────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────┘
```

### 📦 Stack Tecnológico Confirmado

**Frontend - Móvil (Android):**
```kotlin
dependencies {
    // Core Android
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
    
    // Jetpack Compose (UI)
    implementation("androidx.compose.ui:ui:1.6.0")
    implementation("androidx.compose.material3:material3:1.2.0")
    implementation("androidx.activity:activity-compose:1.8.2")
    
    // Navigation
    implementation("androidx.navigation:navigation-compose:2.7.6")
    
    // Retrofit (Consumo de API)
    implementation("com.squareup.retrofit2:retrofit:2.9.0")
    implementation("com.squareup.retrofit2:converter-gson:2.9.0")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("com.squareup.okhttp3:logging-interceptor:4.12.0")
    
    // Room Database (Caché offline)
    implementation("androidx.room:room-runtime:2.6.1")
    implementation("androidx.room:room-ktx:2.6.1")
    kapt("androidx.room:room-compiler:2.6.1")
    
    // ViewModel + LiveData
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.7.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.7.0")
    
    // DataStore (Preferences)
    implementation("androidx.datastore:datastore-preferences:1.0.0")
    
    // Coil (Carga de imágenes)
    implementation("io.coil-kt:coil-compose:2.5.0")
    
    // Compressor (Compresión de imágenes)
    implementation("id.zelory:compressor:3.0.1")
    
    // Work Manager (Sincronización en background)
    implementation("androidx.work:work-runtime-ktx:2.9.0")
}
```

**Backend (Servidor en la Nube):**
```json
{
  "framework": "AdonisJS 6",
  "language": "TypeScript",
  "orm": "Lucid ORM",
  "auth": "@adonisjs/auth (JWT + Sessions)",
  "validation": "@adonisjs/validator",
  "storage": "@adonisjs/drive (AWS S3 para archivos)",
  "mail": "@adonisjs/mail (notificaciones)",
  "database": "MySQL 8.0"
}
```

**Base de Datos (Cloud):**
- **Proveedor:** AWS RDS, DigitalOcean Managed Database, o Azure Database
- **Engine:** MySQL 8.0+
- **Charset:** utf8mb4_unicode_ci
- **Backups:** Diarios automáticos
- **Replicación:** Master-Slave (opcional para alta disponibilidad)

### 🗄️ Estrategia de Caché con Room Database

```kotlin
// data/local/AppDatabase.kt
@Database(
    entities = [
        UsuarioEntity::class,
        EstudianteEntity::class,
        AsignacionEntity::class,
        EntregaEntity::class,
        NotificacionEntity::class,
        PendingSubmissionEntity::class
    ],
    version = 1,
    exportSchema = false
)
abstract class AppDatabase : RoomDatabase() {
    abstract fun asignacionDao(): AsignacionDao
    abstract fun entregaDao(): EntregaDao
    abstract fun notificacionDao(): NotificacionDao
    abstract fun pendingSubmissionDao(): PendingSubmissionDao
    
    companion object {
        @Volatile
        private var INSTANCE: AppDatabase? = null
        
        fun getDatabase(context: Context): AppDatabase {
            return INSTANCE ?: synchronized(this) {
                val instance = Room.databaseBuilder(
                    context.applicationContext,
                    AppDatabase::class.java,
                    "catedra_familia_db"
                ).build()
                INSTANCE = instance
                instance
            }
        }
    }
}

// data/local/dao/PendingSubmissionDao.kt
@Dao
interface PendingSubmissionDao {
    @Query("SELECT * FROM pending_submissions ORDER BY created_at ASC")
    fun getAllPending(): Flow<List<PendingSubmissionEntity>>
    
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insert(submission: PendingSubmissionEntity): Long
    
    @Delete
    suspend fun delete(submission: PendingSubmissionEntity)
    
    @Query("DELETE FROM pending_submissions WHERE id = :id")
    suspend fun deleteById(id: Long)
}

// data/repository/EntregaRepository.kt
class EntregaRepository(
    private val apiService: ApiService,
    private val pendingSubmissionDao: PendingSubmissionDao,
    private val entregaDao: EntregaDao
) {
    suspend fun submitEntrega(entrega: EntregaRequest): Result<EntregaResponse> {
        return try {
            if (NetworkUtils.isOnline()) {
                val response = apiService.submitEntrega(entrega)
                // Cachear en Room
                entregaDao.insert(response.toEntity())
                Result.success(response)
            } else {
                // Guardar en cola offline
                val pendingId = pendingSubmissionDao.insert(
                    PendingSubmissionEntity.fromRequest(entrega)
                )
                Result.failure(OfflineException("Guardado para enviar después"))
            }
        } catch (e: Exception) {
            Result.failure(e)
        }
    }
    
    suspend fun syncPendingSubmissions() {
        pendingSubmissionDao.getAllPending().collect { pending ->
            pending.forEach { submission ->
                try {
                    val response = apiService.submitEntrega(submission.toRequest())
                    entregaDao.insert(response.toEntity())
                    pendingSubmissionDao.delete(submission)
                } catch (e: Exception) {
                    Log.e("Sync", "Failed to sync submission ${submission.id}", e)
                }
            }
        }
    }
}
```

### 🌐 Detección de Conectividad

```kotlin
// utils/NetworkUtils.kt
object NetworkUtils {
    fun isOnline(context: Context): Boolean {
        val connectivityManager = context.getSystemService(
            Context.CONNECTIVITY_SERVICE
        ) as ConnectivityManager
        
        val network = connectivityManager.activeNetwork ?: return false
        val capabilities = connectivityManager.getNetworkCapabilities(network)
        
        return capabilities?.hasCapability(
            NetworkCapabilities.NET_CAPABILITY_INTERNET
        ) == true
    }
    
    fun observeNetworkStatus(context: Context): Flow<Boolean> = callbackFlow {
        val connectivityManager = context.getSystemService(
            Context.CONNECTIVITY_SERVICE
        ) as ConnectivityManager
        
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                trySend(true)
            }
            
            override fun onLost(network: Network) {
                trySend(false)
            }
        }
        
        connectivityManager.registerDefaultNetworkCallback(callback)
        
        awaitClose {
            connectivityManager.unregisterNetworkCallback(callback)
        }
    }
}

// workers/SyncWorker.kt (Auto-sincronización en background)
class SyncWorker(
    context: Context,
    params: WorkerParameters,
    private val repository: EntregaRepository
) : CoroutineWorker(context, params) {
    
    override suspend fun doWork(): Result {
        return try {
            if (NetworkUtils.isOnline(applicationContext)) {
                repository.syncPendingSubmissions()
                Result.success()
            } else {
                Result.retry()
            }
        } catch (e: Exception) {
            Result.retry()
        }
    }
    
    companion object {
        fun enqueue(context: Context) {
            val constraints = Constraints.Builder()
                .setRequiredNetworkType(NetworkType.CONNECTED)
                .build()
            
            val syncWork = OneTimeWorkRequestBuilder<SyncWorker>()
                .setConstraints(constraints)
                .setBackoffCriteria(
                    BackoffPolicy.EXPONENTIAL,
                    WorkRequest.MIN_BACKOFF_MILLIS,
                    TimeUnit.MILLISECONDS
                )
                .build()
            
            WorkManager.getInstance(context).enqueue(syncWork)
        }
    }
}
```

### 📷 Compresión de Imágenes

```kotlin
// utils/ImageCompressor.kt
import android.content.Context
import android.net.Uri
import id.zelory.compressor.Compressor
import id.zelory.compressor.constraint.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaTypeOrNull
import okhttp3.MultipartBody
import okhttp3.RequestBody.Companion.asRequestBody
import java.io.File

object ImageCompressor {
    suspend fun compressAndPrepare(
        context: Context,
        uri: Uri,
        maxSizeKB: Int = 2048
    ): MultipartBody.Part = withContext(Dispatchers.IO) {
        try {
            // Convertir URI a File
            val originalFile = FileUtils.uriToFile(context, uri)
            
            // Comprimir con Compressor
            val compressedFile = Compressor.compress(context, originalFile) {
                resolution(800, 800)
                quality(70)
                format(Bitmap.CompressFormat.JPEG)
                size(maxSizeKB * 1024L) // Tamaño máximo en bytes
            }
            
            // Crear MultipartBody.Part para Retrofit
            val requestFile = compressedFile.asRequestBody(
                "image/jpeg".toMediaTypeOrNull()
            )
            
            MultipartBody.Part.createFormData(
                "archivo",
                compressedFile.name,
                requestFile
            )
        } catch (e: Exception) {
            throw ImageCompressionException("Error al comprimir imagen", e)
        }
    }
    
    suspend fun compressMultiple(
        context: Context,
        uris: List<Uri>,
        maxFiles: Int = 3
    ): List<MultipartBody.Part> = withContext(Dispatchers.IO) {
        uris.take(maxFiles).map { uri ->
            compressAndPrepare(context, uri)
        }
    }
}

class ImageCompressionException(message: String, cause: Throwable?) : 
    Exception(message, cause)
```

---

## 🎯 Prioridades de Implementación

### Fase 1 - MVP (2-3 semanas)
**Backend (AdonisJS):**
1. ✅ Setup inicial: migrations, seeders, autenticación JWT
2. ✅ Endpoints: login, dashboard, asignaciones (GET)
3. ✅ Upload a S3 configurado (AdonisJS Drive)
4. ✅ Modelo de datos completo (20+ tablas)

**Móvil (Android):**
1. ✅ Setup: Retrofit, Room Database, Compose UI
2. ✅ Login + almacenamiento de token (DataStore)
3. ✅ Home/Dashboard con lista de hijos
4. ✅ Vista de Tareas (solo lectura, con caché)
5. ✅ Envío de evidencia básico (texto + 1 foto)
6. ✅ Notificaciones básicas

### Fase 2 - Offline + Optimización (1-2 semanas)
**Backend:**
7. ✅ Rate limiting y compresión
8. ✅ Push notifications (FCM)
9. ✅ Endpoints de sincronización

**Móvil:**
10. ✅ Caché local completo (Room Database)
11. ✅ Cola de envíos pendientes (PendingSubmissionDao)
12. ✅ Compresión de imágenes (Zelory Compressor)
13. ✅ Sincronización automática (WorkManager)
14. ✅ Banner de estado de conectividad (NetworkUtils)

### Fase 3 - Funcionalidades avanzadas (1-2 semanas)
**Backend:**
15. ✅ Sistema de calificaciones
16. ✅ Generación de reportes/boletín
17. ✅ Analytics y métricas

**Móvil:**
18. ✅ Historial completo con filtros
19. ✅ Ver calificaciones y feedback detallado
20. ✅ Múltiples archivos (hasta 3) con preview
21. ✅ Videos cortos (30s) con compresión
22. ✅ Búsqueda y filtros avanzados

---

## 📋 Checklist de UX Rural

- [ ] **Textos claros y concisos** (máx 2 líneas por instrucción)
- [ ] **Iconografía universal** (📷 🎥 📤 ✅ ⚠️ sin ambigüedad)
- [ ] **Botones grandes** (mín 48x48px para pulgar)
- [ ] **Contraste alto** (ratio 4.5:1 mínimo)
- [ ] **Feedback inmediato** (loaders, confirmaciones visuales)
- [ ] **Errores comprensibles** ("No se pudo enviar. Revisa tu conexión" vs "Error 500")
- [ ] **Indicador de carga de datos** (skeletons, no pantallas en blanco)
- [ ] **Modo offline visible** (banner persistente, no solo ícono)
- [ ] **Prevención de pérdida de datos** (guardar borradores automáticamente)
- [ ] **Compresión automática** (sin pedirle al usuario que lo haga)

---

## 🔐 Seguridad y Privacidad

### Datos sensibles
- ✅ Token JWT con expiración corta (15min) + refresh token
- ✅ No almacenar contraseñas en texto plano (ni siquiera localmente)
- ✅ Imágenes de evidencias en CDN con URLs firmadas (expire después de 90 días)
- ✅ Encriptar datos locales sensibles (SQLCipher)

### Permisos
```json
{
  "android.permission.CAMERA": "Para tomar fotos de evidencias",
  "android.permission.READ_EXTERNAL_STORAGE": "Para adjuntar fotos existentes",
  "android.permission.INTERNET": "Para sincronizar tareas y calificaciones",
  "android.permission.ACCESS_NETWORK_STATE": "Para detectar conectividad"
}
```

---

## 📞 Contacto y Soporte

**Proyecto:** Cátedra de Familia - PARCHANDO JUNTOS  
**Email:** parchandojuntos2025@gmail.com  
**Teléfono:** 310 739 2818  
**Ubicación:** Popayán, Cauca - Occidente

**Aliados:**
- SENA Fábrica de Software

---

## 📝 Notas para el Backend (AdonisJS)

### APIs prioritarias para móvil

#### 1. Autenticación
```typescript
POST /api/auth/login
POST /api/auth/refresh-token
POST /api/auth/logout
GET  /api/auth/me  // Obtener usuario actual
```

#### 2. Dashboard Acudiente
```typescript
GET /api/acudientes/:id/dashboard
// Retorna: hijos[], notificaciones_no_leidas, ultima_actualizacion
```

#### 3. Asignaciones (Tareas)
```typescript
GET /api/asignaciones?estudiante_id={id}&periodo_activo=true
GET /api/asignaciones/:id  // Detalle de tarea
```

#### 4. Entregas (Submissions)
```typescript
POST /api/entregas  // Multipart: evidencia_texto + archivos[]
GET  /api/entregas?estudiante_id={id}&periodo_id={periodo}
GET  /api/entregas/:id  // Detalle + calificación
```

#### 5. Notificaciones
```typescript
GET   /api/notificaciones?usuario_id={id}&limit=20
PATCH /api/notificaciones/:id/leer
POST  /api/notificaciones/leer-todas
```

#### 6. Sincronización
```typescript
GET /api/sync/last-update?usuario_id={id}
// Retorna timestamp de última modificación para cada recurso
```

### Middleware requeridos

```typescript
// start/kernel.ts
Server.middleware.registerNamed({
  auth: () => import('App/Middleware/Auth'),
  throttle: () => import('App/Middleware/Throttle'),
  compress: () => import('App/Middleware/Compress')
})

// Aplicar en rutas:
Route.group(() => {
  // Todas las rutas de API móvil
}).middleware(['auth:api', 'throttle:100,1'])  // 100 req/min
```

### Optimizaciones requeridas

**1. Compresión de respuestas:**
```typescript
// config/bodyparser.ts
export const bodyParser: ServerConfig['bodyParser'] = {
  encoding: 'utf-8',
  multipart: true,
  convertEmptyStringsToNull: true,
  types: ['json', 'form', 'multipart', 'urlencoded']
}

// Middleware de compresión (Gzip)
import compression from 'compression'
Server.use(compression())
```

**2. Paginación:**
```typescript
// app/Controllers/Http/AsignacionesController.ts
public async index({ request }: HttpContextContract) {
  const page = request.input('page', 1)
  const limit = request.input('limit', 20)  // Máx 20 por request
  
  const asignaciones = await Asignacion
    .query()
    .paginate(page, limit)
  
  return asignaciones.serialize({
    fields: {
      pick: ['id', 'titulo', 'descripcion', 'fecha_vencimiento']
    }
  })
}
```

**3. Caché HTTP:**
```typescript
// Middleware: app/Middleware/SetCacheHeaders.ts
export default class SetCacheHeaders {
  public async handle({ response }: HttpContextContract, next: () => Promise<void>) {
    await next()
    
    // Recursos estáticos: 1 hora
    response.header('Cache-Control', 'public, max-age=3600')
    
    // Datos dinámicos: sin caché
    response.header('Cache-Control', 'no-cache, no-store, must-revalidate')
  }
}
```

**4. Rate Limiting:**
```typescript
// app/Middleware/Throttle.ts
import { RateLimiterMemory } from 'rate-limiter-flexible'

const rateLimiter = new RateLimiterMemory({
  points: 100,  // 100 requests
  duration: 60  // por minuto
})

export default class Throttle {
  public async handle({ auth, response }: HttpContextContract, next: () => Promise<void>) {
    try {
      await rateLimiter.consume(auth.user!.id.toString())
      await next()
    } catch {
      return response.tooManyRequests({ message: 'Demasiadas solicitudes' })
    }
  }
}
```

**5. Upload a S3 con AdonisJS Drive:**
```typescript
// config/drive.ts
import Env from '@ioc:Adonis/Core/Env'

export const driveConfig: DriveConfig = {
  disk: Env.get('DRIVE_DISK', 's3'),
  disks: {
    s3: {
      driver: 's3',
      key: Env.get('S3_KEY'),
      secret: Env.get('S3_SECRET'),
      region: Env.get('S3_REGION'),
      bucket: Env.get('S3_BUCKET'),
      visibility: 'private'  // URLs firmadas
    }
  }
}
```

**6. Push Notifications (Firebase Cloud Messaging):**
```typescript
// app/Services/NotificationService.ts
import admin from 'firebase-admin'

export default class NotificationService {
  public static async notifyParent(
    userId: number,
    title: string,
    body: string,
    data?: Record<string, string>
  ) {
    const usuario = await User.findOrFail(userId)
    const fcmToken = usuario.fcm_token
    
    if (!fcmToken) return
    
    await admin.messaging().send({
      token: fcmToken,
      notification: { title, body },
      data: data || {},
      android: {
        priority: 'high',
        notification: {
          sound: 'default',
          channelId: 'catedra_familia_notifications'
        }
      }
    })
  }
}
```

### Formato de fechas

```typescript
// Siempre ISO 8601 con timezone
import { DateTime } from 'luxon'

// Serializar fechas en respuestas:
class Asignacion extends BaseModel {
  @column.dateTime()
  public fechaVencimiento: DateTime
  
  public serialize() {
    return {
      ...super.serialize(),
      fecha_vencimiento: this.fechaVencimiento.toISO()  // "2025-11-29T23:59:59-05:00"
    }
  }
}
```

```kotlin
// Android: parsear con kotlinx-datetime
import kotlinx.datetime.Instant
import kotlinx.datetime.toLocalDateTime
import kotlinx.datetime.TimeZone

val instant = Instant.parse("2025-11-29T23:59:59-05:00")
val localDate = instant.toLocalDateTime(TimeZone.currentSystemDefault())

// Formatear para mostrar
val formatter = DateTimeFormatter.ofPattern("dd/MM/yyyy")
localDate.format(formatter)  // "29/11/2025"
```

---

## 🎨 Mockups de Referencia

> **Nota:** El equipo de diseño entregará mockups finales en Figma/Adobe XD. Este documento describe la estructura y funcionalidad. Mantener consistencia con:
> - Landing page existente (mismos colores, tipografía)
> - Guías de Material Design para Android
> - Principios de accesibilidad WCAG 2.1 AA

---

**Estado:** 📄 Documento de especificación  
**Versión:** 1.0  
**Fecha:** 27 Noviembre 2025  
**Próxima revisión:** Después de feedback del equipo de desarrollo
