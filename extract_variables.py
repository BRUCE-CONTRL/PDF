import re
import json
from PyPDF2 import PdfReader

pdf_path = r"c:\Users\bryan\Downloads\pdf\oficio 003 SENA FABRICA DE SOFWARD CATEDRA DE FAMILIA.pdf"

with open(pdf_path, 'rb') as f:
    reader = PdfReader(f)
    text = "\n\n".join((p.extract_text() or "") for p in reader.pages)

# Heurísticas de secciones -> actor
section_patterns = {
    r"PREGUNTAS PARA DATOS DE LOS DOCENTES Y ADMINISTRADORES": "Docente/Administrador",
    r"PREGUNTAS PARA DOCENTE DE AULA": "Docente de Aula",
    r"PREGUNTAS PARA DATOS DE LOS DOCENTES": "Docente/Administrador",
    r"INFORMACIÓN DE LA MADRE": "Madre",
    r"INFORMACIÓN DEL PADRE": "Padre",
    r"INFORMACIÓN DEL CUIDADOR": "Cuidador",
    r"CONDICIÓN ACADÉMICA|CONDICIÓN ESCOLAR|CONDICIÓN ESCOLAR DEL ESTUDIANTE": "Estudiante",
    r"CIERRE ENCUESTA": "Cierre",
}

# Buscar ubicaciones de encabezados
indices = []
for pat, actor in section_patterns.items():
    m = re.search(pat, text, flags=re.IGNORECASE)
    if m:
        indices.append((m.start(), pat, actor))

# Si no se detectan algunos encabezados, añadimos inicio y fin
indices.append((0, 'START', 'General'))
indices.append((len(text), 'END', 'END'))
indices = sorted(indices, key=lambda x: x[0])

# Build sections slices
sections = []
for i in range(len(indices)-1):
    start = indices[i][0]
    end = indices[i+1][0]
    header = indices[i][1]
    actor = indices[i][2]
    content = text[start:end].strip()
    sections.append({'actor': actor, 'header': header, 'content': content})

# Función para extraer preguntas/variables dentro de un bloque
q_re = re.compile(r"(\d{1,3})\.?\s*-?\s*([A-ZÁÉÍÓÚÑ\w\s\-\(\)\?\,\:\.\/\\]+?)(?:\n|$)", re.IGNORECASE)
# Alternativa: capturar líneas que terminan con 'Respuesta Corta' u opciones listadas en mayúsculas

variables_by_actor = {}

for sec in sections:
    actor = sec['actor']
    content = sec['content']
    vars_list = []
    # Buscar patrones de pregunta numerada
    for m in re.finditer(r"\n(\d{1,3})\.?\s*(.*?)\n", "\n"+content, flags=re.DOTALL):
        num = m.group(1)
        q = m.group(2).strip()
        # limpiar exceso de espacios y cortes
        q = re.sub(r"\s+", " ", q)
        # ignorar líneas muy cortas
        if len(q) > 3:
            vars_list.append({'numero': num, 'pregunta': q})

    # Si no se encontraron con la regex anterior, intentar líneas que contienen 'Respuesta Corta' o 'Respuesta corta'
    if not vars_list:
        lines = [ln.strip() for ln in content.splitlines() if ln.strip()]
        for i, ln in enumerate(lines):
            if re.search(r"Respuesta Corta|Respuesta corta|Si|No|Si\s|No\s|Respuesta Larga|Respuesta larga|Seleccione", ln, flags=re.IGNORECASE):
                # tomar la línea anterior como pregunta si parece una pregunta
                if i>0:
                    prev = re.sub(r"\s+", " ", lines[i-1])
                    if len(prev)>3:
                        vars_list.append({'numero': None, 'pregunta': prev})

    # deduplicate by question text
    seen = set()
    clean_vars = []
    for v in vars_list:
        txt = v['pregunta']
        if txt.lower() not in seen:
            seen.add(txt.lower())
            clean_vars.append(v)

    variables_by_actor[actor] = clean_vars

# Post-process: assign general 'Student characterization' variables from the beginning up to any 'INFORMACIÓN' headers
# Additionally, look for obvious student-related words if sections missed
student_keywords = ["estudiante", "grado", "edad", "curso", "jornada", "apellidos", "nombres", "sexo", "documento", "dirección", "barrio", "telefono", "correo"]
if not variables_by_actor.get('Estudiante'):
    # scan first 6 pages of text for lines that look like questions
    lines = [ln.strip() for ln in text.splitlines() if ln.strip()]
    student_vars = []
    for ln in lines[:400]:
        if re.match(r"^\d{1,3}\.", ln) or any(kw in ln.lower() for kw in student_keywords):
            # ignore headers
            if len(ln)>10:
                student_vars.append({'numero': None, 'pregunta': re.sub(r"\s+", " ", ln)})
    # dedup
    seen = set(); clean = []
    for v in student_vars:
        t = v['pregunta'].lower()
        if t not in seen:
            seen.add(t); clean.append(v)
    variables_by_actor['Estudiante'] = clean

# Now compute coincidencias
# Normalize questions to short keys
def normalize(q):
    q = q.lower()
    q = re.sub(r"[^a-z0-9áéíóúñ ]+", " ", q)
    q = re.sub(r"\s+", " ", q).strip()
    return q

norm_by_actor = {a: set(normalize(v['pregunta']) for v in lst) for a,lst in variables_by_actor.items() for a,lst in [(a,lst)]}

# Compare Docente vs Orientador: if both present, else use Docente/Administrador and Docente de Aula as proxies
comparisons = {}
actor_docente = None
if 'Docente/Administrador' in norm_by_actor:
    actor_docente = 'Docente/Administrador'
elif 'Docente de Aula' in norm_by_actor:
    actor_docente = 'Docente de Aula'

if actor_docente and 'Estudiante' in norm_by_actor:
    coincidencias_docente_estudiante = norm_by_actor[actor_docente].intersection(norm_by_actor['Estudiante'])
    comparisons['Docente_vs_Estudiante'] = list(coincidencias_docente_estudiante)
else:
    comparisons['Docente_vs_Estudiante'] = []

# Also check Docente vs Orientador role if roll list exists (we'll search for 'Docente Orientador' role fields)
# Search text for the role list and create a small role_vars set for roles
role_section = re.search(r"ROLL QUE DESEMPEÑA[\s\S]{0,400}", text, flags=re.IGNORECASE)
role_vars = []
if role_section:
    rs = role_section.group(0)
    # split by lines
    for ln in rs.splitlines():
        ln = ln.strip()
        if ln:
            role_vars.append(ln)

# Prepare output
output = {
    'variables_por_actor': {a: [v['pregunta'] for v in lst] for a,lst in variables_by_actor.items() for a,lst in [(a,lst)]},
    'coincidencias': comparisons,
    'roles_detectados_fragmento': role_vars[:50]
}

# Save JSON
with open('variables_por_actor.json', 'w', encoding='utf-8') as out:
    json.dump(output, out, ensure_ascii=False, indent=2)

print('Hecho. Archivo generado: variables_por_actor.json')
