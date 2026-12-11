{
  copyDesktopItems,
  fetchurl,
  git,
  glib,
  gobject-introspection,
  graphene,
  gtk4,
  lib,
  libnotify,
  makeDesktopItem,
  nix-update-script,
  pango,
  python3,
  stdenvNoCC,
  wrapGAppsHook4,
  xdg-utils,
}:

# LuckyHead11/ViceLauncher: GTK 4 launcher (Python) for the community GTA VI PC ports. It ships no
# game files; ports install into a workspace beside your own copy of the game. The release tarball
# is the plain source tree (launcher script, linux/ package, Recipes/, runners.json), so nothing is
# compiled. Runs with the nixpkgs Python + PyGObject. Windows ports go through Proton: it finds
# `umu-run` on PATH, which this config installs in modules/home/gaming/packages.nix.
let
  python = python3.withPackages (ps: [
    ps.pygobject3
    ps.pycairo
  ]);
  appId = "io.github.luckyhead11.ViceLauncher";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "vicelauncher";
  version = "2.3.7";

  src = fetchurl {
    url = "https://github.com/LuckyHead11/ViceLauncher/releases/download/v${finalAttrs.version}/ViceLauncher-${finalAttrs.version}-linux-x86_64.tar.gz";
    hash = "sha256-Lx4hB3bH9S+NHzQWyDlJ/hKKLPAehG2blZMvJkYhI0E=";
  };

  nativeBuildInputs = [
    copyDesktopItems
    gobject-introspection
    wrapGAppsHook4
  ];

  # Typelibs the UI imports (Gtk, Gdk, Gio, GLib, Pango, PangoCairo, Graphene).
  buildInputs = [
    glib
    graphene
    gtk4
    pango
  ];

  # Upstream bug (2.3.7): the Settings page is a SettingsWindow whose content is moved into the main
  # window, and the emptied window stays registered with the application. Closing the main window
  # (SUPER+Q, the close button) then leaves the process running with nothing on screen.
  patches = [ ./destroy-settings-window.patch ];

  dontBuild = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/vicelauncher
    cp -r . $out/share/vicelauncher
    # Their installer scripts symlink into ~/.local; the package replaces them.
    rm $out/share/vicelauncher/install-linux.sh $out/share/vicelauncher/uninstall-linux.sh
    install -Dm644 logo.png $out/share/icons/hicolor/256x256/apps/${appId}.png
    runHook postInstall
  '';

  # REPO_ROOT is derived from the script's own path, so run it in place instead of copying it.
  preFixup = ''
    makeWrapper ${python}/bin/python3 $out/bin/vicelauncher \
      --add-flags $out/share/vicelauncher/vicelauncher \
      --prefix PATH : ${
        lib.makeBinPath [
          git
          libnotify
          xdg-utils
        ]
      } \
      "''${gappsWrapperArgs[@]}"
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "vicelauncher";
      desktopName = "ViceLauncher";
      genericName = "GTA VI port launcher";
      comment = "Install and run the public GTA VI PC port projects, with Proton for Windows builds";
      exec = "vicelauncher";
      icon = appId;
      categories = [ "Game" ];
      keywords = [
        "GTA"
        "Proton"
        "Wine"
        "launcher"
      ];
      startupWMClass = appId;
    })
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Launcher for the community GTA VI PC port projects (GTK 4, Proton)";
    homepage = "https://github.com/LuckyHead11/ViceLauncher";
    license = lib.licenses.asl20;
    mainProgram = "vicelauncher";
    platforms = [ "x86_64-linux" ];
  };
})
