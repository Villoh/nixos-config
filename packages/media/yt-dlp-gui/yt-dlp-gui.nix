{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  wrapGAppsHook3,
  cairo,
  deno,
  ffmpeg,
  gdk-pixbuf,
  glib,
  gtk3,
  libayatana-appindicator,
  libsoup_3,
  webkitgtk_4_1,
  yt-dlp,
  nix-update-script,
}:

# imsyy/yt-dlp-gui: a Tauri 2 app (Rust backend, WebKitGTK webview). Prebuilt .deb for now.
# It would otherwise download its own yt-dlp and Deno into ~/.local/share; the CLI flags below
# pin the ones from nixpkgs, so both follow the system. ffmpeg is looked up on PATH.
# Wayland: GDK_BACKEND is set by default (upstream's AppImage forces x11, a Tauri workaround
# for old WebKitGTK crashes). Override with GDK_BACKEND=x11 if the window misbehaves.
stdenv.mkDerivation (finalAttrs: {
  pname = "yt-dlp-gui";
  version = "1.1.0";

  src = fetchurl {
    url = "https://github.com/imsyy/yt-dlp-gui/releases/download/v${finalAttrs.version}/YDL.GUI_${finalAttrs.version}_amd64.deb";
    hash = "sha256-y7y2rMFkPMdeEvicFaKGY33rnEnlE0NF5H2dPIRu5nQ=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    wrapGAppsHook3
  ];

  buildInputs = [
    cairo
    gdk-pixbuf
    glib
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
    mv "$out/share/applications/YDL GUI.desktop" $out/share/applications/yt-dlp-gui.desktop
    runHook postInstall
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix PATH : ${lib.makeBinPath [ ffmpeg ]}
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libayatana-appindicator ]}
      --set-default GDK_BACKEND wayland
      --add-flags "--yt-dlp-path ${yt-dlp}/bin/yt-dlp --deno-path ${deno}/bin/deno"
    )
  '';

  # The v1.1.0 tag has no Linux binary; v1.0.1 is the latest release with Linux assets.
  passthru.updateScript = nix-update-script { extraArgs = [ "--use-github-releases" ]; };

  meta = {
    description = "Desktop GUI for yt-dlp (Tauri), with yt-dlp and Deno from nixpkgs";
    homepage = "https://github.com/imsyy/yt-dlp-gui";
    license = lib.licenses.mit;
    mainProgram = "yt-dlp-gui";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
