#!/usr/bin/env python3
import evdev, uinput, sys, signal

DEV_PATH = '/dev/input/event12'  # M190

dev = evdev.InputDevice(DEV_PATH)
print(f"Grabbing {dev.name} at {DEV_PATH}...")
dev.grab()

# Mapeo evdev -> uinput (usando constantes numéricas directas para evitar mismatch)
# Obtenemos los códigos numéricos de uinput
BTN_LEFT = uinput.BTN_LEFT
BTN_RIGHT = uinput.BTN_RIGHT
BTN_MIDDLE = uinput.BTN_MIDDLE
BTN_SIDE = uinput.BTN_SIDE
BTN_EXTRA = uinput.BTN_EXTRA
REL_WHEEL = uinput.REL_WHEEL
REL_HWHEEL = uinput.REL_HWHEEL
ABS_X = uinput.ABS_X
ABS_Y = uinput.ABS_Y

# Tabla de traducción: evdev_code -> uinput_code
EVDEV_TO_UINPUT = {
    # Botones
    272: BTN_LEFT,      # BTN_LEFT
    273: BTN_RIGHT,     # BTN_RIGHT
    274: BTN_MIDDLE,    # BTN_MIDDLE
    275: BTN_SIDE,      # BTN_SIDE
    276: BTN_EXTRA,     # BTN_EXTRA
    # Relativos (scroll)
    8: REL_WHEEL,       # REL_WHEEL
    11: REL_HWHEEL,     # REL_HWHEEL
    # Absolutos (movimiento) - el M190 reporta absolutos
    0: ABS_X,           # ABS_X
    1: ABS_Y,           # ABS_Y
}

events = (
    uinput.ABS_X + (0, 32767, 0, 0),
    uinput.ABS_Y + (0, 32767, 0, 0),
    uinput.BTN_LEFT,
    uinput.BTN_RIGHT,
    uinput.BTN_MIDDLE,
    uinput.BTN_SIDE,
    uinput.BTN_EXTRA,
    uinput.REL_WHEEL,
    uinput.REL_HWHEEL,
)
ui = uinput.Device(events, name="M190-virtual", version=1)
print("Forwarding M190 → uinput (M190 físico ya no controla Plasma directamente)")

def cleanup(*_):
    dev.ungrab()
    ui.destroy()
    sys.exit(0)

signal.signal(signal.SIGINT, cleanup)
signal.signal(signal.SIGTERM, cleanup)

try:
    for e in dev.read_loop():
        if e.type == evdev.ecodes.EV_KEY and e.code in EVDEV_TO_UINPUT:
            ui.emit(EVDEV_TO_UINPUT[e.code], e.value)
            ui.syn()
        elif e.type == evdev.ecodes.EV_REL and e.code in EVDEV_TO_UINPUT:
            ui.emit(EVDEV_TO_UINPUT[e.code], e.value)
            ui.syn()
        elif e.type == evdev.ecodes.EV_ABS and e.code in EVDEV_TO_UINPUT:
            ui.emit(EVDEV_TO_UINPUT[e.code], e.value)
            ui.syn()
except Exception as ex:
    print(f"Error: {ex}")
    cleanup()
