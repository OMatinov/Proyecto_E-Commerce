import os
import sys
from docx import Document
from docx.shared import Pt
from docx.enum.text import WD_ALIGN_PARAGRAPH

# --- Paso 1: Leer el archivo fuente ---
doc_in = Document("docs/ERS_EV2_GRWU.docx")

# --- Paso 2: Analizar el código del proyecto (resumido) ---
# Para un análisis real, deberías recorrer carpetas y archivos, aquí solo se simula.
def resumen_codigo():
    resumen = []
    for root, dirs, files in os.walk("."):
        for file in files:
            if file.endswith(".java") or file.endswith(".js") or file.endswith(".jsx") or file.endswith(".py"):
                path = os.path.join(root, file)
                resumen.append(f"{path}")
    return resumen

# --- Paso 3: Crear el nuevo documento adaptado a EV3 ---
doc_out = Document()

# Copiar estilos y estructura básica
for style in doc_in.styles:
    try:
        doc_out.styles.add_style(style.name, style.type)
    except Exception:
        pass  # Algunos estilos ya existen o no se pueden copiar directamente

# Copiar secciones, títulos y tablas
for element in doc_in.element.body:
    doc_out.element.body.append(element)

# Agregar resumen del código actual al final (puedes adaptar la ubicación)
doc_out.add_page_break()
doc_out.add_heading("Resumen del Código Actual (EV3)", level=1)
doc_out.add_paragraph("Archivos fuente detectados en el proyecto:")
for linea in resumen_codigo():
    doc_out.add_paragraph(linea, style="List Bullet")

doc_out.add_paragraph("Este documento fue generado automáticamente para la Evaluación 3.", style="Intense Quote")

# --- Paso 4: Guardar el nuevo archivo ---
doc_out.save("docs/ERS_EV3.docx")

print("Archivo docs/ERS_EV3.docx generado correctamente.")

# --- Paso 5: Eliminar el script temporal ---
os.remove(sys.argv[0])
