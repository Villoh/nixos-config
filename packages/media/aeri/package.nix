{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook3,
  alsa-lib,
  dbus,
  fontconfig,
  glib-networking,
  gsettings-desktop-schemas,
  gst_all_1,
  gtk3,
  libGL,
  libx11,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  libsoup_3,
  pulseaudio,
  vulkan-loader,
  wayland,
  webkitgtk_4_1,
  nix-update-script,
}:

# TEMPORARY prebuilt release of Aeri (ytm-rs): its flake has no binary cache, so the source
# build compiles locally. Same runtime wiring as upstream's linux/package.nix.
# Upstream's repo and binary are still called ytm-rs. The self-updater stays idle: it only
# acts on an install.sh install, and the marker file that install.sh writes is not shipped here.
stdenv.mkDerivation (finalAttrs: {
  pname = "aeri-bin";
  version = "0.5.0";

  src = fetchurl {
    url = "https://github.com/grapedjuice/ytm-rs/releases/download/v${finalAttrs.version}/aeri-${finalAttrs.version}-linux-x86_64.tar.gz";
    hash = "sha256-zO4pWaVKgD13TIfO6GVb6A5Hn+QHrtTWe/SuN2HuCYg=";
  };

  sourceRoot = "aeri-${finalAttrs.version}-linux-x86_64";

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsHook3
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    alsa-lib
    dbus
    fontconfig
    glib-networking
    gsettings-desktop-schemas
    # WebKitGTK plays sound through GStreamer; without the good plugins sign-in freezes at
    # Google's captcha (upstream #625).
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gtk3
    libsoup_3
    webkitgtk_4_1
  ];
  # winit and wgpu dlopen these at run time.
  runtimeDependencies = [
    libGL
    libx11
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    vulkan-loader
    wayland
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 ytm-rs $out/bin/ytm-rs
    install -Dm644 ytm-rs.desktop $out/share/applications/ytm-rs.desktop
    install -Dm644 ytm-rs.png $out/share/icons/hicolor/256x256/apps/ytm-rs.png
    install -Dm644 LICENSE $out/share/licenses/ytm-rs/LICENSE
    install -Dm644 LICENSE-openssl.txt $out/share/licenses/ytm-rs/LICENSE-openssl.txt
    runHook postInstall
  '';

  # Recognize song records with parec: the system's first, if it has one.
  preFixup = ''
    gappsWrapperArgs+=(--suffix PATH : ${lib.makeBinPath [ pulseaudio ]})
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Aeri, a native YouTube Music client (prebuilt release)";
    homepage = "https://github.com/grapedjuice/ytm-rs";
    license = lib.licenses.gpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "ytm-rs";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
