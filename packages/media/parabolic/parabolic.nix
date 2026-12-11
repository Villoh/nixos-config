{
  lib,
  buildDotnetModule,
  dotnetCorePackages,
  fetchFromGitHub,
  blueprint-compiler,
  glib,
  libxml2,
  gtk4,
  libadwaita,
  libsecret,
  wrapGAppsHook4,
  webp-pixbuf-loader,
  gnome,
  aria2,
  deno,
  ffmpeg,
  yt-dlp,
  nix-update-script,
}:

# Parabolic (Nickvision) at upstream's latest tag. nixpkgs' `parabolic` is the old C++ release;
# upstream has since been rewritten in C# (.NET 10 + GirCore). Built framework-dependent, not
# NativeAOT. yt-dlp, deno, ffmpeg and aria2 come from nixpkgs through PATH, so the startup update
# check (app, yt-dlp, deno) is disabled: it would offer to download its own copies.
# After a version bump: `nix build .#parabolic.passthru.fetch-deps && ./result packages/media/parabolic/deps.json`.
buildDotnetModule (finalAttrs: {
  pname = "parabolic";
  version = "2026.5.0";

  src = fetchFromGitHub {
    owner = "NickvisionApps";
    repo = "Parabolic";
    tag = finalAttrs.version;
    hash = "sha256-u7WIbzGNliBEekbHgMDl56EaFuZ4sleMxjoDJLACZlo=";
  };

  projectFile = "Nickvision.Parabolic.GNOME/Nickvision.Parabolic.GNOME.csproj";
  nugetDeps = ./deps.json;

  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;

  nativeBuildInputs = [
    blueprint-compiler
    glib
    libxml2
    wrapGAppsHook4
  ];

  runtimeDeps = [
    glib
    gtk4
    libadwaita
    libsecret
  ];

  executables = [ "Nickvision.Parabolic.GNOME" ];

  postPatch = ''
    substituteInPlace Nickvision.Parabolic.GNOME/Views/MainWindow.cs \
      --replace-fail "_controller.CheckForUpdatesAsync(false);" "System.Threading.Tasks.Task.CompletedTask;"
  '';

  dotnetFlags = [ "-p:PublishAot=false" ];

  # The project's own MSBuild targets compile these into a relative PublishDir, which breaks with
  # the absolute one the nixpkgs hook passes, so do it here. Layout: next to the executable.
  postInstall = ''
    app=$out/lib/parabolic
    proj=Nickvision.Parabolic.GNOME
    glib-compile-resources --sourcedir "$proj/Resources" \
      "$proj/Resources/org.nickvision.tubeconverter.gresource.xml" \
      --target="$app/org.nickvision.tubeconverter.gresource"
    blueprint-compiler batch-compile "$app/ui" "$proj/Blueprints" $(find "$proj/Blueprints" -name '*.blp')

    id=org.nickvision.tubeconverter
    install -Dm644 resources/linux/$id.metainfo.xml -t $out/share/metainfo
    install -Dm644 resources/$id.svg -t $out/share/icons/hicolor/scalable/apps
    install -Dm644 resources/$id-symbolic.svg -t $out/share/icons/hicolor/symbolic/apps
    # DBusActivatable is dropped: the service file would point outside the wrapper.
    sed -e "s|@APP_ID@|$id|g" -e "s|^Exec=.*|Exec=parabolic %u|" -e '/^DBusActivatable/d' \
      resources/linux/$id.desktop.in > $TMPDIR/$id.desktop
    install -Dm644 $TMPDIR/$id.desktop -t $out/share/applications
    export GDK_PIXBUF_MODULE_FILE="${
      gnome._gdkPixbufCacheBuilder_DO_NOT_USE { extraLoaders = [ webp-pixbuf-loader ]; }
    }"
  '';

  postFixup = ''
    mv $out/bin/Nickvision.Parabolic.GNOME $out/bin/parabolic
  '';

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [
      aria2
      deno
      ffmpeg
      yt-dlp
    ])
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Parabolic, a GTK4/libadwaita frontend for yt-dlp (upstream release)";
    homepage = "https://github.com/NickvisionApps/Parabolic";
    license = lib.licenses.gpl3Plus;
    mainProgram = "parabolic";
    platforms = [ "x86_64-linux" ];
  };
})
