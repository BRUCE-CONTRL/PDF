from PyPDF2 import PdfReader

pdf_path = r"c:\Users\bryan\Downloads\pdf\oficio 006 SENA FABRICA DE SOFWARD CATEDRA DE FAMILIA.pdf"
out_path = r"c:\Users\bryan\Downloads\pdf\oficio_006_text.txt"

with open(pdf_path, 'rb') as f:
    reader = PdfReader(f)
    text = "\n\n".join((p.extract_text() or "") for p in reader.pages)

with open(out_path, 'w', encoding='utf-8') as o:
    o.write(text)

print('Extracción completa. Archivo:', out_path)
