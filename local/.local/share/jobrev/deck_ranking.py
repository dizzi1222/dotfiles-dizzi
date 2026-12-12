# -*- coding: utf-8 -*-
"""Generador del deck semanal «Dónde está el dinero esta semana» (identidad editorial).

Uso:
    python3 deck_ranking.py SALIDA.pptx [REV] [FECHA_HDR]

    SALIDA    ruta del .pptx a escribir (obligatoria)
    REV       número de revisión, dos dígitos (por defecto 04)
    FECHA_HDR rótulo de fecha de la cabecera (por defecto 11 DIC 2026)

Los datos del ranking viven en el cuerpo de este archivo: se reescriben lámina por
lámina en cada revisión. El sistema visual (tokens, helpers, retícula) no se toca.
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
OUT = sys.argv[1] if len(sys.argv) > 1 else "deck_ranking.pptx"
REV = (sys.argv[2] if len(sys.argv) > 2 else "04").zfill(2)
FECHA_HDR = sys.argv[3] if len(sys.argv) > 3 else "11 DIC 2026"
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
p(tf, f"DOCUMENTO DE DECISIÓN  ·  REVISIÓN {REV}  ·  RANKING SEMANAL", size=8.6,
  color=ACCENT_2, bold=True, track=3)

tf = textbox(s, ML, 1.5, 10.4, 2.3)
p(tf, "Dónde está el", size=44, color=PAPER, bold=True, line=0.96)
p(tf, "dinero esta semana", size=44, color=PAPER, bold=True, line=0.96)

hline(s, ML, 3.42, 2.2, ACCENT, 2.5)

tf = textbox(s, ML, 3.72, 8.9, 1.2)
p(tf, "Trece ofertas evaluadas y ordenadas por una sola cosa: los días que tardan en convertirse en dinero. La primera del ranking no es la que más paga, es la que antes se aprueba.",
  size=13.5, color=RGBColor(0xC9, 0xC6, 0xBC), line=1.42)

meta = [
    ("Preparado para", "Diego Samuel Härdi Santana"),
    ("Meta de la semana", "20 USD netos en UGLYCASH antes del 12/12/2026, 03:20 UTC"),
    ("Universo evaluado", "16 fuentes primarias · 13 ofertas · 4 tiers"),
]
y = 5.24
for k, v in meta:
    tf = textbox(s, ML, y, 1.9, 0.24)
    p(tf, k.upper(), size=7.6, color=MUTED, bold=True, track=1.8)
    tf = textbox(s, ML + 2.05, y - 0.02, 9.4, 0.26)
    p(tf, v, size=10.5, color=PAPER, line=1.2)
    y += 0.4

tf = textbox(s, ML, 6.82, 8.6, 0.24)
p(tf, "Sustituye las revisiones 02 y 03 del mismo día. La 03 desvió el documento hacia el trabajo local y queda retirada como pieza principal.",
  size=8.2, color=MUTED)
tf = textbox(s, ML + CW - 1.6, 6.82, 1.6, 0.24)
p(tf, f"REV. {REV}", size=8.2, color=MUTED, bold=True, track=2, align=PP_ALIGN.RIGHT)


# ================================================================ 02 Resumen
s = new_slide()
header(s, "Resumen ejecutivo", 2)
footer(s, 2)

tf = textbox(s, ML, 1.02, 11.0, 1.2)
p(tf, "El ranking cambia de ganador: no es un bounty, es un trabajo pequeño de Freelancer.",
  size=21, color=INK, bold=True, line=1.18)

stat(s, ML, 2.12, 3.72, "13", "ofertas reevaluadas con fuente", INK)
stat(s, ML + 4.03, 2.12, 3.72, "0–3 d", "la aprobación más rápida del ranking", GREEN)
stat(s, ML + 8.06, 2.12, 3.71, "14–21 d", "hasta el dinero en mano, la más corta", RED)

tf = textbox(s, ML, 3.5, 7.35, 2.9)
p(tf, "Una de las ofertas que recomendé estaba cerrada desde mayo.", size=12.5, color=INK, bold=True)
p(tf, "El panel mostraba «abierta» por caché; el issue se abrió y se cerró en cuatro minutos. Queda retirada: la oferta se valida en su fuente primaria, no en el tablero de la plataforma.",
  size=11, color=GRAPHITE, line=1.42, sa=7)
p(tf, "La que sí aguanta es la que el propio análisis había puesto en segundo lugar.", size=12.5, color=INK, bold=True)
p(tf, "Freelancer.com, filtrando proyectos de entrega en menos de cuatro horas y cobrando el hito al 100 % antes de empezar: aprobación en horas, dinero en dos o tres semanas.",
  size=11, color=GRAPHITE, line=1.42, sa=7)
p(tf, "Ninguna plataforma entrega dinero en 48 horas.", size=12.5, color=INK, bold=True)
p(tf, "Ese dato no cambia: cambia el orden. Y fuera de plataforma, el único cobro rápido sigue siendo un cliente local con anticipo.",
  size=11, color=GRAPHITE, line=1.42)

rect(s, ML + 7.72, 3.5, 4.06, 2.86, fill=INK)
tf = textbox(s, ML + 8.0, 3.68, 3.5, 0.24)
p(tf, "VEREDICTO", size=7.8, color=ACCENT_2, bold=True, track=2.4)
tf = textbox(s, ML + 8.0, 4.0, 3.5, 0.9)
p(tf, "Aplicar hoy a cinco", size=17, color=PAPER, bold=True, line=1.1)
tf = textbox(s, ML + 8.0, 4.7, 3.5, 1.5)
p(tf, "Cinco propuestas a trabajos de entrega rápida en Freelancer, una a Workana y el bounty solo si el hallazgo aparece solo. El resto del ranking es ruido para esta semana.",
  size=9.8, color=RGBColor(0xC5, 0xC1, 0xB7), line=1.4)


# ================================================================ 03 Corrección
s = new_slide()
header(s, "Corrección", 3)
footer(s, 3)
title_block(s, "Lo que estaba mal",
            "Dos errores, no uno: el dato y el enfoque",
            "La revisión 02 puntuó mal una oferta cerrada. La 03 corrigió el dato y de paso cambió el tema del documento.")

rect(s, ML, 2.44, 5.6, 2.0, fill=PAPER, line=RULE)
tf = textbox(s, ML + 0.26, 2.58, 5.1, 1.8)
p(tf, "REVISIÓN 02  ·  EL DATO", size=7.6, color=ACCENT, bold=True, track=2, sa=6)
p(tf, "Dio 85 % de confianza a un bounty que llevaba seis meses cerrado.", size=11.4, color=INK, bold=True, line=1.24, sa=5)
p(tf, "Leyó el panel de Opire en caché en vez de la API del repositorio. «Cero solvers» no era oportunidad: era abandono.",
  size=9.6, color=GRAPHITE, line=1.36, sa=5)
p(tf, "Corregido en esta revisión con la cronología de api.github.com.", size=9.6, color=GRAPHITE, line=1.36)

rect(s, ML + 5.94, 2.44, 5.83, 2.0, fill=PAPER, line=RULE)
tf = textbox(s, ML + 6.2, 2.58, 5.3, 1.8)
p(tf, "REVISIÓN 03  ·  EL ENFOQUE", size=7.6, color=ACCENT, bold=True, track=2, sa=6)
p(tf, "Convirtió un ranking de trece ofertas en un plan de ventas a negocios locales.", size=11.4, color=INK, bold=True, line=1.24, sa=5)
p(tf, "Seis de veintidós láminas hablaban de prospectos de Jarabacoa y Santiago; el ranking quedó reducido a una tabla final. El eje del análisis es el ranking.",
  size=9.6, color=GRAPHITE, line=1.36, sa=5)
p(tf, "El canal local vuelve a ser una fila más del cuadro, no el documento.", size=9.6, color=GRAPHITE, line=1.36)

tf = textbox(s, ML, 4.78, CW, 0.24)
p(tf, "CRITERIO QUE SE ABANDONA", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML, 5.12, 5.75, 0.6)
p(tf, "—   Un «% de confianza real» compuesto con pesos elegidos a dedo", size=9.4, color=GRAPHITE, line=1.3)
p(tf, "—   Sumar ofertas cerradas o agregadores que no pagan", size=9.4, color=GRAPHITE, line=1.3, sa=3)
tf = textbox(s, ML + 5.95, 5.12, 5.8, 0.6)
p(tf, "—   Ordenar por atractivo del pago y no por fecha de cobro", size=9.4, color=GRAPHITE, line=1.3)
p(tf, "—   Usar el ranking como conclusión y no como cuerpo", size=9.4, color=GRAPHITE, line=1.3, sa=3)

note(s, "Lo que se conserva tal cual: el universo de dieciséis fuentes, las trece ofertas y el sistema visual de las revisiones anteriores.",
     y=6.34)


# ================================================================ 04 Método
s = new_slide()
header(s, "Metodología", 4)
footer(s, 4)
y0 = title_block(s, "Cómo se ordena",
                 "Un solo criterio de orden: los días hasta el dinero",
                 "Sin puntuaciones compuestas ni pesos inventados. Primero se descarta lo que no está abierto; después se ordena por fecha de cobro y se desempata por fricción.")

rect(s, ML, 2.5, 3.62, 1.4, fill=PAPER, line=RULE)
tf = textbox(s, ML + 0.22, 2.64, 3.2, 1.5)
p(tf, "PASO 1 · EXISTE", size=7.2, color=ACCENT, bold=True, track=1.8, sa=4)
p(tf, "¿La oferta sigue abierta hoy?", size=11.4, color=INK, bold=True, sa=3)
p(tf, "Estado del issue, último push del autor, fecha del último mensaje. Es sí o no.",
  size=9.2, color=GRAPHITE, line=1.3)

rect(s, ML + 3.94, 2.5, 3.62, 1.4, fill=PAPER, line=RULE)
tf = textbox(s, ML + 4.16, 2.64, 3.2, 1.5)
p(tf, "PASO 2 · CUÁNDO", size=7.2, color=ACCENT, bold=True, track=1.8, sa=4)
p(tf, "¿Cuántos días hasta el dinero?", size=11.4, color=INK, bold=True, sa=3)
p(tf, "Del «sí» al saldo disponible: escrow, triage, compensación y retiro.",
  size=9.2, color=GRAPHITE, line=1.3)

rect(s, ML + 7.88, 2.5, 3.89, 1.4, fill=PAPER, line=RULE)
tf = textbox(s, ML + 8.1, 2.64, 3.45, 1.5)
p(tf, "PASO 3 · A QUÉ COSTE", size=7.2, color=ACCENT, bold=True, track=1.8, sa=4)
p(tf, "¿Qué se paga por entrar?", size=11.4, color=INK, bold=True, sa=3)
p(tf, "KYC, mínimo de retiro, comisión y depósito previo. Es el desempate.",
  size=9.2, color=GRAPHITE, line=1.3)

tf = textbox(s, ML, 4.2, 5.7, 0.24)
p(tf, "DOS COLUMNAS QUE NO SE PUEDEN MEZCLAR", size=7.8, color=ACCENT, bold=True, track=2)

rows = [("Concepto", "Qué mide", "Dónde se lee"),
        ("Días a la aprobación", "Cuando aceptan tu entrega o validan el reporte", "Términos del proyecto"),
        ("Días al dinero", "Cuando el saldo es retirable o llega al banco", "Política de pagos"),
        ("Fricción", "KYC, mínimo, comisión, depósito", "Registro de la plataforma")]
make_table(s, ML, 4.52, 5.7, [1.9, 2.5, 1.3], rows, row_h=0.4, head_h=0.3,
           size=8.4, head_size=7.2)

XR = ML + 6.15
vline(s, XR - 0.42, 4.16, 2.1, RULE, 0.75)
tf = textbox(s, XR, 4.2, 5.3, 0.24)
p(tf, "LO QUE SE ELIMINÓ", size=7.8, color=ACCENT, bold=True, track=2)
gone = ["El «85 % de confianza real» que la 02 presentó como probabilidad",
        "Los pesos de 25 % sin ninguna serie de datos detrás",
        "Comparar un bounty de 13 días con un cobro en efectivo",
        "Sumar agregadores que no pagan (BountyAtlas)"]
tf = textbox(s, XR, 4.54, 5.2, 1.6)
for i, g in enumerate(gone):
    p(tf, "—   " + g, size=9.6, color=GRAPHITE, line=1.28, sa=4, first=(i == 0))

note(s, "Ordenar por días al dinero y no por tamaño del pago es lo que cambia el primer puesto del ranking: el bounty de 100 USD es más atractivo y más lento; el trabajo de 40 USD se aprueba en horas.",
     y=6.5)


# ================================================================ 05 Panorama
s = new_slide()
header(s, "Panorama", 5)
footer(s, 5)
y0 = title_block(s, "Días hasta el primer pago",
                 "Trece ofertas y ninguna que pague hoy",
                 "Cada barra es el plazo entre el «sí» y el dinero disponible. Fuera de plataforma, el cliente local cobra en el día.")

AX_X0, AX_X1 = ML + 3.35, ML + 9.55
DAYS_MAX = 45


def dpos(d):
    return AX_X0 + (AX_X1 - AX_X0) * (min(d, DAYS_MAX) / float(DAYS_MAX))


barras = [("Cliente local · anticipo", 0, 1, GREEN, "0–1 día", True),
          ("Freelancer · job rápido", 14, 21, AMBER, "14–21 días", True),
          ("Freelancer · Control de Tiempo", 14, 21, RED, "14–21", False),
          ("Upwork MVP", 14, 18, RED, "14–18", False),
          ("HackerOne · Stripchat", 13, 13, RED, "13", False),
          ("Cantina · bounties", 14, 30, RED, "14–30", False),
          ("Fiverr · primer gig", 21, 28, RED, "21–28", False),
          ("Workana · perfil nuevo", 30, 45, RED, "30–45", False),
          ("Immunefi · Polyester", 34, 34, RED, "34", False)]

Y0 = 2.66
RH = 0.375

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

rect(s, ML, 6.14, 5.66, 0.56, fill=PANEL)
tf = textbox(s, ML + 0.2, 6.23, 5.3, 0.4)
p(tf, "Fuera del gráfico: Wellfound y HN Jobs (nómina a 30 días) y HackenProof (más de 60).",
  size=8.6, color=GRAPHITE, line=1.25)

tf = textbox(s, ML + 5.94, 6.12, 5.83, 0.62)
p(tf, "La barra verde es la única que no depende de una plataforma: no hay escrow, ni KYC, ni mínimo de retiro.",
  size=9.4, color=INK, bold=True, line=1.3)


# ================================================================ 06 Ranking 1/2
s = new_slide()
header(s, "Ranking · 1 de 2", 6)
footer(s, 6)
title_block(s, "Las siete primeras",
            "Del trabajo que se aprueba en horas al que paga en un mes")

rows = [
    ("#", "Oferta", "Aprobación", "Al dinero", "KYC / retiro", "Competencia", "Veredicto"),
    ("1", "Freelancer · jobs de entrega rápida", "0–3 d", "14–21 d", "ID y tarjeta · 30", "Alta pero filtrable", ("MEJOR", GREEN, True)),
    ("2", "Freelancer · Control de Tiempo 250–750", "4–7 d", "14–21 d", "ID y tarjeta · 30", "15+ propuestas", ("NO HOY", RED, True)),
    ("3", "Workana · perfil nuevo", "15–30 d", "30–45 d", "DNI y selfie · 50", "1–4 propuestas", ("NO HOY", RED, True)),
    ("4", "Upwork · 66 jobs MVP", "3–7 d", "14–18 d", "Video e ID · 100", "50+ por job", ("NO HOY", RED, True)),
    ("5", "HackerOne · Stripchat", "si hay hallazgo", "13 d", "KYC · 0", "461 hackers", ("NO HOY", RED, True)),
    ("6", "Cantina · bounties Web3", "auditoría", "14–30 d", "Depósito previo", "Alta", ("NO HOY", RED, True)),
    ("7", "Immunefi · Polyester", "cierra 20 dic", "14 ene 2027", "KYC · 0", "Alta", ("NO HOY", RED, True)),
]
make_table(s, ML, 2.12, CW, [0.42, 3.35, 1.5, 1.4, 2.0, 1.75, 1.32], rows,
           row_h=0.37, head_h=0.3, size=8.6, head_size=7.2)

tf = textbox(s, ML, 5.26, 5.7, 0.24)
p(tf, "POR QUÉ EL PRIMERO ES EL PRIMERO", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML, 5.58, 5.65, 0.9)
p(tf, "No gana por pagar más: gana porque el trabajo se acepta el mismo día. Con el hito al 100 % cobrado antes de empezar, el riesgo de impago desaparece aunque el retiro tarde.",
  size=9.4, color=GRAPHITE, line=1.34)

rect(s, ML + 5.94, 5.18, 5.83, 1.22, fill=PANEL)
tf = textbox(s, ML + 6.16, 5.3, 5.4, 0.98)
p(tf, "REGLA DE FILTRO", size=7.2, color=ACCENT, bold=True, track=1.6, sa=3)
p(tf, "Menos de cuatro horas de trabajo, presupuesto de 20 a 50 USD, publicado en las últimas horas y cliente con historial. Todo lo demás es competir con agencias.",
  size=9.2, color=INK, line=1.32)


# ================================================================ 07 Ranking 2/2
s = new_slide()
header(s, "Ranking · 2 de 2", 7)
footer(s, 7)
title_block(s, "Las seis que cierran la tabla",
            "Ninguna es una oportunidad esta semana, pero cada una tiene su motivo")

rows = [
    ("#", "Oferta", "Aprobación", "Al dinero", "KYC / retiro", "Competencia", "Veredicto"),
    ("8", "Fiverr · gig de chatbot", "requiere reseñas", "21–28 d", "ID y selfie · 5", "Saturada", ("NO HOY", RED, True)),
    ("9", "Huntr · Lockdown 15.000 USD", "24 d de leaderboard", "al cierre", "Cuenta", "Leaderboard", ("NO HOY", RED, True)),
    ("10", "HackenProof · bounties", "triage", "más de 60 d", "KYC", "Alta", ("NO HOY", RED, True)),
    ("11", "Wellfound · empleo", "2–6 semanas", "nómina 30 d", "—", "Alta", ("NO APLICA", MUTED, True)),
    ("12", "HN Jobs · empleo", "3–8 semanas", "nómina 30 d", "Visa US", "Alta", ("NO APLICA", MUTED, True)),
    ("13", "BountyAtlas · agregador", "no paga", "no paga", "—", "—", ("DESCARTADA", MUTED, True)),
]

make_table(s, ML, 2.18, CW, [0.42, 3.35, 1.55, 1.35, 1.95, 1.75, 1.37], rows,
           row_h=0.4, head_h=0.32, size=8.6, head_size=7.2)

tf = textbox(s, ML, 5.46, 5.6, 0.24)
p(tf, "TRES RAZONES DISTINTAS PARA QUEDAR FUERA", size=7.8, color=ACCENT, bold=True, track=2)

reasons = [("Skill gap", "Cantina, Immunefi y HackenProof piden auditoría de contratos. No es el stack actual."),
           ("Ciclo largo", "Fiverr necesita reseñas; Huntr reparte al cierre del leaderboard; el empleo paga por nómina."),
           ("No es una oferta", "BountyAtlas solo descubre bounties ajenos; no paga nada por sí mismo.")]
x = ML
for k, v in reasons:
    tf = textbox(s, x, 5.78, 3.6, 0.8)
    p(tf, k, size=10, color=INK, bold=True, sa=2)
    p(tf, v, size=8.8, color=GRAPHITE, line=1.28)
    x += 4.02

note(s, "El ranking completo son trece ofertas: siete en la lámina anterior y estas seis. Ninguna de las trece convierte su pago en dinero disponible esta semana.",
     y=6.66)


# ================================================================ 08 Detalle 1/3
s = new_slide()
header(s, "Detalle · 1 de 3", 8)
footer(s, 8)
title_block(s, "Puesto 1 y 2 · Freelancer",
            "El único bloque donde la entrega se acepta el mismo día",
            "Dos formas de usarlo: tareas pequeñas para cobrar ya, o un proyecto con hito parcial para esta semana.")

rect(s, ML, 2.44, 5.78, 1.7, fill=PAPER, line=RULE)
vline(s, ML, 2.44, 1.7, GREEN, 3)
tf = textbox(s, ML + 0.28, 2.6, 5.2, 1.5)
p(tf, "PUESTO 1  ·  MEJOR DEL RANKING", size=7.2, color=GREEN, bold=True, track=1.8, sa=4)
p(tf, "Jobs de entrega rápida · 20 a 50 USD", size=13, color=INK, bold=True, sa=4)
p(tf, "Proyectos publicados en las últimas horas que se resuelven en menos de cuatro horas: scripts, correcciones, extracción de datos, edición.",
  size=9.4, color=GRAPHITE, line=1.32, sa=4)
p(tf, "Ejemplos vistos en el feed: «Extract Banana and Veins» 26 USD · «Video Editor» 20 USD.",
  size=9, color=MUTED, italic=True, line=1.3)

rect(s, ML + 5.94, 2.44, 5.83, 1.7, fill=PAPER, line=RULE)
vline(s, ML + 5.94, 2.44, 1.7, AMBER, 3)
tf = textbox(s, ML + 6.22, 2.6, 5.3, 1.5)
p(tf, "PUESTO 2  ·  SOLO CON HITO PARCIAL", size=7.2, color=AMBER, bold=True, track=1.8, sa=4)
p(tf, "Aplicación para Controlar Tiempo · 250 a 750 USD", size=13, color=INK, bold=True, sa=4)
p(tf, "Web app de seguimiento de tiempo en JS, HTML y CSS. Ya tiene quince propuestas de agencias a 250–400 USD.",
  size=9.4, color=GRAPHITE, line=1.32, sa=4)
p(tf, "Entra solo si ofreces un primer hito de 50 a 100 USD: prototipo o maqueta funcional en dos o tres días.",
  size=9, color=MUTED, italic=True, line=1.3)

tf = textbox(s, ML, 4.44, 5.7, 0.24)
p(tf, "NÚMEROS QUE HAY QUE ASUMIR", size=7.8, color=ACCENT, bold=True, track=2)

nums = [("Comisión", "10 % de Freelancer más el costo del retiro"),
        ("Retiro mínimo", "30 USD · se cobra con dos tareas, no con una"),
        ("KYC", "Identidad y tarjeta antes de la primera propuesta"),
        ("Primer dinero", "14 a 21 días después del hito aprobado")]
y = 4.76
for k, v in nums:
    tf = textbox(s, ML, y, 1.85, 0.24)
    p(tf, k.upper(), size=7.2, color=MUTED, bold=True, track=1.4)
    tf = textbox(s, ML + 1.95, y - 0.03, 3.75, 0.3)
    p(tf, v, size=9.4, color=GRAPHITE, line=1.2)
    hline(s, ML, y + 0.32, 5.7, RULE, 0.5)
    y += 0.42

XR = ML + 6.15
vline(s, XR - 0.42, 4.4, 1.9, RULE, 0.75)
tf = textbox(s, XR, 4.44, 5.3, 0.24)
p(tf, "CÓMO SE FILTRA EN CINCO MINUTOS", size=7.8, color=ACCENT, bold=True, track=2)
steps = ["Ordenar el feed por fecha, no por presupuesto.",
         "Descartar todo lo que pida más de cuatro horas.",
         "Leer si el cliente tiene historial de pagos.",
         "Proponer hito al 100 % antes de abrir el editor.",
         "Copiar el mismo mensaje corto, cambiando el detalle técnico."]
tf = textbox(s, XR, 4.76, 5.2, 1.5)
for i, g in enumerate(steps):
    p(tf, "—   " + g, size=9.4, color=GRAPHITE, line=1.28, sa=4, first=(i == 0))


# ================================================================ 09 Detalle 2/3
s = new_slide()
header(s, "Detalle · 2 de 3", 9)
footer(s, 9)
title_block(s, "Puestos 3 y 4 · Workana y Upwork",
            "Los dos venden el mismo trabajo y fallan por la misma puerta",
            "Workana por la moderación del perfil; Upwork por el costo de postular. Ninguna es una vía de esta semana.")

rows = [
    ("", "Workana", "Upwork"),
    ("Qué ofrece", "Trabajo en español y portugués, competencia baja en soporte, edición y asistencia", "66 proyectos MVP de 30 a 500 USD, clientes con presupuesto"),
    ("La puerta", "Moderación obligatoria del perfil: 15 a 30 días antes de poder ofertar", "Connects de pago por postulación: 8 a 16 por oferta"),
    ("KYC", "DNI y selfie", "Video e identidad"),
    ("Retiro", "50 USD por Payoneer · 30 por PayPal", "100 USD por transferencia · 10 por PayPal"),
    ("Comisión", "Cercana a 0 %, más el procesador", "10 % más 2,75 % de procesamiento"),
    ("Al dinero", "30 a 45 días", "14 a 18 días"),
    ("Plan gratuito", "2 contactos por semana, 1 proyecto", "Sin créditos iniciales útiles"),
]
make_table(s, ML, 2.26, 8.1, [1.55, 3.35, 3.2], rows, row_h=0.44, head_h=0.34,
           size=8.6, head_size=8.2)

rect(s, ML + 8.38, 2.26, 3.39, 3.5, fill=INK)
tf = textbox(s, ML + 8.6, 2.42, 2.95, 3.2)
p(tf, "LECTURA", size=7.2, color=ACCENT_2, bold=True, track=2, sa=6)
p(tf, "Workana es la mejor de las dos a mediano plazo.", size=11.4, color=PAPER, bold=True, line=1.2, sa=5)
p(tf, "Poca competencia real, idioma nativo y comisión casi nula. Pero el reloj empieza cuando el perfil se aprueba, no cuando envías la propuesta.",
  size=9.4, color=RGBColor(0xC5, 0xC1, 0xB7), line=1.36, sa=6)
p(tf, "Upwork queda fuera por aritmética: los connects cuestan más que el margen de un trabajo de 20 USD.",
  size=9.4, color=RGBColor(0xC5, 0xC1, 0xB7), line=1.36)

tf = textbox(s, ML, 5.94, 8.0, 0.5)
p(tf, "Decisión: Workana se activa hoy solo por el trámite del perfil, que corre en paralelo y no cuesta nada.",
  size=10, color=INK, bold=True, line=1.3)
p(tf, "No se espera dinero de ahí esta semana.", size=9.4, color=GRAPHITE, line=1.3)

note(s, "Datos de registro y retiro según la información pública de cada plataforma recogida el 11 de diciembre de 2026.",
     y=6.66)


# ================================================================ 10 Detalle 3/3
s = new_slide()
header(s, "Detalle · 3 de 3", 10)
footer(s, 10)
title_block(s, "Puestos 5 a 10 · bounties y catálogo",
            "Pagan mejor que todo lo anterior y por eso no sirven esta semana",
            "El problema no es el monto ni la legitimidad: es que el trabajo escaso es encontrar el fallo, no cobrarlo.")

rows = [
    ("Oferta", "Qué es", "Plazo real", "Por qué queda fuera"),
    ("HackerOne · Stripchat", "Bug bounty web, 250 a 5.000 USD por hallazgo", "13 d tras triage", "Hallazgo válido en un programa con 461 investigadores"),
    ("Cantina · bounties", "Auditoría Web3 de 1 a 15 M USD en juego", "14–30 d", "Requiere auditoría de contratos y PoC"),
    ("Immunefi · Polyester", "Competencia de auditoría, no un bounty abierto", "cierra 20 dic · paga 14 ene", "El pago cae un mes después del cierre"),
    ("Huntr · Lockdown", "Red teaming de agentes de IA, pozo de 15.000 USD", "24 d de leaderboard", "Se reparte al cierre entre los primeros del ranking"),
    ("HackenProof", "Bug bounty con el mismo ciclo de triage", "más de 60 d", "Sin ventaja sobre HackerOne"),
    ("Fiverr · chatbot", "Catálogo de gigs de 5 a 10 USD", "21–28 d", "Sin reseñas no hay visibilidad; el primer cobro espera"),
]
make_table(s, ML, 2.24, CW, [2.55, 3.3, 2.35, 3.55], rows, row_h=0.47, head_h=0.32,
           size=8.6, head_size=7.2)

rect(s, ML, 5.68, 5.7, 0.92, fill=PANEL)
tf = textbox(s, ML + 0.22, 5.8, 5.3, 0.7)
p(tf, "EL DATO QUE CAMBIA LA LECTURA", size=7.2, color=ACCENT, bold=True, track=1.6, sa=3)
p(tf, "El pago medio de HackerOne Stripchat son 13 días, el más corto de todo el ranking después de Freelancer. Lo escaso es el hallazgo, no el pago.",
  size=9, color=INK, line=1.3)

tf = textbox(s, ML + 5.94, 5.68, 5.83, 0.94)
p(tf, "Si aparece un fallo evidente en un programa activo, se reporta: cuesta una hora y no bloquea nada. Lo que no se hace es sentarse a buscarlo con el reloj de la semana corriendo.",
  size=9.2, color=GRAPHITE, line=1.32)


# ================================================================ 11 HackerOne
s = new_slide()
header(s, "Bounty · dato corregido", 11)
footer(s, 11)
title_block(s, "Bounties de seguridad",
            "Corrijo el 20 %: pagar, pagan; lo que no llega es el plazo",
            "El error fue mezclar la probabilidad de cobrar con la velocidad de cobro. El programa da los dos datos por separado.")

stat(s, ML, 2.5, 2.86, "94 %", "eficiencia de respuesta", GREEN)
stat(s, ML + 3.05, 2.5, 2.86, "13 días", "del envío al bounty", AMBER)
stat(s, ML + 6.1, 2.5, 2.86, "44,9 %", "de los envíos son severidad baja", AMBER)
stat(s, ML + 9.15, 2.5, 2.62, "$ 200", "bounty medio de severidad baja", AMBER)

rows = [
    ("Severidad", "Bounty", "Cuota de envíos", "Lectura para esta semana"),
    ("Baja", "$ 200 de media", "44,9 %", "El volumen está aquí; el pago, a trece días"),
    ("Media", "$ 750", "36,7 %", "Requiere un hallazgo más serio"),
    ("Alta", "$ 1.250 de media", "14,3 %", "Competido por investigadores con reputación"),
    ("Crítica", "$ 5.000", "4,1 %", "Fuera del alcance de un perfil nuevo"),
]
make_table(s, ML, 3.88, 6.5, [1.3, 1.65, 1.5, 2.05], rows, row_h=0.42, head_h=0.3,
           size=8.8, head_size=7.2)

tf = textbox(s, ML + 6.96, 3.88, 4.82, 0.24)
p(tf, "LO QUE MI CIFRA MEDÍA", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML + 6.96, 4.2, 4.82, 1.5)
p(tf, "El 20 % no era la probabilidad de impago del programa: era mi estimación de que yo cobrara dentro de la semana. Dos preguntas distintas presentadas como una.",
  size=9.8, color=GRAPHITE, line=1.36, sa=5)
p(tf, "Con los datos del programa: si hay hallazgo válido, la probabilidad de cobro es alta; lo escaso es el hallazgo y el tiempo.",
  size=9.8, color=GRAPHITE, line=1.36)

rect(s, ML + 6.96, 5.6, 4.82, 1.0, fill=PANEL)
tf = textbox(s, ML + 7.16, 5.72, 4.44, 0.8)
p(tf, "CORRECCIÓN PUBLICADA", size=7.2, color=ACCENT, bold=True, track=1.6, sa=3)
p(tf, "El 20 % medía mi velocidad de cobro, no la probabilidad de pago. Con 94 % de eficiencia y 13 días de media, el programa paga; lo que no llega es el dinero esta semana.",
  size=9, color=INK, line=1.3)

note(s, "Programa Stripchat en HackerOne, actualizado el 8 de diciembre de 2026: 33.770 USD pagados desde octubre de 2025. Opportunity Discovery: 446 programas con competencia visible.",
     y=6.72)


# ================================================================ 12 Fiverr
s = new_slide()
header(s, "Mediano plazo", 12)
footer(s, 12)
title_block(s, "Puesto 8 · Fiverr",
            "El gig no paga esta semana, pero es el activo del trimestre",
            "El algoritmo premia reseñas acumuladas y el primer cobro neto llega después del periodo de compensación.")

left = [("Confianza de cobro", "Alta una vez hay reseñas; nula sin ellas"),
        ("Comisión", "20 % de Fiverr más el costo de retiro"),
        ("Retiro mínimo", "5 USD"),
        ("Primer cobro neto", "14 días de compensación más el retiro"),
        ("Precio de entrada", "5 a 10 USD por gig: 3,50 a 7 USD netos"),
        ("Palanca real", "Los tres referidos y el catálogo se construyen en paralelo")]
y = 2.52
for k, v in left:
    tf = textbox(s, ML, y, 2.1, 0.24)
    p(tf, k.upper(), size=7.6, color=MUTED, bold=True, track=1.6)
    tf = textbox(s, ML + 2.25, y - 0.02, 4.0, 0.32)
    p(tf, v, size=10.2, color=INK, line=1.18)
    hline(s, ML, y + 0.36, 6.1, RULE, 0.5)
    y += 0.5

XR = ML + 6.55
vline(s, XR - 0.42, 2.46, 3.1, RULE, 0.75)
tf = textbox(s, XR, 2.46, 5.2, 0.6)
p(tf, "Veinte dólares en Fiverr son de tres a seis gigs completados y dos semanas de compensación.",
  size=13, color=INK, bold=True, line=1.24)
tf = textbox(s, XR, 3.16, 5.2, 1.7)
p(tf, "Por eso entra como activo, no como caja: el mismo trabajo que hoy se vende en Freelancer puede publicarse como gig cuando existan diez reseñas que lo sostengan.",
  size=10.2, color=GRAPHITE, line=1.42, sa=6)
p(tf, "Y hay una tensión de posicionamiento: competir ahí exige el empaquetado genérico que este proyecto rechazó desde el principio.",
  size=10.2, color=GRAPHITE, line=1.42)

rect(s, XR, 5.02, 5.22, 1.16, fill=PANEL)
tf = textbox(s, XR + 0.22, 5.16, 4.8, 0.9)
p(tf, "CUÁNDO SÍ", size=7.6, color=ACCENT, bold=True, track=2, sa=4)
p(tf, "Con diez reseñas, el catálogo deja de ser cola de caja y pasa a ser canal estable. Antes de eso, es una distracción.",
  size=9.8, color=INK, line=1.35)


# ================================================================ 13 Empleo
s = new_slide()
header(s, "Puestos 11 y 12 · empleo", 13)
footer(s, 13)
title_block(s, "Wellfound y HN Jobs",
            "No son ofertas: son procesos de contratación",
            "Un puesto full-time paga más que todo el ranking junto y no responde a la pregunta de esta semana.")

tf = textbox(s, ML, 2.5, 5.6, 0.24)
p(tf, "QUÉ SON EN REALIDAD", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML, 2.82, 5.5, 2.4)
p(tf, "Wellfound publica puestos de startups, casi todos presenciales o remotos con huso estadounidense. HN Jobs recoge las ofertas de YC: infraestructura de agentes, bases de datos, producto.",
  size=10, color=GRAPHITE, line=1.38, sa=6)
p(tf, "El rango es de 100 a 200 mil dólares al año, y el proceso es aplicar, filtrar, dos o tres entrevistas técnicas y una oferta. Entre cuatro y seis semanas en el mejor caso.",
  size=10, color=GRAPHITE, line=1.38, sa=6)
p(tf, "Varios exigen autorización de trabajo en Estados Unidos.", size=10, color=INK, bold=True, line=1.38)

XR = ML + 6.15
vline(s, XR - 0.42, 2.46, 2.5, RULE, 0.75)
tf = textbox(s, XR, 2.5, 5.2, 0.6)
p(tf, "Comparar esto con un bounty es comparar un contrato de alquiler con una propina.",
  size=13, color=INK, bold=True, line=1.24)
tf = textbox(s, XR, 3.2, 5.2, 1.9)
p(tf, "Entran al documento por dos razones: estaban en el universo de dieciséis fuentes del análisis original y son la única vía que resuelve el mes siguiente, no esta semana.",
  size=10, color=GRAPHITE, line=1.4, sa=6)
p(tf, "Si el objetivo cambia de veinte dólares a un ingreso estable, estas dos suben al primer puesto sin discusión. Hoy no compiten.",
  size=10, color=GRAPHITE, line=1.4)

rect(s, ML, 5.16, CW, 0.62, fill=PANEL)
tf = textbox(s, ML + 0.24, 5.28, 1.9, 0.24)
p(tf, "DECISIÓN", size=7.4, color=ACCENT, bold=True, track=1.8)
tf = textbox(s, ML + 1.9, 5.24, CW - 2.2, 0.42)
p(tf, "Ninguna de las dos se toca esta semana. Se revisan cuando la meta de 20 USD esté resuelta: en ese momento el ranking se vuelve a ordenar con otro criterio.",
  size=9.8, color=INK, line=1.3)


# ================================================================ 14 Canal propio
s = new_slide()
header(s, "Fuera de plataforma", 14)
footer(s, 14)
title_block(s, "El canal propio",
            "La única fila del cuadro que cobra sin esperar catorce días",
            "No es una plataforma ni una oferta publicada: es trabajo directo, y por eso rompe el ciclo de escrow, KYC y retiro.")

stat(s, ML, 2.5, 2.72, "279", "negocios sin web enlazada", GREEN)
stat(s, ML + 2.92, 2.5, 2.72, "250", "con WhatsApp activo", INK)
stat(s, ML + 5.84, 2.5, 2.72, "0 %", "de comisión", GREEN)
stat(s, ML + 8.76, 2.5, 3.01, "0–1 d", "del sí al anticipo", GREEN)

tf = textbox(s, ML, 3.88, 5.5, 0.24)
p(tf, "PRECIOS DE MERCADO · AGENCIAS DOMINICANAS 2026", size=7.8, color=ACCENT, bold=True, track=2)
bands = [("Página sencilla", "RD$ 15.000 – 60.000"),
         ("Sitio profesional", "RD$ 35.000 – 180.000"),
         ("Reservas a medida", "desde RD$ 145.000")]
y = 4.2
for k, v in bands:
    tf = textbox(s, ML, y, 2.6, 0.26)
    p(tf, k, size=10.2, color=INK, bold=True)
    tf = textbox(s, ML + 2.65, y - 0.01, 2.7, 0.26)
    p(tf, v, size=10.2, color=ACCENT, bold=True, font=MONO)
    hline(s, ML, y + 0.34, 5.3, RULE, 0.5)
    y += 0.48

tf = textbox(s, ML, y + 0.12, 5.3, 0.8)
p(tf, "El 50 % de un proyecto sencillo son RD$ 7.500, cobrados por transferencia o en efectivo el mismo día que se acepta.",
  size=9.8, color=GRAPHITE, line=1.34)

XR = ML + 6.0
rect(s, XR, 3.86, 5.77, 2.1, fill=INK)
tf = textbox(s, XR + 0.24, 4.0, 5.3, 1.84)
p(tf, "DÓNDE ENCAJA EN EL RANKING", size=7.2, color=ACCENT_2, bold=True, track=1.8, sa=5)
p(tf, "Primero en días al dinero, último en repetibilidad: no hay diez clientes esperando cada semana, hay que salir a buscarlos uno por uno.",
  size=10, color=PAPER, line=1.36, sa=6)
p(tf, "Por eso es una fila del cuadro y no el documento entero, como lo fue en la revisión 03.",
  size=10, color=RGBColor(0xC5, 0xC1, 0xB7), line=1.36)

note(s, "Cifras de la prospección del 30 de noviembre de 2026 sobre fichas de Google Maps: 193 negocios en Jarabacoa y 86 en Santiago. Los precios son bandas de mercado, no una cotización.",
     y=6.5)


# ================================================================ 15 Matriz
s = new_slide()
header(s, "Matriz comparativa", 15)
footer(s, 15)
title_block(s, "Trece ofertas en doce filas",
            "La última columna responde a una sola pregunta: ¿paga hoy?")

rows = [
    ("Oferta", "Abierta", "Aprobación", "Al dinero", "Comisión", "KYC / retiro", "¿Hoy?"),
    ("Freelancer · job rápido", "Sí", "0–3 d", "14–21 d", "~13 %", "ID y tarjeta · 30", ("NO, pero 1.º", GREEN, True)),
    ("Freelancer · Control de Tiempo", "Sí", "4–7 d", "14–21 d", "~13 %", "ID y tarjeta · 30", ("NO", RED, True)),
    ("Workana", "Sí", "15–30 d", "30–45 d", "~3 %", "DNI y selfie · 50", ("NO", RED, True)),
    ("Upwork MVP", "Sí", "3–7 d", "14–18 d", "~13 %", "Video e ID · 100", ("NO", RED, True)),
    ("HackerOne · Stripchat", "Sí", "si hay hallazgo", "13 d", "0 %", "KYC · 0", ("NO", RED, True)),
    ("Cantina", "Sí", "auditoría", "14–30 d", "0 %", "Depósito", ("NO", RED, True)),
    ("Immunefi · Polyester", "Hasta 20 dic", "al cerrar", "14 ene 2027", "0 %", "KYC · 0", ("NO", RED, True)),
    ("Fiverr", "Sí", "requiere reseñas", "21–28 d", "~22 %", "ID y selfie · 5", ("NO", RED, True)),
    ("Huntr · Lockdown", "Sí", "24 d", "al cierre", "0 %", "Cuenta", ("NO", RED, True)),
    ("HackenProof", "Sí", "triage", ">60 d", "0 %", "KYC", ("NO", RED, True)),
    ("Wellfound / HN Jobs", "Sí", "2–8 sem", "nómina 30 d", "0 %", "Visa US", ("NO APLICA", MUTED, True)),
    ("BountyAtlas", "Agregador", "no paga", "no paga", "—", "—", ("NO PAGA", MUTED, True)),
]
make_table(s, ML, 2.16, CW, [2.85, 1.55, 1.55, 1.4, 1.0, 1.85, 1.57], rows,
           row_h=0.295, head_h=0.3, size=8.2, head_size=7.0)

note(s, "«Aprobación» es cuando aceptan la entrega o validan el reporte; «al dinero», cuando el saldo es retirable o llega al banco. Wellfound y HN Jobs comparten fila porque comparten comportamiento; la columna de veredicto usa la fecha del dinero, no la de aprobación.",
     y=6.42)


# ================================================================ 16 Plan
s = new_slide()
header(s, "Plan de la semana", 16)
footer(s, 16)
title_block(s, "Las próximas setenta y dos horas",
            "Cinco propuestas, un trámite y un bounty oportunista")

cols = [
    ("Hoy · antes de las 18:00", GREEN, [
        ("Cinco propuestas", "Jobs de menos de cuatro horas en Freelancer, publicados en las últimas horas."),
        ("Hito al 100 %", "Cada propuesta pide el pago completo antes de abrir el editor."),
        ("Trámite de Workana", "Subir DNI y selfie. No cuesta nada y el reloj empieza a correr."),
        ("Bounty oportunista", "Revisar los programas abiertos una hora. Si el fallo salta, se reporta."),
    ]),
    ("Mañana · si hay respuesta", AMBER, [
        ("Entregar en el día", "El trabajo pequeño se termina el mismo día que se acepta."),
        ("Segunda tanda", "Cinco propuestas más, con el texto ya probado."),
        ("Fiverr en paralelo", "Publicar el gig sin esperar ventas: es activo, no caja."),
        ("Canal propio", "Cinco mensajes a negocios con WhatsApp, como refuerzo."),
    ]),
    ("Pasado mañana · cierre", GRAPHITE, [
        ("Retiro configurado", "Verificar que Freelancer puede pagar a la cuenta antes del primer hito."),
        ("Factura y comprobante", "Confirmar RNC y NCF con un contador si entra dinero local."),
        ("Registro", "Cada propuesta enviada y cada respuesta, anotadas como milestone."),
        ("Revisión", "Si no hay adjudicación en 72 h, se cambia de tanda, no de criterio."),
    ]),
]
x = ML
for title, col, items in cols:
    tf = textbox(s, x, 2.2, 3.6, 0.26)
    p(tf, title.upper(), size=8, color=col, bold=True, track=2)
    hline(s, x, 2.47, 3.62, col, 2)
    y = 2.62
    for head, body in items:
        tf = textbox(s, x, y, 3.62, 0.94)
        p(tf, head, size=10.2, color=INK, bold=True, sa=2)
        p(tf, body, size=8.6, color=GRAPHITE, line=1.3)
        y += 1.0
    x += 4.02

rect(s, ML, 6.28, CW, 0.56, fill=PANEL)
tf = textbox(s, ML + 0.22, 6.38, CW - 0.4, 0.4)
p(tf, "Regla: si a las seis de la tarde no hay respuestas, se cambia de tanda. No se reescribe la propuesta ni se amplía el análisis.",
  size=9.4, color=INK, line=1.25)


# ================================================================ 17 Propuesta
s = new_slide()
header(s, "Primer contacto", 17)
footer(s, 17)
title_block(s, "La propuesta para el puesto 1",
            "Corta, con precio, plazo y el hito cobrado por adelantado")

rect(s, ML, 2.24, 6.5, 1.84, fill=INK)
tf = textbox(s, ML + 0.28, 2.38, 5.94, 1.58)
p(tf, "FREELANCER · PROPUESTA ESTÁNDAR", size=7.2, color=ACCENT_2, bold=True, track=1.8, sa=5)
p(tf, "«Puedo tenerlo listo hoy mismo. Son cuatro horas de trabajo y entrego el archivo funcionando, con una revisión incluida. Propongo hito único del 100 % al aceptar la propuesta y entrego antes de la noche. Si algo no funciona como esperas, lo corrijo sin costo.»",
  size=9.8, color=PAPER, line=1.42)

tf = textbox(s, ML, 4.24, 6.4, 0.24)
p(tf, "LAS CUATRO REGLAS", size=7.8, color=ACCENT, bold=True, track=2)
tf = textbox(s, ML, 4.56, 6.4, 1.9)
rules = ["Nunca trabajar sin el hito aceptado, ni «de prueba».",
         "Dar un plazo más corto del que necesitas: cuatro horas, no un día.",
         "Nombrar el resultado concreto, no la tecnología.",
         "Una revisión incluida, la segunda se cobra."]
for i, r in enumerate(rules):
    p(tf, "—   " + r, size=10, color=GRAPHITE, line=1.28, sa=5, first=(i == 0))

XR = ML + 6.95
vline(s, XR - 0.4, 2.2, 4.2, RULE, 0.75)
tf = textbox(s, XR, 2.24, 4.82, 0.24)
p(tf, "CUATRO OBJECIONES Y SU RESPUESTA", size=7.8, color=ACCENT, bold=True, track=2)

obj = [("«Es muy caro»", "El precio está en la banda del proyecto. Lo que cambia es el plazo: hoy, no en una semana."),
       ("«¿Tienes experiencia?»", "Muestro el entregable, no el currículum: un enlace que funciona vale más que diez años."),
       ("«¿Puedes empezar ya?»", "Sí, en cuanto el hito quede aceptado. Es la única condición."),
       ("«Hazlo y luego te pago»", "Con hito de plataforma el dinero queda retenido; ninguno de los dos corre riesgo.")]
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
            "El ranking es tan bueno como sus fuentes, y dos fuentes están ciegas",
            "El documento distingue lo consultado el mismo día de lo que consta por revisión manual.")

lims = [("HackenProof sin datos propios", "El panel devolvió contenido vacío (CRAWL_EMPTY_CONTENT). Su fila del ranking se apoya en el comportamiento general de los bug bounties, no en su tablero."),
        ("Los precios de Freelancer son del feed", "Los ejemplos de 20 a 50 USD se vieron el 11 de diciembre. El feed rota: mañana puede no haber ninguno."),
        ("Las capturas no están transcritas", "Hay 19 capturas del 11 de diciembre sin OCR. El deck se construyó con los JSON y el texto de las páginas, no con las imágenes."),
        ("«Sin respuestas desde 2024» es revisión manual", "Vale para Freelancer y para algunos clientes. No hay API pública que lo confirme."),
        ("El pago local depende de una persona", "Los 279 prospectos salen del barrido del 30 de noviembre y alguien tiene que aceptar el anticipo.")]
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
title_block(s, "Lo que se hace hoy y lo que se hace esta semana",
            "Catorce casillas, ninguna dependiente de una plataforma nueva")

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
    "Completar el KYC de Freelancer (identidad y tarjeta)",
    "Elegir cinco jobs de menos de cuatro horas",
    "Enviar la propuesta con hito al 100 %",
    "Entregar el primero el mismo día que se acepte",
    "Registrar ingresos y gastos del trabajo",
    "Enviar cinco mensajes al canal propio como refuerzo",
    "Verificar que el retiro esté configurado y sin bloqueos",
    "Pagar Claude antes de las 03:20 UTC",
])

check_col(COL2, "Esta semana · en paralelo", AMBER, [
    "Subir el perfil de Workana a moderación",
    "Publicar un gig en Fiverr con precio de entrada",
    "Revisar programas de HackerOne una hora al día",
    "Preparar la segunda tanda de diez propuestas",
    "Configurar referidos de PayPal, Wise y Deel",
    "Confirmar RNC y comprobantes con un contador",
])

tf = textbox(s, COL2, 5.36, 5.4, 0.6)
p(tf, "Nada de esta columna bloquea la ruta crítica: son activos que maduran solos mientras se cobra.",
  size=9.2, color=MUTED, italic=True, line=1.3)

rect(s, ML, 6.06, CW, 0.62, fill=PANEL)
tf = textbox(s, ML + 0.26, 6.18, 1.2, 0.24)
p(tf, "PLAZO DURO", size=7.4, color=ACCENT, bold=True, track=1.8)
tf = textbox(s, ML + 1.62, 6.16, CW - 1.9, 0.34)
p(tf, "20 USD en la tarjeta antes de las 03:20 UTC del 12 de diciembre. Todo lo demás de este documento es opcional.",
  size=9.6, color=INK, line=1.3)


# ================================================================ 20 Cierre
s = new_slide(INK)
rect(s, 0, 0, 0.16, H, fill=ACCENT)
tf = textbox(s, ML, 1.5, 10.4, 0.3)
p(tf, "CIERRE", size=8.4, color=ACCENT_2, bold=True, track=3)
tf = textbox(s, ML, 1.95, 11.2, 1.6)
p(tf, "El ranking está ordenado.", size=34, color=PAPER, bold=True, line=1.05)
p(tf, "Falta enviar la propuesta.", size=34, color=ACCENT_2, bold=True, line=1.05)
hline(s, ML, 3.72, 2.2, ACCENT, 2.5)

tf = textbox(s, ML, 4.0, 8.8, 1.0)
p(tf, "Cinco propuestas, un trámite y una hora de bounties. Ninguna de las trece ofertas paga hoy; el puesto 1 es el que antes se aprueba.",
  size=12.5, color=RGBColor(0xC7, 0xC3, 0xB9), line=1.4)

meta = [("Universo", "16 fuentes · 13 ofertas · 4 tiers"),
        ("Cobro", "link.ugly.cash/money_link/dizzi_hardi/1"),
        ("Plazo", "12 de diciembre de 2026 · 03:20 UTC")]
y = 5.32
for k, v in meta:
    tf = textbox(s, ML, y, 1.5, 0.24)
    p(tf, k.upper(), size=7.2, color=MUTED, bold=True, track=1.6)
    tf = textbox(s, ML + 1.65, y - 0.02, 8.4, 0.26)
    p(tf, v, size=10, color=PAPER, font=MONO)
    y += 0.4

tf = textbox(s, ML, 6.72, 9.0, 0.24)
p(tf, f"Revisión {REV}  ·  ranking semanal  ·  sistema visual editorial", size=8, color=MUTED)
tf = textbox(s, ML + CW - 1.2, 6.72, 1.2, 0.24)
p(tf, "20 / 20", size=8, color=MUTED, font=MONO, align=PP_ALIGN.RIGHT)


# ---------------------------------------------------------------- save
prs.save(OUT)
print("saved", OUT, "slides:", len(prs.slides._sldIdLst))
