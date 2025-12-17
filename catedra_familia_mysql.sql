-- =====================================================
-- ESQUEMA DE BASE DE DATOS - CÁTEDRA DE FAMILIA
-- Motor: MySQL 8.0+
-- Versión: 3.0 Multitenancy Optimizada
-- Fecha: 29 Noviembre 2025
-- Proyecto: PARCHANDO JUNTOS
-- Idioma: Español (consistente)
-- =====================================================

-- =====================================================
-- CREAR BASE DE DATOS
-- =====================================================

CREATE DATABASE IF NOT EXISTS catedra_familia 
CHARACTER SET utf8mb4 
COLLATE utf8mb4_unicode_ci;

USE catedra_familia;

-- =====================================================
-- TABLA: usuarios (autenticación central)
-- =====================================================

CREATE TABLE usuarios (
  id INT AUTO_INCREMENT PRIMARY KEY,
  correo VARCHAR(255) NOT NULL UNIQUE,
  contrasena_hash VARCHAR(255) NOT NULL COMMENT 'Hash bcrypt (60 chars mínimo)',
  rol ENUM('admin', 'docente', 'acudiente', 'estudiante') NOT NULL,
  esta_activo BOOLEAN NOT NULL DEFAULT TRUE,
  debe_cambiar_contrasena BOOLEAN NOT NULL DEFAULT FALSE,
  token_fcm VARCHAR(255) NULL COMMENT 'Token para notificaciones push',
  ultimo_ingreso TIMESTAMP NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL COMMENT 'Eliminación suave',
  INDEX idx_usuarios_rol (rol),
  INDEX idx_usuarios_activo (esta_activo)
) ENGINE=InnoDB COMMENT='Usuarios del sistema con autenticación JWT';

-- =====================================================
-- TABLA: departamentos
-- =====================================================

CREATE TABLE departamentos (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL UNIQUE,
  codigo VARCHAR(10) NULL UNIQUE COMMENT 'Código DANE'
) ENGINE=InnoDB COMMENT='Departamentos de Colombia';

-- =====================================================
-- TABLA: municipios
-- =====================================================

CREATE TABLE municipios (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL,
  departamento_id INT NOT NULL,
  codigo VARCHAR(10) NULL UNIQUE COMMENT 'Código DANE',
  INDEX idx_municipios_departamento (departamento_id),
  FOREIGN KEY (departamento_id) REFERENCES departamentos(id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Municipios de Colombia';

-- =====================================================
-- TABLA: instituciones
-- =====================================================

CREATE TABLE instituciones (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(255) NOT NULL,
  telefono VARCHAR(20) NULL,
  correo VARCHAR(255) NULL,
  direccion VARCHAR(255) NULL,
  naturaleza ENUM('publica', 'privada') NOT NULL,
  municipio_id INT NOT NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL,
  INDEX idx_instituciones_municipio (municipio_id),
  INDEX idx_instituciones_naturaleza (naturaleza),
  FOREIGN KEY (municipio_id) REFERENCES municipios(id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Instituciones educativas';

-- =====================================================
-- TABLA: grados
-- =====================================================

CREATE TABLE grados (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(50) NOT NULL UNIQUE COMMENT 'Ej: Preescolar, 1°, 2°, ... 11°',
  orden INT NULL COMMENT 'Para ordenar (1=Preescolar, 2=1°, etc)',
  INDEX idx_grados_orden (orden)
) ENGINE=InnoDB COMMENT='Grados académicos';

-- =====================================================
-- TABLA: cursos
-- =====================================================

CREATE TABLE cursos (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL COMMENT 'Ej: 5° A, 11° B',
  grado_id INT NOT NULL,
  jornada ENUM('diurna', 'nocturna', 'fin_semana') NOT NULL,
  institucion_id INT NOT NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_cursos_grado (grado_id),
  INDEX idx_cursos_institucion (institucion_id),
  INDEX idx_cursos_jornada (jornada),
  INDEX idx_cursos_tenant_compuesto (institucion_id, grado_id),
  FOREIGN KEY (grado_id) REFERENCES grados(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (institucion_id) REFERENCES instituciones(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Cursos por grado e institución';

-- =====================================================
-- TABLA: acudientes
-- =====================================================

CREATE TABLE acudientes (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombres VARCHAR(100) NOT NULL,
  apellidos VARCHAR(100) NOT NULL,
  tipo_documento ENUM('cedula', 'tarjeta_identidad', 'pasaporte', 'cedula_extranjeria') NOT NULL,
  numero_documento VARCHAR(50) NOT NULL UNIQUE,
  telefono VARCHAR(20) NOT NULL,
  telefono_alternativo VARCHAR(20) NULL,
  correo VARCHAR(255) NULL,
  direccion VARCHAR(255) NULL,
  parentesco ENUM('madre', 'padre', 'cuidador', 'abuelo_a', 'tio_a', 'hermano_a', 'otro') NULL,
  ocupacion VARCHAR(100) NULL,
  tipo_trabajo ENUM('formal', 'informal', 'no_aplica') NULL,
  nivel_educativo ENUM('ninguno', 'primaria_incompleta', 'primaria_completa', 'bachillerato_incompleto', 'bachillerato_completo', 'tecnico', 'tecnologico', 'profesional', 'posgrado') NULL,
  aporta_economia BOOLEAN NULL,
  horario_trabajo VARCHAR(100) NULL,
  usuario_id INT NOT NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL,
  INDEX idx_acudientes_usuario (usuario_id),
  INDEX idx_acudientes_parentesco (parentesco),
  FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Acudientes o padres de familia';

-- =====================================================
-- TABLA: estudiantes
-- =====================================================

CREATE TABLE estudiantes (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombres VARCHAR(100) NOT NULL,
  apellidos VARCHAR(100) NOT NULL,
  tipo_documento ENUM('tarjeta_identidad', 'cedula', 'pasaporte', 'registro_civil') NOT NULL,
  numero_documento VARCHAR(50) NOT NULL UNIQUE,
  fecha_nacimiento DATE NOT NULL,
  sexo ENUM('masculino', 'femenino', 'otro') NOT NULL,
  grupo_sanguineo ENUM('A', 'B', 'AB', 'O') NULL,
  rh ENUM('+', '-') NULL,
  pais_nacimiento VARCHAR(100) NULL,
  ciudad_nacimiento VARCHAR(100) NULL,
  estrato TINYINT NULL CHECK (estrato BETWEEN 1 AND 6) COMMENT '1-6',
  etnia VARCHAR(50) NULL,
  eps VARCHAR(100) NULL COMMENT 'Entidad de salud',
  correo_estudiante VARCHAR(255) NULL,
  curso_id INT NOT NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL,
  INDEX idx_estudiantes_curso (curso_id),
  INDEX idx_estudiantes_sexo (sexo),
  INDEX idx_estudiantes_curso_eliminado (curso_id, eliminado_en),
  FOREIGN KEY (curso_id) REFERENCES cursos(id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Estudiantes del sistema';

-- =====================================================
-- TABLA: estudiante_acudiente (many-to-many)
-- =====================================================

CREATE TABLE estudiante_acudiente (
  estudiante_id INT NOT NULL,
  acudiente_id INT NOT NULL,
  relacion ENUM('madre', 'padre', 'cuidador', 'otro') NOT NULL,
  es_principal BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'Acudiente principal para notificaciones',
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (estudiante_id, acudiente_id),
  INDEX idx_ea_acudiente (acudiente_id),
  INDEX idx_ea_principal (es_principal),
  FOREIGN KEY (estudiante_id) REFERENCES estudiantes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (acudiente_id) REFERENCES acudientes(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Relación many-to-many entre estudiantes y acudientes';

-- =====================================================
-- TABLA: docentes
-- =====================================================

CREATE TABLE docentes (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombres VARCHAR(100) NOT NULL,
  apellidos VARCHAR(100) NOT NULL,
  tipo_documento ENUM('cedula', 'cedula_extranjeria', 'pasaporte') NOT NULL,
  numero_documento VARCHAR(50) NOT NULL UNIQUE,
  telefono VARCHAR(20) NOT NULL,
  telefono_emergencia VARCHAR(20) NULL,
  persona_emergencia VARCHAR(200) NULL,
  correo VARCHAR(255) NOT NULL,
  direccion VARCHAR(255) NULL,
  rol ENUM('docente_aula', 'orientador', 'coordinador', 'rector', 'ptafi') NOT NULL,
  es_director_grado BOOLEAN NOT NULL DEFAULT FALSE,
  grado_asignado INT NULL COMMENT 'Si es director de grado',
  area_que_orienta VARCHAR(100) NULL,
  centro_interes VARCHAR(100) NULL COMMENT 'Centro de interés cultural/deportivo/vocacional',
  institucion_id INT NOT NULL,
  usuario_id INT NOT NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL,
  INDEX idx_docentes_institucion (institucion_id),
  INDEX idx_docentes_usuario (usuario_id),
  INDEX idx_docentes_grado (grado_asignado),
  INDEX idx_docentes_rol (rol),
  INDEX idx_docentes_tenant_rol (institucion_id, rol),
  FOREIGN KEY (grado_asignado) REFERENCES grados(id) ON DELETE SET NULL ON UPDATE CASCADE,
  FOREIGN KEY (institucion_id) REFERENCES instituciones(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Docentes y personal educativo';

-- =====================================================
-- TABLA: docente_curso (many-to-many)
-- =====================================================

CREATE TABLE docente_curso (
  docente_id INT NOT NULL,
  curso_id INT NOT NULL,
  es_director BOOLEAN NOT NULL DEFAULT FALSE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (docente_id, curso_id),
  INDEX idx_dc_curso (curso_id),
  INDEX idx_dc_director (es_director),
  FOREIGN KEY (docente_id) REFERENCES docentes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (curso_id) REFERENCES cursos(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Relación many-to-many entre docentes y cursos';

-- =====================================================
-- TABLA: categorias (para banco de tareas)
-- =====================================================

CREATE TABLE categorias (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL UNIQUE,
  descripcion TEXT NULL,
  color VARCHAR(7) NULL COMMENT 'Color hex para UI, ej: #2563EB',
  icono VARCHAR(50) NULL COMMENT 'Nombre del ícono para UI'
) ENGINE=InnoDB COMMENT='Categorías para clasificar tareas';

-- =====================================================
-- TABLA: banco_tareas (templates reutilizables)
-- =====================================================

CREATE TABLE banco_tareas (
  id INT AUTO_INCREMENT PRIMARY KEY,
  titulo VARCHAR(255) NOT NULL,
  descripcion TEXT NOT NULL,
  enlace VARCHAR(500) NULL COMMENT 'URL de recursos adicionales (PDF, video, etc)',
  categoria_id INT NOT NULL,
  creado_por INT NULL COMMENT 'Usuario que creó la tarea',
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_banco_categoria (categoria_id),
  INDEX idx_banco_creado_por (creado_por),
  FULLTEXT KEY idx_banco_titulo_fulltext (titulo),
  FULLTEXT KEY idx_banco_descripcion_fulltext (descripcion),
  FOREIGN KEY (categoria_id) REFERENCES categorias(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (creado_por) REFERENCES usuarios(id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Banco de tareas reutilizables';

-- =====================================================
-- TABLA: periodos (periodos lectivos)
-- =====================================================

CREATE TABLE periodos (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL COMMENT 'Ej: Periodo 1 - 2025',
  fecha_inicio DATE NOT NULL,
  fecha_fin DATE NOT NULL,
  institucion_id INT NOT NULL,
  esta_activo BOOLEAN NOT NULL DEFAULT FALSE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_periodos_institucion (institucion_id),
  INDEX idx_periodos_activo (esta_activo),
  INDEX idx_periodos_fechas (fecha_inicio, fecha_fin),
  CONSTRAINT chk_fechas_periodo CHECK (fecha_fin >= fecha_inicio),
  FOREIGN KEY (institucion_id) REFERENCES instituciones(id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Periodos académicos';

-- =====================================================
-- TABLA: asignaciones (tareas de Cátedra de Familia)
-- =====================================================

CREATE TABLE asignaciones (
  id INT AUTO_INCREMENT PRIMARY KEY,
  titulo VARCHAR(255) NOT NULL,
  descripcion TEXT NOT NULL,
  frecuencia ENUM('semanal', 'quincenal', 'mensual', 'unica') NOT NULL,
  fecha_inicio DATE NOT NULL,
  fecha_vencimiento DATE NULL,
  incluir_en_boletin BOOLEAN NOT NULL DEFAULT TRUE,
  curso_id INT NOT NULL,
  docente_id INT NOT NULL COMMENT 'Docente que asigna la tarea',
  categoria_id INT NULL,
  banco_tarea_id INT NULL COMMENT 'Si se basa en template del banco',
  periodo_id INT NOT NULL,
  institucion_id INT NULL COMMENT 'Columna desnormalizada para optimizar consultas multitenancy',
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_asignaciones_curso (curso_id),
  INDEX idx_asignaciones_docente (docente_id),
  INDEX idx_asignaciones_categoria (categoria_id),
  INDEX idx_asignaciones_banco (banco_tarea_id),
  INDEX idx_asignaciones_periodo (periodo_id),
  INDEX idx_asignaciones_vencimiento (fecha_vencimiento),
  INDEX idx_asignaciones_boletin (incluir_en_boletin),
  INDEX idx_asignaciones_institucion (institucion_id, fecha_vencimiento),
  FULLTEXT KEY idx_asignaciones_titulo_fulltext (titulo),
  FULLTEXT KEY idx_asignaciones_descripcion_fulltext (descripcion),
  FOREIGN KEY (curso_id) REFERENCES cursos(id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (docente_id) REFERENCES docentes(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (categoria_id) REFERENCES categorias(id) ON DELETE SET NULL ON UPDATE CASCADE,
  FOREIGN KEY (banco_tarea_id) REFERENCES banco_tareas(id) ON DELETE SET NULL ON UPDATE CASCADE,
  FOREIGN KEY (periodo_id) REFERENCES periodos(id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Asignaciones/tareas para Cátedra de Familia';

-- =====================================================
-- TABLA: entregas (submissions de acudientes)
-- =====================================================

CREATE TABLE entregas (
  id INT AUTO_INCREMENT PRIMARY KEY,
  asignacion_id INT NOT NULL,
  estudiante_id INT NOT NULL,
  acudiente_id INT NOT NULL COMMENT 'Quién envió la evidencia',
  evidencia_texto TEXT NULL,
  archivos_url JSON NULL COMMENT 'Array de URLs de archivos subidos a S3',
  fecha_entrega TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  estado ENUM('pendiente', 'enviada', 'en_revision', 'aprobada', 'rechazada') NOT NULL DEFAULT 'enviada',
  institucion_id INT NULL COMMENT 'Columna desnormalizada para optimizar consultas multitenancy',
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_entregas_asignacion (asignacion_id),
  INDEX idx_entregas_estudiante (estudiante_id),
  INDEX idx_entregas_acudiente (acudiente_id),
  INDEX idx_entregas_estado (estado),
  INDEX idx_entregas_fecha (fecha_entrega),
  INDEX idx_entregas_institucion (institucion_id, fecha_entrega),
  FOREIGN KEY (asignacion_id) REFERENCES asignaciones(id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (estudiante_id) REFERENCES estudiantes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (acudiente_id) REFERENCES acudientes(id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Entregas de evidencias por parte de acudientes';

-- =====================================================
-- TABLA: calificaciones (grades para boletín)
-- =====================================================

CREATE TABLE calificaciones (
  id INT AUTO_INCREMENT PRIMARY KEY,
  entrega_id INT NOT NULL UNIQUE,
  estudiante_id INT NOT NULL,
  asignacion_id INT NOT NULL,
  nota DECIMAL(5,2) NULL COMMENT 'Nota numérica si aplica (ej: 4.5)',
  escala ENUM('numerica', 'cualitativa') NOT NULL,
  nota_cualitativa ENUM('superior', 'alto', 'basico', 'bajo') NULL,
  retroalimentacion TEXT NULL COMMENT 'Retroalimentación del docente',
  calificado_por INT NOT NULL COMMENT 'docente_id que calificó',
  calificado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  periodo_id INT NOT NULL,
  institucion_id INT NULL COMMENT 'Columna desnormalizada para optimizar consultas multitenancy',
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_calificaciones_estudiante (estudiante_id),
  INDEX idx_calificaciones_asignacion (asignacion_id),
  INDEX idx_calificaciones_docente (calificado_por),
  INDEX idx_calificaciones_periodo (periodo_id),
  INDEX idx_calificaciones_escala (escala),
  INDEX idx_calificaciones_nota_cualitativa (nota_cualitativa),
  INDEX idx_calificaciones_institucion (institucion_id, periodo_id),
  FOREIGN KEY (entrega_id) REFERENCES entregas(id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (estudiante_id) REFERENCES estudiantes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (asignacion_id) REFERENCES asignaciones(id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (calificado_por) REFERENCES docentes(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (periodo_id) REFERENCES periodos(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_nota_escala CHECK (
    (escala = 'numerica' AND nota IS NOT NULL AND nota_cualitativa IS NULL) OR
    (escala = 'cualitativa' AND nota_cualitativa IS NOT NULL AND nota IS NULL)
  )
) ENGINE=InnoDB COMMENT='Calificaciones de entregas para boletín';

-- =====================================================
-- TABLA: notificaciones (registro de envíos)
-- =====================================================

CREATE TABLE notificaciones (
  id INT AUTO_INCREMENT PRIMARY KEY,
  destinatario_id INT NOT NULL COMMENT 'usuario_id que recibe la notificación',
  tipo ENUM('email', 'sms', 'push', 'sistema') NOT NULL,
  asunto VARCHAR(255) NULL,
  mensaje TEXT NOT NULL,
  estado ENUM('pendiente', 'enviada', 'fallida', 'leida') NOT NULL DEFAULT 'pendiente',
  enviado_en TIMESTAMP NULL,
  leido_en TIMESTAMP NULL,
  asignacion_id INT NULL COMMENT 'Si la notif está vinculada a una asignación',
  metadatos JSON NULL COMMENT 'Datos adicionales (deeplink, etc)',
  institucion_id INT NULL COMMENT 'Columna desnormalizada para filtrar notificaciones por tenant',
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_notificaciones_destinatario (destinatario_id),
  INDEX idx_notificaciones_asignacion (asignacion_id),
  INDEX idx_notificaciones_estado (estado),
  INDEX idx_notificaciones_tipo (tipo),
  INDEX idx_notificaciones_creado (creado_en DESC),
  INDEX idx_notificaciones_institucion (institucion_id, creado_en DESC),
  FOREIGN KEY (destinatario_id) REFERENCES usuarios(id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (asignacion_id) REFERENCES asignaciones(id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Notificaciones enviadas a usuarios';

-- =====================================================
-- TABLA: auditoria (log de acciones importantes)
-- =====================================================

CREATE TABLE auditoria (
  id INT AUTO_INCREMENT PRIMARY KEY,
  usuario_id INT NULL COMMENT 'Puede ser NULL si es acción del sistema',
  accion ENUM('create', 'update', 'delete', 'login', 'logout', 'export', 'import') NOT NULL,
  entidad VARCHAR(100) NOT NULL COMMENT 'Nombre de la tabla afectada',
  entidad_id INT NOT NULL COMMENT 'ID del registro afectado',
  cambios_json JSON NULL COMMENT 'Diff de campos modificados (antes/después)',
  direccion_ip VARCHAR(50) NULL,
  agente_usuario VARCHAR(255) NULL,
  institucion_id INT NULL COMMENT 'Columna desnormalizada para auditoría por tenant',
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_auditoria_usuario (usuario_id),
  INDEX idx_auditoria_entidad (entidad, entidad_id),
  INDEX idx_auditoria_accion (accion),
  INDEX idx_auditoria_creado (creado_en DESC),
  INDEX idx_auditoria_institucion (institucion_id, creado_en DESC),
  FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Auditoría de acciones del sistema';

-- =====================================================
-- TRIGGERS PARA VALIDACIÓN MULTITENANCY
-- =====================================================

DELIMITER $$

-- Trigger para validar consistencia de tenant en docente_curso
CREATE TRIGGER trg_validar_tenant_docente_curso
BEFORE INSERT ON docente_curso
FOR EACH ROW
BEGIN
  DECLARE docente_institucion INT;
  DECLARE curso_institucion INT;
  
  SELECT institucion_id INTO docente_institucion FROM docentes WHERE id = NEW.docente_id;
  SELECT institucion_id INTO curso_institucion FROM cursos WHERE id = NEW.curso_id;
  
  IF docente_institucion != curso_institucion THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error de multitenancy: docente y curso deben pertenecer a la misma institución';
  END IF;
END$$

-- Trigger para rellenar automáticamente institucion_id en asignaciones
CREATE TRIGGER trg_rellenar_institucion_asignaciones
BEFORE INSERT ON asignaciones
FOR EACH ROW
BEGIN
  DECLARE institucion INT;
  SELECT c.institucion_id INTO institucion FROM cursos c WHERE c.id = NEW.curso_id;
  SET NEW.institucion_id = institucion;
END$$

-- Trigger para rellenar automáticamente institucion_id en entregas
CREATE TRIGGER trg_rellenar_institucion_entregas
BEFORE INSERT ON entregas
FOR EACH ROW
BEGIN
  DECLARE institucion INT;
  SELECT c.institucion_id INTO institucion 
  FROM cursos c 
  INNER JOIN estudiantes e ON e.curso_id = c.id 
  WHERE e.id = NEW.estudiante_id;
  SET NEW.institucion_id = institucion;
END$$

-- Trigger para rellenar automáticamente institucion_id en calificaciones
CREATE TRIGGER trg_rellenar_institucion_calificaciones
BEFORE INSERT ON calificaciones
FOR EACH ROW
BEGIN
  DECLARE institucion INT;
  SELECT c.institucion_id INTO institucion 
  FROM cursos c 
  INNER JOIN estudiantes e ON e.curso_id = c.id 
  WHERE e.id = NEW.estudiante_id;
  SET NEW.institucion_id = institucion;
END$$

-- Trigger para rellenar automáticamente institucion_id en notificaciones
CREATE TRIGGER trg_rellenar_institucion_notificaciones
BEFORE INSERT ON notificaciones
FOR EACH ROW
BEGIN
  DECLARE institucion INT DEFAULT NULL;
  
  IF NEW.asignacion_id IS NOT NULL THEN
    SELECT c.institucion_id INTO institucion
    FROM asignaciones a
    INNER JOIN cursos c ON a.curso_id = c.id
    WHERE a.id = NEW.asignacion_id;
    SET NEW.institucion_id = institucion;
  END IF;
END$$

DELIMITER ;

-- =====================================================
-- INSERTAR DATOS INICIALES (SEEDERS)
-- =====================================================

-- Grados académicos
INSERT INTO grados (nombre, orden) VALUES
('Preescolar', 1),
('1°', 2),
('2°', 3),
('3°', 4),
('4°', 5),
('5°', 6),
('6°', 7),
('7°', 8),
('8°', 9),
('9°', 10),
('10°', 11),
('11°', 12);

-- Categorías de tareas
INSERT INTO categorias (nombre, descripcion, color, icono) VALUES
('Lectura Familiar', 'Actividades de lectura en familia', '#2563EB', '📚'),
('Juegos', 'Juegos de mesa o actividades lúdicas', '#10B981', '🎲'),
('Conversación', 'Diálogos sobre valores y convivencia', '#F59E0B', '💬'),
('Creatividad', 'Manualidades y proyectos creativos', '#8B5CF6', '🎨'),
('Cocina', 'Preparación de recetas en familia', '#EF4444', '👨‍🍳'),
('Deporte', 'Actividades físicas familiares', '#06B6D4', '⚽'),
('Cultura', 'Visitas culturales y aprendizaje', '#EC4899', '🏛️'),
('Reflexión', 'Actividades de reflexión y espiritualidad', '#6366F1', '🙏');

-- Departamento y Municipio (ejemplo: Cauca - Popayán)
INSERT INTO departamentos (nombre, codigo) VALUES
('Cauca', '19');

INSERT INTO municipios (nombre, departamento_id, codigo) VALUES
('Popayán', 1, '19001');

-- Usuario administrador por defecto
-- Contraseña: Admin123! (hash bcrypt)
INSERT INTO usuarios (correo, contrasena_hash, rol, esta_activo) VALUES
('admin@catedrafamilia.edu.co', '$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'admin', TRUE);

-- =====================================================
-- VISTAS ÚTILES PARA CONSULTAS
-- =====================================================

-- Vista: Estudiantes con sus acudientes principales
CREATE OR REPLACE VIEW v_estudiantes_acudientes AS
SELECT 
  e.id AS estudiante_id,
  CONCAT(e.nombres, ' ', e.apellidos) AS estudiante_nombre,
  e.numero_documento AS estudiante_documento,
  c.nombre AS curso,
  g.nombre AS grado,
  CONCAT(a.nombres, ' ', a.apellidos) AS acudiente_nombre,
  a.telefono AS acudiente_telefono,
  a.correo AS acudiente_correo,
  ea.relacion,
  ea.es_principal
FROM estudiantes e
INNER JOIN cursos c ON e.curso_id = c.id
INNER JOIN grados g ON c.grado_id = g.id
INNER JOIN estudiante_acudiente ea ON e.id = ea.estudiante_id
INNER JOIN acudientes a ON ea.acudiente_id = a.id
WHERE e.eliminado_en IS NULL;

-- Vista: Resumen de asignaciones por curso
CREATE OR REPLACE VIEW v_asignaciones_resumen AS
SELECT 
  a.id,
  a.titulo,
  a.fecha_vencimiento,
  c.nombre AS curso,
  g.nombre AS grado,
  CONCAT(d.nombres, ' ', d.apellidos) AS docente,
  cat.nombre AS categoria,
  COUNT(DISTINCT e.id) AS entregas_recibidas,
  COUNT(DISTINCT est.id) AS total_estudiantes,
  ROUND((COUNT(DISTINCT e.id) / NULLIF(COUNT(DISTINCT est.id), 0)) * 100, 2) AS porcentaje_entregado
FROM asignaciones a
INNER JOIN cursos c ON a.curso_id = c.id
INNER JOIN grados g ON c.grado_id = g.id
INNER JOIN docentes d ON a.docente_id = d.id
LEFT JOIN categorias cat ON a.categoria_id = cat.id
LEFT JOIN estudiantes est ON est.curso_id = c.id AND est.eliminado_en IS NULL
LEFT JOIN entregas e ON a.id = e.asignacion_id
GROUP BY a.id, a.titulo, a.fecha_vencimiento, c.nombre, g.nombre, d.nombres, d.apellidos, cat.nombre;

-- Vista: Calificaciones de estudiantes para boletín
CREATE OR REPLACE VIEW v_calificaciones_boletin AS
SELECT 
  e.id AS estudiante_id,
  CONCAT(e.nombres, ' ', e.apellidos) AS estudiante_nombre,
  c.nombre AS curso,
  p.nombre AS periodo,
  a.titulo AS tarea,
  cal.escala,
  cal.nota,
  cal.nota_cualitativa,
  cal.retroalimentacion,
  CONCAT(d.nombres, ' ', d.apellidos) AS docente,
  cal.calificado_en
FROM calificaciones cal
INNER JOIN estudiantes e ON cal.estudiante_id = e.id
INNER JOIN asignaciones a ON cal.asignacion_id = a.id
INNER JOIN cursos c ON e.curso_id = c.id
INNER JOIN periodos p ON cal.periodo_id = p.id
INNER JOIN docentes d ON cal.calificado_por = d.id
WHERE a.incluir_en_boletin = TRUE
  AND e.eliminado_en IS NULL
ORDER BY e.id, p.fecha_inicio, cal.calificado_en;

-- =====================================================
-- FIN DEL SCRIPT
-- =====================================================

-- Verificar tablas creadas
SELECT 'Base de datos catedra_familia (v3.0 Multitenancy) creada exitosamente en MySQL' AS estado;
SELECT COUNT(*) AS total_tablas FROM information_schema.tables WHERE table_schema = 'catedra_familia';
SELECT COUNT(*) AS total_triggers FROM information_schema.triggers WHERE trigger_schema = 'catedra_familia';