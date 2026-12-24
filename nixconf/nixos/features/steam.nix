{ config, pkgs, ... }:

{
  # ── Steam ──────────────────────────────────────────────────
  programs.steam = {
    enable = true;
    # DWProton 11.0-20 (WuWa 4.0): stubs de kernel32 que ACE exige desde el
    # parche 4.0. GE-Proton11-19 se conserva para el resto de juegos/gachas.
    # El paquete (packages/dwproton.nix) expone la salida `steamcompattool`
    # que el módulo añade a STEAM_EXTRA_COMPAT_TOOLS_PATHS.
    extraCompatPackages = [ pkgs.dwproton ];
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
  };

  # ── Gaming packages ────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    # Launchers
    steam
    lutris
    heroic

    # Wine
    wine
    winetricks
    wineWow64Packages.stable
    wineWow64Packages.unstable
    wine64Packages.stable

    # Performance
    gamemode
    mangohud
    gamescope

    # Cloud gaming / streaming
    # sunshine  # ← movido a services.sunshine (remote-control.nix) con capSysAdmin
    moonlight-qt

    # Compatibility layers
    protonup-qt
    dxvk
    vkd3d-proton

    # Emulators
    dolphin-emu
    ryubing
    snes9x
    rpcs3
    cemu
    xemu
    mgba
    dosbox
    melonds

    # Minecraft
    prismlauncher
    modrinth-app-unwrapped

    # More Games
    (pkgs.callPackage ../pkgs/pokemmo-flatpak.nix { })
    # (pkgs.callPackage ../pkgs/pokemmo-launcher.nix { })
    # pokemmo-installer

    # Misc gaming
    protontricks

    # WuWa (local/.local/bin/juegos/wuwa.sh): recoloca ventanas fuera de
    # pantalla y calcula el ancho de escritorio; útiles también en XWayland.
    wmctrl
    xrandr
  ];

  # ── Gamemode ───────────────────────────────────────────────
  programs.gamemode.enable = true;

  # wuwa.sh lanza el cliente directo (sin Steam) y respeta $WUWA_PROTON;
  # apunta al mismo DWProton del store que usa Steam. En Bazzite/Arch/CachyOS
  # no está definida y wuwa.sh cae a compatibilitytools.d/dwproton-11.0-20.
  environment.sessionVariables.WUWA_PROTON =
    "${pkgs.dwproton.steamcompattool}/proton";

}
