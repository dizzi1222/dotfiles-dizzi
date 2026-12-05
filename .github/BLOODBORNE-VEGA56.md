# Bloodborne (bbport) — CONFIG · Radeon RX Vega 56 (eGPU)

Configuración de la Vega al 2026-12-05. **Casi 60 FPS, todavía no fijos.**

## Lo más importante

La ARZOPA va conectada al **HDMI de la laptop, no al de la eGPU**. El juego se sigue
dibujando en la Vega.

La causa no está confirmada. La sospecha es que, como el escritorio (KWin) dibuja en la
gráfica Intel, con la pantalla en la eGPU la imagen va y vuelve por Thunderbolt. La medición
del tráfico PCIe no lo mostró con claridad.

| Dónde estaba la pantalla | FPS |
| --- | --- |
| ARZOPA en el HDMI de la eGPU | 30–45 |
| Pantalla de la laptop | 50–60 |
| ARZOPA en el HDMI de la laptop (actual) | 43–60 según la zona |

## Qué esperar según la zona

| Objetos en pantalla | FPS | Qué limita |
| --- | --- | --- |
| ~540 | 59–60 | casi nada |
| ~700–850 | ~50 | procesador y Vega |
| ~1000 o más | 43–45 | procesador (hilo `GpuComm` del port) |

En las zonas pesadas bajar el preset o la resolución casi no ayuda. Durante unos 10 minutos
de juego no hubo throttling térmico: CPU a 3.6–4.1 GHz y Vega al 91–99 % con 134–155 W.

## Hardware de referencia

| Item | Valor |
| --- | --- |
| GPU | AMD Radeon RX Vega 56 (RADV VEGA10), 8 GB, eGPU por Thunderbolt 40 Gb/s, límite 245 W |
| Driver | Mesa 26.3.1 · Vulkan 1.4.363 |
| CPU | i7-9850H · perfil `throughput-performance-bazzite` (no sobrevive al reinicio) |
| Pantalla | ARZOPA 1920x1080 a 144 Hz, escala KDE 100 % |
| Port | Bloodborne Hunter's Atlas (AppImage) |

## Valores clave

`bbport.ini`

```ini
upscaler=fsr3
preset=2            # Balanced: escena 1130x635 -> 1920x1080
output_res=1920x1080
frame_gen=off
live_resolution=0
object_motion=0
model_lod=0
effect_dof=1
effect_ssao=1
effect_bloom=1
effect_motion_blur=0
effect_dynamic_shadows=0
effect_ssr=0
```

`settings.json` (launcher): `fps_mode=60`, `fps_limit=0`, `present_mode=Mailbox`, `fullscreen=true`.

`input.ini`: intercambia L3 y flecha derecha (flecha derecha = mapa, LS = cambiar arma).

## Restaurar

Los archivos de config no están en este repo, están en Drive. Con el juego cerrado:

```sh
rclone copy "gd-musica:[Juegos]/Bloodborne (PC)/CONFIG-VEGA56-20261205" /tmp/bb-vega56
cd /tmp/bb-vega56
cp bbport.ini input.ini mods.json patches.json ~/.local/share/bbport-atlas/
cp settings.json ~/.config/bbport-launcher/
```

`settings.json` va sin usuario ni contraseña del modo online: hay que volver a iniciar sesión.

## Descartado

- Perfil Low-VRAM (`BB_LOW_VRAM=1`) a 540p: el cazador se ve deformado y casi no gana FPS.
