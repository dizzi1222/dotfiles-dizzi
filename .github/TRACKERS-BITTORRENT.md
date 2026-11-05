# Trackers BitTorrent — fuentes y uso

> Referencia rápida de dónde salen las listas de trackers públicos, cómo
> refrescarlas y cómo aplicarlas en Transmission / qBittorrent.

## Fuentes canónicas

### 1. `ngosang/trackerslist` (GitHub)

La referencia de facto. Un bot prueba cada tracker varias veces al día y
publica solo los que responden.

| Archivo | Contenido |
| --- | --- |
| `trackers_best.txt` | Los ~20 mejores (recomendado para pegar a mano) |
| `trackers_all_udp.txt` | Todos los UDP |
| `trackers_all_http.txt` | Todos los HTTP |
| `trackers_all_https.txt` | Todos los HTTPS |
| `trackers_all.txt` | Todo mezclado |

```
https://raw.githubusercontent.com/ngosang/trackerslist/master/trackers_best.txt
https://raw.githubusercontent.com/ngosang/trackerslist/master/trackers_all_udp.txt
https://raw.githubusercontent.com/ngosang/trackerslist/master/trackers_all.txt
```

Repo: <https://github.com/ngosang/trackerslist>

### 2. `newtrackon.com`

Verificador en vivo: dice si un tracker responde **ahora mismo**.

```
https://newtrackon.com/list          # web, con estado por tracker
https://newtrackon.com/api/stable    # API: solo estables
https://newtrackon.com/api/udp       # API: solo UDP
https://newtrackon.com/api/live      # API: todos los vivos
```

## Refrescar la lista local

```bash
# los 20 mejores, listos para pegar
curl -s https://raw.githubusercontent.com/ngosang/trackerslist/master/trackers_best.txt \
  | grep -v '^$'

# guardarlos
curl -s https://raw.githubusercontent.com/ngosang/trackerslist/master/trackers_best.txt \
  | grep -v '^$' > ~/trackers_best.txt
```

## Aplicarlos

### Transmission (Flatpak en Bazzite)

No tiene auto-añadido: hay que pegarlos a mano.

1. Seleccionar el torrent → **Propiedades**.
2. Pestaña **Rastreadores** → **Añadir**.
3. Pegar uno por uno (Transmission añade una línea por tracker).

Los trackers añadidos **no se guardan** si el torrent ya estaba en la lista
desde el `.torrent` original: se pierden al reiniciar Transmission salvo que
se marque el torrent como propio o se edite el `.torrent`.

### qBittorrent

Sí acepta lista automática:

**Opciones → BitTorrent → "Añadir trackers automáticamente a torrents
públicos"** y pegar la URL raw de `trackers_best.txt`.

## Notas

- Un torrent **sin tracker vivo** igual funciona si tiene **DHT + PEX**
  activados: encuentra peers por su cuenta.
- El error de Transmission `IPv4 connection failed` en un tracker UDP suele
  ser intermitente (tracker saturado o ISP bloqueando UDP), no un tracker
  muerto. Comprobar en `newtrackon.com` antes de descartarlo.
- Añadir 20 trackers muertos no ayuda y ensucia el panel: usar la lista
  verificada, no una copia vieja.
