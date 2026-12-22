{
  callPackage,
  fetchFromGitHub,
}:

# Penguin Mail from source, with upstream's own Nix package (packaging/nix, built with the
# `packaging-nix` feature so the app does not try to update itself). Upstream's flake only wraps
# that file, so it is read straight from the source. Compiles locally (no binary cache).
# Bump by hand: change `tag` and the hash (nix-update cannot see through the nested package).
let
  src = fetchFromGitHub {
    owner = "c9dev";
    repo = "penguin-mail";
    tag = "v1.1.2";
    hash = "sha256-JC2lAhRny+YYcwKT+clEEEap/nNazLh1UhSz6OGNsak=";
  };
in
callPackage "${src}/packaging/nix/package.nix" { }
