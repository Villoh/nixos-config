{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  atk,
  at-spi2-atk,
  bubblewrap,
  expat,
  fontconfig,
  freetype,
  glib,
  glib-networking,
  harfbuzz,
  lcms2,
  libdrm,
  libepoxy,
  libgbm,
  libgcrypt,
  libglvnd,
  libpng,
  libseccomp,
  libsoup_3,
  libtasn1,
  libwebp,
  libx11,
  libxcb,
  libxkbcommon,
  openssl,
  sqlite,
  vulkan-loader,
  wayland,
  xdg-dbus-proxy,
  xz,
  zlib,
  nix-update-script,
}:

# Nimbra from upstream's Linux tarball (alpha). Upstream ships no flake and nixpkgs has no
# package; a source build would be GPUI plus WPE WebKit. The tarball bundles its own WPE WebKit
# (built on Ubuntu 22.04: ICU 70, libjpeg 8, libxml2 2.9, ...) in lib/nimbra, which the binary
# finds through its RUNPATH ($ORIGIN/../lib/nimbra), so keep that layout. The tarball's own
# updater cannot replace files in the store: turn it off in Settings › General.
stdenv.mkDerivation (finalAttrs: {
  pname = "nimbra";
  version = "0.1.80";

  src = fetchurl {
    url = "https://github.com/nimbra-mail/desktop/releases/download/v${finalAttrs.version}/nimbra-${finalAttrs.version}-linux-x86_64.tar.gz";
    hash = "sha256-7ThFDSIgeVnY1/Byb0QrFz/E39WMgOk0yS2dq/SWNMM=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  # What the bundled WPE WebKit links against and does not carry.
  buildInputs = [
    stdenv.cc.cc.lib
    at-spi2-atk
    atk
    expat
    fontconfig
    freetype
    glib
    harfbuzz
    lcms2
    libdrm
    libepoxy
    libgbm
    libgcrypt
    libpng
    libseccomp
    libsoup_3
    libtasn1
    libwebp
    libxcb
    libxkbcommon
    openssl
    sqlite
    xz
    zlib
  ];
  # Loaded with dlopen at run time: the GPU and windowing stack.
  runtimeDependencies = [
    libglvnd
    libx11
    vulkan-loader
    wayland
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a bin lib share $out/
    # Where the sandboxed WPE processes find their helpers, and TLS for libsoup.
    wrapProgram $out/bin/nimbra \
      --prefix PATH : ${
        lib.makeBinPath [
          bubblewrap
          xdg-dbus-proxy
        ]
      } \
      --set-default GIO_EXTRA_MODULES ${glib-networking}/lib/gio/modules
    substituteInPlace $out/share/applications/com.riangle.nimbra.desktop \
      --replace-fail "Exec=nimbra " "Exec=$out/bin/nimbra "
    runHook postInstall
  '';

  # Bundled libs sit in lib/nimbra: the binary's RUNPATH reaches them, and so must autoPatchelf.
  preFixup = ''
    addAutoPatchelfSearchPath $out/lib/nimbra
  '';

  # Upstream only publishes alpha tags; the default "stable" filter would skip them.
  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=unstable" ];
  };

  meta = {
    description = "Fast native email client in Rust and GPUI (prebuilt tarball, alpha)";
    homepage = "https://github.com/nimbra-mail/desktop";
    license = lib.licenses.gpl3Plus;
    platforms = [ "x86_64-linux" ];
    mainProgram = "nimbra";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
