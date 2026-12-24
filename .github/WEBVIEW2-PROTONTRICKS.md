# WebView2 + Protontricks en prefijos Proton (Epic Seven / STOVE y Wuthering Waves)

Estado al **2026-12-23**. Bazzite con Steam/Protontricks Flatpak **1.15.2**,
Arch/CachyOS con `protontricks` desde AUR y NixOS con `protontricks` nativo de
nixpkgs-unstable (**1.15.2**). Prefijo de Epic Seven / STOVE (`5019180`) en
`/run/media/diego/Linux Hynix/SteamLibrary/steamapps/compatdata/5019180`.

## Lo más importante

Son **dos juegos con necesidades distintas**; no hay que mezclar sus pasos:

| Juego | AppID | WebView2 | Cómo se lanza |
| --- | --- | --- | --- |
| Epic Seven / STOVE | `5019180` | **Sí** requiere Microsoft Edge WebView2 x64 instalado en el prefijo | `protontricks-launch` para instalar; lanzar desde Steam |
| Wuthering Waves | `3513350` | **No** usa el instalador externo: incluye `KRWebViewRuntime` | `wuwa.sh` + `wuwa-launch` + `DWProton 11.0-20` |

- En Epic Seven/STOVE el instalador de WebView2 bajo Wine a veces copia los
  archivos pero **no escribe las claves de `EdgeUpdate`** que consulta el SDK.
  El resultado es `Fail to initialize ViewUI. WebView rumtime is not available.`
  (`STOVE_INITIALIZE Code -80`). Hay que ejecutar el instalador en el prefijo y
  asegurar `pv` (y `EBWebView`) en `Clients` / `ClientState`, en 64 bits y
  `WOW6432Node`.
- En Wuthering Waves el fallo de launcher no se arregla instalando Edge WebView2:
  el juego trae su propio `KRWebViewRuntime`. El problema estaba en `wuwa.sh`
  (ruta de prefijo/juego y ejecución del wrapper), no en un runtime ausente.
- Protontricks Flatpak debe estar en **>= 1.15.1** y con acceso a `home`
  (`flatpak override --user --filesystem=home ...`). Sin eso aparece
  `FileNotFoundError: .../appcache/appinfo.vdf` por la caché dividida de Steam.
- `WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS` se pasa **al proceso del juego** (opción
  de lanzamiento de Steam o variable del comando), nunca en `environment.d`.

## Epic Seven / STOVE (5019180)

### 1. Prerrequisitos de Protontricks

En Bazzite (Flatpak):

```bash
flatpak update -y com.github.Matoking.protontricks
# Si no está instalado:
# flatpak install -y flathub com.github.Matoking.protontricks
flatpak override --user --filesystem=home com.github.Matoking.protontricks
```

`>= 1.15.1` corrige la lectura de `appinfo.vdf` con Steam dividido entre
`~/.local/share/Steam` y otra biblioteca. El `override` permite que el Flatpak
lea el instalador de `~/Descargas` (el manifiesto ya monta `home`, pero el
override explícito evita que se pierda entre actualizaciones).

En Arch/CachyOS:

```bash
yay -S --needed protontricks
```

Alternativa temporal si no se puede actualizar Protontricks Flatpak: pasar
`PROTON_VERSION="GE-Proton11-19-x86_64"` delante de `flatpak run` para saltar la
lectura de `appinfo.vdf`. Es un parche, no reemplaza actualizar a 1.15.1+.

### 2. Instalar el Evergreen Standalone Installer x64

Descargar el instalador oficial x64 (si no existe ya en `~/Descargas`):

```bash
curl -fL -o ~/Descargas/MicrosoftEdgeWebView2RuntimeInstallerX64.exe \
  "https://go.microsoft.com/fwlink/?linkid=2124701"
```

Ejecutarlo **dentro del prefijo 5019180** (no en `~/.wine`):

```bash
protontricks-launch --appid 5019180 \
  ~/Descargas/MicrosoftEdgeWebView2RuntimeInstallerX64.exe /silent /install
```

Con Protontricks solo Flatpak:

```bash
flatpak run --command=protontricks-launch com.github.Matoking.protontricks \
  --appid 5019180 \
  ~/Descargas/MicrosoftEdgeWebView2RuntimeInstallerX64.exe /silent /install
```

O usando el helper del repo, que además inyecta el registro:

```bash
source ~/scripts/lib/webview2.sh
install_webview2_prefix 5019180
```

El helper acepta otro instalador como segundo argumento y la variable
`WEBVIEW2_PV` como versión de reserva (`159.0.4402.78`).

### 3. Claves de registro que deben quedar

Instalar WebView2 crea los binarios en
`C:\Program Files (x86)\Microsoft\EdgeWebView\Application\<versión>`, pero bajo
Wine pueden faltar las claves que el loader de WebView2 y STOVE consultan. El
`pv` es la versión instalada (en este equipo quedó `159.0.4402.78`).

| Clave (HKCU y HKLM, vista normal y `WOW6432Node`) | Valor | Dato |
| --- | --- | --- |
| `...\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}` | `pv` | `159.0.4402.78` |
| `...\Microsoft\EdgeUpdate\ClientState\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}` | `pv` | `159.0.4402.78` |
| `...\Microsoft\EdgeUpdate\ClientState\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}` | `EBWebView` | `C:\Program Files (x86)\Microsoft\EdgeWebView\Application\159.0.4402.78` |

`...` es `Software` para la vista de 64 bits y `Software\WOW6432Node` para la de
32 bits. El helper `install_webview2_prefix` escribe estas ramas en `HKCU` y
`HKLM`; si se hace a mano, la clave que desbloquea STOVE es la de `ClientState`
(`EBWebView` + `pv`) y las de `Clients` (`pv`):

```bash
APPID=5019180
GUID='{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
PV='159.0.4402.78'
WEBVIEW_DIR='C:\Program Files (x86)\Microsoft\EdgeWebView\Application\'"$PV"

for hive in HKCU HKLM; do
  for view in '' 'WOW6432Node\'; do
    base="$hive\\Software\\${view}Microsoft\\EdgeUpdate"
    protontricks -c "wine reg add '$base\\Clients\\$GUID' /v pv /t REG_SZ /d '$PV' /f" "$APPID"
    protontricks -c "wine reg add '$base\\ClientState\\$GUID' /v pv /t REG_SZ /d '$PV' /f" "$APPID"
    protontricks -c "wine reg add '$base\\ClientState\\$GUID' /v EBWebView /t REG_SZ /d '$WEBVIEW_DIR' /f" "$APPID"
  done
done
```

> Si `protontricks` es el Flatpak y no está el wrapper del sistema, usar
> `flatpak run --command=protontricks com.github.Matoking.protontricks` en su lugar.

### 4. Opciones de lanzamiento en Steam

Solo si hay ventana blanca/negra o `msedgewebview2.exe` se cierra solo:

```
WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS="--no-sandbox --disable-gpu" %command%
```

No exportar esta variable en `~/.config/environment.d`: debe aplicarse únicamente
al proceso del juego (o al lanzador, en Wuthering Waves).

### Evidencia de que quedó bien

En el log de STOVE dentro del prefijo
(`.../compatdata/5019180/pfx/drive_c/users/steamuser/AppData/Local/STOVEPCSDK3/logs/STOVE_EPIC7/BaseSDK_*.log`):

- Antes: `Failed to initialize ViewUISDK ... WebView rumtime is not available.`
- Después: `Success to initialize ViewUISDK.` y `Base_SetGameProfile ... world_global`.
- El aviso `This feature is not supported in the current country.` sigue
  apareciendo, pero **no es fatal**: el juego alcanza el perfil y entra.

## Wuthering Waves (3513350) — no usa el instalador externo

Wuthering Waves incluye su propio `KRWebViewRuntime` en el juego y se lanza con
`wuwa.sh` + `wuwa-launch` + `dwproton-11.0-20-x86_64` (AppID `3513350`). **No**
hay que instalar `MicrosoftEdgeWebView2RuntimeInstallerX64.exe` en su prefijo.

Desde el parche 4.0, ACE necesita stubs de API de `kernel32.dll` que faltan en
`GE-Proton11-19` (provoca `Código de error [40]: error al cargar kernel32.dll`).
`DWProton 11.0-20` añade esos stubs. El tarball `dwproton-11.0-20-x86_64` está
extraído en `/run/media/diego/Linux Hynix/SteamLibrary/compatibilitytools.d/` y
enlazado en `~/.local/share/Steam/compatibilitytools.d/dwproton-11.0-20` para no
llenar `/var/home`.

El fallo de launcher se debía a `wuwa.sh`:

- `STEAM_COMPAT_INSTALL_PATH` debe ser el directorio del juego
  (`.../steamapps/common/Wuthering Waves`), no la raíz de la biblioteca
  (`.../SteamLibrary`): `wuwa-launch` le concatena `/Wuthering Waves Game/...`.
- El wrapper debe recibir el runner de Proton (DWProton/GE-Proton) como comando:
  `"$WUWA_FIX_DIR/wuwa-launch" "$PROTON" run "launcher.exe"`. Llamar directamente
  a `launcher.exe` termina en `/usr/bin/wine` (binfmt `windowsPE`), no en el runner de Proton.
- `WUWA_LAUNCHER_WINDOW=0` (sin `WUWA_LAUNCHER_WINDOW_ARGS`) y, solo para el
  launcher:
  `WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS="--disable-gpu --disable-gpu-compositing"`.
- Si el log de `KRLauncher` dice `KRWebViewRuntime` no encontrado, revisar el
  prefijo/ruta de lanzamiento, no instalar el runtime de Microsoft.

## Bazzite: automatización en el instalador

`home/bazzite-install.sh` añade, dentro del bloque Flatpak, un `gum confirm`
opcional que:

1. Actualiza o instala `com.github.Matoking.protontricks` (sistema o usuario).
2. Aplica `flatpak override --user --filesystem=home com.github.Matoking.protontricks`.
3. Pregunta (otra vez, solo si aceptas) si instalar WebView2 en `5019180` con
   `install_webview2_prefix`; nunca lo ejecuta de forma desatendida.

En Arch/CachyOS, los scripts de Fase 2 instalan `protontricks` desde AUR con
`yay` y cargan el mismo helper. Para usarlo manualmente:

```bash
source ~/scripts/lib/webview2.sh
install_webview2_prefix 5019180
```

`home/HYPER-arch-INSTALL.sh` sigue siendo solo Fase 1 (chroot): habilita
`multilib` y agrega `vulkan-icd-loader lib32-vulkan-icd-loader`; no toca Flatpak,
Steam ni prefijos.

### NixOS (`nixconf`)

No usa instaladores imperativos: `nixconf/nixos/features/steam.nix` incluye
`protontricks` nativo de nixpkgs-unstable (**1.15.2**), que ya trae
`protontricks-launch`. El helper detecta el binario nativo antes de Flatpak y no
necesita `flatpak override --filesystem=home`. `nixconf/home-manager/home.nix`
enlaza `~/scripts` → `home/scripts` y `~/.local/bin` → `local/.local/bin`, así
que el helper y `wuwa` quedan disponibles tras el rebuild. `steam.nix` añade
`wmctrl` y `xrandr` para la reubicación de ventanas/monitores de `wuwa.sh`.

```bash
source ~/scripts/lib/webview2.sh
install_webview2_prefix 5019180
```

## Mantenimiento seguro de `libraryfolders.vdf` y bibliotecas

Steam debe estar **cerrado** antes de mover carpetas, editar manifiestos `.acf` o
quitar entradas duplicadas de `libraryfolders.vdf` (por ejemplo
`/run/media/system/Marian/SteamLibrary` frente a
`/run/media/diego/Marian/SteamLibrary`). Con Steam abierto sobrescribe el archivo
y el resultado es impredecible.

```bash
steam -shutdown
pgrep -a steam || true          # esperar a que no quede proceso
cp ~/.local/share/Steam/steamapps/libraryfolders.vdf \
  ~/libraryfolders.vdf.bak-$(date +%F)
```

Después de editar (o mover un juego con Steam cerrado):

1. Verificar que la ruta que se conserva existe y está montada.
2. No borrar entradas de unidades que sí tienen juegos; quitar solo duplicados o
   rutas inexistentes.
3. Abrir Steam, comprobar que las bibliotecas aparecen y que
   `protontricks -l` ya no muestra `Steam library folder ... does not exist`.

## Verificación rápida

```bash
# Versión de Protontricks (>= 1.15.1)
flatpak info com.github.Matoking.protontricks | grep -E 'Versión|Version'
# Permiso de home
flatpak override --user --show com.github.Matoking.protontricks

# Versión WebView2 instalada en el prefijo
ls "/run/media/diego/Linux Hynix/SteamLibrary/steamapps/compatdata/5019180/pfx/drive_c/Program Files (x86)/Microsoft/EdgeWebView/Application"

# pv / EBWebView en el registro del prefijo
protontricks -c 'wine reg query "HKCU\Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" /v pv' 5019180
protontricks -c 'wine reg query "HKCU\Software\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" /v pv' 5019180
protontricks -c 'wine reg query "HKLM\Software\WOW6432Node\Microsoft\EdgeUpdate\ClientState\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" /v EBWebView' 5019180
```

Y en Steam/Epic Seven: `Success to initialize ViewUISDK.` en el log de STOVE.

## Archivos tocados

| Archivo | Qué |
| --- | --- |
| `.github/WEBVIEW2-PROTONTRICKS.md` | Este documento |
| `home/scripts/lib/webview2.sh` | Helper `install_webview2_prefix <APPID>` |
| `home/bazzite-install.sh` | Confirmación opcional de Protontricks, override y WebView2 |
| `home/fase2-HyprInstall-CachyOS-Edition.sh` | `protontricks` por `yay` + helper |
| `home/fase2-HyprInstall-full.sh` | Igual que la edición CachyOS |
| `home/HYPER-arch-INSTALL.sh` | `multilib` + `vulkan-icd-loader` base |
| `local/.local/bin/juegos/wuwa.sh` | Ruta de juego/prefijo y lanzamiento con GE-Proton/DWProton |
| `nixconf/nixos/features/steam.nix` | Dependencias `wmctrl` y `xrandr` para `wuwa.sh` en NixOS |

## Referencias

- Microsoft Edge WebView2: <https://developer.microsoft.com/en-us/microsoft-edge/webview2/>
- Evergreen Standalone Installer x64: <https://go.microsoft.com/fwlink/?linkid=2124701>
- Protontricks: <https://github.com/Matoking/protontricks>
- `wuwa-launch`: `~/.local/share/linux-game-fixes/wuthering-waves/README.md`
- Estilo de notas: `.github/SUNSHINE-BAZZITE.md`, `.github/BLOODBORNE-VEGA56.md`
