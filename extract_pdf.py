import PyPDF2
import sys

pdf_path = r"c:\Users\bryan\Downloads\pdf\oficio 003 SENA FABRICA DE SOFWARD CATEDRA DE FAMILIA.pdf"

try:
    with open(pdf_path, 'rb') as file:
        pdf_reader = PyPDF2.PdfReader(file)
        
        print(f"Número de páginas: {len(pdf_reader.pages)}")
        print("\n" + "="*80)
        print("CONTENIDO DEL PDF:")
        print("="*80 + "\n")
        
        for i, page in enumerate(pdf_reader.pages):
            text = page.extract_text()
            print(f"\n--- Página {i+1} ---\n")
            print(text)
            
except Exception as e:
    print(f"Error al leer el PDF: {e}")
    sys.exit(1)
