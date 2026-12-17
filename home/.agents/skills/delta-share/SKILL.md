---
name: delta-share
description: Comparte la sesión actual como hilo de Delta y devuelve el enlace delta.dev/join. Úsalo cuando el usuario pida /delta-share, /share o compartir esta conversación con alguien.
---

# /delta-share — compartir la sesión en Delta

Herramienta: `delta-cowork` (en `~/.local/bin`, usa la CLI `delta`). Identifícate con tu nombre:
`delta-cowork --agent <tu-nombre> ...` (opencode, hermes, codex, agy, claude).

## Antes de nada: pedir permiso

Todo lo que se registra en un hilo **se sube a la nube de Delta** (privado por defecto) y los
compañeros con acceso verán la conversación y las salidas de herramientas. Avisa de eso y **espera un
«sí» explícito** antes de ejecutar `start`. No compartas si en la sesión hubo claves, tokens o
contraseñas sin decírselo al usuario.

## Pasos

1. `delta-cowork --agent <tú> start --title "<título corto>" --yes`  → crea el hilo privado y da el enlace.
2. Compartir (pregunta a quién):
   - por correo: `delta-cowork --agent <tú> share --invite correo1@x.com correo2@x.com`
   - toda la organización (solo si el usuario lo pide): `delta-cowork --agent <tú> share --org --yes`
3. Entrega el enlace al usuario. Si ya existe un hilo, usa `delta-cowork --agent <tú> status`.
4. Para volcar un resumen de lo hecho: `delta-cowork --agent <tú> say "<resumen>"`.

Para que otros agentes colaboren en el mismo hilo, usa la skill `delta-cowork`.
