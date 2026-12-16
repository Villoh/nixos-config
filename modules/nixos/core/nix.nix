{ inputs, pkgs, ... }:

{
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # Upstream CI caches for sonora, kopuz, handy, llm-agents (agent CLIs, t3code, claude-desktop) and affinity-nix. A flake
  # input's nixConfig is ignored, so they are trusted here; without them these compile from source.
  nix.settings = {
    extra-substituters = [
      "https://sonora.cachix.org"
      "https://kopuz.cachix.org"
      "https://handy-computer.cachix.org"
      "https://cache.numtide.com"
      "https://cache.forall.systems"
    ];
    extra-trusted-public-keys = [
      "sonora.cachix.org-1:qbPeDsvZPbwUWHpQS5Oe0bjz5oHAVscHem+MCzwrc9Q="
      "kopuz.cachix.org-1:J2X3AnAYhKTJW5S3aCLoA1ckonQXVNZMQvhZA0YAufw="
      "handy-computer.cachix.org-1:Sihzctn6DC0CJM5QeL+9nBEL3CL8c33m777C+eIv748="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "cache.forall.systems:5PmD7QO4MSF8YgyRZtkSGXRDo96H3bybIf2SsQh8ScI="
    ];
  };

  # PENDING: cache. Fill in when the pipeline pushes to the private cache, then revert the
  # `-bin` swaps (see docs/maintenance/updates.md). Keep the key public; never commit the secret.
  # nix.settings = {
  #   extra-substituters = [ "https://<private-cache>" ];
  #   extra-trusted-public-keys = [ "<cache-name>:<public-key>" ];
  # };

  programs.nh.enable = true;
  environment.systemPackages = [
    inputs.nixup.packages.${pkgs.stdenv.hostPlatform.system}.default
    # `nixup update` edits the packages in packages/ with it; without it on PATH nixup falls
    # back to `nix run nixpkgs#nix-update`, which needs the network after every GC.
    pkgs.nix-update
  ];

  # Allow Pi's prebuilt Linux computer-use helper to run on NixOS.
  programs.nix-ld.enable = true;
  # Libraries for downloaded Chromium builds (Playwright, agent-browser).
  programs.nix-ld.libraries = with pkgs; [
    glib nspr nss atk at-spi2-atk at-spi2-core cups dbus cairo pango gtk3
    gdk-pixbuf expat alsa-lib systemd libgbm libdrm libglvnd mesa
    vulkan-loader fontconfig freetype libxkbcommon libxcb libx11
    libxcomposite libxdamage libxext libxfixes libxrandr libxi libxtst
    libxcursor libxrender
  ];
  nixpkgs.config.allowUnfree = true;

  # uv's standalone Pythons look for the CA bundle in /etc/ssl/cert.pem (NixOS has no such file),
  # so every HTTPS call from them fails with CERTIFICATE_VERIFY_FAILED.
  environment.etc."ssl/cert.pem".source = "/etc/ssl/certs/ca-bundle.crt";

  nixpkgs.overlays = [
    inputs.self.overlays.default
    (final: prev: {
      # Hyprland 0.57 sends HDR as the preferred description to every fullscreen window, so mpv and
      # browsers modeset into HDR (screen blinks) even for SDR content. Upstream draft PR #16976
      # restores opt-in auto HDR (cm_auto_hdr = 1). Drop this once a release includes it. Plugins
      # (hyprglass, hyprgrass) build against pkgs.hyprland, so they follow the patched one.
      # opaque-surface-size.patch: 0.57.2 compares a window's opaque region (surface coordinates)
      # with the buffer size, so at a fractional scale no fullscreen window counts as opaque and
      # tearing/direct scanout never start (the `// TODO: this is wrong` in opaque()). Drop it
      # once a release fixes that.
      hyprland = prev.hyprland.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          ../../../packages/desktop/hyprland/auto-hdr-opt-in.patch
          ../../../packages/desktop/hyprland/opaque-surface-size.patch
        ];
      });
      # Handy from its own flake (cached by handy-computer.cachix.org): 0.10 already ships the
      # WEBKIT_DMABUF_RENDERER_FORCE_SHM fix that nixpkgs' 0.9.x needed a patch for.
      handy = inputs.handy.packages.${prev.stdenv.hostPlatform.system}.default;
      # nixpkgs a349d4b: nanopb's generator ships nanopb_generator.py as a bash wrapper, and
      # chiaki-ng runs it with python ("SyntaxError"). Point it at the wrapped Python script.
      # Drop this once NixOS/nixpkgs#599542 is in the locked nixpkgs.
      chiaki-ng = prev.chiaki-ng.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace lib/protobuf/CMakeLists.txt \
            --replace-fail '"''${NANOPB_GENERATOR_PY}"' '"${prev.nanopb}/bin/.nanopb_generator.py-wrapped"'
        '';
      });
      # PENDING: cache. hex is the prebuilt release (packages/prebuilt) meanwhile; the source
      # build below is kept for when a binary cache serves it.
      hex = final.hex-bin;
      # Upstream's Russian i18n test fails on a missing macOS string at this rev; skip checks.
      # hex = inputs.hex.packages.${prev.stdenv.hostPlatform.system}.default.overrideAttrs (_: {
      #   doCheck = false;
      # });
    })
  ];
}
