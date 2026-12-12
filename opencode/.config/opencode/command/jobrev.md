---
description: Emite la revisión semanal en 2 ediciones (/jobrev global o /jobrev local) en PPTX y PDF
agent: build
---

Ejecuta el workflow completo del documento de decisión semanal en la edición solicitada (`global` o `local`; si no se indica, emitir ambas por separado, nunca mezcladas) y entrega en PPTX y PDF.

Lee primero el playbook y síguelo al pie de la letra:

`~/.local/share/jobrev/PLAYBOOK.md`

Edición / indicaciones adicionales para esta revisión, si las hay: $ARGUMENTS

Resumen operativo (el playbook manda si hay diferencia):

1. Determinar edición (`global` → `rev00.Evaluacion Ofertas Semanal/` estilo `rev04`; `local` → `rev01.Jobrev_Local_RD/` estilo `rev03`). Resolver la semana (lunes → `AAAA-MM-DD_semana-NN`) y `revNN` (última de esa categoría + 1).
2. Leer el estado anterior de la categoría correspondiente en `/var/home/diego/mi_gdmusica/- HERMES AI Workspace/` y el generador `~/.local/share/jobrev/deck_ranking.py`. La revisión hereda estructura y sistema visual; solo se reajustan datos, veredicto y láminas afectadas.
3. Verificar **cada oferta en su fuente primaria** (API, estado del issue, último commit, términos del programa, o listado `Jarabacoa_cazar-presas [LOCAL]/`) con `webfetch` / archivos locales. Nunca el panel de la plataforma. Lo no verificable sale del ranking y se anota en Limitaciones.
4. Reescribir los datos en `deck_ranking.py` y construir con el intérprete de Hermes. Mínimo tres láminas de detalle; en `global` el canal local es una fila de contraste y en `local` el remoto es una fila paralela; ofertas cerradas con una mención breve, sin lámina propia.
5. Rasterizar a PDF y revisar **todas** las imágenes una por una antes de entregar.
6. Entregar: PDF (`Jobrev_Global_AAAAMMDD_revNN.pdf` o `Jobrev_Local_AAAAMMDD_revNN.pdf`) en la raíz de `- HERMES AI Workspace/` (la revisión anterior de esa categoría baja a su carpeta de semana) y PPTX + PDF en la carpeta de la semana.
7. Guardar memoria en Engram del proyecto `dotfiles-dizzi`.

Reglas que no se rompen:

- «Días a la aprobación» y «días al dinero» son dos columnas distintas. Se ordena por la segunda.
- Cero gasto previo e incluir cuentas de cobro vigentes (`UGLYCASH`, `Phantom`, `Deel`, `Ko-fi`, `BMAC`, `Banco RD`).
- Ningún porcentaje de confianza propio: solo datos del programa, con fecha y fuente.
- Español, sin emojis, con el sistema visual ya aprobado (papel, grafito, acento cobre).
- Los rótulos numéricos deben cuadrar con lo que hay en la lámina.

Al terminar, reporta en el chat: qué cambió respecto a la revisión anterior, los defectos de maqueta corregidos en la revisión visual y la ruta de los archivos.
