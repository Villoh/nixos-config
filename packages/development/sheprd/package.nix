{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  alsa-lib,
  cairo,
  glib,
  glib-networking,
  gtk3,
  libsoup_3,
  webkitgtk_4_1,
  fontconfig,
  freetype,
  libglvnd,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  vulkan-loader,
  wayland,
  wl-clipboard,
  xclip,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "sheprd";
  version = "20261211.129";

  src = fetchurl {
    url = "https://github.com/sheprd-labs/sheprd/releases/download/v${finalAttrs.version}/Sheprd-${finalAttrs.version}-x86_64-unknown-linux-gnu.tar.gz";
    hash = "sha256-FvnTQvEYujNHbZ5eQreg/XovJqDDK1D63nRKxFet0kk=";
  };

  sourceRoot = "Sheprd-${finalAttrs.version}-x86_64-unknown-linux-gnu";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    alsa-lib
    cairo
    glib
    gtk3
    libsoup_3
    libxcb
    libxkbcommon
    webkitgtk_4_1
  ];
  # Since 20261211 the app embeds a WebKitGTK view (links libgtk-3, libwebkit2gtk-4.1).
  # The GPUI window dlopens these at run time.
  runtimeDependencies = [
    fontconfig
    freetype
    libglvnd
    libx11
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    vulkan-loader
    wayland
  ];

  # The release bundles its own herdr-core (0.1.13) in bin/. It is left out: the profile
  # already carries llm-agents' herdr-core, and two bin/herdr-core would collide in the
  # profile. The flake build did not bundle one either.
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a bin share $out/
    rm $out/bin/herdr-core
    wrapProgram $out/bin/sheprd --prefix GIO_EXTRA_MODULES : ${glib-networking}/lib/gio/modules --prefix PATH : ${
      lib.makeBinPath [
        wl-clipboard
        xclip
      ]
    }
    runHook postInstall
  '';

  # Releases, not tags: the repo tags every merge, and only some become a release.
  passthru.updateScript = nix-update-script { extraArgs = [ "--use-github-releases" ]; };

  meta = {
    description = "Native client for Herdr, built with GPUI";
    homepage = "https://github.com/sheprd-labs/sheprd";
    platforms = [ "x86_64-linux" ];
    mainProgram = "sheprd";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
