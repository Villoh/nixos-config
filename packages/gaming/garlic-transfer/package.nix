{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  asar,
  autoPatchelfHook,
  wrapGAppsHook3,
  python3,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  glib,
  gtk3,
  libdrm,
  libglvnd,
  libgbm,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  nspr,
  nss,
  pango,
  systemdLibs,
  vulkan-loader,
  wayland,
  nix-update-script,
}:

# PS5 save downloader/uploader (Electron + Python backend). The upstream .deb carries its own
# Electron, so it is only patched, not swapped for nixpkgs' (upstream pins an older major).
# Pairing and upload run the Python backend through `pkexec` (ports 1004-1006 are privileged),
# and pkexec resets PATH, so the interpreter is patched in as an absolute path to a Python that
# already has the backend's dependencies. This is also why the AppImage under appimage-run fails:
# its bwrap sandbox blocks setuid, so pkexec cannot work there.
let
  python = python3.withPackages (ps: [
    ps.cryptography
    ps.psutil
  ]);
in
stdenv.mkDerivation (finalAttrs: {
  pname = "garlic-transfer";
  version = "0.4.26";

  src = fetchurl {
    url = "https://github.com/earthonion/GarlicTransfer/releases/download/v${finalAttrs.version}/garlic-transfer_${finalAttrs.version}_amd64.deb";
    hash = "sha256-IE/IFShPmgsz6Ykk2yT1FpWZRBlUu5UsPyqi9+M12h4=";
  };

  nativeBuildInputs = [
    dpkg
    asar
    autoPatchelfHook
    wrapGAppsHook3
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libdrm
    libgbm
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    pango
  ];
  # Loaded with dlopen by Chromium. Without libudev it aborts at start-up (SIGTRAP, no window).
  runtimeDependencies = [
    libglvnd
    systemdLibs
    vulkan-loader
    wayland
  ];

  unpackPhase = "dpkg-deb -x $src .";

  dontWrapGApps = true;
  # resources/poc/local_worker/*.elf is a PS5 payload sent to the console: patching it would
  # corrupt it. Only Electron's own files are patched, in postFixup.
  dontAutoPatchelf = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib $out/bin $out/share
    cp -a opt/GarlicTransfer $out/lib/garlic-transfer
    cp -a usr/share/icons $out/share/icons

    # The sandbox helper needs setuid root, which the store cannot hold.
    rm $out/lib/garlic-transfer/chrome-sandbox

    asar extract $out/lib/garlic-transfer/resources/app.asar app
    substituteInPlace app/electron/paths.cjs \
      --replace-fail "return process.platform === 'darwin' ? selectedMacPython : 'python3';" \
                     "return process.platform === 'darwin' ? selectedMacPython : '${python}/bin/python3';"
    asar pack app $out/lib/garlic-transfer/resources/app.asar

    install -Dm644 usr/share/applications/garlic-transfer.desktop \
      $out/share/applications/garlic-transfer.desktop
    substituteInPlace $out/share/applications/garlic-transfer.desktop \
      --replace-fail "Exec=/opt/GarlicTransfer/garlic-transfer" "Exec=$out/bin/garlic-transfer"

    runHook postInstall
  '';

  postFixup = ''
    autoPatchelf $out/lib/garlic-transfer/garlic-transfer \
      $out/lib/garlic-transfer/chrome_crashpad_handler \
      $out/lib/garlic-transfer/*.so $out/lib/garlic-transfer/*.so.1

    makeWrapper $out/lib/garlic-transfer/garlic-transfer $out/bin/garlic-transfer \
      "''${gappsWrapperArgs[@]}" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          libglvnd
          systemdLibs
          vulkan-loader
          wayland
        ]
      } \
      --add-flags "--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations" \
      --add-flags "--disable-gpu" # shortcut: GBM buffer creation fails on NVIDIA/Wayland; plain forms, so software rendering is enough
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "PS5 save download and upload through Sony's Data Transfer protocol";
    homepage = "https://github.com/earthonion/GarlicTransfer";
    license = lib.licenses.gpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "garlic-transfer";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
