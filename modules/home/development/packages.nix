{ inputs, pkgs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;
  llm-agents = inputs.llm-agents.packages.${system};

  # Default providerPackages would build codex/opencode/grok/cursor-agent from
  # source; the agents below come from the same input instead.
  # Electron only picks the libsecret backend on known DEs; Hyprland is not one.
  claude-desktop = llm-agents.claude-desktop.override {
    commandLineArgs = "--password-store=gnome-libsecret";
  };

  t3code-desktop = (llm-agents.t3code.override { providerPackages = [ ]; }).desktop;

  # OpenCode v2 ships `opencode2` only; keep the `opencode` command the old mise install had.
  opencode = pkgs.symlinkJoin {
    name = "opencode";
    paths = [ llm-agents.opencode2 ];
    postBuild = "ln -sf $out/bin/opencode2 $out/bin/opencode";
  };

  # Herdr 1 TUI as `herdr-tui` only: Sheprd starts Herdr 1 whenever `herdr` is on PATH.
  herdr-tui = pkgs.runCommand "herdr-tui" { } ''
    mkdir -p $out/bin
    ln -s ${pkgs.herdr}/bin/herdr $out/bin/herdr-tui
  '';
in
{
  home.packages = with pkgs; [
    # Editor and formatters
    zed-editor
    ttt # terminal editor, opened by the ttt.editor Herdr plugin
    fresh-editor # terminal IDE with agent workboard
    nixfmt
    nixpkgs-review

    # Language servers (rust-analyzer comes from rustup, see Languages below)
    nil
    nixd
    qt6.qtdeclarative # qmlls, qmlformat, qmllint
    vtsls
    typescript-language-server # alternative to vtsls (pi-lens, Zed)
    bash-language-server
    powershell # pwsh, which runs the PowerShell language server
    powershell-editor-services
    lua-language-server
    basedpyright
    zuban
    ty
    gopls
    clang-tools # clangd, clang-format, clang-tidy
    jdt-language-server # jdtls, used by the Claude Code Java plugin
    csharp-ls # used by the Claude Code csharp-lsp plugin and pi-lens

    # Databases
    mysql84.client
    usql

    # API testing (collections are plain files; MCP: npx -y @usebruno/mcp)
    bruno
    bruno-cli # bru

    # AI agents
    llm-agents.claude-code
    llm-agents.codex
    llm-agents.antigravity-cli # `agy`
    llm-agents.omp
    llm-agents.cli-proxy-api
    llm-agents.prime-agent
    llm-agents.tokscale
    llm-agents.happy-coder # CLI (npm `happy`), not the desktop app
    llm-agents.goose-cli # `goose`
    codewhale-bin # Prebuilt release; avoid compiling Rust on this machine.
    open-interpreter # `interpreter`
    opencode
    pi-coding-agent
    computer-use-linux # MCP for opencode, binary for pi's @avifen extension
    claude-desktop
    t3code-desktop
    herdr-tui
    openspec
    spec-kit
    graphify
    moji

    # CLI tools
    pre-commit
    gitleaks
    bun
    git-filter-repo
    nchat
    agent-browser
    ctx7
    defuddle
    devcontainer
    wrangler
    android-tools

    # Languages + toolchains
    # Toolchains live in ~/.rustup, not in Nix. On a new machine run once:
    #   rustup default stable
    #   rustup component add rust-analyzer
    # (default stable installs cargo, clippy, rustfmt, rust-docs, rust-std and rustc.)
    rustup
    # Linker for `rustup target add x86_64-pc-windows-gnu`. packages/development/mingw-w64-rust.
    mingw-w64-rust
    directx-shader-compiler
    # pdflatex, with what career-ops' LaTeX CV template needs.
    (texliveSmall.withPackages (
      ps: with ps; [
        preprint # fullpage
        titlesec
        marvosym
        enumitem
        fancyhdr
        fontawesome
      ]
    ))
    go
    gcc
    gnumake
    nodejs_24
    deno
    jdk
    maven
    tomcat9 # wannme-v2-admin: make admin TOMCAT_HOME=$(dirname $(dirname $(readlink -f $(which catalina.sh))))
    dotnet-sdk_10
    python3

    # Version/package managers
    # PENDING: cache. Source build (packages/development/aube, nixpkgs runs behind upstream),
    # swapped for the prebuilt release meanwhile.
    # aube
    aube-bin
    mise
    uv
    pnpm

    # Own CLI tools
    inputs.holded-tt.packages.${system}.default
    inputs.goopdl.packages.${system}.default
    inputs.masamune.packages.${system}.default
  ];

  # The Claude Code powershell-editor-services plugin runs `Get-Module -ListAvailable
  # PowerShellEditorServices`; the CurrentUser module path is on pwsh's default PSModulePath.
  home.file.".local/share/powershell/Modules/PowerShellEditorServices".source =
    "${pkgs.powershell-editor-services}/lib/powershell-editor-services/PowerShellEditorServices";
}
