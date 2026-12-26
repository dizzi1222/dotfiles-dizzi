# Sunshine + Moonlight en Bazzite (KDE Plasma Wayland)

Estado al **2026-12-18**. Host: `dev.lizardbyte.app.Sunshine` (Flatpak de sistema,
versión 2026.914.233613) en Bazzite, sesión **KDE Wayland** con **KWin 6.8.2**.
IP del PC: `10.0.0.23` (`wlp82s0`). Cliente: Moonlight en Android.

## Lo más importante

No era un solo problema: eran **cuatro fallos encadenados**, y arreglar uno solo no da
video. El orden en que aparecen es el orden en que se diagnostican.

| # | Fallo | Síntoma en el log |
| --- | --- | --- |
| 1 | `capture = kms` sin CAP_SYS_ADMIN | `Failed to gain CAP_SYS_ADMIN` |
| 2 | KWin 6.8 bloquea el screencast a todo Flatpak | `zkde_screencast_unstable_v1 not found in registry` |
| 3 | Certificado de cliente viejo | `Client certificate identity is not enabled` |
| 4 | Encoder caído al arrancar → Moonlight "Fallo al iniciar Desktop (error 0)" | `Fatal: Unable to find display or encoder during startup` |

Desde el 5 de dic Sunshine arrancaba "bien" (panel, tray, avahi) pero sin video:
`Fatal: Unable to find display or encoder during startup`. Ese mensaje del
troubleshooting apunta a la pantalla o a la GPU, y era falso en ambos casos.

## 1. Captura: `kms` → `kwin` → `portal`

`sunshine.conf` venía del setup de **niri** con `capture = kms`. KMS lee el framebuffer
del DRM y necesita `CAP_SYS_ADMIN`; en NixOS lo daba el wrapper de `home.nix`. En el
Flatpak de Bazzite no existe y cualquier `setcap` se pierde en cada update.

```
Error: Failed to gain CAP_SYS_ADMIN
Info: [misc] drop_elevated_privileges succeeded in dropping capabilities
...
Fatal: Unable to find display or encoder during startup
```

Los cuatro encoders fallaban (`nvenc`, `vulkan`, `vaapi`, `software`) porque **todos**
pasan por la captura. La GPU nunca fue el problema: el log lista bien
`eDP-1` y `HDMI-A-1: GWD ARZOPA`.

Con `capture = kwin` (protocolo KWin ScreenCast) también falla, por el punto 2. El
camino vigente para Flatpak, en `sunshine/.config/sunshine/sunshine.conf`:

```
capture = portal
```

Usa `xdg-desktop-portal` (`org.freedesktop.portal.ScreenCast`) → PipeWire. La doc de
Sunshine lo dice explícitamente: *Flatpak users currently shouldn't use `kwin` and use
`portal` instead*. La primera vez el portal KDE pide **elegir pantalla + Compartir**;
después Sunshine persiste el restore token (`portal_token.<session>`) y no vuelve a
preguntar.

> **Si volvés a niri**: ahí sigue haciendo falta `capture = kms`. niri usa Smithay, no
> wlroots, y `wlgrab` falla al importar los dmabufs
> (LizardByte/Sunshine#5258) → pantalla con líneas horizontales.

## 2. KWin 6.8: filtro a clientes sandboxed (el "Error 503" de Bazzite)

Con `capture = kwin` el log quedaba:

```
Info: Screencasting with KWin ScreenCast
Info: [wayland] Found display [wayland-1]
Error: [kwingrab] zkde_screencast_unstable_v1 not found in registry
Error: [pipewire] Could not find display with name: ''
```

El doc anterior hablaba de un "permission desktop file" y de
`KWIN_WAYLAND_NO_PERMISSION_CHECKS=1`. **Las dos cosas quedaron obsoletas en KWin 6.8**:

- `libkwin.so.6.8.2` no contiene las cadenas `X-KDE-Wayland-Interfaces` ni
  `NO_PERMISSION_CHECKS` (`strings`). El variable de `environment.d` es inerte.
- `src/wayland_server.cpp` (`KWinDisplay::allowInterface`) hace:

  ```cpp
  if (client->isSandboxed()) {
      return !restrictedInterfaces.contains(interfaceName);
  }
  ```

  y `restrictedInterfaces` incluye `zkde_screencast_unstable_v1`.
- `ClientConnection::isSandboxed()` (en `src/wayland/clientconnection.cpp`) mira la
  unidad systemd del proceso (`app-flatpak-*` o `snap.`), **pero además Flatpak 1.18.4
  usa `wp_security_context_manager_v1`** (`common/flatpak-run-wayland.c`,
  `set_sandbox_engine("org.flatpak")`): KWin recibe esa conexión marcada y hace
  `sandboxed = true` en `clientconnection.cpp:194`. Por eso Sunshine Flatpak corre en
  `app-flatpak-dev.lizardbyte.app.Sunshine-<n>.scope` (o incluso lanzado fuera del scope
  con bwrap) y el global nunca aparece en su registry, sin importar desktop files ni
  env vars.

Alternativas si algún día hace falta `kwin` directo: Sunshine nativo (Homebrew en
Bazzite Deck: `ujust setup-sunshine` → *Enable (Brew)*) que corre como
`homebrew.sunshine.service` (no sandboxed). El Flatpak siempre va por `portal`.

## 3. Pareo: certificado viejo + panel inaccesible

Moonlight mostraba candado y `Host PC returned error: The client is not authorized`.
La causa no era el PIN ni la red:

- `sunshine_state.json` tenía `devices: 0`.
- El log **no registraba ninguna línea de pairing**, solo el aviso TLS en el segundo
  exacto del intento del cel.
- El panel respondía `Web UI: [127.0.0.1] -- not authorized`, o sea que el PIN nunca
  se pudo enviar desde el host.

Es decir: el cel mandaba un certificado de un pareo anterior, Sunshine no lo conocía y lo
rechazaba **antes** de abrir el flujo de PIN.

Fix aplicado: se borró `sunshine_state.json` (backup en `/tmp`) para regenerar la
identidad del host. Se conserva `credentials/` (certificado del servidor) y el panel queda
en modo primer arranque: `/welcome` responde 200 para crear admin nuevo.

Después de eso el error cambió a:

```
Host PC returned error: A pairing session with this client is already in progress
```

Eso ya es progreso: el pareo **sí** llega. Significa que quedó una sesión de pareo abierta
esperando el PIN que nunca se escribió; al reintentar, Sunshine la rechaza. Se limpia
reiniciando Sunshine (las sesiones de pareo viven en memoria).

### Orden correcto para parear

1. Entrar al panel **antes** de tocar el cel, y confirmar que se ve el dashboard
   (`https://localhost:47990`; si el navegador arrastra cookie vieja, ventana incógnito).
   Si el panel devuelve `not authorized`, el pareo se va a colgar igual.
2. En Moonlight: borrar **datos de la app** (no solo la entrada del host). El keypair del
   cliente vive dentro de la app; borrar el host no lo elimina.
3. Agregar `10.0.0.23` → el cel muestra 4 dígitos.
4. En el panel, pestaña **PIN**, escribirlos dentro de ~1 minuto.

## Verificación

```bash
# ¿quedó el error de kwin?
grep -c "zkde_screencast_unstable_v1 not found" \
  ~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/sunshine.log

# ¿arrancó un encoder / la captura?
grep -E "portalgrab|Encoder \[(nvenc|vaapi|vulkan)\] succeeded|Fatal" \
  ~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/sunshine.log | tail -5

# ¿hay cliente pareado?
jq '.devices | length' \
  ~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/sunshine_state.json
```

Con el pareo hecho, `devices` debe ser > 0. Mientras el log repita el error de `kwingrab`,
la pantalla va a salir negra aunque el pareo esté perfecto. Con `capture = portal`, el
diálogo de compartir de KDE tiene que estar aceptado (si no, el arranque se queda esperando
y el log se corta después de `config: 'capture' = portal`).

## Puertos y firewall

No son el problema y **no hay puerto nuevo**:

| Uso | Puerto |
| --- | --- |
| Moonlight (pareo/control, HTTPS) | 47989 (47984 alterno) |
| Panel web | 47990 |
| RTSP / video | 48010 + UDP 47998-48002 |

En Moonlight se escribe **solo la IP**, sin puerto. La zona `FedoraWorkstation` de Bazzite
ya permite TCP y UDP `1025-65535`, así que los puertos de Sunshine quedan abiertos de
fábrica; la sección de `firewalld` del instalador es redundante en esta zona (sí hace falta
si se cambia a la zona `public`).

## Archivos tocados

| Archivo | Qué |
| --- | --- |
| `sunshine/.config/sunshine/sunshine.conf` | `capture = portal`, `sunshine_name` |
| `~/.config/environment.d/98-kwin-no-permission-checks.conf` | **inerte** en KWin 6.8 (se conserva por si se usa KWin viejo) |
| `home/bazzite-install.sh` | bloque post-install idempotente |

Detalle de por qué el config del Flatpak se enlaza al repo: `~/.var/app/.../sunshine` es
symlink a `sunshine/.config/sunshine`, así que lo que se edita en el repo es lo que lee
Sunshine. Si esa ruta se crea como directorio real, el Flatpak genera su propio
`sunshine.conf` con `capture` por defecto y vuelve el fallo 1.

## Estado

- ✅ Captura: `capture = portal` aplicado (2026-12-18 23:18). Sunshine arrancó y quedó
  esperando el diálogo de compartir de `xdg-desktop-portal-kde` (hay 2 requests y sesión
  `Sunshine1` abiertas).
- ⏳ Diálogo portal: falta aceptarlo en pantalla (pantalla + Compartir); luego Sunshine
  persiste el restore token.
- ✅ Nombre: Moonlight ya muestra **Linux Bazzite** (`sunshine_name`).
- ⏳ Pareo: identidad reseteada y sesión colgada limpiada; falta entrar al panel y escribir
  el PIN.
- ✅ Video: codificándose con  (software, H.264). Bitrate ~580–630 kb/s, FPS variable (0/1). Primeros frames visibles en el log del 26 dic 16:05. El stream está activo; pequeños drops de PipeWire () pueden causar cortes momentáneos, pero se auto-recupera.
- ⚠️ Calidad/fluidez: encoder de software (usa CPU). No hay aceleración NVENC en el Flatpak. El bitrate actual (~600 kbps) es conservador; se puede subir en  si la red lo permite.
- ⏳ Pareo: identidad reseteada y sesión colgada limpiada; falta entrar al panel y escribir el PIN (ver sección "Pareo" arriba).

## Referencias

- Bazzite: <https://docs.bazzite.gg/Advanced/sunshine/>
- niri / Smithay: LizardByte/Sunshine#5258
- KWin 6.8: `src/wayland_server.cpp` (`allowInterface`), `src/wayland/clientconnection.cpp`
  (`isSandboxed`), `src/plugins/screencast/screencastmanager.cpp` (registro de
  `zkde_screencast_unstable_v1`).
- Sunshine: `docs/configuration.md` (opción `capture`: `portal` para Flatpak),
  `src/platform/linux/portalgrab.cpp`, `src/platform/linux/kwingrab.cpp`.
