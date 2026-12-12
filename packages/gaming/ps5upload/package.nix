{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  wrapGAppsHook3,
  alsa-lib,
  cairo,
  dbus,
  gdk-pixbuf,
  glib,
  glib-networking,
  gtk3,
  libayatana-appindicator,
  libsoup_3,
  webkitgtk_4_1,
  nix-update-script,
}:

# PS5Upload: PS5 companion app (Tauri, WebKitGTK), a single binary with the engine and the PS5
# payloads built in. Prebuilt .deb. Only useful with a jailbroken PS5 running a payload loader.
# The udev rule (DualSense hidraw access for Remote Play) lands in $out/lib/udev/rules.d; it
# only takes effect if this package is added to `services.udev.packages`.
stdenv.mkDerivation (finalAttrs: {
  pname = "ps5upload";
  version = "13.1.32";

  src = fetchurl {
    url = "https://github.com/phantomptr/ps5upload/releases/download/v${finalAttrs.version}/PS5Upload-${finalAttrs.version}-linux-x64.deb";
    hash = "sha256-CUaQyShrftD2hcC3SKYuV/xFcE3ESoPOnqFu2qDbpPA=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    wrapGAppsHook3
  ];

  buildInputs = [
    alsa-lib
    cairo
    dbus
    gdk-pixbuf
    glib
    glib-networking # TLS backend for WebKitGTK
    gtk3
    libsoup_3
    webkitgtk_4_1
    stdenv.cc.cc.lib
  ];

  unpackPhase = "dpkg-deb -x $src .";

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r usr/bin usr/lib usr/share $out/
    substituteInPlace $out/share/applications/PS5Upload.desktop \
      --replace-fail "Exec=ps5upload-desktop" "Exec=$out/bin/ps5upload-desktop"
    runHook postInstall
  '';

  # Tray icon library is dlopen'ed, so autoPatchelf cannot see it.
  preFixup = ''
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libayatana-appindicator ]}
    )
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "All-in-one PS5 companion app: uploads, installs, file manager, Remote Play";
    homepage = "https://github.com/phantomptr/ps5upload";
    license = lib.licenses.gpl3Only;
    mainProgram = "ps5upload-desktop";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
