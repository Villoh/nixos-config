{
  lib,
  stdenvNoCC,
  fetchurl,
  nix-update-script,
}:

# Upstream's musl release: fully static, so no autoPatchelf. The activity indicator overlay sits
# next to the server because the server resolves it from its own directory or PATH.
let
  base = "https://github.com/agent-sh/computer-use-linux/releases/download";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "computer-use-linux";
  version = "0.7.68";

  srcs = [
    (fetchurl {
      url = "${base}/v${finalAttrs.version}/computer-use-linux-x86_64-unknown-linux-musl";
      hash = "sha256-y8AdUNG4Gf0GmX+ycCjuUfBxcxEnV0YfktxgKoxrU08=";
    })
    (fetchurl {
      url = "${base}/v${finalAttrs.version}/computer-use-linux-indicator-x86_64-unknown-linux-musl";
      hash = "sha256-05uX7n3Krs+JN6AU1SsP5ddJ1zMwRN4ZIBkKlBhX6bQ=";
    })
  ];

  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    set -- $srcs
    install -Dm755 "$1" $out/bin/computer-use-linux
    install -Dm755 "$2" $out/bin/computer-use-linux-indicator
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Linux desktop control for AI agents over MCP (AT-SPI, screenshots, Wayland/X11 input)";
    homepage = "https://github.com/agent-sh/computer-use-linux";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "computer-use-linux";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
