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
  systemdLibs,
  vulkan-loader,
  wayland,
  nix-update-script,
}:

# LearnHarness desktop app (amosblomqvist) from upstream's .deb. Upstream ships no flake and
# nixpkgs has no package. The .deb carries its own Electron and the Next.js server it spawns on
# 127.0.0.1, so it is only patched, not rebuilt. Data lives under ~/.config/LearnHarness.
stdenv.mkDerivation (finalAttrs: {
  pname = "learnharness";
  version = "0.8.0";

  src = fetchurl {
    url = "https://github.com/amosblomqvist/learnharness/releases/download/v${finalAttrs.version}/LearnHarness-${finalAttrs.version}-amd64.deb";
    hash = "sha256-0cK1tO/lU/YqsXVisLc++ra4ln+wsAxhWOu/Ow12OXw=";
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

  unpackPhase = "dpkg-deb -x $src .";

  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib $out/bin $out/share
    cp -a opt/LearnHarness $out/lib/learnharness
    cp -a usr/share/icons $out/share/icons
    # The sandbox helper needs setuid root, which the store cannot hold.
    rm $out/lib/learnharness/chrome-sandbox

    install -Dm644 usr/share/applications/learnharness.desktop \
      $out/share/applications/learnharness.desktop
    substituteInPlace $out/share/applications/learnharness.desktop \
      --replace-fail "Exec=/opt/LearnHarness/learnharness" "Exec=$out/bin/learnharness"
    runHook postInstall
  '';

  postFixup = ''
    makeWrapper $out/lib/learnharness/learnharness $out/bin/learnharness \
      "''${gappsWrapperArgs[@]}" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          libglvnd
          systemdLibs
          vulkan-loader
          wayland
        ]
      } \
      --add-flags "--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations"
  '';

  # shortcut: the in-app updater still checks GitHub and would offer the .deb, which cannot
  # install on NixOS. Ignore the banner; update here with nix-update.
  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Agent harness for learning difficult things: adaptive teaching, practice and a knowledge graph";
    homepage = "https://learnharness.ai";
    license = lib.licenses.agpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "learnharness";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
