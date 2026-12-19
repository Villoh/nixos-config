{
  lib,
  stdenvNoCC,
  fetchurl,
  fetchFromGitHub,
  brotli,
  buildFHSEnv,
  appimageTools,
  writeShellScript,
  makeDesktopItem,
  copyDesktopItems,
  glib-networking,
  libsecret,
  libglvnd,
  libva,
  pipewire,
  gst_all_1,
  nix-update-script,
}:

# Sunbird (client mod for Discord Phoenix) plus the official Discord Phoenix it mods.
# Discord Phoenix ships as a generic Linux binary, so it runs in an FHS env, like Sunbird's own
# NixOS test (nix/live.nix upstream) and unpatched: the loader finds hook points by scanning the
# binary, so patchelf must not touch it. Sunbird is LD_PRELOADed from inside that env (the FHS
# wrapper drops the variable on its way in). The upstream installer (curl | sh into ~/.local)
# is not used.
#
# One version moves everything: Sunbird's release. The Discord build to run is the one that
# release is tested with (web/discord.json at its tag, read from `src`), so only the loader
# keeps a hash of its own, updated through `--subpackage loader`.
let
  # Video embeds play through GStreamer: AAC audio needs libav, MP4 needs the good plugins.
  gstPlugins = map lib.getLib (
    with gst_all_1;
    [
      gstreamer
      gst-plugins-base
      gst-plugins-good
      gst-plugins-bad
      gst-libav
    ]
  );
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "sunbird";
  version = "0.8.5";

  # Only the two files used, not the whole repository.
  src = fetchFromGitHub {
    owner = "sunbird-tools";
    repo = "sunbird";
    tag = "v${finalAttrs.version}";
    sparseCheckout = [
      "web/discord.json"
      ".github/assets"
    ];
    hash = "sha256-dfLVsZQtATp1mhbsVhW8J6ZiYgxMsdkK6Az8PW0F0tg=";
  };

  nativeBuildInputs = [ copyDesktopItems ];

  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    ln -s ${finalAttrs.passthru.fhs}/bin/sunbird $out/bin/sunbird
    install -Dm644 ${finalAttrs.src}/.github/assets/sunbird-light.svg \
      $out/share/icons/hicolor/scalable/apps/tools.sunbird.Sunbird.svg
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "sunbird";
      desktopName = "Sunbird";
      comment = "Discord Phoenix with the Sunbird mod";
      exec = "sunbird %U";
      icon = "tools.sunbird.Sunbird";
      categories = [
        "Network"
        "InstantMessaging"
      ];
      startupWMClass = "com.discord.libdiscord";
      actions.gate-only = {
        name = "Sunbird (access gate only)";
        exec = "sunbird --gate-only";
      };
    })
  ];

  passthru = {
    # nix-update's --subpackage needs a `version` defined in this file.
    loader =
      (fetchurl {
        url = "https://github.com/sunbird-tools/sunbird/releases/download/v${finalAttrs.version}/libphoenix-linux-x86_64.so";
        hash = "sha256-+522ZpQjygPczH8j9DfSxpjMy0Q9ZmVwrRpW7wSUhlg=";
      }).overrideAttrs
        { inherit (finalAttrs) version; };

    discord =
      let
        pin = (lib.importJSON "${finalAttrs.src}/web/discord.json").distros.linux-x86_64;
      in
      stdenvNoCC.mkDerivation {
        pname = "discord-phoenix";
        inherit (pin) version;
        src = fetchurl { inherit (pin) url sha256; };
        nativeBuildInputs = [ brotli ];
        dontUnpack = true;
        dontFixup = true; # no patching, see above
        installPhase = ''
          mkdir $out
          brotli -dc < $src | tar -x -C $out --strip-components=1 files
        '';
        meta = {
          description = "Discord Phoenix, Discord's native Rust client (official build)";
          homepage = "https://discord.com";
          license = lib.licenses.unfree;
          platforms = [ "x86_64-linux" ];
          sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
        };
      };

    fhs = buildFHSEnv (
      appimageTools.defaultFhsEnvArgs
      // {
        pname = "sunbird";
        inherit (finalAttrs) version;
        targetPkgs =
          pkgs:
          appimageTools.defaultFhsEnvArgs.targetPkgs pkgs
          ++ [
            libsecret # login is kept in the Secret Service
            libglvnd
            libva # hardware video decode
            pipewire
          ]
          ++ gstPlugins;
        # `--gate-only` starts Discord without the runtime: it only opens the early access gate.
        runScript = writeShellScript "sunbird-inner" ''
          export LD_PRELOAD=${finalAttrs.passthru.loader}''${LD_PRELOAD:+:$LD_PRELOAD}
          export GST_PLUGIN_SYSTEM_PATH_1_0=${lib.makeSearchPath "lib/gstreamer-1.0" gstPlugins}
          export GIO_EXTRA_MODULES=${glib-networking}/lib/gio/modules
          if [ "''${1:-}" = --gate-only ]; then
            export SUNBIRD_GATE_ONLY=1
            shift
          fi
          exec ${finalAttrs.passthru.discord}/bin/discord-phoenix "$@"
        '';
      }
    );

    updateScript = nix-update-script {
      extraArgs = [
        "--use-github-releases"
        # `src` is a sparse git checkout: nixup finds the repository from this.
        "--url"
        "https://github.com/sunbird-tools/sunbird"
        "--subpackage"
        "loader"
      ];
    };
  };

  meta = {
    description = "Client mod and plugin platform for Discord Phoenix, with the official client";
    homepage = "https://sunbird.tools";
    license = lib.licenses.unfree; # Sunbird's own license plus Discord's
    platforms = [ "x86_64-linux" ];
    mainProgram = "sunbird";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
