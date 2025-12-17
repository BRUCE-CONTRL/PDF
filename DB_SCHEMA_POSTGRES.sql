-- =====================================================
-- ESQUEMA DE BASE DE DATOS - CÁTEDRA DE FAMILIA
-- Motor: PostgreSQL 14+
-- Versión: 3.0 Multitenancy Optimizada
-- Fecha: 29 Noviembre 2025
-- Proyecto: PARCHANDO JUNTOS
-- Idioma: Español (consistente)
-- =====================================================

-- =====================================================
-- CREAR BASE DE DATOS Y EXTENSIONES
-- =====================================================

-- Ejecutar primero como superusuario:
-- CREATE DATABASE catedra_familia WITH ENCODING 'UTF8' LC_COLLATE = 'es_CO.UTF-8' LC_CTYPE = 'es_CO.UTF-8';

\c catedra_familia;

-- Extensiones necesarias
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm"; -- Para búsquedas de texto

-- =====================================================
-- TIPOS ENUMERADOS (ENUMS)
-- =====================================================

CREATE TYPE rol_usuario AS ENUM ('admin', 'docente', 'acudiente', 'estudiante');
CREATE TYPE tipo_documento_acudiente AS ENUM ('cedula', 'tarjeta_identidad', 'pasaporte', 'cedula_extranjeria');
CREATE TYPE tipo_documento_estudiante AS ENUM ('tarjeta_identidad', 'cedula', 'pasaporte', 'registro_civil');
CREATE TYPE tipo_documento_docente AS ENUM ('cedula', 'cedula_extranjeria', 'pasaporte');
CREATE TYPE sexo_enum AS ENUM ('masculino', 'femenino', 'otro');
CREATE TYPE grupo_sanguineo AS ENUM ('A', 'B', 'AB', 'O');
CREATE TYPE rh_enum AS ENUM ('+', '-');
CREATE TYPE naturaleza_enum AS ENUM ('publica', 'privada');
CREATE TYPE jornada_enum AS ENUM ('diurna', 'nocturna', 'fin_semana');
CREATE TYPE parentesco_enum AS ENUM ('madre', 'padre', 'cuidador', 'abuelo_a', 'tio_a', 'hermano_a', 'otro');
CREATE TYPE tipo_trabajo_enum AS ENUM ('formal', 'informal', 'no_aplica');
CREATE TYPE nivel_educativo_enum AS ENUM ('ninguno', 'primaria_incompleta', 'primaria_completa', 'bachillerato_incompleto', 'bachillerato_completo', 'tecnico', 'tecnologico', 'profesional', 'posgrado');
CREATE TYPE rol_docente_enum AS ENUM ('docente_aula', 'orientador', 'coordinador', 'rector', 'ptafi');
CREATE TYPE frecuencia_enum AS ENUM ('semanal', 'quincenal', 'mensual', 'unica');
CREATE TYPE estado_entrega_enum AS ENUM ('pendiente', 'enviada', 'en_revision', 'aprobada', 'rechazada');
CREATE TYPE escala_calificacion_enum AS ENUM ('numerica', 'cualitativa');
CREATE TYPE nota_cualitativa_enum AS ENUM ('superior', 'alto', 'basico', 'bajo');
CREATE TYPE tipo_notificacion_enum AS ENUM ('email', 'sms', 'push', 'sistema');
CREATE TYPE estado_notificacion_enum AS ENUM ('pendiente', 'enviada', 'fallida', 'leida');
CREATE TYPE accion_auditoria_enum AS ENUM ('create', 'update', 'delete', 'login', 'logout', 'export', 'import');
CREATE TYPE relacion_enum AS ENUM ('madre', 'padre', 'cuidador', 'otro');

-- =====================================================
-- TABLA: usuarios (autenticación central)
-- =====================================================

CREATE TABLE usuarios (
  id SERIAL PRIMARY KEY,
  correo VARCHAR(255) NOT NULL UNIQUE,
  contrasena_hash VARCHAR(255) NOT NULL, -- Hash bcrypt (60 chars mínimo)
  rol rol_usuario NOT NULL,
  esta_activo BOOLEAN NOT NULL DEFAULT TRUE,
  debe_cambiar_contrasena BOOLEAN NOT NULL DEFAULT FALSE,
  token_fcm VARCHAR(255) NULL, -- Token para notificaciones push
  ultimo_ingreso TIMESTAMP NULL,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL -- Eliminación suave
);

CREATE INDEX idx_usuarios_rol ON usuarios(rol);
CREATE INDEX idx_usuarios_activo ON usuarios(esta_activo);

COMMENT ON TABLE usuarios IS 'Usuarios del sistema con autenticación JWT';
COMMENT ON COLUMN usuarios.contrasena_hash IS 'Hash bcrypt (60 caracteres mínimo)';
COMMENT ON COLUMN usuarios.token_fcm IS 'Token para notificaciones push';
COMMENT ON COLUMN usuarios.eliminado_en IS 'Eliminación suave';

-- =====================================================
-- TABLA: departamentos
-- =====================================================

CREATE TABLE departamentos (
  id SERIAL PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL UNIQUE,
  codigo VARCHAR(10) NULL UNIQUE -- Código DANE
);

COMMENT ON TABLE departamentos IS 'Departamentos de Colombia';
COMMENT ON COLUMN departamentos.codigo IS 'Código DANE';

-- =====================================================
-- TABLA: municipios
-- =====================================================

CREATE TABLE municipios (
  id SERIAL PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL,
  departamento_id INTEGER NOT NULL REFERENCES departamentos(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  codigo VARCHAR(10) NULL UNIQUE -- Código DANE
);

CREATE INDEX idx_municipios_departamento ON municipios(departamento_id);

COMMENT ON TABLE municipios IS 'Municipios de Colombia';
COMMENT ON COLUMN municipios.codigo IS 'Código DANE';

-- =====================================================
-- TABLA: instituciones
-- =====================================================

CREATE TABLE instituciones (
  id SERIAL PRIMARY KEY,
  nombre VARCHAR(255) NOT NULL,
  telefono VARCHAR(20) NULL,
  correo VARCHAR(255) NULL,
  direccion VARCHAR(255) NULL,
  naturaleza naturaleza_enum NOT NULL,
  municipio_id INTEGER NOT NULL REFERENCES municipios(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL
);

CREATE INDEX idx_instituciones_municipio ON instituciones(municipio_id);
CREATE INDEX idx_instituciones_naturaleza ON instituciones(naturaleza);

COMMENT ON TABLE instituciones IS 'Instituciones educativas';

-- =====================================================
-- TABLA: grados
-- =====================================================

CREATE TABLE grados (
  id SERIAL PRIMARY KEY,
  nombre VARCHAR(50) NOT NULL UNIQUE, -- Ej: Preescolar, 1°, 2°, ... 11°
  orden INTEGER NULL -- Para ordenar (1=Preescolar, 2=1°, etc)
);

CREATE INDEX idx_grados_orden ON grados(orden);

COMMENT ON TABLE grados IS 'Grados académicos';
COMMENT ON COLUMN grados.orden IS 'Para ordenar (1=Preescolar, 2=1°, etc)';

-- =====================================================
-- TABLA: cursos
-- =====================================================

CREATE TABLE cursos (
  id SERIAL PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL, -- Ej: 5° A, 11° B
  grado_id INTEGER NOT NULL REFERENCES grados(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  jornada jornada_enum NOT NULL,
  institucion_id INTEGER NOT NULL REFERENCES instituciones(id) ON DELETE CASCADE ON UPDATE CASCADE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_cursos_grado ON cursos(grado_id);
CREATE INDEX idx_cursos_institucion ON cursos(institucion_id);
CREATE INDEX idx_cursos_jornada ON cursos(jornada);

COMMENT ON TABLE cursos IS 'Cursos por grado e institución';
COMMENT ON COLUMN cursos.nombre IS 'Ej: 5° A, 11° B';

-- =====================================================
-- TABLA: acudientes
-- =====================================================

CREATE TABLE acudientes (
  id SERIAL PRIMARY KEY,
  nombres VARCHAR(100) NOT NULL,
  apellidos VARCHAR(100) NOT NULL,
  tipo_documento tipo_documento_acudiente NOT NULL,
  numero_documento VARCHAR(50) NOT NULL UNIQUE,
  telefono VARCHAR(20) NOT NULL,
  telefono_alternativo VARCHAR(20) NULL,
  correo VARCHAR(255) NULL,
  direccion VARCHAR(255) NULL,
  parentesco parentesco_enum NULL,
  ocupacion VARCHAR(100) NULL,
  tipo_trabajo tipo_trabajo_enum NULL,
  nivel_educativo nivel_educativo_enum NULL,
  aporta_economia BOOLEAN NULL,
  horario_trabajo VARCHAR(100) NULL,
  usuario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL
);

CREATE INDEX idx_acudientes_usuario ON acudientes(usuario_id);
CREATE INDEX idx_acudientes_parentesco ON acudientes(parentesco);

COMMENT ON TABLE acudientes IS 'Acudientes o padres de familia';

-- =====================================================
-- TABLA: estudiantes
-- =====================================================

CREATE TABLE estudiantes (
  id SERIAL PRIMARY KEY,
  nombres VARCHAR(100) NOT NULL,
  apellidos VARCHAR(100) NOT NULL,
  tipo_documento tipo_documento_estudiante NOT NULL,
  numero_documento VARCHAR(50) NOT NULL UNIQUE,
  fecha_nacimiento DATE NOT NULL,
  sexo sexo_enum NOT NULL,
  grupo_sanguineo grupo_sanguineo NULL,
  rh rh_enum NULL,
  pais_nacimiento VARCHAR(100) NULL,
  ciudad_nacimiento VARCHAR(100) NULL,
  estrato SMALLINT NULL CHECK (estrato BETWEEN 1 AND 6), -- 1-6
  etnia VARCHAR(50) NULL,
  eps VARCHAR(100) NULL, -- Entidad de salud
  correo_estudiante VARCHAR(255) NULL,
  curso_id INTEGER NOT NULL REFERENCES cursos(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL
);

CREATE INDEX idx_estudiantes_curso ON estudiantes(curso_id);
CREATE INDEX idx_estudiantes_sexo ON estudiantes(sexo);

COMMENT ON TABLE estudiantes IS 'Estudiantes del sistema';
COMMENT ON COLUMN estudiantes.estrato IS '1-6';
COMMENT ON COLUMN estudiantes.eps IS 'Entidad de salud';

-- =====================================================
-- TABLA: estudiante_acudiente (many-to-many)
-- =====================================================

CREATE TABLE estudiante_acudiente (
  estudiante_id INTEGER NOT NULL REFERENCES estudiantes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  acudiente_id INTEGER NOT NULL REFERENCES acudientes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  relacion relacion_enum NOT NULL,
  es_principal BOOLEAN NOT NULL DEFAULT FALSE, -- Acudiente principal para notificaciones
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (estudiante_id, acudiente_id)
);

CREATE INDEX idx_ea_acudiente ON estudiante_acudiente(acudiente_id);
CREATE INDEX idx_ea_principal ON estudiante_acudiente(es_principal);

COMMENT ON TABLE estudiante_acudiente IS 'Relación many-to-many entre estudiantes y acudientes';
COMMENT ON COLUMN estudiante_acudiente.es_principal IS 'Acudiente principal para notificaciones';

-- =====================================================
-- TABLA: docentes
-- =====================================================

CREATE TABLE docentes (
  id SERIAL PRIMARY KEY,
  nombres VARCHAR(100) NOT NULL,
  apellidos VARCHAR(100) NOT NULL,
  tipo_documento tipo_documento_docente NOT NULL,
  numero_documento VARCHAR(50) NOT NULL UNIQUE,
  telefono VARCHAR(20) NOT NULL,
  telefono_emergencia VARCHAR(20) NULL,
  persona_emergencia VARCHAR(200) NULL,
  correo VARCHAR(255) NOT NULL,
  direccion VARCHAR(255) NULL,
  rol rol_docente_enum NOT NULL,
  es_director_grado BOOLEAN NOT NULL DEFAULT FALSE,
  grado_asignado INTEGER NULL REFERENCES grados(id) ON DELETE SET NULL ON UPDATE CASCADE, -- Si es director de grado
  area_que_orienta VARCHAR(100) NULL,
  centro_interes VARCHAR(100) NULL, -- Centro de interés cultural/deportivo/vocacional
  institucion_id INTEGER NOT NULL REFERENCES instituciones(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  usuario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  eliminado_en TIMESTAMP NULL
);

CREATE INDEX idx_docentes_institucion ON docentes(institucion_id);
CREATE INDEX idx_docentes_usuario ON docentes(usuario_id);
CREATE INDEX idx_docentes_grado ON docentes(grado_asignado);
CREATE INDEX idx_docentes_rol ON docentes(rol);

COMMENT ON TABLE docentes IS 'Docentes y personal educativo';
COMMENT ON COLUMN docentes.grado_asignado IS 'Si es director de grado';
COMMENT ON COLUMN docentes.centro_interes IS 'Centro de interés cultural/deportivo/vocacional';

-- =====================================================
-- TABLA: docente_curso (many-to-many)
-- =====================================================

CREATE TABLE docente_curso (
  docente_id INTEGER NOT NULL REFERENCES docentes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  curso_id INTEGER NOT NULL REFERENCES cursos(id) ON DELETE CASCADE ON UPDATE CASCADE,
  es_director BOOLEAN NOT NULL DEFAULT FALSE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (docente_id, curso_id)
);

CREATE INDEX idx_dc_curso ON docente_curso(curso_id);
CREATE INDEX idx_dc_director ON docente_curso(es_director);

COMMENT ON TABLE docente_curso IS 'Relación many-to-many entre docentes y cursos';

-- =====================================================
-- TABLA: categorias (para banco de tareas)
-- =====================================================

CREATE TABLE categorias (
  id SERIAL PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL UNIQUE,
  descripcion TEXT NULL,
  color VARCHAR(7) NULL, -- Color hex para UI, ej: #2563EB
  icono VARCHAR(50) NULL -- Nombre del ícono para UI
);

COMMENT ON TABLE categorias IS 'Categorías para clasificar tareas';
COMMENT ON COLUMN categorias.color IS 'Color hex para UI, ej: #2563EB';
COMMENT ON COLUMN categorias.icono IS 'Nombre del ícono para UI';

-- =====================================================
-- TABLA: banco_tareas (templates reutilizables)
-- =====================================================

CREATE TABLE banco_tareas (
  id SERIAL PRIMARY KEY,
  titulo VARCHAR(255) NOT NULL,
  descripcion TEXT NOT NULL,
  enlace VARCHAR(500) NULL, -- URL de recursos adicionales (PDF, video, etc)
  categoria_id INTEGER NOT NULL REFERENCES categorias(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  creado_por INTEGER NULL REFERENCES usuarios(id) ON DELETE SET NULL ON UPDATE CASCADE, -- Usuario que creó la tarea
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_banco_categoria ON banco_tareas(categoria_id);
CREATE INDEX idx_banco_creado_por ON banco_tareas(creado_por);
CREATE INDEX idx_banco_titulo_trgm ON banco_tareas USING gin (titulo gin_trgm_ops);
CREATE INDEX idx_banco_descripcion_trgm ON banco_tareas USING gin (descripcion gin_trgm_ops);

COMMENT ON TABLE banco_tareas IS 'Banco de tareas reutilizables';
COMMENT ON COLUMN banco_tareas.enlace IS 'URL de recursos adicionales (PDF, video, etc)';
COMMENT ON COLUMN banco_tareas.creado_por IS 'Usuario que creó la tarea';

-- =====================================================
-- TABLA: periodos (periodos lectivos)
-- =====================================================

CREATE TABLE periodos (
  id SERIAL PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL, -- Ej: Periodo 1 - 2025
  fecha_inicio DATE NOT NULL,
  fecha_fin DATE NOT NULL CHECK (fecha_fin >= fecha_inicio),
  institucion_id INTEGER NOT NULL REFERENCES instituciones(id) ON DELETE CASCADE ON UPDATE CASCADE,
  esta_activo BOOLEAN NOT NULL DEFAULT FALSE,
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_periodos_institucion ON periodos(institucion_id);
CREATE INDEX idx_periodos_activo ON periodos(esta_activo);
CREATE INDEX idx_periodos_fechas ON periodos(fecha_inicio, fecha_fin);

COMMENT ON TABLE periodos IS 'Periodos académicos';
COMMENT ON COLUMN periodos.nombre IS 'Ej: Periodo 1 - 2025';

-- =====================================================
-- TABLA: asignaciones (tareas de Cátedra de Familia)
-- =====================================================

CREATE TABLE asignaciones (
  id SERIAL PRIMARY KEY,
  titulo VARCHAR(255) NOT NULL,
  descripcion TEXT NOT NULL,
  frecuencia frecuencia_enum NOT NULL,
  fecha_inicio DATE NOT NULL,
  fecha_vencimiento DATE NULL,
  incluir_en_boletin BOOLEAN NOT NULL DEFAULT TRUE,
  curso_id INTEGER NOT NULL REFERENCES cursos(id) ON DELETE CASCADE ON UPDATE CASCADE,
  docente_id INTEGER NOT NULL REFERENCES docentes(id) ON DELETE RESTRICT ON UPDATE CASCADE, -- Docente que asigna la tarea
  categoria_id INTEGER NULL REFERENCES categorias(id) ON DELETE SET NULL ON UPDATE CASCADE,
  banco_tarea_id INTEGER NULL REFERENCES banco_tareas(id) ON DELETE SET NULL ON UPDATE CASCADE, -- Si se basa en template del banco
  periodo_id INTEGER NOT NULL REFERENCES periodos(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  institucion_id INTEGER NULL, -- Columna desnormalizada para optimizar consultas multitenancy
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_asignaciones_curso ON asignaciones(curso_id);
CREATE INDEX idx_asignaciones_docente ON asignaciones(docente_id);
CREATE INDEX idx_asignaciones_categoria ON asignaciones(categoria_id);
CREATE INDEX idx_asignaciones_banco ON asignaciones(banco_tarea_id);
CREATE INDEX idx_asignaciones_periodo ON asignaciones(periodo_id);
CREATE INDEX idx_asignaciones_vencimiento ON asignaciones(fecha_vencimiento);
CREATE INDEX idx_asignaciones_boletin ON asignaciones(incluir_en_boletin);
CREATE INDEX idx_asignaciones_titulo_trgm ON asignaciones USING gin (titulo gin_trgm_ops);
CREATE INDEX idx_asignaciones_descripcion_trgm ON asignaciones USING gin (descripcion gin_trgm_ops);
-- Índices compuestos para optimizar consultas multitenancy
CREATE INDEX idx_asignaciones_institucion ON asignaciones(institucion_id, fecha_vencimiento);

COMMENT ON TABLE asignaciones IS 'Asignaciones/tareas para Cátedra de Familia';
COMMENT ON COLUMN asignaciones.docente_id IS 'Docente que asigna la tarea';
COMMENT ON COLUMN asignaciones.banco_tarea_id IS 'Si se basa en template del banco';

-- =====================================================
-- TABLA: entregas (submissions de acudientes)
-- =====================================================

CREATE TABLE entregas (
  id SERIAL PRIMARY KEY,
  asignacion_id INTEGER NOT NULL REFERENCES asignaciones(id) ON DELETE CASCADE ON UPDATE CASCADE,
  estudiante_id INTEGER NOT NULL REFERENCES estudiantes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  acudiente_id INTEGER NOT NULL REFERENCES acudientes(id) ON DELETE RESTRICT ON UPDATE CASCADE, -- Quién envió la evidencia
  evidencia_texto TEXT NULL,
  archivos_url JSONB NULL, -- Array de URLs de archivos subidos a S3
  fecha_entrega TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  estado estado_entrega_enum NOT NULL DEFAULT 'enviada',
  institucion_id INTEGER NULL, -- Columna desnormalizada para optimizar consultas multitenancy
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_entregas_asignacion ON entregas(asignacion_id);
CREATE INDEX idx_entregas_estudiante ON entregas(estudiante_id);
CREATE INDEX idx_entregas_acudiente ON entregas(acudiente_id);
CREATE INDEX idx_entregas_estado ON entregas(estado);
CREATE INDEX idx_entregas_fecha ON entregas(fecha_entrega);
-- Índices compuestos para optimizar consultas multitenancy
CREATE INDEX idx_entregas_institucion ON entregas(institucion_id, fecha_entrega);

COMMENT ON TABLE entregas IS 'Entregas de evidencias por parte de acudientes';
COMMENT ON COLUMN entregas.acudiente_id IS 'Quién envió la evidencia';
COMMENT ON COLUMN entregas.archivos_url IS 'Array de URLs de archivos subidos a S3';

-- =====================================================
-- TABLA: calificaciones (grades para boletín)
-- =====================================================

CREATE TABLE calificaciones (
  id SERIAL PRIMARY KEY,
  entrega_id INTEGER NOT NULL UNIQUE REFERENCES entregas(id) ON DELETE CASCADE ON UPDATE CASCADE,
  estudiante_id INTEGER NOT NULL REFERENCES estudiantes(id) ON DELETE CASCADE ON UPDATE CASCADE,
  asignacion_id INTEGER NOT NULL REFERENCES asignaciones(id) ON DELETE CASCADE ON UPDATE CASCADE,
  nota DECIMAL(5,2) NULL, -- Nota numérica si aplica (ej: 4.5)
  escala escala_calificacion_enum NOT NULL,
  nota_cualitativa nota_cualitativa_enum NULL,
  retroalimentacion TEXT NULL, -- Retroalimentación del docente
  calificado_por INTEGER NOT NULL REFERENCES docentes(id) ON DELETE RESTRICT ON UPDATE CASCADE, -- docente_id que calificó
  calificado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  periodo_id INTEGER NOT NULL REFERENCES periodos(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  institucion_id INTEGER NULL, -- Columna desnormalizada para optimizar consultas multitenancy
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_nota_escala CHECK (
    (escala = 'numerica' AND nota IS NOT NULL AND nota_cualitativa IS NULL) OR
    (escala = 'cualitativa' AND nota_cualitativa IS NOT NULL AND nota IS NULL)
  )
);

CREATE INDEX idx_calificaciones_estudiante ON calificaciones(estudiante_id);
CREATE INDEX idx_calificaciones_asignacion ON calificaciones(asignacion_id);
CREATE INDEX idx_calificaciones_docente ON calificaciones(calificado_por);
CREATE INDEX idx_calificaciones_periodo ON calificaciones(periodo_id);
CREATE INDEX idx_calificaciones_escala ON calificaciones(escala);
CREATE INDEX idx_calificaciones_nota_cualitativa ON calificaciones(nota_cualitativa);
-- Índices compuestos para optimizar consultas multitenancy
CREATE INDEX idx_calificaciones_institucion ON calificaciones(institucion_id, periodo_id);

COMMENT ON TABLE calificaciones IS 'Calificaciones de entregas para boletín';
COMMENT ON COLUMN calificaciones.nota IS 'Nota numérica si aplica (ej: 4.5)';
COMMENT ON COLUMN calificaciones.retroalimentacion IS 'Retroalimentación del docente';
COMMENT ON COLUMN calificaciones.calificado_por IS 'docente_id que calificó';

-- =====================================================
-- TABLA: notificaciones (registro de envíos)
-- =====================================================

CREATE TABLE notificaciones (
  id SERIAL PRIMARY KEY,
  destinatario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE ON UPDATE CASCADE, -- usuario_id que recibe la notificación
  tipo tipo_notificacion_enum NOT NULL,
  asunto VARCHAR(255) NULL,
  mensaje TEXT NOT NULL,
  estado estado_notificacion_enum NOT NULL DEFAULT 'pendiente',
  enviado_en TIMESTAMP NULL,
  leido_en TIMESTAMP NULL,
  asignacion_id INTEGER NULL REFERENCES asignaciones(id) ON DELETE SET NULL ON UPDATE CASCADE, -- Si la notif está vinculada a una asignación
  metadatos JSONB NULL, -- Datos adicionales (deeplink, etc)
  institucion_id INTEGER NULL, -- Columna desnormalizada para filtrar notificaciones por tenant
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_notificaciones_destinatario ON notificaciones(destinatario_id);
CREATE INDEX idx_notificaciones_asignacion ON notificaciones(asignacion_id);
CREATE INDEX idx_notificaciones_estado ON notificaciones(estado);
CREATE INDEX idx_notificaciones_tipo ON notificaciones(tipo);
CREATE INDEX idx_notificaciones_creado ON notificaciones(creado_en DESC);
-- Índices compuestos para optimizar consultas multitenancy
CREATE INDEX idx_notificaciones_institucion ON notificaciones(institucion_id, creado_en DESC);

COMMENT ON TABLE notificaciones IS 'Notificaciones enviadas a usuarios';
COMMENT ON COLUMN notificaciones.destinatario_id IS 'usuario_id que recibe la notificación';
COMMENT ON COLUMN notificaciones.asignacion_id IS 'Si la notif está vinculada a una asignación';
COMMENT ON COLUMN notificaciones.metadatos IS 'Datos adicionales (deeplink, etc)';

-- =====================================================
-- TABLA: auditoria (log de acciones importantes)
-- =====================================================

CREATE TABLE auditoria (
  id SERIAL PRIMARY KEY,
  usuario_id INTEGER NULL REFERENCES usuarios(id) ON DELETE SET NULL ON UPDATE CASCADE, -- Puede ser NULL si es acción del sistema
  accion accion_auditoria_enum NOT NULL,
  entidad VARCHAR(100) NOT NULL, -- Nombre de la tabla afectada
  entidad_id INTEGER NOT NULL, -- ID del registro afectado
  cambios_json JSONB NULL, -- Diff de campos modificados (antes/después)
  direccion_ip VARCHAR(50) NULL,
  agente_usuario VARCHAR(255) NULL,
  institucion_id INTEGER NULL, -- Columna desnormalizada para auditoría por tenant
  creado_en TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_auditoria_usuario ON auditoria(usuario_id);
CREATE INDEX idx_auditoria_entidad ON auditoria(entidad, entidad_id);
CREATE INDEX idx_auditoria_accion ON auditoria(accion);
CREATE INDEX idx_auditoria_creado ON auditoria(creado_en DESC);
-- Índices compuestos para optimizar consultas multitenancy
CREATE INDEX idx_auditoria_institucion ON auditoria(institucion_id, creado_en DESC);

COMMENT ON TABLE auditoria IS 'Auditoría de acciones del sistema';
COMMENT ON COLUMN auditoria.usuario_id IS 'Puede ser NULL si es acción del sistema';
COMMENT ON COLUMN auditoria.entidad IS 'Nombre de la tabla afectada';
COMMENT ON COLUMN auditoria.entidad_id IS 'ID del registro afectado';
COMMENT ON COLUMN auditoria.cambios_json IS 'Diff de campos modificados (antes/después)';

-- =====================================================
-- FUNCIÓN PARA ACTUALIZAR actualizado_en AUTOMÁTICAMENTE
-- =====================================================

CREATE OR REPLACE FUNCTION actualizar_timestamp_actualizacion()
RETURNS TRIGGER AS $$
BEGIN
  NEW.actualizado_en = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar trigger a todas las tablas con actualizado_en
CREATE TRIGGER trg_usuarios_actualizado BEFORE UPDATE ON usuarios FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_instituciones_actualizado BEFORE UPDATE ON instituciones FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_cursos_actualizado BEFORE UPDATE ON cursos FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_acudientes_actualizado BEFORE UPDATE ON acudientes FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_estudiantes_actualizado BEFORE UPDATE ON estudiantes FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_docentes_actualizado BEFORE UPDATE ON docentes FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_banco_tareas_actualizado BEFORE UPDATE ON banco_tareas FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_periodos_actualizado BEFORE UPDATE ON periodos FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_asignaciones_actualizado BEFORE UPDATE ON asignaciones FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_entregas_actualizado BEFORE UPDATE ON entregas FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();
CREATE TRIGGER trg_calificaciones_actualizado BEFORE UPDATE ON calificaciones FOR EACH ROW EXECUTE FUNCTION actualizar_timestamp_actualizacion();

-- =====================================================
-- TRIGGERS PARA AUDITORÍA AUTOMÁTICA
-- =====================================================

-- Función para auditar creación de usuarios
CREATE OR REPLACE FUNCTION trg_usuarios_after_insert_fn()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO auditoria (usuario_id, accion, entidad, entidad_id, cambios_json)
  VALUES (NULL, 'create', 'usuarios', NEW.id, jsonb_build_object('correo', NEW.correo, 'rol', NEW.rol));
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_usuarios_after_insert
AFTER INSERT ON usuarios
FOR EACH ROW EXECUTE FUNCTION trg_usuarios_after_insert_fn();

-- Función para auditar actualización de usuarios
CREATE OR REPLACE FUNCTION trg_usuarios_after_update_fn()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.correo IS DISTINCT FROM NEW.correo OR OLD.rol IS DISTINCT FROM NEW.rol OR OLD.esta_activo IS DISTINCT FROM NEW.esta_activo THEN
    INSERT INTO auditoria (usuario_id, accion, entidad, entidad_id, cambios_json)
    VALUES (NEW.id, 'update', 'usuarios', NEW.id,
      jsonb_build_object(
        'antes', jsonb_build_object('correo', OLD.correo, 'rol', OLD.rol, 'esta_activo', OLD.esta_activo),
        'despues', jsonb_build_object('correo', NEW.correo, 'rol', NEW.rol, 'esta_activo', NEW.esta_activo)
      )
    );
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_usuarios_after_update
AFTER UPDATE ON usuarios
FOR EACH ROW EXECUTE FUNCTION trg_usuarios_after_update_fn();

-- Función para auditar eliminación lógica de usuarios
CREATE OR REPLACE FUNCTION trg_usuarios_eliminacion_suave_fn()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.eliminado_en IS NULL AND NEW.eliminado_en IS NOT NULL THEN
    INSERT INTO auditoria (usuario_id, accion, entidad, entidad_id, cambios_json, creado_en)
    VALUES (NEW.id, 'delete', 'usuarios', NEW.id, jsonb_build_object('correo', OLD.correo), CURRENT_TIMESTAMP);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_usuarios_eliminacion_suave
BEFORE UPDATE ON usuarios
FOR EACH ROW EXECUTE FUNCTION trg_usuarios_eliminacion_suave_fn();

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
  ROUND((COUNT(DISTINCT e.id)::NUMERIC / NULLIF(COUNT(DISTINCT est.id), 0)) * 100, 2) AS porcentaje_entregado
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
-- TRIGGERS Y FUNCIONES PARA VALIDACIÓN MULTITENANCY
-- =====================================================

-- Función para validar consistencia de tenant entre docentes y cursos
CREATE OR REPLACE FUNCTION validar_consistencia_tenant()
RETURNS TRIGGER AS $$
DECLARE
  curso_institucion INTEGER;
  docente_institucion INTEGER;
BEGIN
  -- Validar para inserciones en docente_curso
  IF TG_TABLE_NAME = 'docente_curso' THEN
    SELECT institucion_id INTO docente_institucion FROM docentes WHERE id = NEW.docente_id;
    SELECT institucion_id INTO curso_institucion FROM cursos WHERE id = NEW.curso_id;
    IF docente_institucion IS NULL OR curso_institucion IS NULL OR docente_institucion <> curso_institucion THEN
      RAISE EXCEPTION 'Error de multitenancy: docente.institucion_id (%) <> curso.institucion_id (%)', 
                      docente_institucion, curso_institucion;
    END IF;
    RETURN NEW;
  END IF;

  -- Validar para inserciones en asignaciones
  IF TG_TABLE_NAME = 'asignaciones' THEN
    SELECT institucion_id INTO curso_institucion FROM cursos WHERE id = NEW.curso_id;
    SELECT institucion_id INTO docente_institucion FROM docentes WHERE id = NEW.docente_id;
    IF docente_institucion IS NULL OR curso_institucion IS NULL OR docente_institucion <> curso_institucion THEN
      RAISE EXCEPTION 'Error de multitenancy en asignaciones: docente.institucion_id (%) <> curso.institucion_id (%)', 
                      docente_institucion, curso_institucion;
    END IF;
    -- Rellenar automáticamente la columna institucion_id desnormalizada
    NEW.institucion_id = curso_institucion;
    RETURN NEW;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar triggers de validación multitenancy
CREATE TRIGGER trg_validar_tenant_docente_curso
BEFORE INSERT OR UPDATE ON docente_curso
FOR EACH ROW EXECUTE FUNCTION validar_consistencia_tenant();

CREATE TRIGGER trg_validar_tenant_asignaciones
BEFORE INSERT OR UPDATE ON asignaciones
FOR EACH ROW EXECUTE FUNCTION validar_consistencia_tenant();

-- =====================================================
-- TRIGGERS PARA DESNORMALIZAR INSTITUCIÓN EN TABLAS DE ALTO VOLUMEN
-- =====================================================

-- Función para rellenar automáticamente institucion_id en entregas
CREATE OR REPLACE FUNCTION rellenar_institucion_entregas()
RETURNS TRIGGER AS $$
DECLARE
  institucion INTEGER;
BEGIN
  -- Obtener institucion_id a través de estudiante -> curso -> institucion
  SELECT c.institucion_id INTO institucion
  FROM cursos c
  INNER JOIN estudiantes e ON e.curso_id = c.id
  WHERE e.id = NEW.estudiante_id;
  
  NEW.institucion_id = institucion;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Función para rellenar automáticamente institucion_id en calificaciones
CREATE OR REPLACE FUNCTION rellenar_institucion_calificaciones()
RETURNS TRIGGER AS $$
DECLARE
  institucion INTEGER;
BEGIN
  -- Obtener institucion_id a través de estudiante -> curso -> institucion
  SELECT c.institucion_id INTO institucion
  FROM cursos c
  INNER JOIN estudiantes e ON e.curso_id = c.id
  WHERE e.id = NEW.estudiante_id;
  
  NEW.institucion_id = institucion;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Función para rellenar automáticamente institucion_id en notificaciones
CREATE OR REPLACE FUNCTION rellenar_institucion_notificaciones()
RETURNS TRIGGER AS $$
DECLARE
  institucion INTEGER;
BEGIN
  -- Si la notificación está vinculada a una asignación, obtener la institución
  IF NEW.asignacion_id IS NOT NULL THEN
    SELECT c.institucion_id INTO institucion
    FROM asignaciones a
    INNER JOIN cursos c ON a.curso_id = c.id
    WHERE a.id = NEW.asignacion_id;
    
    NEW.institucion_id = institucion;
  END IF;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar triggers para desnormalización automática
CREATE TRIGGER trg_rellenar_institucion_entregas
BEFORE INSERT OR UPDATE ON entregas
FOR EACH ROW EXECUTE FUNCTION rellenar_institucion_entregas();

CREATE TRIGGER trg_rellenar_institucion_calificaciones
BEFORE INSERT OR UPDATE ON calificaciones
FOR EACH ROW EXECUTE FUNCTION rellenar_institucion_calificaciones();

CREATE TRIGGER trg_rellenar_institucion_notificaciones
BEFORE INSERT OR UPDATE ON notificaciones
FOR EACH ROW EXECUTE FUNCTION rellenar_institucion_notificaciones();

-- =====================================================
-- ÍNDICES COMPUESTOS ADICIONALES PARA MULTITENANCY
-- =====================================================

-- Índices compuestos específicos para mejorar rendimiento en consultas por tenant
CREATE INDEX IF NOT EXISTS idx_cursos_tenant_compuesto ON cursos(institucion_id, grado_id);
CREATE INDEX IF NOT EXISTS idx_estudiantes_curso_eliminado ON estudiantes(curso_id, eliminado_en);
CREATE INDEX IF NOT EXISTS idx_docentes_tenant_rol ON docentes(institucion_id, rol);

-- =====================================================
-- COMENTARIOS FINALES Y DOCUMENTACIÓN
-- =====================================================

COMMENT ON FUNCTION validar_consistencia_tenant() IS 'Valida que docentes y cursos pertenezcan a la misma institución';
COMMENT ON FUNCTION rellenar_institucion_entregas() IS 'Rellena automáticamente institucion_id en entregas para optimizar consultas';
COMMENT ON FUNCTION rellenar_institucion_calificaciones() IS 'Rellena automáticamente institucion_id en calificaciones para optimizar consultas';
COMMENT ON FUNCTION rellenar_institucion_notificaciones() IS 'Rellena automáticamente institucion_id en notificaciones para optimizar consultas';

-- =====================================================
-- FIN DEL SCRIPT
-- =====================================================

-- Verificar tablas creadas
SELECT 'Base de datos catedra_familia (v3.0 Multitenancy) creada exitosamente en PostgreSQL' AS estado;
SELECT COUNT(*) AS total_tablas FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE';
SELECT COUNT(*) AS total_triggers FROM information_schema.triggers WHERE trigger_schema = 'public';
SELECT COUNT(*) AS total_funciones FROM information_schema.routines WHERE routine_schema = 'public' AND routine_type = 'FUNCTION';
