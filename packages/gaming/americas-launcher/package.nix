{
  autoPatchelfHook,
  cargo-xwin,
  clang,
  copyDesktopItems,
  dbus,
  fetchurl,
  fontconfig,
  freetype,
  git,
  gtk3,
  icu,
  lib,
  libglvnd,
  libice,
  libsm,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  lld,
  llvm,
  makeDesktopItem,
  makeWrapper,
  nix-update-script,
  openssl,
  python3,
  rustup,
  stdenv,
  umu-launcher,
  winetricks,
  xdg-utils,
  zlib,
}:

# isaac-btw/AmericasLauncher-linux: Avalonia (.NET 10) app that installs, builds and runs the community
# GTA VI port runners (Darner, FoxHound, ReVIctory, CNF/Larpcity). You bring your own game copy.
# Prebuilt self-contained single-file release. Runners are built for Windows with cargo-xwin and
# run with GE-Proton through umu-launcher, so those tools are put on PATH instead of letting its
# "Install" step fetch them with pkexec and a distro package manager (it cannot on NixOS).
stdenv.mkDerivation (finalAttrs: {
  pname = "americas-launcher";
  version = "0.1.6";

  src = fetchurl {
    url = "https://github.com/isaac-btw/AmericasLauncher-linux/releases/download/v${finalAttrs.version}/AmericasLauncher-v${finalAttrs.version}-linux-x64.tar.gz";
    hash = "sha256-JOq1t0B+xQJu69Z6X7pAhuIq4hBjUg2KxA2w4ZtCpac=";
  };

  icon = fetchurl {
    url = "https://raw.githubusercontent.com/isaac-btw/AmericasLauncher-linux/v${finalAttrs.version}/src/AmericasLauncher/assets/logo.png";
    hash = "sha256-0W5KaS9Ln7OlCBgipc98nDrkn5Jqu/+mcmx7UkD4Z1A=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    makeWrapper
  ];

  buildInputs = [ stdenv.cc.cc.lib ];

  # The .NET single-file bundle is appended to the ELF: stripping would cut it off.
  dontStrip = true;

  desktopItems = [
    (makeDesktopItem {
      name = "americas-launcher";
      desktopName = "Americas Launcher";
      comment = "Install, build and launch the community runners";
      exec = "AmericasLauncher";
      icon = "americas-launcher";
      categories = [ "Game" ];
      startupWMClass = "AmericasLauncher";
    })
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 AmericasLauncher $out/libexec/americas-launcher/AmericasLauncher
    cp -r Data $out/libexec/americas-launcher/
    install -Dm644 $icon $out/share/icons/hicolor/256x256/apps/americas-launcher.png
    # Natives that the app extracts at run time (Skia, HarfBuzz) and .NET itself dlopen these.
    makeWrapper $out/libexec/americas-launcher/AmericasLauncher $out/bin/AmericasLauncher \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          dbus
          fontconfig
          freetype
          gtk3
          icu
          libglvnd
          libice
          libsm
          libx11
          libxcursor
          libxi
          libxrandr
          openssl
          zlib
        ]
      } \
      --prefix PATH : ${
        lib.makeBinPath [
          cargo-xwin
          clang
          git
          lld
          llvm
          python3
          rustup
          umu-launcher
          winetricks
          xdg-utils
        ]
      }
    ln -s AmericasLauncher $out/bin/americas-launcher
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Launcher for the community GTA VI PC port runners (Avalonia, Linux build)";
    homepage = "https://github.com/isaac-btw/AmericasLauncher-linux";
    license = lib.licenses.gpl3Only;
    mainProgram = "AmericasLauncher";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
