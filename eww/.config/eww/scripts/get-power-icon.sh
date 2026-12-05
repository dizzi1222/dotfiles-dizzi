#!/bin/bash
# Devuelve el icono basado en el perfil de energía activo.
# Orden: perfil de tuned (/etc/tuned/active_profile, lectura barata) > governor.
# En Bazzite no hay CLI de power-profiles-daemon; el perfil lo manda tuned-ppd.

PROFILE=$(cat /etc/tuned/active_profile 2>/dev/null)
case "$PROFILE" in
    *powersave*)                           GOVERNOR="powersave" ;;
    *balanced*)                            GOVERNOR="balanced" ;;
    *throughput*|*latency*|*accelerator*)  GOVERNOR="performance" ;;
    *)                                     GOVERNOR=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null) ;;
esac

case "$GOVERNOR" in
    powersave)
        # Modo Ahorro (Low Power)
        echo "󰂄"
        ;;
    balanced)
        # Modo Equilibrado
        echo "󰗑"
        ;;
    performance)
        # Modo Juego/Rendimiento (Performance/Optimized)
        echo ""
        ;;
    *)
        # Fallback (Icono de batería genérico si falla)
        echo "󱊡"
        ;;
esac
