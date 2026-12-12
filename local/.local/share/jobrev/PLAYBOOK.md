# jobrev · «Dónde está el dinero esta semana» (2 ediciones independientes)

Playbook del documento de decisión semanal. Es la fuente única: los comandos
`/jobrev` de OpenCode y de Hermes solo lo leen y lo ejecutan.

Se dispara cuando Diego dice **«rev»**, **«actualiza el powerpoint»** o pide
**«el ranking de la semana»**. Soporta **`/jobrev global`** y **`/jobrev local`**;
**nunca mezclar ambas ediciones en el mismo ranking**. Si se invoca `/jobrev`
sin parámetro, emitir ambas ediciones en documentos separados (o confirmar cuál
priorizar).

## Ediciones independientes

1. **`/jobrev global` (estilo `rev04`)**: portales freelance (Freelancer, Upwork,
   Workana, Fiverr), Bug Bounties (HackerOne, Cantina, Immunefi, Huntr) y empleo
   remoto (Wellfound, HN). Ordenado por **días reales hasta dinero en mano / UGLYCASH**.
   - Carpeta categoría: `rev00.Evaluacion Ofertas Semanal/`
   - Copia en raíz: `Jobrev_Global_AAAAMMDD_revNN.pdf` *(histórico rev02–rev04: `Evaluacion_Ofertas_Ingreso_Rapido_...`)*
2. **`/jobrev local` (estilo `rev03`)**: prospección presencial en RD
   (`Jarabacoa_cazar-presas [LOCAL]/`), Vitrina Marketplace, gaming rooms, cabañas,
   clínicas/comercios y e-CF/contadores. Ordenado por **anticipo en 0–24 h**,
   estacionalidad de la semana y facilidad de cierre.
   - Carpeta categoría: `rev01.Jobrev_Local_RD/`
   - Copia en raíz: `Jobrev_Local_AAAAMMDD_revNN.pdf`

## Qué se produce

Un deck PPTX + PDF de 20 láminas, con el ranking de oportunidades ordenado por
una sola cosa: **los días que tardan en convertirse en dinero**.

| Bloque | Láminas | Contenido |
| --- | --- | --- |
| Apertura | 1–2 | Portada con meta y plazo · resumen con tres cifras y veredicto |
| Corrección | 3 | Qué se corrigió respecto a la revisión anterior y qué criterio se abandona |
| Método | 4–5 | Cómo se ordena (existe → cuándo → a qué coste) · panorama de días al pago |
| Ranking | 6–7 | Las ofertas numeradas con aprobación, días al dinero, KYC/retiro, competencia y veredicto |
| Detalle | 8–10 | Mínimo tres láminas: puestos 1–2, 3–4 y el bloque principal de la edición |
| Lecturas | 11–13 | Dato corregido del canal clave · activo de mediano plazo · paralelo |
| Referencia cruzada | 14 | En `global`: fila resumen del canal local RD. En `local`: fila resumen del paralelo remoto |
| Cierre | 15–20 | Matriz · plan de 72 h · propuesta tipo · limitaciones · checklist · cierre |

## Entradas

- Deck vigente: el último PDF de la raíz de
  `/var/home/diego/mi_gdmusica/- HERMES AI Workspace/` y su `.pptx` archivado en la carpeta de semana.
- Generador: `~/.local/share/jobrev/deck_ranking.py` (tokens, helpers y las 20 láminas).
  Los datos del ranking viven en su cuerpo y se reescriben en cada revisión.
- Fuentes crudas de la prospección y del análisis: los `.xlsx` de
  `Jarabacoa_cazar-presas [LOCAL]/`, `Jobs portales_freelance_google_sheets/`, los JSON exportados y las capturas del día.
- Verificación externa: `webfetch` y las APIs públicas de cada plataforma.

## Cuentas y pipeline de cobro disponibles

- **Local RD:** Banco RD (transferencia directa) / efectivo (50 % anticipo al aprobar alcance, 50 % contra entrega).
- **Global / USD / B2B:** **UGLYCASH** (cuenta USA / USDC), **Deel** (contratos B2B internacionales), **Binance P2P**, **PayPal / Airtm**.
- **Crypto / Links rápidos:** **Phantom** (Solana / USDC), **Ko-fi** (`https://ko-fi.com/dizzi1222`) y **Buy Me a Coffee**.

## Pasos

1. **Resolver edición, semana y revisión.** Determinar `global` o `local`. Lunes de la semana en curso → carpeta
   `AAAA-MM-DD_semana-NN`. `revNN` = la última del disco en esa categoría + 1, sin reiniciar dentro
   de la semana.
2. **Leer el estado anterior.** El PDF vigente de esa categoría da el veredicto anterior; el
   generador, la estructura y los tokens. La revisión nueva hereda y solo reajusta
   datos, veredicto y láminas afectadas.
3. **Verificar cada oferta en su fuente primaria** antes de puntuarla: estado del
   issue, último push del autor, fecha del último mensaje, términos del programa.
   Nunca el panel de la plataforma (cachea). Lo que no se pueda verificar sale del
   ranking y se anota en Limitaciones.
4. **Reescribir los datos** en `deck_ranking.py` para la edición elegida. El sistema visual no se toca.
5. **Generar y rasterizar.** `deck_ranking.py SALIDA.pptx REV "FECHA"` → PDF →
   `pdftoppm -r 110 -png` → revisar **todas** las imágenes, una por una.
6. **Corregir y repetir** hasta que no queden defectos. Los solapes no aparecen en
   el XML: aparecen en el rasterizado.
7. **Entregar y archivar** según la convención de abajo, y actualizar el `README.md`
   de la categoría correspondiente (`rev00` o `rev01`) si cambió algo del formato.
8. **Guardar memoria** en Engram (`dotfiles-dizzi`): qué cambió de una revisión a
   otra, qué defecto de maqueta apareció y cómo se resolvió.

## Reglas duras

- **Dos métricas separadas, siempre:** «días a la aprobación» (cuando aceptan la
  entrega o validan el reporte) y «días al dinero» (cuando el saldo es retirable).
  Se ordena por la segunda. No se mezclan en un solo porcentaje.
- **Cero gasto previo:** no incluir canales que exijan comprar *connects*/bids ni hosting adelantado antes de cobrar.
- **Nada de porcentajes inventados.** Si se habla de la probabilidad de cobro de un
  programa, se citan sus datos publicados con fecha; si no hay dato, no hay cifra.
- **El ranking es el cuerpo del documento**, no la conclusión. Mínimo tres láminas
  de detalle con oferta, señal, entregable y banda de precio.
- **Separación estricta `global` vs `local`:** en `global` el canal local entra como una sola fila de contraste; en `local` las ofertas remotas entran solo como referencia paralela.
- **Ofertas cerradas:** una mención breve dentro de la lámina de corrección. Nunca
  una lámina propia, ni fila en el ranking, ni fila en la matriz.
- **Coherencia numérica de los rótulos:** «trece ofertas» exige trece filas; «catorce
  casillas» exige catorce casillas. Al borrar una lámina, revisar las notas que citan
  números de lámina.
- **Español, sin emojis, sin estética de presentación genérica.** Tinta sobre papel,
  acento cobre, Lato + Fira Code. El diseño aprobado se conserva salvo petición
  explícita.

## Convención de nombres y archivo

| Pieza | Patrón | Ejemplo |
| --- | --- | --- |
| Categoría Global | `rev00.Evaluacion Ofertas Semanal` | `rev00.Evaluacion Ofertas Semanal` |
| Categoría Local | `rev01.Jobrev_Local_RD` | `rev01.Jobrev_Local_RD` |
| Semana | `AAAA-MM-DD_semana-NN` (lunes) | `2026-12-07_semana-50` |
| Archivo Global | `Jobrev_Global_AAAAMMDD_revNN.ext` | `Jobrev_Global_20261217_rev05.pdf` |
| Archivo Local | `Jobrev_Local_AAAAMMDD_revNN.ext` | `Jobrev_Local_20261217_rev01.pdf` |

- La raíz de `- HERMES AI Workspace/` conserva **solo la última revisión** de cada edición (`Jobrev_Global_...pdf` y `Jobrev_Local_...pdf`), en PDF.
  La anterior de su misma categoría baja a su carpeta de semana; nunca conviven dos revisiones de la misma edición en la raíz.
- La carpeta de la semana guarda todas las revisiones de esa semana, en PDF y PPTX.

## Pipeline técnico

```bash
PY=/home/diego/.hermes/tools/python-3.14.9+20261021-linux-x64/bin/python3
GEN=~/.local/share/jobrev/deck_ranking.py
WORK=/tmp/opencode/jobrev          # zona de trabajo desechable
mkdir -p "$WORK"

# 1. construir
"$PY" "$GEN" "$WORK/rev.pptx" 05 "17 DIC 2026"

# 2. rasterizar (el flatpak de LibreOffice no lee /tmp: copiar a ~)
mkdir -p ~/tmp-loconv && cp "$WORK/rev.pptx" ~/tmp-loconv/rev.pptx
flatpak run org.libreoffice.LibreOffice --headless \
  --convert-to pdf --outdir ~/tmp-loconv ~/tmp-loconv/rev.pptx
cd ~/tmp-loconv && rm -f q-*.png && pdftoppm -r 110 -png rev.pdf q

# 3. revisar cada q-NN.png antes de entregar
```

Gotchas del generador y del rasterizado:

- Las tablas de `python-pptx` crecen más que `head_h + row_h*(filas-1)` cuando el
  texto envuelve: dejan de respetar el alto útil y desbordan sobre lo que haya
  debajo. Con siete filas, `row_h` máx ≈ 0.37 in.
- Un título de dos líneas en `title_block()` invade el rótulo de la sección
  siguiente: dejarlo en una línea.
- Fuentes del sistema: Lato y Fira Code deben estar instaladas; si faltan, LibreOffice
  sustituye y cambia todos los anchos.

## Qué NO se hace

- No se reescribe la historia del repo ni se toca el diseño sin que lo pidan.
- No se entrega un deck sin haberlo visto rasterizado.
- No se recomienda una oferta que no se haya verificado ese mismo día.
