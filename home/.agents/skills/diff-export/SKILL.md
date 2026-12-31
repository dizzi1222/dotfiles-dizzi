---
name: diff-export
description: Exporta un diff de git (o el último diff mostrado en el chat) a un archivo .md dentro de .opencode/diffs/ para analizarlo. Úsalo cuando el usuario pida /diff-export o exportar un diff a Markdown.
---

# /diff-export — exportar un diff a Markdown

Herramienta: `diff-export` (en `~/.local/bin`). Exporta un diff a
`<raíz-del-repo>/.opencode/diffs/<AAAAMMDD-HHMMSS>-<etiqueta>.md` e imprime la ruta absoluta.

## Qué diff exportar

1. **Con un ref de git** (hash, `HEAD`, `HEAD~1`, rama, tag): ejecuta
   `diff-export <ref>` (equivale a `git show <ref>`, como el atajo `Y` de lazygit).
2. **Con `--staged`**: ejecuta `diff-export --staged` (`git diff --cached`).
3. **Sin argumentos y con un diff ya mostrado en tu último mensaje** (bloque `diff`/`patch`):
   pásalo literalmente por stdin:

   ```bash
   diff-export --stdin <<'DIFF_EOF'
   <el diff completo tal como lo mostraste>
   DIFF_EOF
   ```

   Si es más cómodo, escribe tú el `.md` en `.opencode/diffs/` con el mismo formato
   que genera el script (cabecera + bloque `diff`).
4. **Sin argumentos ni diff en el chat**: ejecuta `diff-export` para exportar
   `git diff HEAD` (cambios sin commitear).

## Después de exportar

- Responde con la **ruta absoluta** del `.md` generado.
- Si el usuario pide analizarlo, lee ese archivo y analiza el diff: archivos afectados,
  riesgos, errores y cambios relevantes.
- No edites el diff ni omitas hunks; la exportación es literal y de solo lectura.
