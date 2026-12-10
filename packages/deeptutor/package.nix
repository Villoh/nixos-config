{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  wrapGAppsHook3,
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
  openssl,
  libarchive,
  coreutils,
  bash,
  systemdLibs,
  vulkan-loader,
  wayland,
  zlib,
  nix-update-script,
}:

# Open DeepTutor (HKUDS), the desktop app, from upstream's .deb. Upstream ships no flake and
# nixpkgs has no package. Only the Electron shell is patched here. On first launch the app
# unpacks its own Python 3.12 + Node runtime (resources/seed, generic Linux binaries, signature
# checked, so it cannot be patched) under ~/.config/Open DeepTutor and runs the backend from it.
# Those binaries run through nix-ld, which the host enables in modules/nixos/core/nix.nix.
stdenv.mkDerivation (finalAttrs: {
  pname = "deeptutor";
  version = "1.7.6";

  src = fetchurl {
    url = "https://github.com/HKUDS/DeepTutor/releases/download/v${finalAttrs.version}/Open-DeepTutor-Linux-v${finalAttrs.version}.deb";
    hash = "sha256-D653xXfTD5eyjDdfsieGgfkwOPJH93ulxGjzmt2xMw8=";
  };

  nativeBuildInputs = [
    dpkg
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

  unpackPhase = "dpkg-deb --fsys-tarfile $src | tar -x --no-same-permissions --no-same-owner";

  dontWrapGApps = true;
  # resources/seed is a signed tarball: nothing in it may change.
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib $out/bin $out/share
    cp -a opt/open-deeptutor $out/lib/deeptutor
    cp -a usr/share/icons $out/share/icons
    # NixOS has no /usr/bin/tar and no /bin/sh worth the name: the app unpacks its runtime with
    # the system tar (bsdtar upstream) and gives the backend a PATH of OS tools only.
    substituteInPlace $out/lib/deeptutor/resources/app/src/platform.mjs \
      --replace-fail "'/usr/bin/tar'" "'${libarchive}/bin/bsdtar'" \
      --replace-fail "'/usr/bin:/bin:/usr/sbin:/sbin'" "'${
        lib.makeBinPath [
          coreutils
          bash
        ]
      }:/usr/bin:/bin'"
    # The sandbox helper needs setuid root, which the store cannot hold.
    rm $out/lib/deeptutor/chrome-sandbox

    install -Dm644 usr/share/applications/open-deeptutor.desktop \
      $out/share/applications/open-deeptutor.desktop
    substituteInPlace $out/share/applications/open-deeptutor.desktop \
      --replace-fail "Exec=/opt/open-deeptutor/open-deeptutor" "Exec=$out/bin/deeptutor"
    runHook postInstall
  '';

  postFixup = ''
    makeWrapper $out/lib/deeptutor/open-deeptutor $out/bin/deeptutor \
      "''${gappsWrapperArgs[@]}" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          libglvnd
          systemdLibs
          vulkan-loader
          wayland
        ]
      } \
      --prefix NIX_LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          stdenv.cc.cc.lib
          openssl
          zlib
        ]
      } \
      --add-flags "--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations"
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Agent-native intelligent learning companion (desktop app)";
    homepage = "https://github.com/HKUDS/DeepTutor";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" ];
    mainProgram = "deeptutor";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
