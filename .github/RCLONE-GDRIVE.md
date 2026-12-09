# Rclone + Google Drive — configuración completa

> Guía de referencia para los tres remotes de Google Drive (`gdrive`, `gd-musica`,
> `gd-libros`), su montaje en Bazzite y el **client_id propio de OAuth**, que desde
> 2026 es obligatorio porque rclone está retirando el compartido.
>
> Equipo: ThinkPad X1E2 · Bazzite 45 (`ghcr.io/ublue-os/bazzite-deck-nvidia:stable`)

## Inventario actual

| Remote | Punto de montaje | Script | Autostart |
| --- | --- | --- | --- |
| `gdrive` | `~/mi_gdrive` | `~/montar_gdrive.sh` | `montar_gdrive.desktop` |
| `gd-musica` | `~/mi_gdmusica` | `~/montar_gd-musica.sh` | `montar_gd-musica.desktop` |
| `gd-libros` | `~/mi_gdlibros` | `~/montar_gd-libros.sh` | `montar_gd-libros.desktop` |

Fuentes versionadas (symlinks desde `$HOME`):

```text
dotfiles-dizzi/home/montar_gdrive.sh         -> ~/montar_gdrive.sh
dotfiles-dizzi/home/montar_gd-musica.sh      -> ~/montar_gd-musica.sh
dotfiles-dizzi/home/montar_gd-libros.sh      -> ~/montar_gd-libros.sh
dotfiles-dizzi/autostart/.config/autostart/  -> ~/.config/autostart/
```

Archivo de configuración (⚠️ **NUNCA** se versiona: contiene tokens):

```text
~/.config/rclone/rclone.conf
```

> Ojo: `~/mi_gd-musica` (con guion) es una carpeta **vacía y duplicada**; el punto de
> montaje real es `~/mi_gdmusica` (sin guion).

## Comprobar salud de los remotes

```bash
rclone version
rclone listremotes
for r in gdrive gd-musica gd-libros; do echo "--- $r"; rclone lsd "$r:" --max-depth 1; done
```

También sirve para ver el estado de los montajes:

```bash
mountpoint ~/mi_gdrive ~/mi_gdmusica ~/mi_gdlibros
```

## Diagnóstico: síntoma → causa → solución

| Síntoma | Causa | Solución |
| --- | --- | --- |
| `Error 403: rate_limit_exceeded` en el navegador al autorizar | client_id compartido de rclone saturado | client_id propio (§ Crear client_id) |
| `Error 403: access_denied` — *"la app se está probando y solo pueden acceder los verificadores aprobados"* | la pantalla de consentimiento está en **Prueba** y esa cuenta no es usuario de prueba (el dueño del proyecto tampoco entra solo) | **Google Auth Platform → Público → + Añadir usuarios** con el email, o **Publicar aplicación** |
| `Error 401: Request had invalid authentication credentials` | token emitido al client_id retirado | re-autenticar con client_id propio |
| `invalid_grant` | token revocado o caducado (app en modo *Testing*) | re-autenticar + publicar la app |
| `NOTICE: This remote uses rclone's shared Google Drive client_id…` | `client_id` vacío en la config | client_id propio |
| El script dice que montó pero no hay nada en la carpeta | el 401 ocurrió dentro del proceso en background | los tres scripts validan con `rclone lsd` antes de montar |
| El token muere cada ~7 días | proyecto con consent screen *External* + publicación en *Testing*: Google expira el refresh token a los 7 días | **Publicar aplicación** (Google Auth Platform → Público) |

Log del montaje de gdrive:

```bash
tail -f ~/.local/state/rclone/gdrive-mount.log
```

## Crear el client_id propio

Trámite único, ~10 minutos. **No se necesita tarjeta ni los $300 de prueba gratuita**:
la Google Drive API no cobra por el uso que hace rclone. Cualquier cuenta de Google
sirve (no tiene que ser la misma del Drive).

### 1. Proyecto

<https://console.cloud.google.com> → selector de proyecto (arriba) → **New project** →
nombre `rclone-diego` → **Create** → dejar ese proyecto seleccionado.

### 2. Habilitar la API

<https://console.cloud.google.com/apis/library/drive.googleapis.com> → **Enable**.

### 3. Credenciales → pantalla de consentimiento

Menú lateral → **APIs y servicios → Credenciales → Crear credenciales → ID de cliente
de OAuth**. Si pide configurar antes la pantalla de consentimiento:

| Campo | Valor |
| --- | --- |
| ¿Qué API? | Google Drive API |
| ¿A qué datos? | **Datos de los usuarios** (crea un cliente OAuth, no una cuenta de servicio) |
| Nombre de la aplicación | `rclone` |
| Correo de asistencia | tu email |
| **Logotipo** | ⛔ **dejar vacío** |
| Correo de contacto del desarrollador | tu email |
| Público / Audience | **Externo** |

> ⛔ **No subas logotipo.** Subir imagen obliga a pasar por verificación de Google
> (`Después de subir un logotipo, deberás enviar tu app para verificarla`), lo que
> bloquea el flujo durante semanas. Sin logo, no hay verificación.

### 4. Permisos (scopes)

En el paso *Permisos* (o luego en **Acceso a los datos**) añadir:

```text
https://www.googleapis.com/auth/docs
https://www.googleapis.com/auth/drive
https://www.googleapis.com/auth/drive.metadata.readonly
```

Y guardar. Para montar y copiar archivos basta `drive`; `docs` habilita la conversión
de Google Docs y `drive.metadata.readonly` acelera los listados.

### 5. Tipo de cliente

**Tipo de aplicación: Aplicación de escritorio (Desktop app)** → nombre `rclone` →
**Crear**. No usar "Aplicación web": el flujo de escritorio usa loopback en
`http://127.0.0.1:53682/` sin registrar redirect URI.

Al final la consola muestra:

```text
ID de cliente    1234567890-abcdefghijklmnop.apps.googleusercontent.com
Secreto de cliente   GOCSPX-xxxxxxxxxxxxxxxxxxxx
```

### 6. Publicar la app (evita caducidad semanal)

**Público (Audience)** → **Publicar aplicación**.

- Si el botón está gris: **Branding** → rellenar *Página principal de la aplicación*,
  *Enlace a la política de privacidad* y *Dominios autorizados* (un GitHub Pages
  propio sirve) → guardar → volver a *Audience*.
- Con la app publicada y **sin verificar** funciona igual: al autorizar aparece
  `Google no ha verificado esta aplicación` → **Configuración avanzada** →
  **Ir a rclone (no seguro)**.
- En modo *Testing* los tokens caducan **cada 7 días**.

## Aplicar el client_id a los remotes

Respaldar la config primero:

```bash
cp ~/.config/rclone/rclone.conf ~/.config/rclone/rclone.conf.bak
```

Los valores quedan guardados en `~/.api-keys.sh` y `~/.api-keys.ps1` (fuera del repo,
junto al resto de secretos). rclone **no las lee** por sí solo: son respaldo para
restaurar la máquina, hay que pasarlas con `rclone config update`.

### Credenciales por remote

Cada remote puede usar su propio client_id, y conviene hacerlo: el límite de ~10
transacciones/segundo es **por client_id**, no por remote.

| Remote | Cuenta Google | Variable del client_id | Endpoint `rc` | Estado |
| --- | --- | --- | --- | --- |
| `gdrive` | `sanakyds@gmail.com` | `RCLONE_GDRIVE_CLIENT_ID` | `127.0.0.1:5570` | ✅ operativo |
| `gd-musica` | `diegosamuel042@gmail.com` | `RCLONE_GDMUSICA_CLIENT_ID` | `127.0.0.1:5572` | ✅ operativo |
| `gd-libros` | `baneadoporquezy@gmail.com` | `RCLONE_GDLIBROS_CLIENT_ID` | `127.0.0.1:5574` | ✅ operativo |

Cada remote usa el client_id de la cuenta dueña de **su** Drive. Autorizar `gd-libros`
con la sesión de `sanakyds` enlaza el Drive equivocado, así que hay que entrar con la
cuenta correcta en el navegador.

Actualizar los remotes sin pasar por el asistente interactivo:

```bash
source ~/.api-keys.sh

rclone config update gdrive    client_id="$RCLONE_GDRIVE_CLIENT_ID" \
                               client_secret="$RCLONE_GDRIVE_CLIENT_SECRET" --non-interactive

rclone config update gd-musica client_id="$RCLONE_GDMUSICA_CLIENT_ID" \
                               client_secret="$RCLONE_GDMUSICA_CLIENT_SECRET" --non-interactive

rclone config update gd-libros client_id="$RCLONE_GDLIBROS_CLIENT_ID" \
                               client_secret="$RCLONE_GDLIBROS_CLIENT_SECRET" --non-interactive
```

Re-autenticar (una vez por remote; cada uno pide su propio consentimiento):

```bash
for r in gdrive gd-musica gd-libros; do rclone config reconnect "$r:"; done
```

En el asistente: reemplazar token → `y`, usar navegador → `y`, autorizar en el
navegador. Si el navegador no abre solo: añadir `--auth-no-open-browser` y pegar la
URL a mano.

Verificación final — sin `NOTICE` del client_id compartido y sin 401:

```bash
for r in gdrive gd-musica gd-libros; do echo "--- $r"; rclone lsd "$r:" | head -3; done
```

## Montajes

Los scripts `~/montar_g*.sh` son el mecanismo actual; se lanzan al iniciar sesión
desde `~/.config/autostart/*.desktop` (symlinks a `dotfiles-dizzi/autostart/`).

| Script | Montaje | Endpoint `rc` | Comportamiento |
| --- | --- | --- | --- |
| `montar_gdrive.sh` | `~/mi_gdrive` | `5570` | valida auth con `rclone lsd`, `--vfs-cache-mode full`, `--daemon --daemon-wait 20s`, log en `~/.local/state/rclone/gdrive-mount.log` |
| `montar_gd-musica.sh` | `~/mi_gdmusica` | `5572` | valida auth, `fusermount -u` previo, `--stats 30s`, log en `~/.local/state/rclone/gd-musica.log` |
| `montar_gd-libros.sh` | `~/mi_gdlibros` | `5574` | valida auth (incluye aviso específico de `403 access_denied`), log en `~/.local/state/rclone/gd-libros.log` |

Los tres comparten: caché VFS limitada a `2G` / `24h`, `--rc` en un puerto propio y log
persistente, así que un fallo de OAuth se ve en el log en vez de dejar la carpeta vacía.

Los montajes **no persisten**: si la carpeta aparece vacía, volver a lanzar el script.

Desmontar a mano:

```bash
fusermount -u ~/mi_gdrive      # o -uz (lazy) si está ocupado
```

Un montaje **obsoleto** (token caducado: el directorio existe pero `ls` da `Error de
entrada/salida`) hay que desmontarlo antes de volver a montar, o el script contestará
"ya está montado" y seguirá roto.

> En el setup viejo de NixOS (`nixconf/`) el montaje lo hacían unidades
> `systemd.user.services.rclone-mount-*` con `Restart=on-failure`. En Bazzite esas
> unidades **no existen** (`systemctl --user | grep rclone` sale vacío): manda el
> autostart de XDG.

## Monitorear la conexión

### ¿Está montado y el token vive?

```bash
mountpoint ~/mi_gdrive ~/mi_gdmusica ~/mi_gdlibros
pgrep -af "rclone mount"
for r in gdrive gd-musica gd-libros; do rclone about "$r:" | head -2; done   # cuota: si responde, el OAuth está sano
```

Un `401` / `invalid_grant` es token caducado, no un problema de montaje. Un montaje que
existe pero da `Error de entrada/salida` al hacer `ls` es **obsoleto**: desmontar y
volver a lanzar el script.

### Puertos de control por remote

| Remote | Endpoint `rc` |
| --- | --- |
| `gdrive` | `127.0.0.1:5570` |
| `gd-musica` | `127.0.0.1:5572` |
| `gd-libros` | `127.0.0.1:5574` |

### Desde el navegador

El endpoint `rc` del montaje solo acepta **POST** con JSON, así que abrir la URL a pelo
devuelve `404`. Para verlo en vivo desde terminal:

```bash
watch -n5 'curl -s -X POST http://127.0.0.1:5572/vfs/stats'   # caché y subidas
curl -s -X POST http://127.0.0.1:5572/core/stats              # bytes y velocidad
```

Para un panel real en el navegador, levantar el **Web GUI** de rclone (proceso aparte):

```bash
rclone rcd --rc-web-gui --rc-web-gui-no-open-browser \
  --rc-addr 127.0.0.1:5573 --rc-no-auth
```

```text
http://127.0.0.1:5573/
```

Desde ahí se exploran los remotes, se navega el contenido del Drive, se lanzan copias y
se ven los jobs. Ojo: ese panel es su propio proceso `rcd`; las estadísticas del *mount*
siguen saliendo de los puertos 5570/5572/5574 del punto anterior.

- Solo localhost: `--rc-no-auth` desactiva la autenticación del panel. No exponerlo a la red.
- Parar el panel: `pkill -f "rclone rcd"`.

Navegar el Drive sin montar nada:

```bash
rclone serve http gd-musica: --addr 127.0.0.1:8080
```

### Logs y consumo

```bash
tail -f ~/.local/state/rclone/gd-musica.log     # --stats 30s, montajes y errores
du -sh ~/.cache/rclone/vfs ~/.cache/rclone/vfsMeta
ss -tpn 2>/dev/null | grep rclone
```

## Reglas a respetar

1. **`rclone.conf` nunca se versiona.** Contiene `access_token` y `refresh_token`. Si
   se necesita respaldo, hacerlo fuera del repo (ver `~/.api-keys.sh` para secretos).
2. **No editar los tokens a mano** ni intentar "arreglarlos": la re-autenticación
   exige interacción en el navegador.
3. **No usar `stow --adopt`** con `~/.config/autostart/`: los `.desktop` viven en el
   repo y el symlink va en el otro sentido.
4. **Un token por remote.** Cada remote tiene su propio token aunque compartan
   `client_id`; re-autenticar uno no arregla los demás.
5. **Un client_id por cuenta.** `gdrive` → `sanakyds@gmail.com`, `gd-musica` →
   `diegosamuel042@gmail.com`, `gd-libros` → `baneadoporquezy@gmail.com`. El límite de
   ~10 transacciones/segundo es por client_id. Al autorizar en el navegador hay que
   entrar con la cuenta dueña de **ese** Drive, no con cualquier otra.

## Restaurar en una máquina nueva

1. Instalar rclone (`brew install rclone` o el binario oficial).
2. Recuperar `~/.config/rclone/rclone.conf` desde el respaldo privado.
3. Si el token ya no vale: crear client_id (§ Crear client_id) y repetir
   `rclone config update` + `rclone config reconnect`.
4. Restaurar el autostart y los scripts:

   ```bash
   cd ~/dotfiles-dizzi && stow local autostart   # según el paquete correspondiente
   ```

5. Comprobar con `rclone lsd` en los tres remotes.

## Referencias (documentación oficial consultada)

| Fuente | Qué se sacó de ahí |
| --- | --- |
| <https://rclone.org/drive/> | Backend Google Drive: opciones `client_id`, `scope`, flujo de `rclone config` |
| <https://rclone.org/drive/#making-your-own-client-id> | Procedimiento exacto para crear el client_id: tipo **Desktop app**, scopes `docs` + `drive` + `drive.metadata.readonly`, aviso de no subir logo, publicación para evitar el refresco semanal |
| <https://rclone.org/rc/> | Endpoint `--rc` y llamadas `vfs/stats`, `core/stats` (solo POST) |
| <https://rclone.org/commands/rclone_rcd/> | Web GUI (`--rc-web-gui`, `--rc-web-gui-no-open-browser`) |
| <https://developers.google.com/identity/protocols/oauth2> | *"A Google Cloud Platform project with an OAuth consent screen configured for an external user type and a publishing status of Testing is issued a refresh token expiring in 7 days"* — también el límite de 100 refresh tokens por cuenta y client_id |
| <https://console.cloud.google.com> | Pantallas usadas: *Google Auth Platform* → Descripción general / Información de la marca / Público / Clientes / Acceso a los datos |

Nota de honestidad: la causa del `403 access_denied` **no** salió de la doc de rclone,
salió del propio mensaje del navegador y de la consola (*Público → Usuarios de prueba*),
y se confirmó arreglándolo en vivo.

