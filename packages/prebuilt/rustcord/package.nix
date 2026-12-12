{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook3,
  alsa-lib,
  dbus,
  glib,
  glib-networking,
  gtk3,
  libglvnd,
  libsoup_3,
  libx11,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  openssl,
  wayland,
  webkitgtk_4_1,
  nix-update-script,
}:

# Upstream's Linux release (experimental there), built on Ubuntu 22.04. Unofficial client: Discord's
# Terms of Service forbid third-party clients, so the account can get flagged. Linux has no Go Live
# screen sharing or camera yet, and on Wayland it runs through XWayland.
stdenv.mkDerivation (finalAttrs: {
  pname = "rustcord";
  version = "0.4.48";

  src = fetchurl {
    url = "https://github.com/VRonGitHub/RustCord/releases/download/v${finalAttrs.version}/RustCord-${finalAttrs.version}-linux-x86_64.tar.gz";
    hash = "sha256-DdoVJEwOvLEc7EpUPD4YkLUcHcjbs++UD4kqVZ8DFOM=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsHook3
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    alsa-lib
    dbus
    glib
    # GIO's TLS backend, which libsoup loads for the login page; wrapGAppsHook3 puts it in
    # GIO_EXTRA_MODULES. Without it the page says "TLS support is not available".
    glib-networking
    gtk3
    libsoup_3
    openssl
    webkitgtk_4_1
  ];
  # The window system and GL libraries are dlopen'd at run time.
  runtimeDependencies = [
    libglvnd
    libx11
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    wayland
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 rustcord $out/bin/rustcord
    install -Dm644 rustcord.png $out/share/icons/hicolor/256x256/apps/rustcord.png
    install -Dm644 rustcord.desktop -t $out/share/applications
    runHook postInstall
  '';

  # NixOS keeps the GPU driver's libraries in /run/opengl-driver.
  preFixup = ''
    gappsWrapperArgs+=(--suffix LD_LIBRARY_PATH : /run/opengl-driver/lib)
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Lightweight native Discord client written in Rust (unofficial)";
    homepage = "https://github.com/VRonGitHub/RustCord";
    license = {
      shortName = "polyform-noncommercial-1.0.0";
      fullName = "PolyForm Noncommercial License 1.0.0";
      url = "https://polyformproject.org/licenses/noncommercial/1.0.0/";
      free = false;
    };
    platforms = [ "x86_64-linux" ];
    mainProgram = "rustcord";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
