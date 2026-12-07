# Sunshine + Moonlight en Bazzite (KDE Plasma Wayland)

Estado al **2026-12-07**. Host: `dev.lizardbyte.app.Sunshine` (Flatpak de sistema,
versión 2026.914.233613) en Bazzite, sesión **KDE Wayland**.
IP del PC: `10.0.0.23` (`wlp82s0`). Cliente: Moonlight en Android.

## Lo más importante

No era un solo problema: eran **tres fallos encadenados**, y arreglar uno solo no da
video. El orden en que aparecen es el orden en que se diagnostican.

| # | Fallo | Síntoma en el log |
| --- | --- | --- |
| 1 | `capture = kms` sin CAP_SYS_ADMIN | `Failed to gain CAP_SYS_ADMIN` |
| 2 | KWin niega el screencast (Error 503) | `zkde_screencast_unstable_v1 not found` |
| 3 | Certificado de cliente viejo | `Client certificate identity is not enabled` |

Desde el 5 de dic Sunshine arrancaba "bien" (panel, tray, avahi) pero sin video:
`Fatal: Unable to find display or encoder during startup`. Ese mensaje del
troubleshooting apunta a la pantalla o a la GPU, y era falso en ambos casos.

## 1. Captura: de `kms` a `kwin`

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

Fix, en `sunshine/.config/sunshine/sunshine.conf`:

```
capture = kwin
```

Es el camino soportado en KDE: portal **KWin ScreenCast**
(`zkde_screencast_unstable_v1` + PipeWire), captura desde el compositor.

> **Si volvés a niri**: ahí sigue haciendo falta `capture = kms`. niri usa Smithay, no
> wlroots, y `wlgrab` falla al importar los dmabufs
> (LizardByte/Sunshine#5258) → pantalla con líneas horizontales.

## 2. Permiso de KWin (el "Error 503" de Bazzite)

Con `capture = kwin` el log pasa a:

```
Info: Screencasting with KWin ScreenCast
Info: [wayland] Found display [wayland-1]
Error: [kwingrab] zkde_screencast_unstable_v1 not found in registry
Error: [pipewire] Could not find display with name: ''
```

Sunshine crea el archivo de permisos que KWin debería leer, pero lo escribe **dentro del
sandbox** (`/run/user/1000/app/dev.lizardbyte.app.Sunshine/...`), donde KWin no lo ve.

Fix: crear `~/.config/environment.d/98-kwin-no-permission-checks.conf`

```
KWIN_WAYLAND_NO_PERMISSION_CHECKS=1
```

> **Trampa**: `environment.d` lo lee **KWin al iniciar sesión**. Reiniciar Sunshine no
> alcanza — se probó dos veces y el error siguió idéntico. Hace falta
> **cerrar sesión y volver a entrar** (o reboot).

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
# ¿quedó el error de KWin?
grep -c "zkde_screencast_unstable_v1 not found" \
  ~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/sunshine.log

# ¿arrancó un encoder?
grep -E "Encoder \[(nvenc|vaapi|vulkan)\] succeeded|Fatal" \
  ~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/sunshine.log | tail -3

# ¿hay cliente pareado?
jq '.devices | length' \
  ~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/sunshine_state.json
```

Con el pareo hecho, `devices` debe ser > 0. Mientras el log repita el error de `kwingrab`,
la pantalla va a salir negra aunque el pareo esté perfecto.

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
| `sunshine/.config/sunshine/sunshine.conf` | `capture = kwin`, `sunshine_name` |
| `~/.config/environment.d/98-kwin-no-permission-checks.conf` | fix KWin |
| `home/bazzite-install.sh` | bloque post-install idempotente |

Detalle de por qué el config del Flatpak se enlaza al repo: `~/.var/app/.../sunshine` es
symlink a `sunshine/.config/sunshine`, así que lo que se edita en el repo es lo que lee
Sunshine. Si esa ruta se crea como directorio real, el Flatpak genera su propio
`sunshine.conf` con `capture` por defecto y vuelve el fallo 1.

## Estado

- ✅ Captura: `capture = kwin` configurado; **pendiente cerrar sesión** para que KWin lo
  autorice (verificado que sin logout el error sigue).
- ✅ Nombre: Moonlight ya muestra **Linux Bazzite** (`sunshine_name`).
- ⏳ Pareo: identidad reseteada y sesión colgada limpiada; falta entrar al panel y escribir
  el PIN.
- ❌ No verificado todavía: video en Moonlight.

## Referencias

- Bazzite: <https://docs.bazzite.gg/Advanced/sunshine/>
- niri / Smithay: LizardByte/Sunshine#5258
