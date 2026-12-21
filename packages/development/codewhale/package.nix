{
  lib,
  stdenv,
  fetchurl,
  nix-update-script,
}:

# Use upstream's statically linked Linux release to avoid building Rust on the host.
stdenv.mkDerivation (finalAttrs: {
  pname = "codewhale";
  version = "0.10.5";

  src = fetchurl {
    url = "https://github.com/codewhale-hq/Codewhale/releases/download/v${finalAttrs.version}/codewhale-linux-x64";
    hash = "sha256-qa5pCa6VNbm5A1I3X2OWfbjoLRNfwfRblNjZPXQlr10=";
  };

  dontUnpack = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/codewhale
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { extraArgs = [ "--use-github-releases" ]; };

  meta = {
    description = "Provider-neutral coding agent for the terminal";
    homepage = "https://github.com/codewhale-hq/Codewhale";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "codewhale";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
