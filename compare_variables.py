import json
import difflib
from itertools import combinations

# Cargar variables por actor
with open('variables_por_actor.json', 'r', encoding='utf-8') as f:
    data = json.load(f)

vars_by_actor = data.get('variables_por_actor', {})
actors = list(vars_by_actor.keys())

# Normalización simple
def normalize(s):
    s = s.lower().strip()
    s = s.replace('  ', ' ')
    return s

# Preparar estructuras normalizadas
norm = {a: [normalize(v) for v in vars_by_actor[a]] for a in actors}
orig = {a: vars_by_actor[a] for a in actors}

# Parámetros
threshold = 0.72  # umbral para considerar 'similar'

results = {}
for a1, a2 in combinations(actors, 2):
    pairs = []
    for i, v1 in enumerate(norm[a1]):
        for j, v2 in enumerate(norm[a2]):
            if not v1 or not v2:
                continue
            # puntuación de similitud
            score = difflib.SequenceMatcher(None, v1, v2).ratio()
            if score >= threshold:
                pairs.append({
                    'actor_1': a1,
                    'actor_2': a2,
                    'index_actor_1': i,
                    'index_actor_2': j,
                    'texto_actor_1': orig[a1][i],
                    'texto_actor_2': orig[a2][j],
                    'score': round(score, 3)
                })
    if pairs:
        key = f"{a1} <-> {a2}"
        results[key] = sorted(pairs, key=lambda x: -x['score'])

# Guardar JSON con coincidencias
with open('variables_coincidencias.json', 'w', encoding='utf-8') as out:
    json.dump({'threshold': threshold, 'matches': results}, out, ensure_ascii=False, indent=2)

# Crear texto listo para Word
lines = []
lines.append('Coincidencias entre variables por actor (umbral = {:.2f})\n'.format(threshold))
if not results:
    lines.append('No se encontraron coincidencias por encima del umbral.\n')
else:
    for pair_key, matches in results.items():
        lines.append('--- {} ---\n'.format(pair_key))
        for m in matches:
            lines.append('- Score: {score} | [{actor1}] "{t1}"  <--->  [{actor2}] "{t2}"'.format(
                score=m['score'], actor1=m['actor_1'], t1=m['texto_actor_1'], actor2=m['actor_2'], t2=m['texto_actor_2']
            ))
        lines.append('')

with open('variables_coincidencias_for_word.txt', 'w', encoding='utf-8') as out:
    out.write('\n'.join(lines))

print('Hecho. Archivos generados: variables_coincidencias.json y variables_coincidencias_for_word.txt')
