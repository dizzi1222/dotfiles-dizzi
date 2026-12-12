---
description: Emite la revisión semanal del ranking «Dónde está el dinero esta semana»
agent: build
---

Ejecuta el workflow completo del documento de decisión semanal y entrega la
revisión nueva en PPTX y PDF.

Lee primero el playbook y síguelo al pie de la letra:

`~/.local/share/jobrev/PLAYBOOK.md`

Indicaciones adicionales para esta revisión, si las hay: $ARGUMENTS

Resumen operativo (el playbook manda si hay diferencia):

1. Resolver la semana (lunes de esta semana → `AAAA-MM-DD_semana-NN`) y el número
   de revisión: la última del disco + 1, sin reiniciar dentro de la semana.
2. Leer el estado anterior: último PDF de `~/mi_gdmusica/HERMES AI Workspace/` y
   el generador `~/.local/share/jobrev/deck_ranking.py`. La revisión hereda
   estructura y sistema visual; solo se reajustan datos, veredicto y láminas afectadas.
3. Verificar **cada oferta en su fuente primaria** (API, estado del issue, último
   commit, términos del programa) con `webfetch`. Nunca el panel de la plataforma.
   Lo no verificable sale del ranking y se anota en Limitaciones.
4. Reescribir los datos en `deck_ranking.py` y construir con el intérprete de
   Hermes. Mínimo tres láminas de detalle; canal local en una sola fila del cuadro;
   ofertas cerradas con una mención breve, sin lámina propia.
5. Rasterizar a PDF y revisar **todas** las imágenes una por una antes de entregar.
6. Entregar: PDF en la raíz de `HERMES AI Workspace/` (la revisión anterior baja a
   su carpeta de semana) y PPTX + PDF en la carpeta de la semana.
7. Guardar memoria en Engram del proyecto `dotfiles-dizzi`.

Reglas que no se rompen:

- «Días a la aprobación» y «días al dinero» son dos columnas distintas. Se ordena
  por la segunda.
- Ningún porcentaje de confianza propio: solo datos del programa, con fecha y fuente.
- El ranking es el cuerpo del documento; el trabajo local es una fila más.
- Español, sin emojis, con el sistema visual ya aprobado (papel, grafito, acento cobre).
- Los rótulos numéricos deben cuadrar con lo que hay en la lámina.

Al terminar, reporta en el chat: qué cambió respecto a la revisión anterior, los
defectos de maqueta corregidos en la revisión visual y la ruta de los archivos.
