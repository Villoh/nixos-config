{
  autoPatchelfHook,
  fetchurl,
  lib,
  nix-update-script,
  stdenv,
  stdenvNoCC,
}:

# aria2 fork that Varia now requires (it passes --state-dir, which aria2 1.37 rejects).
# Prebuilt release, so nothing is compiled. Pinned to the version Varia's CI ships.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "aria2-next";
  version = "3.1.4";

  src = fetchurl {
    url = "https://github.com/AnInsomniacy/aria2-next/releases/download/v${finalAttrs.version}/aria2-next-${finalAttrs.version}-linux-x86_64";
    hash = "sha256-wtPqRPs4PgJ+lUrqdoejwHvog9riEhHXRqMgYzZNJwo=";
  };

  dontUnpack = true;
  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/aria2-next
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Maintained fork of aria2 (download utility)";
    homepage = "https://github.com/AnInsomniacy/aria2-next";
    license = lib.licenses.gpl2Plus;
    mainProgram = "aria2-next";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
