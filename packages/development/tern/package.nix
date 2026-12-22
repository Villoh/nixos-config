{
  lib,
  stdenv,
  runCommand,
  cacert,
  autoPatchelfHook,
  makeWrapper,
  glib,
  zenity,
  libxcb,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  libxext,
  libxfixes,
  libxrender,
  libxinerama,
  libxkbcommon,
  wayland,
  libglvnd,
  mesa,
  vulkan-loader,
  fontconfig,
  freetype,
  libpulseaudio,
  linux-pam,
  dbus,
  curl,
  jq,
  nix-update-script,
}:

# Stencil's Tern (MIT, https://github.com/stencil-hq/tern): prebuilt release, because the
# source needs a pinned nightly toolchain and patched vendored crates. The -bin suffix also
# keeps it apart from nixpkgs' unrelated `tern`.
stdenv.mkDerivation (finalAttrs: {
  pname = "tern-bin";
  version = "1.0.1";

  # The tarball URL embeds a build id that the version does not give, so a fixed-output
  # derivation asks the build service for it. src then depends on version and hash alone,
  # which is what nix-update (and so nixup) rewrites.
  src =
    runCommand "Tern-${finalAttrs.version}-linux-x86_64.tar.gz"
      {
        nativeBuildInputs = [
          curl
          jq
        ];
        SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
        outputHash = "sha256-qfRVenGzHYBBJRl0kqe/fIhLm3tZ7EF+lfrjcYFf23E=";
      }
      ''
        url=$(curl -fsS https://build.stencil.so/api/products/tern/versions/${finalAttrs.version}/linux-x86_64 | jq -r .download)
        curl -fsSL "$url" -o $out
      '';

  sourceRoot = "tern";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ];
  # GUI and GPU stack, dlopen'ed at run time.
  runtimeDependencies = [
    libxcb
    libx11
    libxcursor
    libxi
    libxrandr
    libxext
    libxfixes
    libxrender
    libxinerama
    libxkbcommon
    wayland
    libglvnd
    mesa
    vulkan-loader
    fontconfig
    freetype
    libpulseaudio
    linux-pam
    dbus
  ];

  # gdbus; zenity draws the confirm-before-close dialog (without it Tern never closes).
  # STENCIL_GPU: 1.0.1 draws on the Intel iGPU of hybrid laptops and shows a black window.
  installPhase = ''
    runHook preInstall
    install -Dm755 tern $out/bin/tern
    install -Dm644 LICENSE THIRD-PARTY-NOTICES.txt -t $out/share/doc/tern-bin
    wrapProgram $out/bin/tern --set-default STENCIL_GPU high-performance --prefix PATH : ${
      lib.makeBinPath [
        glib
        zenity
      ]
    }
    runHook postInstall
  '';

  # Releases are only tags on GitHub; the sdk/* tags are other components.
  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "^v(\\d+\\.\\d+\\.\\d+)$"
    ];
  };

  meta = {
    description = "Multiplexing terminal on Stencil's native Rust UI stack";
    homepage = "https://github.com/stencil-hq/tern";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "tern";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
