{
  aria2-next,
  desktop-file-utils,
  fetchFromGitHub,
  ffmpeg,
  _7zz,
  gobject-introspection,
  gtk3,
  lib,
  libadwaita,
  libayatana-appindicator,
  meson,
  nix-update-script,
  ninja,
  pkg-config,
  python3Packages,
  quickjs,
  wrapGAppsHook4,
}:

# Shadows nixpkgs' varia (2025.10.14-1) on purpose: nixpkgs runs behind upstream. Based on its
# package, plus what the newer releases need: aria2-next (aria2 1.37 rejects --state-dir), libtorrent
# for torrents, a JS runtime for yt-dlp, 7zz, and the GTK3 + appindicator typelibs for the tray helper.
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "varia";
  version = "2026.11.16";
  pyproject = false;

  src = fetchFromGitHub {
    owner = "giantpinkrobots";
    repo = "varia";
    tag = "v${finalAttrs.version}";
    hash = "sha256-FmOIP6+B6eaa8Eg1Ueh/2EjxRlzQZnwYL4bipRtj+PU=";
  };

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    gobject-introspection
    wrapGAppsHook4
    desktop-file-utils
  ];

  buildInputs = [
    libadwaita
    gtk3
    libayatana-appindicator
  ];

  dependencies = with python3Packages; [
    pygobject3
    aria2p
    yt-dlp
    emoji-country-flag
    libtorrent-rasterbar
    requests
  ];

  postInstall = ''
    rm $out/bin/varia
    mv $out/bin/varia-py.py $out/bin/varia
  '';

  dontWrapGApps = true;

  # Replaces upstream's varia wrapper: argv is aria2, ffmpeg, 7zz, JS runtime name, JS runtime exec, SNAP.
  preFixup = ''
    makeWrapperArgs+=(
      "''${gappsWrapperArgs[@]}"
      --add-flag "${lib.getExe aria2-next}"
      --add-flag "${lib.getExe ffmpeg}"
      --add-flag "${lib.getExe _7zz}"
      --add-flag "quickjs"
      --add-flag "${lib.getExe quickjs}"
      --add-flag "NOSNAP"
    )
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Simple download manager based on aria2 and libadwaita";
    homepage = "https://giantpinkrobots.github.io/varia";
    license = lib.licenses.mpl20;
    mainProgram = "varia";
    platforms = lib.platforms.linux;
  };
})
