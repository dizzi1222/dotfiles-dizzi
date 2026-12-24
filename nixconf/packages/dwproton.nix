# DWProton 11.0-20 — tool de compatibilidad de Steam para Wuthering Waves 4.0.
#
# WuWa 4.0 necesita los stubs de kernel32 que añade DWProton; GE-Proton11-19
# se mantiene para el resto de juegos/gachas. DWProton no está en nixpkgs:
# se empaqueta el tarball binario oficial de dawn.wine, igual que hace
# nixpkgs con proton-ge-bin, exponiendo la salida `steamcompattool` que usa
# programs.steam.extraCompatPackages.
#
# El flake.lock actual no tiene mkProtonBinDerivation (llegó después a
# nixpkgs), por eso se replica aquí el esquema de su proton-ge-bin.
{ lib, stdenvNoCC, fetchzip }:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "dwproton";
  version = "11.0-20";
  steamDisplayName = "DWProton-11.0-20";
  toolName = "dwproton-${finalAttrs.version}-x86_64";

  src = fetchzip {
    urls = [
      "https://dawn.wine/dawn-winery/dwproton/releases/download/dwproton-${finalAttrs.version}/dwproton-${finalAttrs.version}-x86_64.tar.xz"
      "https://github.com/dawn-winery/dwproton-mirror/releases/download/dwproton-${finalAttrs.version}/dwproton-${finalAttrs.version}-x86_64.tar.xz"
    ];
    hash = "sha256-VxELaxq1UPQdfrIDZZKUmkRxe0zJWCVikNBTihbgwMM=";
  };

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  outputs = [ "out" "steamcompattool" ];

  installPhase = ''
    runHook preInstall

    # No debe instalarse en environments; solo vía programs.steam.extraCompatPackages.
    echo "${finalAttrs.pname} should not be installed into environments. Please use programs.steam.extraCompatPackages instead." > $out

    mkdir $steamcompattool
    ln -s $src/* $steamcompattool
    rm $steamcompattool/compatibilitytool.vdf
    cp $src/compatibilitytool.vdf $steamcompattool

    runHook postInstall
  '';

  preFixup = ''
    substituteInPlace "$steamcompattool/compatibilitytool.vdf" \
      --replace-fail "$toolName" "$steamDisplayName"
  '';

  meta = {
    description = "DWProton 11.0-20 compatibility tool for Steam (kernel32 stubs for Wuthering Waves 4.0)";
    homepage = "https://dawn.wine/dawn-winery/dwproton";
    license = lib.licenses.bsd3;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
