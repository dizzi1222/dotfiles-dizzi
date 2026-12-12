# -*- coding: utf-8 -*-
"""Generador del deck semanal «Dónde está el dinero esta semana» · edición local RD.

Uso:
    python3 deck_local.py SALIDA.pptx [REV] [FECHA_HDR]

    SALIDA    ruta del .pptx a escribir (obligatoria)
    REV       número de revisión, dos dígitos (por defecto 01)
    FECHA_HDR rótulo de fecha de la cabecera (por defecto 17 DIC 2026)

Los datos del ranking local viven en el cuerpo de este archivo: se reescriben
lámina por lámina en cada revisión. El sistema visual (tokens, helpers, retícula)
es el mismo de la edición global y de la revisión local 03.
"""

import sys

from pptx import Presentation
from pptx.util import Inches, Pt, Emu
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR, MSO_AUTO_SIZE
from pptx.enum.shapes import MSO_SHAPE
from pptx.oxml.ns import qn
from lxml import etree

# ---------------------------------------------------------------- Design tokens
PAPER      = RGBColor(0xF7, 0xF5, 0xF0)
PANEL      = RGBColor(0xEC, 0xE8, 0xDD)
PANEL_2    = RGBColor(0xE3, 0xDE, 0xD1)
INK        = RGBColor(0x12, 0x14, 0x17)
GRAPHITE   = RGBColor(0x3A, 0x40, 0x47)
MUTED      = RGBColor(0x78, 0x7D, 0x84)
RULE       = RGBColor(0xD5, 0xCF, 0xC1)
ACCENT     = RGBColor(0x9A, 0x46, 0x22)
ACCENT_2   = RGBColor(0xC0, 0x69, 0x3F)
GREEN      = RGBColor(0x2C, 0x5B, 0x45)
AMBER      = RGBColor(0x86, 0x66, 0x24)
RED        = RGBColor(0x7C, 0x31, 0x25)
WHITE      = RGBColor(0xFF, 0xFF, 0xFF)

SANS = "Lato"
MONO = "Fira Code"

W, H = 13.333, 7.5
ML = 0.78
CW = W - 2 * ML

prs = Presentation()
prs.slide_width = Inches(W)
prs.slide_height = Inches(H)
BLANK = prs.slide_layouts[6]

TOTAL = 17


# ---------------------------------------------------------------- primitives
def new_slide(bg=PAPER):
    s = prs.slides.add_slide(BLANK)
    f = s.background.fill
    f.solid()
    f.fore_color.rgb = bg
    return s


def textbox(s, x, y, w, h, anchor=MSO_ANCHOR.TOP):
    tb = s.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.auto_size = MSO_AUTO_SIZE.NONE
    tf.margin_left = 0
    tf.margin_right = 0
    tf.margin_top = 0
    tf.margin_bottom = 0
    tf.vertical_anchor = anchor
    return tf


def p(tf, text, size=11.5, color=INK, bold=False, font=SANS, sb=0, sa=0,
      line=1.16, align=None, track=None, italic=False, first=True):
    if first and len(tf.paragraphs) == 1 and not tf.paragraphs[0].runs:
        par = tf.paragraphs[0]
    else:
        par = tf.add_paragraph()
    par.line_spacing = line
    par.space_before = Pt(sb)
    par.space_after = Pt(sa)
    if align is not None:
        par.alignment = align
    r = par.add_run()
    r.text = text
    f = r.font
    f.name = font
    f.size = Pt(size)
    f.bold = bold
    f.italic = italic
    f.color.rgb = color
    if track:
        r._r.get_or_add_rPr().set("spc", str(int(track * 100)))
    return par


def _strip_style(sh):
    """Quita el estilo de tema (sombra heredada) del autoshape."""
    el = sh._element
    style = el.find(qn("p:style"))
    if style is not None:
        el.remove(style)
    spPr = el.spPr
    for e in spPr.findall(qn("a:effectLst")):
        spPr.remove(e)
    etree.SubElement(spPr, qn("a:effectLst"))


def rect(s, x, y, w, h, fill=None, line=None, lw=0.75, shape=MSO_SHAPE.RECTANGLE):
    sh = s.shapes.add_shape(shape, Inches(x), Inches(y), Inches(w), Inches(h))
    _strip_style(sh)
    sh.shadow.inherit = False
    if fill is None:
        sh.fill.background()
    else:
        sh.fill.solid()
        sh.fill.fore_color.rgb = fill
    if line is None:
        sh.line.fill.background()
    else:
        sh.line.color.rgb = line
        sh.line.width = Pt(lw)
    sh.text_frame.word_wrap = True
    return sh


def hline(s, x, y, w, color=RULE, pt=0.75):
    return rect(s, x, y, w, max(pt / 72.0, 0.006), fill=color)


def vline(s, x, y, h, color=RULE, pt=0.75):
    return rect(s, x, y, max(pt / 72.0, 0.006), h, fill=color)


def header(s, section, idx):
    tf = textbox(s, ML, 0.42, CW, 0.24)
    p(tf, section.upper(), size=8.2, color=MUTED, bold=True, track=2.4)
    tf2 = textbox(s, ML + CW - 3.2, 0.42, 3.2, 0.24)
    p(tf2, f"DECISIÓN · {FECHA_HDR}", size=8.2, color=MUTED, bold=True,
      track=2.4, align=PP_ALIGN.RIGHT)
    hline(s, ML, 0.74, CW, RULE, 1)
    vline(s, ML, 0.74, 0.16, ACCENT, 2)


def footer(s, n):
    tf = textbox(s, ML, 7.05, CW - 1.4, 0.2)
    p(tf, "Evaluación de oportunidades de ingreso rápido  ·  Diego Samuel Härdi Santana  ·  uso interno",
      size=7.4, color=MUTED, track=0.4)
    tf2 = textbox(s, ML + CW - 1.4, 7.05, 1.4, 0.2)
    p(tf2, f"{n:02d} / {TOTAL}", size=7.4, color=MUTED, font=MONO, align=PP_ALIGN.RIGHT)


def title_block(s, kicker, title, dek=None):
    if kicker:
        tf = textbox(s, ML, 0.95, CW, 0.22)
        p(tf, kicker.upper(), size=8.6, color=ACCENT, bold=True, track=2.2)
    tf = textbox(s, ML, 1.18 if kicker else 0.95, CW, 0.55)
    p(tf, title, size=25, color=INK, bold=True, line=1.06)
    if dek:
        tf = textbox(s, ML, 1.79, CW - 1.2, 0.5)
        p(tf, dek, size=11.5, color=GRAPHITE, line=1.35)
        return 2.42
    return 1.98


# ---------------------------------------------------------------- tables
def _ln(tag, color, w):
    ln = etree.Element(qn(tag), w=str(int(w * 12700)), cap="flat", cmpd="sng", algn="ctr")
    sf = etree.SubElement(ln, qn("a:solidFill"))
    etree.SubElement(sf, qn("a:srgbClr"), val=f"{color}")
    return ln


def cell_borders(cell, edges):
    """edges: dict like {'B': (RULE, 0.75)} — rebuilds the four ln elements."""
    tcPr = cell._tc.get_or_add_tcPr()
    for tag in ("a:lnL", "a:lnR", "a:lnT", "a:lnB"):
        for e in tcPr.findall(qn(tag)):
            tcPr.remove(e)
    pos = 0
    for tag in ("a:lnL", "a:lnR", "a:lnT", "a:lnB"):
        edge = tag[2]
        if edge in edges:
            color, wt = edges[edge]
            tcPr.insert(pos, _ln(tag, color, wt))
            pos += 1


def make_table(s, x, y, w, col_w, rows, header_fill=INK, header_color=PAPER,
               row_h=0.30, head_h=0.34, size=9, head_size=7.6):
    nrows, ncols = len(rows), len(rows[0])
    gf = s.shapes.add_table(nrows, ncols, Inches(x), Inches(y), Inches(w),
                            Inches(head_h + row_h * (nrows - 1)))
    tbl = gf.table
    tbl.first_row = True
    tbl.horz_banding = False
    for i, cw in enumerate(col_w):
        tbl.columns[i].width = Inches(cw)
    for r in range(nrows):
        tbl.rows[r].height = Inches(head_h if r == 0 else row_h)
    for r, row in enumerate(rows):
        for c, val in enumerate(row):
            cell = tbl.cell(r, c)
            cell.margin_left = Inches(0.09)
            cell.margin_right = Inches(0.07)
            cell.margin_top = Inches(0.05)
            cell.margin_bottom = Inches(0.04)
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            cell.fill.solid()
            if r == 0:
                cell.fill.fore_color.rgb = header_fill
            else:
                cell.fill.fore_color.rgb = PAPER if r % 2 else PANEL
            cell_borders(cell, {"B": (RULE, 0.75), "T": (RULE, 0.75)})
            tf = cell.text_frame
            tf.word_wrap = True
            if isinstance(val, tuple):
                txt, color, bold = val
            else:
                txt, color, bold = val, (header_color if r == 0 else INK), False
            p(tf, txt, size=head_size if r == 0 else size,
              color=color, bold=bold or r == 0, line=1.05,
              track=1.2 if r == 0 else None)
    return tbl


# ---------------------------------------------------------------- overrides
OUT = sys.argv[1] if len(sys.argv) > 1 else "deck_local.pptx"
REV = (sys.argv[2] if len(sys.argv) > 2 else "01").zfill(2)
FECHA_HDR = sys.argv[3] if len(sys.argv) > 3 else "17 DIC 2026"
TOTAL = 20


def stat(s, x, y, w, val, lab, col, h=1.06, sub=None):
    """Tarjeta de cifra: valor grande, etiqueta, filete de acento."""
    rect(s, x, y, w, h, fill=PAPER, line=RULE)
    vline(s, x, y, h, col, 3)
    tf = textbox(s, x + 0.24, y + 0.16, w - 0.42, 0.44)
    p(tf, val, size=23, color=col, bold=True, line=1.0)
    tf = textbox(s, x + 0.24, y + 0.66, w - 0.42, 0.26)
    p(tf, lab, size=8.4, color=MUTED, track=0.6)
    if sub:
        tf = textbox(s, x + 0.24, y + 0.86, w - 0.42, 0.22)
        p(tf, sub, size=7.6, color=MUTED, italic=True)


def note(s, text, y=6.68, color=MUTED, size=8.4):
    tf = textbox(s, ML, y, CW, 0.28)
    p(tf, text, size=size, color=color, italic=True, line=1.25)


# ================================================================ 01 Portada
s = new_slide(INK)
rect(s, 0, 0, 0.16, H, fill=ACCENT)

tf = textbox(s, ML, 0.75, CW, 0.3)
p(tf, f"DOCUMENTO DE DECISIÓN  ·  REVISIÓN {REV}  ·  RANKING LOCAL RD", size=8.6,
  color=ACCENT_2, bold=True, track=3)

tf = textbox(s, ML, 1.5, 10.4, 2.3)
p(tf, "Dónde está el", size=44, color=PAPER, bold=True, line=0.96)
p(tf, "dinero esta semana", size=44, color=PAPER, bold=True, line=0.96)

hline(s, ML, 3.42, 2.2, ACCENT, 2.5)

tf = textbox(s, ML, 3.72, 8.9, 1.2)
p(tf, "Un cliente local paga un anticipo del 50 % antes de que ninguna plataforma libere un centavo. Diez vías locales ordenadas por los días que tardan en convertirse en dinero.",
  size=13.5, color=RGBColor(0xC9, 0xC6, 0xBC), line=1.42)

meta = [
    ("Preparado para", "Diego Samuel Härdi Santana"),
    ("Meta de la semana", "20 USD netos en UGLYCASH antes del 20/12/2026, 23:59 UTC"),
    ("Base de datos", "280 prospectos · 192 Jarabacoa / 88 Santiago · 251 WhatsApp"),
]
y = 5.24
for k, v in meta:
    tf = textbox(s, ML, y, 1.9, 0.24)
    p(tf, k.upper(), size=7.6, color=MUTED, bold=True, track=1.8)
    tf = textbox(s, ML + 2.05, y - 0.02, 9.4, 0.26)
    p(tf, v, size=10.5, color=PAPER, line=1.2)
    y += 0.4

tf = textbox(s, ML, 6.82, 8.6, 0.24)
p(tf, "Sustituye la revisión 03 del 11 de diciembre. Corrige la base a 280 prospectos, reabre el plazo al 20 de diciembre y separa el paralelo remoto.",
  size=8.2, color=MUTED)
tf = textbox(s, ML + CW - 1.6, 6.82, 1.6, 0.24)
p(tf, f"REV. {REV}", size=8.2, color=MUTED, bold=True, track=2, align=PP_ALIGN.RIGHT)


# ================================================================ 02 Resumen
s = new_slide()
header(s, "Resumen ejecutivo", 2)
footer(s, 2)

tf = textbox(s, ML, 1.02, 11.0, 1.2)
p(tf, "Ninguna plataforma paga esta semana. Un cliente local puede pagar esta tarde.",
  size=21, color=INK, bold=True, line=1.18)

stat(s, ML, 2.12, 3.72, "0", "plataformas con pago en 0–24 h", INK)
stat(s, ML + 4.03, 2.12, 3.72, "RD$ 7.500", "anticipo del 50 % de un proyecto simple", GREEN)
stat(s, ML + 8.06, 2.12, 3.71, "280", "negocios locales prospectados", GREEN)

tf = textbox(s, ML, 3.5, 7.35, 2.9)
p(tf, "El primer pago no depende de una plataforma.", size=12.5, color=INK, bold=True)
p(tf, "Los 280 prospectos salen del barrido del 30 de noviembre: 192 en Jarabacoa y 88 en Santiago. 224 no enlazan web, 45 solo redes y 11 una web gratis o de terceros; 251 tienen WhatsApp activo.",
  size=11, color=GRAPHITE, line=1.42, sa=7)
p(tf, "El paralelo remoto no entra a la tabla local.", size=12.5, color=INK, bold=True)
p(tf, "Freelancer, Workana y los bounties se leen como referencia en las láminas 13 y 14: sus plazos van de 13 a 45 días y no compiten con un anticipo de 0–1 día.",
  size=11, color=GRAPHITE, line=1.42, sa=7)
p(tf, "El plazo vuelve a estar abierto: 20 de diciembre, 23:59 UTC.", size=12.5, color=INK, bold=True)
p(tf, "Se corrige la base de 279 a 280 prospectos y se conserva el sistema visual de la revisión 03.",
  size=11, color=GRAPHITE, line=1.42)

rect(s, ML + 7.72, 3.5, 4.06, 2.86, fill=INK)
tf = textbox(s, ML + 8.0, 3.68, 3.5, 0.24)
p(tf, "VEREDICTO", size=7.8, color=ACCENT_2, bold=True, track=2.4)
tf = textbox(s, ML + 8.0, 4.0, 3.5, 0.9)
p(tf, "Salir a vender hoy", size=17, color=PAPER, bold=True, line=1.1)
tf = textbox(s, ML + 8.0, 4.7, 3.5, 1.5)
p(tf, "Diez mensajes y tres visitas antes de las seis de la tarde. Si un negocio acepta el anticipo del 50 %, el pago de Claude se resuelve esta noche.",
  size=9.8, color=RGBColor(0xC5, 0xC1, 0xB7), line=1.4)


# ================================================================ 03 Corrección
s = new_slide()
header(s, "Corrección", 3)
footer(s, 3)
title_block(s, "Lo que cambió desde la revisión 03",
            "Un conteo corregido, un plazo vencido y un perímetro más estrecho",
            "La revisión 03 ordenó la prospección local con la meta al 12 de diciembre. Hoy tres supuestos se reajustan y el paralelo remoto sale de la tabla principal.")

rect(s, ML, 2.44, 3.62, 1.78, fill=PAPER, line=RULE)
vline(s, ML, 2.44, 1.78, AMBER, 3)
tf = textbox(s, ML + 0.24, 2.58, 3.18, 1.58)
p(tf, "REVISIÓN 03  ·  LA BASE", size=7.4, color=ACCENT, bold=True, track=1.8, sa=5)
p(tf, "Eran 279 prospectos; hoy son 280.", size=11.8, color=INK, bold=True, line=1.2, sa=4)
p(tf, "El barrido del 30 de noviembre cierra en 280: 192 Jarabacoa y 88 Santiago, 251 con WhatsApp. Se corrige el conteo de la revisión anterior.",
  size=9.4, color=GRAPHITE, line=1.34)

rect(s, ML + 3.86, 2.44, 3.85, 1.78, fill=PAPER, line=RULE)
vline(s, ML + 3.86, 2.44, 1.78, RED, 3)
tf = textbox(s, ML + 4.1, 2.58, 3.4, 1.58)
p(tf, "REVISIÓN 03  ·  EL PLAZO", size=7.4, color=ACCENT, bold=True, track=1.8, sa=5)
p(tf, "La meta estaba vencida.", size=11.8, color=INK, bold=True, line=1.2, sa=4)
p(tf, "El corte del 12/12/2026, 03:20 UTC ya pasó. Se reabre al 20/12/2026, 23:59 UTC sin tocar el criterio de orden.",
  size=9.4, color=GRAPHITE, line=1.34)

rect(s, ML + 7.85, 2.44, 3.92, 1.78, fill=PAPER, line=RULE)
vline(s, ML + 7.85, 2.44, 1.78, AMBER, 3)
tf = textbox(s, ML + 8.09, 2.58, 3.46, 1.58)
p(tf, "REVISIÓN 03  ·  EL PERÍMETRO", size=7.4, color=ACCENT, bold=True, track=1.8, sa=5)
p(tf, "El paralelo remoto sale de la tabla.", size=11.8, color=INK, bold=True, line=1.2, sa=4)
p(tf, "Freelancer, Workana y bounties dejan de mezclarse con los anticipos locales: quedan como una sola fila de referencia en la lámina 14.",
  size=9.4, color=GRAPHITE, line=1.34)

tf = textbox(s, ML, 4.44, 5.75, 0.24)
p(tf, "OFERTAS Y FUENTES QUE QUEDAN FUERA DEL RANKING", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML, 4.78, 5.75, 1.6)
out = ["Opire: cerrado desde el 31/05/2026; no vuelve al conteo.",
       "Upwork: connects de pago; incumple la regla de cero gasto previo.",
       "Fiverr y bounties: solo referencia remota, nunca fila local.",
       "Parapente Ecoturismo: solo si confirma seguros y permisos."]
for i, g in enumerate(out):
    p(tf, "—   " + g, size=9.6, color=GRAPHITE, line=1.28, sa=4, first=(i == 0))

tf = textbox(s, ML + 5.95, 4.44, 5.8, 0.24)
p(tf, "CRITERIO QUE SE ABANDONA", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML + 5.95, 4.78, 5.8, 1.6)
gone = ["Medir el canal local con la misma tabla que el paralelo remoto.",
        "Leer «sin web» como «no tiene web en ningún lado».",
        "Reutilizar la meta vencida de la revisión anterior.",
        "Dar por firmados los precios de mercado de agencias."]
for i, g in enumerate(gone):
    p(tf, "—   " + g, size=9.6, color=GRAPHITE, line=1.28, sa=4, first=(i == 0))

note(s, "Se conserva el método de dos métricas separadas, la base de prospectos del 30 de noviembre y el sistema visual de las revisiones anteriores.",
     y=6.42)


# ================================================================ 04 Método
s = new_slide()
header(s, "Metodología", 4)
footer(s, 4)
y0 = title_block(s, "Cómo se ordena",
                 "Un solo criterio de orden: los días hasta el anticipo",
                 "Primero se descarta lo que no está en la lista; después se ordena por fecha de cobro y se desempata por estacionalidad y facilidad de cierre.")

rect(s, ML, 2.5, 3.62, 1.4, fill=PAPER, line=RULE)
tf = textbox(s, ML + 0.22, 2.64, 3.2, 1.5)
p(tf, "PASO 1 · EXISTE", size=7.2, color=ACCENT, bold=True, track=1.8, sa=4)
p(tf, "¿La ficha no enlaza web?", size=11.4, color=INK, bold=True, sa=3)
p(tf, "Google Maps, 30 nov: 280 prospectos; 224 sin web, 45 solo redes y 11 web gratis o de terceros. Es sí o no.",
  size=9.2, color=GRAPHITE, line=1.3)

rect(s, ML + 3.94, 2.5, 3.62, 1.4, fill=PAPER, line=RULE)
tf = textbox(s, ML + 4.16, 2.64, 3.2, 1.5)
p(tf, "PASO 2 · CUÁNDO", size=7.2, color=ACCENT, bold=True, track=1.8, sa=4)
p(tf, "¿Cuántos días hasta el anticipo?", size=11.4, color=INK, bold=True, sa=3)
p(tf, "Del «sí» al 50 % en cuenta o en efectivo. El resto contra entrega; los recurrentes cobran al mes.",
  size=9.2, color=GRAPHITE, line=1.3)

rect(s, ML + 7.88, 2.5, 3.89, 1.4, fill=PAPER, line=RULE)
tf = textbox(s, ML + 8.1, 2.64, 3.45, 1.5)
p(tf, "PASO 3 · A QUÉ COSTE", size=7.2, color=ACCENT, bold=True, track=1.8, sa=4)
p(tf, "¿Qué se paga por entrar?", size=11.4, color=INK, bold=True, sa=3)
p(tf, "Nada: sin comisión de plataforma, sin KYC, sin escrow ni retiro mínimo. Dominio y hosting a nombre del cliente.",
  size=9.2, color=GRAPHITE, line=1.3)

tf = textbox(s, ML, 4.2, 5.7, 0.24)
p(tf, "DOS COLUMNAS QUE NO SE PUEDEN MEZCLAR", size=7.8, color=ACCENT, bold=True, track=2)

rows = [("Concepto", "Qué mide", "Dónde se lee"),
        ("Días a la aprobación", "Cuando el negocio acepta la propuesta", "Conversación y visita"),
        ("Días al dinero", "Cuando el anticipo está en banco o en mano", "Condición de pago"),
        ("Fricción", "KYC, mínimo, comisión, depósito", "Ninguna en local")]
make_table(s, ML, 4.52, 5.7, [1.9, 2.5, 1.3], rows, row_h=0.4, head_h=0.3,
           size=8.4, head_size=7.2)

XR = ML + 6.15
vline(s, XR - 0.42, 4.16, 2.1, RULE, 0.75)
tf = textbox(s, XR, 4.2, 5.3, 0.24)
p(tf, "LO QUE SE ELIMINÓ", size=7.8, color=ACCENT, bold=True, track=2)
gone = ["El «85 % de confianza real» que la 02 presentó como probabilidad",
        "Los pesos de 25 % sin ninguna serie de datos detrás",
        "Mezclar un pago remoto de 13 días con un anticipo local de un día",
        "Los canales que piden comprar connects, bids o hosting adelantado"]
tf = textbox(s, XR, 4.54, 5.2, 1.6)
for i, g in enumerate(gone):
    p(tf, "—   " + g, size=9.6, color=GRAPHITE, line=1.28, sa=4, first=(i == 0))

note(s, "Milestone: cada tanda de diez contactos y cada anticipo cobrado se registran como unidad de entrega verificable, con fecha y criterio de aceptación.",
     y=6.5)


# ================================================================ 05 Panorama
s = new_slide()
header(s, "Panorama", 5)
footer(s, 5)
y0 = title_block(s, "Días hasta el primer pago",
                 "Un solo plazo paga esta semana: el anticipo local",
                 "Cada barra es el plazo típico entre el «sí» y el dinero disponible. Escala en días: el extremo derecho queda fuera del plazo de esta semana.")

AX_X0, AX_X1 = ML + 3.35, ML + 9.55
DAYS_MAX = 45


def dpos(d):
    return AX_X0 + (AX_X1 - AX_X0) * (min(d, DAYS_MAX) / float(DAYS_MAX))


barras = [("Cliente local · anticipo", 0, 1, GREEN, "0–1 día", True),
          ("Resto contra entrega", 7, 20, AMBER, "7–20 d", False),
          ("Escáner y expedientes", 7, 15, AMBER, "7–15 d", False),
          ("e-CF recurrente", 15, 30, RED, "15–30 d", False),
          ("Mantenimiento mensual", 15, 30, RED, "15–30 d", False),
          ("Catálogo Fiverr (activo)", 21, 28, RED, "21–28 d", False)]

Y0 = 2.72
RH = 0.44

for d in (0, 7, 14, 21, 30, 45):
    x = dpos(d)
    vline(s, x, Y0 - 0.02, RH * len(barras), RULE, 0.5)
    tf = textbox(s, x - 0.3, Y0 - 0.36, 0.6, 0.22)
    p(tf, "hoy" if d == 0 else f"{d} d", size=7.2, color=MUTED, font=MONO,
      align=PP_ALIGN.CENTER)

for i, (name, d0, d1, col, lab, hi) in enumerate(barras):
    y = Y0 + i * RH
    tf = textbox(s, ML, y - 0.01, AX_X0 - ML - 0.2, 0.24)
    p(tf, name, size=9.2, color=INK, bold=hi, align=PP_ALIGN.RIGHT)
    xa, xb = dpos(d0), dpos(d1)
    rect(s, xa, y + 0.05, max(xb - xa, 0.09), 0.17, fill=col,
         shape=MSO_SHAPE.ROUNDED_RECTANGLE if hi else MSO_SHAPE.RECTANGLE)
    tf = textbox(s, xb + 0.16, y + 0.02, 1.0, 0.22)
    p(tf, lab, size=8, color=col, font=MONO)

hline(s, ML, Y0 + RH * len(barras) - 0.01, CW, RULE, 0.75)

rect(s, ML, 5.5, 5.66, 0.68, fill=PANEL)
tf = textbox(s, ML + 0.2, 5.62, 5.3, 0.5)
p(tf, "Fuera del gráfico: el paralelo remoto (Freelancer 14–21 d, Workana 30–45 d, bounties 13–34 d) se lee solo como referencia en las láminas 13 y 14.",
  size=8.6, color=GRAPHITE, line=1.25)

tf = textbox(s, ML + 5.94, 5.52, 5.83, 0.7)
p(tf, "La barra verde es la única que no depende de una plataforma: sin escrow, ni KYC, ni mínimo de retiro. Paga el 50 % al aceptar y el resto contra entrega.",
  size=9.4, color=INK, bold=True, line=1.3)

note(s, "Fuente: barrido de prospectos del 30 de noviembre de 2026 y precios de agencias dominicanas 2026. Los plazos de servicios recurrentes corresponden al ciclo de cobro mensual.",
     y=6.48)


# ================================================================ 06 Ranking 1/2
s = new_slide()
header(s, "Ranking local · 1 de 2", 6)
footer(s, 6)
title_block(s, "Las cinco primeras",
            "Las cinco primeras: las que pueden pagar en el día",
            "Todas cobran el 50 % al aceptar; se ordenan por aprobación, estacionalidad y facilidad de cierre.")

rows = [
    ("#", "Oferta", "Aprobación", "Al dinero", "KYC / retiro", "Competencia", "Veredicto"),
    ("1", "Página ES/EN + reservas · Tanda 1", "0–1 d", "0–1 d", "Ninguno", "Baja", ("HOY", GREEN, True)),
    ("2", "Página sencilla + WhatsApp · Tanda 1", "0–1 d", "0–1 d", "Ninguno", "Baja", ("HOY", GREEN, True)),
    ("3", "Renovación + dominio · webs gratis", "1–3 d", "0–1 d", "Ninguno", "Media", ("ESTA SEMANA", GREEN, True)),
    ("4", "Catálogo con filtros · inmobiliarias", "1–3 d", "0–1 d", "Ninguno", "Baja", ("ESTA SEMANA", GREEN, True)),
    ("5", "Web + agenda · spa y dentistas", "1–3 d", "0–1 d", "Ninguno", "Baja", ("ESTA SEMANA", AMBER, True)),
]
make_table(s, ML, 2.34, CW, [0.42, 3.6, 1.55, 1.35, 1.8, 1.7, 1.35], rows,
           row_h=0.46, head_h=0.32, size=8.8, head_size=7.2)

tf = textbox(s, ML, 5.22, 5.7, 0.24)
p(tf, "POR QUÉ LA PRIMERA ES LA PRIMERA", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML, 5.54, 5.65, 0.9)
p(tf, "No gana por pagar más: gana porque la Tanda 1 ya está en temporada alta y el anticipo del 50 % llega en el día. Los ocho negocios tienen 4,5–5,0★, WhatsApp activo y una ficha de Maps sin web enlazada.",
  size=9.4, color=GRAPHITE, line=1.34)

rect(s, ML + 5.94, 5.1, 5.83, 1.22, fill=PANEL)
tf = textbox(s, ML + 6.16, 5.22, 5.4, 0.98)
p(tf, "REGLA DE FILTRO", size=7.2, color=ACCENT, bold=True, track=1.6, sa=3)
p(tf, "Negocio con ficha de Google Maps sin web enlazada, WhatsApp activo, 4,3★ o más y un paquete de 15 a 60 mil pesos. Todo lo demás espera a la Tanda 3.",
  size=9.2, color=INK, line=1.32)


# ================================================================ 07 Ranking 2/2
s = new_slide()
header(s, "Ranking local · 2 de 2", 7)
footer(s, 7)
title_block(s, "Las cinco que cierran la tabla",
            "Las cinco que esperan por recurrencia o cierre",
            "Ninguna es una oportunidad de hoy, pero cada una tiene su motivo y su temporada.")

rows = [
    ("#", "Oferta", "Aprobación", "Al dinero", "KYC / retiro", "Competencia", "Veredicto"),
    ("6", "Web corporativa · eventos y abogados", "2–5 d", "0–1 d", "Ninguno", "Baja", ("ESTA SEMANA", AMBER, True)),
    ("7", "Reservas a medida · desde RD$145k", "5–10 d", "0–1 d", "Ninguno", "Baja", ("DESPUÉS", AMBER, True)),
    ("8", "Escáner y expedientes · 70 oficinas", "5–10 d", "7–15 d", "Ninguno", "Media", ("ESTE MES", RED, True)),
    ("9", "e-CF recurrente · 103 comercios", "10–20 d", "15–30 d", "Ninguno", "Media", ("MES SIGUIENTE", RED, True)),
    ("10", "Mantenimiento web mensual", "0–1 d", "15–30 d", "Ninguno", "Baja", ("MES SIGUIENTE", RED, True)),
]

make_table(s, ML, 2.34, CW, [0.42, 3.6, 1.55, 1.35, 1.8, 1.7, 1.35], rows,
           row_h=0.46, head_h=0.32, size=8.8, head_size=7.2)

tf = textbox(s, ML, 5.46, 5.6, 0.24)
p(tf, "TRES RAZONES DISTINTAS PARA QUEDAR FUERA DE HOY", size=7.8, color=ACCENT, bold=True, track=2)

reasons = [("Ciclo de cierre", "Web corporativa y reservas a medida piden más conversaciones y un ticket alto."),
           ("Recurrencia", "Escáner, e-CF y mantenimiento cobran después del primer entregable o al mes."),
           ("Fuera del ranking", "El paralelo remoto no compite en esta tabla: se lee como referencia en la lámina 14.")]
x = ML
for k, v in reasons:
    tf = textbox(s, x, 5.78, 3.65, 0.8)
    p(tf, k, size=10, color=INK, bold=True, sa=2)
    p(tf, v, size=8.8, color=GRAPHITE, line=1.28)
    x += 4.02

note(s, "El ranking completo son diez vías locales: cinco en la lámina anterior y estas cinco. Solo las cinco primeras pueden convertirse en anticipo esta semana.",
     y=6.66)


# ================================================================ 08 Detalle 1/3
s = new_slide()
header(s, "Detalle · 1 de 3", 8)
footer(s, 8)
title_block(s, "Puestos 1 y 2 · la Tanda 1",
            "Puestos 1 y 2 · las dos puertas de la Tanda 1",
            "Dos formatos de página que ya tienen ocho negocios en temporada alta, 4,5–5,0★ y WhatsApp activo.")

rect(s, ML, 2.46, 5.78, 1.68, fill=PAPER, line=RULE)
vline(s, ML, 2.46, 1.68, GREEN, 3)
tf = textbox(s, ML + 0.28, 2.6, 5.2, 1.5)
p(tf, "PUESTO 1  ·  PÁGINA ES/EN + RESERVAS", size=7.2, color=GREEN, bold=True, track=1.8, sa=4)
p(tf, "Alojamiento, tours y eventos en temporada alta", size=12.2, color=INK, bold=True, sa=4)
p(tf, "Brey Four Wheel, Villa Rosalía, GGP Jarabacoa Real Estate, Rancho Fernández, Jarabacoa Adventure, Quinta de las Nubes, Yovelis Super Eventos y Aleida Spa.",
  size=9.2, color=GRAPHITE, line=1.3, sa=4)
p(tf, "Página ES/EN 1–3 secciones + galería + reservas por WhatsApp + enlace en Maps · banda RD$35–180k.",
  size=8.4, color=MUTED, italic=True, line=1.26)

rect(s, ML + 5.94, 2.46, 5.83, 1.68, fill=PAPER, line=RULE)
vline(s, ML + 5.94, 2.46, 1.68, GREEN, 3)
tf = textbox(s, ML + 6.22, 2.6, 5.3, 1.5)
p(tf, "PUESTO 2  ·  PÁGINA SENCILLA + WHATSAPP", size=7.2, color=GREEN, bold=True, track=1.8, sa=4)
p(tf, "La entrada barata para el primer sí", size=12.2, color=INK, bold=True, sa=4)
p(tf, "Una sección con fotos, servicios, botón de WhatsApp y dominio propio. Ideal para Brey, Jarabacoa Adventure, Quinta de las Nubes y Aleida Spa.",
  size=9.2, color=GRAPHITE, line=1.3, sa=4)
p(tf, "Banda RD$15–60k · anticipo del 50 % el mismo día (desde RD$7.500).",
  size=8.4, color=MUTED, italic=True, line=1.26)

tf = textbox(s, ML, 4.44, 5.7, 0.24)
p(tf, "NÚMEROS QUE HAY QUE ASUMIR", size=7.8, color=ACCENT, bold=True, track=2)

nums = [("Página sencilla", "RD$15.000–60.000 · una sección, fotos, WhatsApp"),
        ("Sitio profesional", "RD$35.000–180.000 · varias secciones, catálogo, SEO local"),
        ("Reservas a medida", "desde RD$145.000 · agenda, disponibilidad, panel"),
        ("Anticipo", "50 % al aceptar, 50 % al entregar · transferencia o efectivo")]
y = 4.76
for k, v in nums:
    tf = textbox(s, ML, y, 1.85, 0.24)
    p(tf, k.upper(), size=7.2, color=MUTED, bold=True, track=1.4)
    tf = textbox(s, ML + 1.95, y - 0.03, 3.75, 0.3)
    p(tf, v, size=9.2, color=GRAPHITE, line=1.18)
    hline(s, ML, y + 0.34, 5.7, RULE, 0.5)
    y += 0.44

XR = ML + 6.15
vline(s, XR - 0.42, 4.4, 1.9, RULE, 0.75)
tf = textbox(s, XR, 4.44, 5.3, 0.24)
p(tf, "CÓMO SE FILTRA EN CINCO MINUTOS", size=7.8, color=ACCENT, bold=True, track=2)
steps = ["Revisar la ficha de Google Maps: reseñas reales y sin web enlazada.",
         "Confirmar WhatsApp activo y quién decide (dueño, sociedad o socio).",
         "Ofrecer una página de una sección como demostración en el móvil.",
         "Pedir el 50 % por transferencia o efectivo si acepta.",
         "Registrar cada tanda como milestone con fecha y monto."]
tf = textbox(s, XR, 4.76, 5.2, 1.5)
for i, g in enumerate(steps):
    p(tf, "—   " + g, size=9.4, color=GRAPHITE, line=1.28, sa=4, first=(i == 0))


# ================================================================ 09 Detalle 2/3
s = new_slide()
header(s, "Detalle · 2 de 3", 9)
footer(s, 9)
title_block(s, "Puestos 3 y 4 · Tanda 2",
            "Puestos 3 y 4 · renovar lo que ya existe",
            "Dos negocios ya invirtieron en web o en Instagram; el argumento no es el precio, es el dominio propio y el enlace.")

rect(s, ML, 2.46, 5.78, 1.68, fill=PAPER, line=RULE)
vline(s, ML, 2.46, 1.68, AMBER, 3)
tf = textbox(s, ML + 0.28, 2.6, 5.2, 1.5)
p(tf, "PUESTO 3  ·  RENOVACIÓN + DOMINIO PROPIO", size=7.2, color=AMBER, bold=True, track=1.8, sa=4)
p(tf, "Inmobiliaria Jarabacoa y Ramírez Tours", size=12.2, color=INK, bold=True, sa=4)
p(tf, "Inmobiliaria Jarabacoa Real Estate (web gratis en nicepage.io sin enlazar, 5,0★) y Ramírez Tours (ramireztours.com sin enlazar en Maps, anuncios de 2021, 4,7★).",
  size=9.2, color=GRAPHITE, line=1.3, sa=4)
p(tf, "Renovación + dominio propio + enlace en Maps · banda RD$15–60k.",
  size=8.4, color=MUTED, italic=True, line=1.26)

rect(s, ML + 5.94, 2.46, 5.83, 1.68, fill=PAPER, line=RULE)
vline(s, ML + 5.94, 2.46, 1.68, AMBER, 3)
tf = textbox(s, ML + 6.22, 2.6, 5.3, 1.5)
p(tf, "PUESTO 4  ·  CATÁLOGO CON FILTROS", size=7.2, color=AMBER, bold=True, track=1.8, sa=4)
p(tf, "Inmobiliarias que ya invierten en digital", size=12.2, color=INK, bold=True, sa=4)
p(tf, "Inmobiliaria Jarabacoa Real Estate y Bienes Raíces Jarabacoa (5,0★; tres negocios en la Tanda 2; ya invierte en Instagram y portales).",
  size=9.2, color=GRAPHITE, line=1.3, sa=4)
p(tf, "Catálogo ES/EN con filtros por tipo, ciudad y precio + WhatsApp · banda RD$35–180k.",
  size=8.4, color=MUTED, italic=True, line=1.26)

tf = textbox(s, ML, 4.44, 5.7, 0.24)
p(tf, "LO QUE SE VENDE EN CADA UNO", size=7.8, color=ACCENT, bold=True, track=2)

nums = [("Renovación", "Dominio propio + enlace en Maps · RD$15–60k"),
        ("Actualizar web", "Rescatar contenido y anuncios de 2021 · dos rondas"),
        ("Catálogo", "Filtros por tipo, ciudad y precio · ES/EN"),
        ("Banda", "RD$35–180k según nº de propiedades y secciones")]
y = 4.76
for k, v in nums:
    tf = textbox(s, ML, y, 1.85, 0.24)
    p(tf, k.upper(), size=7.2, color=MUTED, bold=True, track=1.4)
    tf = textbox(s, ML + 1.95, y - 0.03, 3.75, 0.3)
    p(tf, v, size=9.2, color=GRAPHITE, line=1.18)
    hline(s, ML, y + 0.34, 5.7, RULE, 0.5)
    y += 0.44

XR = ML + 6.15
vline(s, XR - 0.42, 4.4, 1.9, RULE, 0.75)
tf = textbox(s, XR, 4.44, 5.3, 0.24)
p(tf, "CÓMO SE CIERRA", size=7.8, color=ACCENT, bold=True, track=2)
steps = ["Confirmar quién mantiene la web actual y si hay acceso.",
         "Mostrar la ficha de Maps: la web existe pero no está enlazada.",
         "Ofrecer catálogo con filtros si maneja varias propiedades.",
         "Cerrar reunión en el local y pedir el 50 % al aceptar.",
         "Registrar la tanda como milestone con fecha y monto."]
tf = textbox(s, XR, 4.76, 5.2, 1.5)
for i, g in enumerate(steps):
    p(tf, "—   " + g, size=9.4, color=GRAPHITE, line=1.28, sa=4, first=(i == 0))


# ================================================================ 10 Detalle 3/3
s = new_slide()
header(s, "Detalle · 3 de 3", 10)
footer(s, 10)
title_block(s, "Bloque principal · las tres tandas",
            "Las tres tandas y los servicios recurrentes",
            "Veinte negocios priorizados por temporada y tres servicios que se cobran todos los meses.")

tanda1 = [
    ("Brey Four Wheel Rentals", "Tours 4x4 · Jarabacoa · 4,9★ · 35–60k"),
    ("Villa Rosalía", "Alojamiento · Jarabacoa · 5,0★ · 35–180k"),
    ("GGP Jarabacoa Real Estate", "Alquiler vacacional · Jarabacoa · 4,9★ · 35–180k"),
    ("Rancho Fernández", "Finca de eventos · Jarabacoa · 4,9★ · 35–180k"),
    ("Jarabacoa Adventure", "Tours · Jarabacoa · 4,5★ · 15–60k"),
    ("Quinta de las Nubes", "Cabaña · Jarabacoa · 4,7★ · 15–60k"),
    ("Yovelis Super Eventos", "Eventos · Santiago · 4,6★ · 35–180k"),
    ("Aleida Spa", "Spa · Jarabacoa · 5,0★ · 35–180k"),
]
tanda2 = [
    ("Precisión Migratoria", "Abogado migratorio · Santiago · 4,8★ · 35–180k"),
    ("Inmobiliaria Jarabacoa Real Estate", "Inmobiliaria · Jarabacoa · 5,0★ · 15–60k"),
    ("Bienes Raíces Jarabacoa", "Inmobiliaria · Jarabacoa · 5,0★ · 35–180k"),
    ("Ramírez Tours", "Alquiler de villas · Jarabacoa · 4,7★ · 15–60k"),
    ("Los Bohíos Campo Añil", "Alojamiento · Jarabacoa · 4,5★ · 15–60k"),
    ("Oasis de Paz 2 & 3", "Alojamiento · Jarabacoa · 4,3★ · 15–60k"),
    ("Parapente Ecoturismo", "Tours parapente · Jarabacoa · 4,8★ · solo con permisos"),
]
tanda3 = [
    ("Centro Dental Dra. Patricia Franco", "Implantes · Jarabacoa · 5,0★ · 35–180k"),
    ("Centro Pagan Odontología", "Dentista · Jarabacoa · 5,0★ · 15–60k"),
    ("Clínica Dental Dr. Rafael Abreu", "Dentista · Jarabacoa · 5,0★ · 15–60k"),
    ("Alcántara García y Asociados", "Abogados · Jarabacoa · 5,0★ · 35–180k"),
    ("INCabral & Asociados", "Abogados · Jarabacoa · 5,0★ · 15–60k"),
]

cols = [
    (ML, "TANDA 1 · 1–6 DIC · TEMPORADA ALTA", GREEN, tanda1),
    (ML + 3.98, "TANDA 2 · 7–18 DIC · FIN DE AÑO", AMBER, tanda2),
    (ML + 7.96, "TANDA 3 · 4–15 ENE · TICKET ALTO", GRAPHITE, tanda3),
]
for x, title, col, items in cols:
    tf = textbox(s, x, 2.38, 3.72, 0.24)
    p(tf, title, size=7.2, color=col, bold=True, track=1.5)
    hline(s, x, 2.64, 3.72, col, 1.5)
    y = 2.72
    for name, sub in items:
        tf = textbox(s, x, y, 3.72, 0.4)
        p(tf, name, size=8.2, color=INK, bold=True, line=1.0, sa=1)
        p(tf, sub, size=7.0, color=MUTED, line=1.0)
        y += 0.4

tf = textbox(s, ML + 7.96, 4.84, 3.72, 0.95)
p(tf, "Parapente entra al final a propósito: sin seguros y permisos no se publica una web de una actividad de riesgo. Nada de «garantizamos resultados» ni «visa segura»: los textos legales y médicos los aprueba el cliente por escrito.",
  size=7.4, color=GRAPHITE, line=1.28)

rect(s, ML, 5.96, CW, 0.86, fill=PANEL)
tf = textbox(s, ML + 0.22, 6.06, 3.6, 0.24)
p(tf, "SERVICIOS RECURRENTES EN LA MISMA ZONA", size=6.8, color=ACCENT, bold=True, track=1.5)
tx = ML + 0.22
rec = [
    ("103 comercios e-CF · 92 con WhatsApp", "Cuota mensual por comercio, derivada por contadores."),
    ("70 oficinas con papeles · 66 con WhatsApp", "Escáner, correo y expedientes; fallo típico: SMTP sin contraseña."),
    ("2 contadores como canal", "«Asesoría y Servicios» y «Grupo Innova» derivan clientes."),
]
for i, (head, body) in enumerate(rec):
    tf = textbox(s, tx, 6.3, 3.58, 0.5)
    p(tf, head, size=8.4, color=INK, bold=True, line=1.08, sa=1)
    p(tf, body, size=7.2, color=GRAPHITE, line=1.12)
    tx += 3.86


# ================================================================ 11 Lectura · canal clave
s = new_slide()
header(s, "Lectura · canal clave", 11)
footer(s, 11)
title_block(s, "El dato corregido del canal local",
            "El canal clave son 251 WhatsApp y dos contadores",
            "El canal de la edición local no es una plataforma: es la lista de fichas con teléfono y los contadores que derivan comercios.")

rows = [
    ("Dato", "Valor", "Fuente · fecha", "Tipo"),
    ("Prospectos", "280 · 192 Jarabacoa / 88 Santiago", "Cazar presas · 30 nov 2026", "VERIFICADO"),
    ("WhatsApp", "251 de 280", "Cazar presas · 30 nov 2026", "VERIFICADO"),
    ("Estado web", "224 sin web · 45 solo redes · 11 web gratis", "Cazar presas · 30 nov 2026", "VERIFICADO"),
    ("Comercios e-CF", "103 revisados · 92 con WhatsApp", "Cazar presas · segmentos", "VERIFICADO"),
    ("Oficinas", "70 con papeles · 66 con WhatsApp", "Cazar presas · segmentos", "VERIFICADO"),
    ("Contadores", "2 como canal de derivación", "Cazar presas · segmentos", "VERIFICADO"),
    ("Precios", "RD$15k–60k · 35k–180k", "Agencias RD · 2026", "REFERENCIA"),
]
make_table(s, ML, 2.42, 6.6, [1.55, 2.55, 1.55, 0.95], rows, row_h=0.43, head_h=0.3,
           size=7.8, head_size=7.0)

rect(s, ML + 6.95, 2.42, 4.82, 1.92, fill=INK)
tf = textbox(s, ML + 7.17, 2.56, 4.4, 1.66)
p(tf, "CORRECCIÓN PUBLICADA", size=7.2, color=ACCENT_2, bold=True, track=1.8, sa=5)
p(tf, "La revisión 03 decía 279 prospectos (193 Jarabacoa / 86 Santiago). El barrido del 30 de noviembre cierra en 280: 192 Jarabacoa y 88 Santiago; 251 con WhatsApp.",
  size=9.2, color=PAPER, line=1.34, sa=5)
p(tf, "La diferencia no cambia el veredicto: cambia el tamaño de la lista que se recorre hoy.",
  size=9.2, color=RGBColor(0xC5, 0xC1, 0xB7), line=1.34)

rect(s, ML + 6.95, 4.52, 4.82, 1.28, fill=PANEL)
tf = textbox(s, ML + 7.17, 4.64, 4.4, 1.06)
p(tf, "EL CANAL NO ES UNA PLATAFORMA", size=7.2, color=ACCENT, bold=True, track=1.6, sa=4)
p(tf, "251 fichas con teléfono permiten diez mensajes al día sin intermediarios. 103 comercios y 70 oficinas ya tienen un contador de por medio: «Asesoría y Servicios» y «Grupo Innova» pueden derivar clientes de e-CF y digitalización.",
  size=8.8, color=INK, line=1.3)

note(s, "Datos de la prospección del 30 de noviembre de 2026. e-CF y oficinas son conteos de segmentos del mismo barrido; los precios son bandas de mercado, no una cotización.",
     y=6.12)


# ================================================================ 12 Activo mediano plazo
s = new_slide()
header(s, "Mediano plazo", 12)
footer(s, 12)
title_block(s, "Activos que maduran solos",
            "Cuatro activos que nacen de los clientes locales",
            "No son caja de esta semana: son la renta del trimestre que se construye mientras se cobran los anticipos.")

cards = [
    (ML, 2.42, "CUANDO HAYA DIEZ RESEÑAS", "Catálogo en Fiverr",
     "Los mismos entregables locales, publicados como gig cuando existan diez reseñas que los sostengan. Entra al catálogo después, no antes.",
     "Precio por gig: 5–10 USD · primer cobro neto a 14 días de compensación"),
    (ML + 5.98, 2.42, "103 COMERCIOS EN JARABACOA", "e-CF como servicio",
     "Facturación electrónica para colmados y oficinas, derivada por contadores. Ingreso recurrente mensual por comercio.",
     "Cuota mensual por comercio · canal: 2 contadores"),
    (ML, 4.22, "PAQUETE DE VALIDACIÓN", "Audit Pack 2026",
     "Diez ideas evaluadas con matriz de viabilidad, en PDF o Notion, más una llamada de treinta minutos.",
     "47 a 97 USD"),
    (ML + 5.98, 4.22, "MICRO-SAAS EN DESARROLLO", "Appointment OS",
     "Agenda para talleres y servicios locales con turnos por hora y multi-recurso, más WhatsApp nativo.",
     "Licencia 147 USD · despliegue 197 USD"),
]
for x, y, label, title, body, price in cards:
    rect(s, x, y, 5.75, 1.58, fill=PAPER, line=RULE)
    vline(s, x, y, 1.58, ACCENT, 3)
    tf = textbox(s, x + 0.26, y + 0.13, 5.25, 1.36)
    p(tf, label, size=6.9, color=ACCENT, bold=True, track=1.5, sa=3)
    p(tf, title, size=12.4, color=INK, bold=True, line=1.12, sa=3)
    p(tf, body, size=8.8, color=GRAPHITE, line=1.28, sa=4)
    p(tf, price, size=7.8, color=MUTED, italic=True, line=1.2)

note(s, "Regla de oro: ningún entregable debe parecer una plantilla generada. Voz propia, criterio propio y código verificable.",
     y=6.28)


# ================================================================ 13 Paralelo remoto
s = new_slide()
header(s, "Paralelo remoto", 13)
footer(s, 13)
title_block(s, "Solo como referencia",
            "El paralelo remoto no compite en esta tabla",
            "Los canales remotos siguen en el radar, pero no forman fila del ranking local: sus plazos son de semanas, no de horas.")

cards = [
    ("Freelancer · jobs rápidos", "Aprobación 0–3 d · al retiro 14–21 d", "Comisión ~13 % · ID y tarjeta · retiro mínimo 30 USD. Es la mejor vía remota, pero no paga en 0–24 h; en la edición global ocupa el puesto 1."),
    ("Workana · perfil nuevo", "Moderación 15–30 d · al retiro 30–45 d", "Comisión ~3 % · DNI y selfie · retiro mínimo 50 USD por Payoneer o 30 por PayPal. El trámite es gratuito y corre en paralelo."),
    ("HackerOne · bounties", "Pago medio 13 d · eficiencia 94 %", "44,9 % de los envíos son de severidad baja y compiten 461 hackers en Stripchat. Solo si el hallazgo aparece solo; no es ruta de esta semana."),
]
x = ML
for title, line, body in cards:
    rect(s, x, 2.42, 3.72, 2.02, fill=PAPER, line=RULE)
    vline(s, x, 2.42, 2.02, AMBER, 3)
    tf = textbox(s, x + 0.24, 2.56, 3.28, 1.78)
    p(tf, title, size=11.2, color=INK, bold=True, line=1.15, sa=3)
    p(tf, line, size=7.8, color=AMBER, bold=True, line=1.2, sa=5)
    p(tf, body, size=8.8, color=GRAPHITE, line=1.3)
    x += 4.02

rect(s, ML, 4.72, CW, 1.36, fill=INK)
tf = textbox(s, ML + 0.28, 4.86, 11.2, 1.1)
p(tf, "REGLA DE SEPARACIÓN", size=7.4, color=ACCENT_2, bold=True, track=1.8, sa=4)
p(tf, "En la edición local lo remoto entra solo como referencia: no forma fila del ranking local, no se desglosa en la matriz y no se mezcla con los anticipos de 0–1 día. Upwork exige comprar connects de pago y queda fuera por la regla de cero gasto previo; Opire cerró el 31/05/2026 y no vuelve al conteo.",
  size=10, color=PAPER, line=1.38)

note(s, "Datos remotos verificados el 17 de diciembre de 2026: Freelancer mantiene 4.480 proyectos activos; HackerOne Stripchat actualizado el 8 de diciembre; Opire cerrado desde el 31 de mayo de 2026.",
     y=6.32)


# ================================================================ 14 Referencia cruzada
s = new_slide()
header(s, "Referencia cruzada", 14)
footer(s, 14)
title_block(s, "La fila que cruza las dos ediciones",
            "Una sola fila resume el paralelo remoto",
            "La edición global ordena estas vías entre sí. Aquí solo se contrastan con el canal local: días al dinero y coste de entrada, sin desglose por plataforma.")

rows = [
    ("Vía", "Estado hoy", "Aprobación", "Al dinero", "Coste de entrada", "¿Esta semana?"),
    ("Paralelo remoto · Freelancer / Workana / bounties gratis", "Activo, fuera del ranking local", "0–30 d", "13–45 d", "0 USD en canales gratis", ("NO", RED, True)),
]
make_table(s, ML, 2.5, CW, [3.55, 2.3, 1.35, 1.35, 1.85, 1.37], rows,
           row_h=0.5, head_h=0.34, size=8.8, head_size=7.2)

stat(s, ML, 3.96, 3.72, "0–1 d", "del sí al anticipo local", GREEN)
stat(s, ML + 4.03, 3.96, 3.72, "0 %", "comisión del canal local", INK)
stat(s, ML + 8.06, 3.96, 3.71, "0 USD", "coste de entrada local", INK)

tf = textbox(s, ML, 5.38, 5.7, 0.24)
p(tf, "CÓMO SE LEE ESTA FILA", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML, 5.7, 5.65, 1.0)
p(tf, "Es una referencia de la edición global, no una oferta del ranking local. Sus plazos van de 13 a 45 días y dependen de aprobación, KYC y retiro; no alteran el orden de las diez vías locales.",
  size=9.2, color=GRAPHITE, line=1.32)

rect(s, ML + 5.94, 5.32, 5.83, 1.08, fill=PANEL)
tf = textbox(s, ML + 6.16, 5.44, 5.4, 0.86)
p(tf, "CONTRASTE CON EL CANAL LOCAL", size=7.2, color=ACCENT, bold=True, track=1.6, sa=3)
p(tf, "Sin KYC, sin retiro mínimo y sin comisión: el anticipo del 50 % llega por transferencia o efectivo el mismo día que el negocio acepta.",
  size=9.2, color=INK, line=1.3)


# ================================================================ 15 Matriz
s = new_slide()
header(s, "Matriz comparativa", 15)
footer(s, 15)
title_block(s, "Diez vías locales y una fila de referencia",
            "Diez vías locales y una fila de referencia remota",
            "La última columna responde a una sola pregunta: ¿paga hoy?")

rows = [
    ("Vía", "Abierta", "Aprobación", "Al dinero", "Comisión", "KYC / retiro", "¿Hoy?"),
    ("Página ES/EN + reservas · Tanda 1", "Sí", "0–1 d", "0–1 d", "0 %", "Ninguno", ("SÍ", GREEN, True)),
    ("Página sencilla + WhatsApp · Tanda 1", "Sí", "0–1 d", "0–1 d", "0 %", "Ninguno", ("SÍ", GREEN, True)),
    ("Renovación + dominio · webs gratis", "Sí", "1–3 d", "0–1 d", "0 %", "Ninguno", ("SÍ", GREEN, True)),
    ("Catálogo con filtros · inmobiliarias", "Sí", "1–3 d", "0–1 d", "0 %", "Ninguno", ("SÍ", GREEN, True)),
    ("Web + agenda · spa y dentistas", "Sí", "1–3 d", "0–1 d", "0 %", "Ninguno", ("SÍ", GREEN, True)),
    ("Web corporativa · eventos y abogados", "Sí", "2–5 d", "0–1 d", "0 %", "Ninguno", ("SÍ", GREEN, True)),
    ("Reservas a medida", "Sí", "5–10 d", "0–1 d", "0 %", "Ninguno", ("DESPUÉS", AMBER, True)),
    ("Escáner y expedientes · 70 oficinas", "Sí", "5–10 d", "7–15 d", "0 %", "Ninguno", ("NO", RED, True)),
    ("e-CF recurrente · 103 comercios", "Sí", "10–20 d", "15–30 d", "0 %", "Ninguno", ("NO", RED, True)),
    ("Mantenimiento web mensual", "Sí", "0–1 d", "15–30 d", "0 %", "Ninguno", ("NO", RED, True)),
    ("Paralelo remoto · referencia", "Sí (gratis)", "0–30 d", "13–45 d", "hasta ~22 %", "KYC sí", ("NO", MUTED, True)),
]
make_table(s, ML, 2.1, CW, [2.9, 1.3, 1.5, 1.35, 0.95, 1.9, 1.87], rows,
           row_h=0.31, head_h=0.3, size=8.2, head_size=7.0)

note(s, "«Aprobación» es cuando el negocio acepta la propuesta; «al dinero», cuando el anticipo del 50 % está en banco o en mano. La fila remota es solo referencia de la edición global; Upwork queda fuera por connects de pago y Opire cerró el 31/05/2026.",
     y=6.14)


# ================================================================ 16 Plan
s = new_slide()
header(s, "Plan de la semana", 16)
footer(s, 16)
title_block(s, "Plan de la semana",
            "Las próximas setenta y dos horas",
            "Diez mensajes hoy, tres visitas y el anticipo del 50 % antes del fin de semana.")

cols = [
    ("Hoy · antes de las 18:00", GREEN, [
        ("Mensaje 1 a 10", "Los ocho de la Tanda 1 más Precisión Migratoria e Inmobiliaria Jarabacoa Real Estate."),
        ("Tres visitas", "Los que estén a menos de quince minutos y tengan local abierto."),
        ("Muestra lista", "Página de alojamiento y tours ES/EN con galería y botón de WhatsApp."),
        ("Anticipo", "Si alguien acepta, cobrar el 50 % hoy por transferencia o efectivo."),
    ]),
    ("Mañana · seguimiento", AMBER, [
        ("Segundo intento", "Quien no respondió recibe una sola llamada, no cinco mensajes."),
        ("Propuesta escrita", "Alcance, plazo, dos rondas de cambios y precio en una página."),
        ("Agenda de citas", "Cerrar reunión en el local, no por chat."),
        ("Reserva", "Preparar la Tanda 2: inmobiliarias y Precisión Migratoria."),
    ]),
    ("Pasado mañana · cierre", GRAPHITE, [
        ("Contra entrega", "Publicar solo con el segundo pago cobrado."),
        ("Dominio", "Registrado a nombre del cliente, con sus accesos."),
        ("Reseña y referido", "Pedir testimonio y un contacto del mismo sector."),
        ("Contador", "Confirmar RNC, NCF/e-CF e ITBIS antes de facturar."),
    ]),
]
x = ML
for title, col, items in cols:
    tf = textbox(s, x, 2.38, 3.6, 0.26)
    p(tf, title.upper(), size=8, color=col, bold=True, track=2)
    hline(s, x, 2.65, 3.62, col, 2)
    y = 2.78
    for head, body in items:
        tf = textbox(s, x, y, 3.62, 0.8)
        p(tf, head, size=10.0, color=INK, bold=True, sa=2)
        p(tf, body, size=8.6, color=GRAPHITE, line=1.28)
        y += 0.86
    x += 4.02

rect(s, ML, 6.26, CW, 0.56, fill=PANEL)
tf = textbox(s, ML + 0.22, 6.36, CW - 0.4, 0.4)
p(tf, "Regla: si a las seis de la tarde no hay respuestas, se cambia de tanda. No se reescribe el mensaje ni se amplía el análisis.",
  size=9.4, color=INK, line=1.25)


# ================================================================ 17 Propuesta
s = new_slide()
header(s, "Primer contacto", 17)
footer(s, 17)
title_block(s, "Primer contacto",
            "La propuesta para el puesto 1",
            "Un texto corto, concreto y sin promesas.")

rect(s, ML, 2.24, 6.5, 1.84, fill=INK)
tf = textbox(s, ML + 0.28, 2.38, 5.94, 1.58)
p(tf, "WHATSAPP · VERSIÓN CORTA", size=7.2, color=ACCENT_2, bold=True, track=1.8, sa=5)
p(tf, "«Buenas, Villa Rosalía. Soy Diego Härdi, desarrollador web de Jarabacoa. Vi que su ficha de Google Maps no enlaza una página web. Les puedo hacer una página en español e inglés, con fotos, servicios y un botón para reservar directo por WhatsApp, sin comisión de plataformas. ¿Les muestro un ejemplo de dos minutos, sin compromiso?»",
  size=9.8, color=PAPER, line=1.42)

tf = textbox(s, ML, 4.24, 6.4, 0.24)
p(tf, "LAS CUATRO REGLAS", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML, 4.56, 6.4, 1.9)
rules = ["Uno a uno, nunca difusión ni lista.",
         "Máximo diez mensajes al día y tres intentos por negocio.",
         "Nunca decir «no tienen web»: su ficha no la enlaza.",
         "Si dicen que no, no se insiste."]
for i, r in enumerate(rules):
    p(tf, "—   " + r, size=10, color=GRAPHITE, line=1.28, sa=5, first=(i == 0))

XR = ML + 6.95
vline(s, XR - 0.4, 2.2, 4.2, RULE, 0.75)
tf = textbox(s, XR, 2.24, 4.82, 0.24)
p(tf, "CUATRO OBJECIONES Y SU RESPUESTA", size=7.8, color=ACCENT, bold=True, track=2)

obj = [("«Ya tengo Instagram»", "Instagram no aparece cuando alguien busca «cabaña en Jarabacoa» ni deja reservar sin escribir."),
       ("«Está caro»", "Se empieza con una página de una sección y se amplía después. El precio se fija antes, no se improvisa."),
       ("«Ahora no es buen momento»", "La temporada es ahora: cada semana sin web son reservas que se van a Booking con comisión."),
       ("«Mándame la propuesta»", "Una página escrita con alcance, plazo, dos rondas de cambios y los dos pagos.")]
y = 2.6
for q, a in obj:
    tf = textbox(s, XR, y, 4.82, 0.94)
    p(tf, q, size=10, color=INK, bold=True, sa=2)
    p(tf, a, size=8.8, color=GRAPHITE, line=1.28)
    y += 0.96


# ================================================================ 18 Limitaciones
s = new_slide()
header(s, "Limitaciones", 18)
footer(s, 18)
title_block(s, "Qué no se pudo verificar",
            "El ranking es tan bueno como sus fuentes",
            "El documento distingue lo consultado el mismo día de lo que consta como revisión manual o referencia de mercado.")

lims = [("Prospectos de hace diecisiete días", "Los 280 negocios salen del barrido del 30 de noviembre. Puede haber altas, bajas o webs nuevas en el intervalo."),
        ("«Sin web» significa sin web enlazada", "Se revisa la ficha de Google Maps, no el mundo: algún negocio puede tener página sin enlazarla."),
        ("Precios sin cotización", "Las bandas de RD$15k–60k y 35k–180k vienen de agencias dominicanas en 2026, no de una propuesta firmada."),
        ("e-CF y contadores sin contrato", "103 comercios y 70 oficinas son conteo manual de segmentos; RNC, NCF/e-CF e ITBIS se confirman con un contador antes de facturar."),
        ("El pago local depende de una persona", "Nada garantiza que alguien acepte hoy: por eso el plan son diez contactos y no una apuesta única.")]
y = 2.62
for k, v in lims:
    rect(s, ML, y, 0.055, 0.6, fill=ACCENT)
    tf = textbox(s, ML + 0.28, y + 0.02, 3.95, 0.56)
    p(tf, k, size=10.4, color=INK, bold=True, line=1.1)
    tf = textbox(s, ML + 4.4, y, 7.3, 0.64)
    p(tf, v, size=9.2, color=GRAPHITE, line=1.3)
    hline(s, ML, y + 0.72, CW, RULE, 0.5)
    y += 0.78

note(s, "Mitigación: cada dato con fecha lleva su fuente en la nota al pie de la lámina que lo afirma; lo demás queda marcado como referencia o revisión manual.",
     y=6.5)


# ================================================================ 19 Checklist
s = new_slide()
header(s, "Checklist", 19)
footer(s, 19)
title_block(s, "Checklist",
            "Catorce casillas, ninguna dependiente de una plataforma nueva",
            "Lo que se hace hoy y lo que se hace esta semana.")

COL = ML
COL2 = ML + 6.05


def check_col(x, title, color, items):
    tf = textbox(s, x, 2.24, 5.4, 0.26)
    p(tf, title.upper(), size=8, color=color, bold=True, track=2.2)
    hline(s, x, 2.5, 5.4, RULE, 1)
    y = 2.64
    for it in items:
        rect(s, x, y + 0.03, 0.12, 0.12, fill=None, line=color, lw=1)
        tf = textbox(s, x + 0.26, y - 0.02, 5.1, 0.3)
        p(tf, it, size=9.8, color=GRAPHITE, line=1.25)
        y += 0.36


check_col(COL, "Hoy · ruta crítica", GREEN, [
    "Confirmar precio de entrada y horas disponibles",
    "Tener la página de muestra de alojamiento y tours lista",
    "Enviar diez mensajes de la Tanda 1",
    "Visitar tres negocios con local abierto",
    "Enviar propuesta escrita al primer interesado",
    "Cobrar el 50 % por transferencia o efectivo",
    "Depositar en UGLYCASH y confirmar el saldo",
    "Pagar Claude antes de las 23:59 UTC",
])

check_col(COL2, "Esta semana · en paralelo", AMBER, [
    "Preparar la Tanda 2: inmobiliarias y migración",
    "Configurar referidos de PayPal, Wise y Deel",
    "Confirmar RNC y comprobantes con un contador",
    "Registrar cada tanda como milestone cerrado",
    "Publicar el catálogo en Fiverr sin esperar ventas",
    "Pedir reseña y referido tras la primera entrega",
])

tf = textbox(s, COL2, 5.36, 5.4, 0.6)
p(tf, "Nada de esta columna bloquea la ruta crítica: son activos que maduran solos mientras se cobra.",
  size=9.2, color=MUTED, italic=True, line=1.3)

rect(s, ML, 6.06, CW, 0.62, fill=PANEL)
tf = textbox(s, ML + 0.26, 6.18, 1.2, 0.24)
p(tf, "PLAZO DURO", size=7.4, color=ACCENT, bold=True, track=1.8)
tf = textbox(s, ML + 1.62, 6.16, CW - 1.9, 0.34)
p(tf, "20 USD en la tarjeta antes de las 23:59 UTC del 20 de diciembre. Todo lo demás de este documento es opcional.",
  size=9.6, color=INK, line=1.3)


# ================================================================ 20 Cierre
s = new_slide(INK)
rect(s, 0, 0, 0.16, H, fill=ACCENT)
tf = textbox(s, ML, 1.5, 10.4, 0.3)
p(tf, "CIERRE", size=8.4, color=ACCENT_2, bold=True, track=3)
tf = textbox(s, ML, 1.95, 11.2, 1.6)
p(tf, "El ranking está ordenado.", size=34, color=PAPER, bold=True, line=1.05)
p(tf, "Falta enviar el mensaje.", size=34, color=ACCENT_2, bold=True, line=1.05)
hline(s, ML, 3.72, 2.2, ACCENT, 2.5)

tf = textbox(s, ML, 4.0, 8.8, 1.0)
p(tf, "Diez mensajes, tres visitas y un anticipo del 50 %: la ruta completa cabe en una tarde y no depende de ninguna plataforma.",
  size=12.5, color=RGBColor(0xC7, 0xC3, 0xB9), line=1.4)

meta = [("Universo", "280 prospectos · 192 Jarabacoa / 88 Santiago · 251 WhatsApp"),
        ("Cobro", "link.ugly.cash/money_link/dizzi_hardi/1"),
        ("Plazo", "20 de diciembre de 2026 · 23:59 UTC")]
y = 5.32
for k, v in meta:
    tf = textbox(s, ML, y, 1.5, 0.24)
    p(tf, k.upper(), size=7.2, color=MUTED, bold=True, track=1.6)
    tf = textbox(s, ML + 1.65, y - 0.02, 8.4, 0.26)
    p(tf, v, size=10, color=PAPER, font=MONO)
    y += 0.4

tf = textbox(s, ML, 6.72, 9.0, 0.24)
p(tf, f"Revisión {REV}  ·  ranking local semanal  ·  sistema visual editorial", size=8, color=MUTED)
tf = textbox(s, ML + CW - 1.2, 6.72, 1.2, 0.24)
p(tf, "20 / 20", size=8, color=MUTED, font=MONO, align=PP_ALIGN.RIGHT)


# ---------------------------------------------------------------- save
prs.save(OUT)
print("saved", OUT, "slides:", len(prs.slides._sldIdLst))
