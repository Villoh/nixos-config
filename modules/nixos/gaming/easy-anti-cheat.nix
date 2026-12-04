{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

# Games protected by Easy Anti-Cheat Linux v2 (Fortnite on Linux).
#
# EAC v2 only accepts a boot manager and a kernel signed by a key Epic recognises. Lanzaboote signs
# with our own key and nixpkgs kernels are built here, so neither can pass. This keeps Lanzaboote
# as the normal boot and adds a second chain made only of files CachyOS signed: its prebuilt
# kernel and systemd-boot, started once on demand with `sudo boot-eac` (the next boot is
# Lanzaboote again). Binaries and Epic's service module come from nix-cachyos-kernel
# (experimental upstream); the ESP install is adapted from patrickhaahr/nixos-config#41 (MIT).
#
# Limits, by design: the EAC kernel loads only modules CachyOS signed. That session has no usb_oc
# (a module of ours) and no hibernation (CONFIG_HIBERNATION=n); the normal system keeps both. The
# eGPU works through CachyOS's signed NVIDIA module, which only matches one userspace version
# (620.73.04 today, the one nixpkgs ships). When nixpkgs moves on, the session falls back to the
# iGPU alone (nouveau blocked) with a warning, instead of breaking every rebuild.
#
# One-time steps are manual: `sudo easy-anti-cheat-enroll-ca` (dry run; `--execute` appends the
# CachyOS EAC CA to the Secure Boot `db`), then `nh os boot` once to copy the chain to the ESP.
let
  cfg = config.easyAntiCheat;
  eac = pkgs.cachyosKernels;
  eacPackages = eac.linuxPackages-cachyos-eac;
  # Upstream throws when nixpkgs has no NVIDIA userspace of the signed module's exact version.
  nvidiaModule = builtins.tryEval eacPackages.nvidiaPackages.stable.open;
  hasNvidia = nvidiaModule.success;
  specialisation = "eac";
  entry = "cachyos-eac.conf";
  esp = config.boot.loader.efi.efiSysMountPoint;
  bootEfi = "${eac.systemd-boot-cachyos-signed}/systemd-bootx64.efi";
  caCrt = "${eac.cachyos-eac-signing-key}/cachyos-eac-ca.crt";
  caDer = "${eac.cachyos-eac-signing-key}/cachyos-eac-ca.der";
  # SHA-256 of the CachyOS EAC CA, as pinned by CachyOS's cachyos-eac-signing-key PKGBUILD.
  caSha256 = "2D:EC:B6:43:0E:3A:D1:22:1A:4E:6F:D3:20:00:29:7F:13:BE:51:DC:76:AB:76:F4:1F:26:FE:44:C5:E8:36:AD";

  # Copies the CachyOS-signed boot chain to the ESP, after Lanzaboote's own install hook.
  # Adapted from patrickhaahr/nixos-config#41 (MIT, Copyright (c) 2026 patrickhaahr). Unlike that
  # one it leaves BootOrder and the default entry alone unless `easyAntiCheat.bootByDefault` is on:
  # Lanzaboote stays the default boot and this chain only runs when `boot-eac` asks for it once.
  installEntry = pkgs.writeShellApplication {
    name = "install-eac-entry";
    runtimeInputs = with pkgs; [
      coreutils
      diffutils
      efibootmgr
      gnugrep
      gnused
      sbsigntool
      systemd
      util-linux
    ];
    text = ''
      esp=${lib.escapeShellArg esp}
      dst="$esp/EFI/cachyos-eac"
      label="CachyOS EAC"

      # $1 is the toplevel being installed.
      spec=$(readlink -f "$1/specialisation/${specialisation}")

      # Never install a kernel that is not signed by the CachyOS EAC CA.
      sbverify --cert ${caCrt} "$spec/kernel" > /dev/null || {
        echo "easy-anti-cheat: $spec/kernel is not signed by the CachyOS EAC CA" >&2
        exit 1
      }

      put() {
        cmp -s "$1" "$2" || install -m644 "$1" "$2"
      }

      mkdir -p "$dst" "$esp/loader/entries"
      put ${bootEfi} "$dst/systemd-bootx64.efi"
      put "$spec/kernel" "$dst/vmlinuz"
      put "$spec/initrd" "$dst/initrd"
      sbverify --cert ${caCrt} "$dst/vmlinuz" > /dev/null
      sbverify --cert ${caCrt} "$dst/systemd-bootx64.efi" > /dev/null

      tmp_entry=$(mktemp)
      trap 'rm -f "$tmp_entry"' EXIT
      printf 'title   CachyOS (EAC)\nsort-key zz-eac\nlinux   /EFI/cachyos-eac/vmlinuz\ninitrd  /EFI/cachyos-eac/initrd\noptions init=%s/init %s\n' \
        "$spec" "$(cat "$spec/kernel-params")" > "$tmp_entry"
      put "$tmp_entry" "$esp/loader/entries/${entry}"

      # --create-only: the entry exists for BootNext but is not added to BootOrder.
      boot_list=$(efibootmgr)
      if ! grep -qF "$label" <<< "$boot_list"; then
        dev=$(findmnt -no SOURCE "$esp")
        efibootmgr --quiet --create-only \
          --disk "/dev/$(lsblk -no PKNAME "$dev")" \
          --part "$(cat "/sys/class/block/$(basename "$dev")/partition")" \
          --label "$label" \
          --loader '\EFI\cachyos-eac\systemd-bootx64.efi'
      fi
    ''
    + lib.optionalString cfg.bootByDefault ''

      # Boot the CachyOS chain by default. The entry goes first in BootOrder so the firmware starts
      # CachyOS's systemd-boot. Nothing is changed unless the firmware entry exists, and BootOrder
      # is only touched after the default entry is set. Lanzaboote's loader reads the same
      # LoaderEntryDefault, so `boot-normal` sets a one-shot entry to get back to the normal system.
      boot_list=$(efibootmgr)
      num=$(sed -n "s/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} \+$label\b.*/\1/p" <<< "$boot_list" | head -n1)
      [ -n "$num" ] || {
        echo "easy-anti-cheat: no \"$label\" firmware entry, BootOrder left as it was" >&2
        exit 1
      }
      bootctl --esp-path="$esp" set-default ${entry}
      order=$(sed -n 's/^BootOrder: //p' <<< "$boot_list")
      new=$num
      IFS=, read -ra ids <<< "$order"
      for id in "''${ids[@]}"; do
        [ "$id" = "$num" ] || new="$new,$id"
      done
      [ "$order" = "$new" ] || efibootmgr --quiet --bootorder "$new"
    '';
  };

  # Boot the CachyOS-signed chain once; the boot after that returns to the normal default.
  bootEac = pkgs.writeShellApplication {
    name = "boot-eac";
    runtimeInputs = with pkgs; [
      efibootmgr
      gnused
      systemd
    ];
    text = ''
      [ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"

      boot_list=$(efibootmgr)
      num=$(sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} \+CachyOS EAC\b.*/\1/p' <<< "$boot_list" | head -n1)
      [ -n "$num" ] || {
        echo 'no "CachyOS EAC" firmware entry: the boot loader install (nh os boot) creates it' >&2
        exit 1
      }

      efibootmgr --quiet --bootnext "$num"
      # The CachyOS systemd-boot reads the same loader/entries as Lanzaboote's; without a one-shot
      # it would stop at its menu (hold Space to see it either way).
      bootctl set-oneshot ${entry} || echo 'note: no one-shot entry set; pick "CachyOS (EAC)" in the menu' >&2

      echo "Booting CachyOS (EAC) once (firmware entry $num)"
      systemctl reboot
    '';
  };

  # Counterpart of boot-eac when the CachyOS chain is the default: start Lanzaboote's boot manager
  # once, on the newest generation. Lanzaboote's loader also honours LoaderEntryDefault (the EAC
  # entry), so a one-shot entry is needed on top of BootNext.
  bootNormal = pkgs.writeShellApplication {
    name = "boot-normal";
    runtimeInputs = with pkgs; [
      coreutils
      efibootmgr
      findutils
      gnugrep
      gnused
      systemd
    ];
    text = ''
      [ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"

      esp=${lib.escapeShellArg esp}
      # Lanzaboote's entries are EFI/Linux/nixos-generation-<N>-<hash>.efi; specialisations have a
      # longer name and are skipped. The newest generation is the one its menu lists first.
      gen=$(find "$esp/EFI/Linux" -maxdepth 1 -name 'nixos-generation-*.efi' -printf '%f\n' \
        | grep -E '^nixos-generation-[0-9]+-[0-9a-z]+\.efi$' | sort -t- -k3,3n | tail -n1 || true)
      [ -n "$gen" ] || {
        echo "no nixos-generation-*.efi under $esp/EFI/Linux" >&2
        exit 1
      }

      boot_list=$(efibootmgr -v)
      num=$(grep -iF '\EFI\systemd\systemd-bootx64.efi' <<< "$boot_list" | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\).*/\1/p' | head -n1)
      [ -n "$num" ] || {
        echo "no firmware entry for Lanzaboote's systemd-boot (EFI\systemd\systemd-bootx64.efi)" >&2
        exit 1
      }

      bootctl --esp-path="$esp" set-oneshot "$gen"
      efibootmgr --quiet --bootnext "$num"

      echo "Booting the normal system once ($gen, firmware entry $num)"
      systemctl reboot
    '';
  };

  # One-time Secure Boot step. Prints the plan unless --execute is given. sbctl does not
  # deduplicate, so a second run would add the certificate again (the firmware key storage is
  # small): it refuses when the CA is already enrolled.
  enrollCa = pkgs.writeShellApplication {
    name = "easy-anti-cheat-enroll-ca";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      openssl
      sbctl
    ];
    text = ''
      [ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"

      execute=0
      if [ "''${1:-}" = "--execute" ]; then execute=1; fi

      # The package must carry the certificate CachyOS publishes in its signing-key PKGBUILD.
      fingerprint=$(openssl x509 -in ${caCrt} -noout -fingerprint -sha256 | cut -d= -f2)
      [ "$fingerprint" = "${caSha256}" ] || {
        echo "refusing: CA fingerprint $fingerprint is not the expected ${caSha256}" >&2
        exit 1
      }

      sbctl status || true
      echo

      enrolled=$(sbctl list-enrolled-keys)
      if grep -q 'CachyOS EAC CA' <<< "$enrolled"; then
        echo "refusing: the CachyOS EAC CA is already in the db; enrolling it again would duplicate it" >&2
        exit 1
      fi

      cat << EOF
      CachyOS EAC CA, SHA-256 $fingerprint

      This will:
        1. install ${caDer} as /var/lib/sbctl/keys/custom/db/cachyos-eac-ca.der
        2. run: sbctl enroll-keys --append --partial db --custom --ignore-immutable

      It appends the CA to db and keeps the keys already there. It does not touch PK, KEK or dbx.
      From then on the firmware boots anything CachyOS signs. Changing Secure Boot keys changes
      what the TPM measures; keep the LUKS passphrase at hand.

      EOF

      if [ "$execute" -eq 0 ]; then
        echo "Dry run. Run again with --execute to do it."
        exit 0
      fi

      install -Dm644 ${caDer} /var/lib/sbctl/keys/custom/db/cachyos-eac-ca.der
      sbctl enroll-keys --append --partial db --custom --ignore-immutable
      echo
      sbctl list-enrolled-keys
      echo
      echo 'The db section must list "CachyOS EAC CA" next to the entries it had.'
    '';
  };

  # Post-boot checklist for the EAC session, after CachyOS's `eac-status` (it ships in
  # cachyos-settings, which NixOS does not have). Read-only. Passing it does not prove that Epic
  # accepts the system; only launching a protected game does.
  checkEac = pkgs.writeShellApplication {
    name = "easy-anti-cheat-check";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gawk
      gnugrep
      openssl
      sbsigntool
      tpm2-tools
    ];
    text = ''
      [ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"

      bad=0
      ok() { printf '[ OK ] %s\n' "$*"; }
      fail() { printf '[FAIL] %s\n' "$*"; bad=$((bad + 1)); }
      warn() { printf '[WARN] %s\n' "$*"; }
      check() {
        desc=$1
        shift
        if "$@"; then ok "$desc"; else fail "$desc"; fi
      }
      efivar() {
        od -An -tu1 -j4 -N1 "/sys/firmware/efi/efivars/$1-8be4df61-93ca-11d2-aa0d-00e098032b8c" | tr -d ' '
      }
      hex() { od -An -v -tx1 | tr -d ' \n'; }

      check "running the EAC kernel ${eacPackages.kernel.modDirVersion} (uname: $(uname -r))" \
        test "$(uname -r)" = "${eacPackages.kernel.modDirVersion}"

      check "Secure Boot is enabled" test "$(efivar SecureBoot)" = 1
      check "firmware is not in Setup Mode" test "$(efivar SetupMode)" = 0
      check "TPM 2.0 is present" test "$(cat /sys/class/tpm/tpm0/tpm_version_major)" = 2
      check "lockdown is in integrity mode" grep -q '\[integrity\]' /sys/kernel/security/lockdown
      check "module signature enforcement is on" \
        test "$(cat /sys/module/module/parameters/sig_enforce)" = Y
      check "kexec is disabled" test "$(cat /proc/sys/kernel/kexec_load_disabled)" = 1
      check "the BPF LSM is active" grep -qw bpf /sys/kernel/security/lsm
      check "IOMMU is active with DMA translation (iommu.passthrough=0)" \
        grep -q 'iommu.passthrough=0' /proc/cmdline
      check "IOMMU groups exist" \
        test "$(find /sys/kernel/iommu_groups -mindepth 1 -maxdepth 1 | wc -l)" -gt 0
      ${lib.optionalString hasNvidia ''
        check "NVIDIA module is CachyOS's signed ${nvidiaModule.value.version}" \
          test "$(cat /sys/module/nvidia/version)" = "${nvidiaModule.value.version}"
      ''}

      # The files the firmware loaded must carry CachyOS's signature, not ours.
      check "the booted kernel is signed by the CachyOS EAC CA" \
        sbverify --cert ${caCrt} /run/booted-system/kernel
      check "the EFI/cachyos-eac kernel is signed by the CachyOS EAC CA" \
        sbverify --cert ${caCrt} ${lib.escapeShellArg esp}/EFI/cachyos-eac/vmlinuz
      check "the EFI/cachyos-eac systemd-boot is signed by the CachyOS EAC CA" \
        sbverify --cert ${caCrt} ${lib.escapeShellArg esp}/EFI/cachyos-eac/systemd-bootx64.efi

      ca_hex=$(openssl x509 -in ${caCrt} -outform der | hex)
      db_hex=$(hex < /sys/firmware/efi/efivars/db-d719b2cb-3d3a-4596-a3bc-dad00e67656f)
      check "the CachyOS EAC CA is in the Secure Boot db" grep -qF "$ca_hex" <<< "$db_hex"

      # What the firmware used to verify each image is in the TPM event log (PCR 7, authority
      # events). EAC wants those to be well-known keys: CachyOS's, and Microsoft's for option ROMs.
      # Our own db key showing up there means a loader signed by us took part in this boot.
      authority=$(tpm2_eventlog /sys/kernel/security/tpm0/binary_bios_measurements 2> /dev/null \
        | awk -v RS='- EventNum:' '/EV_EFI_VARIABLE_AUTHORITY/ { gsub(/[^0-9a-f]/, ""); print }') || true
      if [ -z "$authority" ]; then
        warn "cannot read the authority events of the TPM event log: boot chain keys not checked"
      else
        if grep -qF "$ca_hex" <<< "$authority"; then
          ok "the boot chain was verified by the CachyOS EAC CA (TPM event log)"
        else
          fail "no image of this boot was verified by the CachyOS EAC CA (TPM event log)"
        fi
        own=/var/lib/sbctl/keys/db/db.pem
        if [ -r "$own" ] && grep -qF "$(openssl x509 -in "$own" -outform der | hex)" <<< "$authority"; then
          warn "the boot was also verified by our own db key: EAC reports this"
        else
          ok "no image of this boot was verified by our own db key"
        fi
      fi

      echo
      if [ "$bad" -eq 0 ]; then
        echo "All checks passed. Only launching a protected game shows whether Epic accepts it."
      else
        echo "$bad check(s) failed."
        exit 1
      fi
    '';
  };

  # Nix pins the packages by hash, but the hash only says "the bytes did not change". This checks
  # that the pinned files are what CachyOS signed (the detached .sig of each Arch package, made
  # with the repository key). Run it after moving the input: `nixup update nix-cachyos-kernel`.
  # Network only here, never in a build. The key file holds the public key; its fingerprint is
  # checked below, and it is the same key CachyOS's own repo script imports (F3B607488DB35A47).
  pins = lib.importJSON "${inputs.nix-cachyos-kernel}/eac/version.json";
  checkedPins = [
    "linux-cachyos-eac"
    "linux-cachyos-eac-headers"
    "systemd-boot-cachyos-signed"
    "cachyos-eac-signing-key"
  ]
  ++ lib.optional hasNvidia "linux-cachyos-eac-nvidia-open";
  # One line per package, each ending in a newline: `read` skips a last line without one.
  pinList = pkgs.writeText "easy-anti-cheat-pins" (
    lib.concatMapStrings (n: "${n} ${pins.${n}.url} ${pins.${n}.hash}\n") checkedPins
  );
  verifySources = pkgs.writeShellApplication {
    name = "easy-anti-cheat-verify-sources";
    runtimeInputs = with pkgs; [
      coreutils
      curl
      gawk
      gnugrep
      gnupg
      openssl
    ];
    text = ''
      cache="''${XDG_CACHE_HOME:-$HOME/.cache}/easy-anti-cheat-sources"
      if [ "''${1:-}" = "--cache" ]; then cache=''${2:?--cache needs a directory}; fi
      mkdir -p "$cache"

      expected=882DCFE48E2051D48E2562ABF3B607488DB35A47
      GNUPGHOME=$(mktemp -d)
      export GNUPGHOME
      trap 'rm -rf "$GNUPGHOME"' EXIT
      gpg --batch --quiet --import ${./cachyos-signing-key.asc} 2> /dev/null
      fpr=$(gpg --batch --with-colons --fingerprint | awk -F: '/^fpr:/ { print $10; exit }')
      [ "$fpr" = "$expected" ] || {
        echo "refusing: the key file is $fpr, expected $expected" >&2
        exit 1
      }

      bad=0
      while read -r name url hash; do
        file="$cache/$(basename "$url")"
        got=
        [ -s "$file" ] && got="sha256-$(openssl dgst -sha256 -binary "$file" | base64 -w0)"
        if [ "$got" != "$hash" ]; then
          curl -fsSL -o "$file" "$url" < /dev/null
          got="sha256-$(openssl dgst -sha256 -binary "$file" | base64 -w0)"
        fi
        if [ "$got" != "$hash" ]; then
          printf '[FAIL] %-32s hash is %s, pinned %s\n' "$name" "$got" "$hash"
          bad=$((bad + 1))
          continue
        fi

        curl -fsSL -o "$file.sig" "$url.sig" < /dev/null || {
          printf '[FAIL] %-32s no .sig at %s.sig\n' "$name" "$url"
          bad=$((bad + 1))
          continue
        }
        status=$(gpg --batch --status-fd 1 --verify "$file.sig" "$file" 2> /dev/null < /dev/null || true)
        if grep -q "^\[GNUPG:\] VALIDSIG .* $expected\$" <<< "$status"; then
          printf '[ OK ] %-32s hash matches the pin, signed by CachyOS\n' "$name"
        else
          printf '[FAIL] %-32s signature is not a valid CachyOS signature\n' "$name"
          bad=$((bad + 1))
        fi
      done < ${pinList}

      echo
      if [ "$bad" -eq 0 ]; then
        echo "All pinned packages are signed by the CachyOS repository key ($expected)."
      else
        echo "$bad package(s) failed."
        exit 1
      fi
    '';
  };
in
{
  imports = [ inputs.nix-cachyos-kernel.nixosModules.epic-eac ];

  options.easyAntiCheat.bootByDefault = lib.mkEnableOption ''
    booting the CachyOS EAC session by default: `nh os boot`/`switch` put its firmware entry first
    in BootOrder and set it as the default loader entry. `boot-normal` then boots the normal
    system once. Off: Lanzaboote stays the default and `boot-eac` boots the EAC session once.
    Turning it off later does not undo it: run `sudo bootctl set-default ""` and reorder with
    `sudo efibootmgr -o`'';

  config = {

    nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.default ];

    assertions = [
      {
        assertion = config.boot.loader.external.enable;
        message = "easy-anti-cheat installs its boot entry after the external boot loader hook (Lanzaboote).";
      }
    ];

    environment.systemPackages = [
      bootEac
      # boot-eac asks for the sudo password and then reboots, so it needs a terminal; the window stays
      # open after it exits so errors can be read.
      (pkgs.makeDesktopItem {
        name = "boot-eac";
        desktopName = "Restart PC into Fortnite (CachyOS EAC)";
        comment = "Boot the CachyOS Easy Anti-Cheat session once";
        exec = "ghostty --wait-after-command=true -e boot-eac";
        icon = "system-reboot";
        categories = [ "System" ];
      })
      enrollCa
      checkEac
      verifySources
    ]
    ++ lib.optional cfg.bootByDefault bootNormal;

    # NixOS only compares the inhibitors present in both systems, so the key must exist in the normal
    # system too. A different value stops `switch`/`test` from moving between this session and the
    # normal one (different kernel and modules); `nh os boot` is still fine.
    system.switch.inhibitors.easy-anti-cheat = "normal";

    # Run Lanzaboote's hook (its failure still fails the install), then copy the CachyOS chain. A
    # failure of that second step only warns: it must never stop the normal boot loader install.
    system.build.installBootLoader = lib.mkForce (
      pkgs.writeShellScript "install-bootloader" ''
        ${config.boot.loader.external.installHook} "$@" || exit
        ${lib.getExe installEntry} "$1" || echo "warning: the CachyOS EAC boot entry was not updated" >&2
      ''
    );

    specialisation.${specialisation}.configuration = {
      boot = {
        kernelPackages = lib.mkForce eacPackages;
        kernelPatches = lib.mkForce [ ];

        # Only modules CachyOS signed load: usb_oc and v4l2loopback (out-of-tree, ours) go; the NVIDIA
        # module is CachyOS's signed build, the same version as the userspace driver. hardware.nvidia
        # blacklists nouveau as usual.
        extraModulePackages = lib.mkForce (lib.optional hasNvidia nvidiaModule.value);
        kernelModules = lib.mkForce (
          lib.filter (
            m:
            !(lib.elem m [
              "usb_oc"
              "v4l2loopback"
            ])
            && (hasNvidia || !(lib.hasPrefix "nvidia" m))
          ) config.boot.kernelModules
        );

        # Fallback without NVIDIA: nouveau would bind the eGPU and hang its display engine ("core
        # notifier timeout", GSP RPC warning), blocking the greeter's Hyprland: black screen after
        # the LUKS prompt (seen on 2026-12-04). hardware.nvidia blocks it when enabled, so block it
        # here; with no driver bound there is no /dev/dri/egpu and Hyprland uses the iGPU.
        blacklistedKernelModules = lib.optionals (!hasNvidia) [
          "nouveau"
          "nova_core"
          "nvidiafb"
        ];
        initrd.availableKernelModules = lib.mkIf (!hasNvidia) (
          lib.mkForce (lib.filter (m: !(lib.hasPrefix "nvidia" m)) config.boot.initrd.availableKernelModules)
        );

        # CONFIG_HIBERNATION=n; also keeps the eGPU resume units out of its initrd.
        resumeDevice = lib.mkForce "";

        # What EAC checks on the measured command line (CachyOS's eac-setup writes the same).
        kernelParams = lib.mkAfter (
          [
            "lockdown=integrity"
            "iommu.passthrough=0"
            "intel_iommu=on"
            "module.sig_enforce=1"
            "sysctl.kernel.kexec_load_disabled=1"
          ]
          # The blacklist above is read from /etc/modprobe.d; this one also covers the first boot stage.
          ++ lib.optional (!hasNvidia) "modprobe.blacklist=nouveau,nova_core,nvidiafb"
        );
        kernel.sysctl."kernel.kexec_load_disabled" = 1;
      };

      security.lsm = lib.mkForce [
        "landlock"
        "lockdown"
        "yama"
        "integrity"
        "bpf"
      ];

      # Inside this session `nh os switch` must pick this specialisation (nh reads /etc/specialisation,
      # which NixOS does not write) and NixOS must refuse to switch to the normal system; a new EAC
      # kernel or NVIDIA module version needs a reboot too.
      environment.etc."specialisation".text = specialisation;
      system.switch.inhibitors.easy-anti-cheat = lib.mkForce (
        "eac-${eacPackages.kernel.modDirVersion}"
        + lib.optionalString hasNvidia "-nvidia-${nvidiaModule.value.version}"
      );

      # Epic's installer/service and launcher exist only in this session, not in the normal system.
      services.epic-eac.enable = true;
      # DualSense: GE-Proton10-34 puts its own libxkbcommon (up to V_1.9.0) first in LD_LIBRARY_PATH,
      # but the nixpkgs libSDL3 that winebus loads in this FHS sandbox needs V_1.10.0, so winebus dies
      # ("Failed loading SDL3 library") and no controller reaches the game. Heroic is not affected:
      # umu runs Proton in Steam Linux Runtime 4, whose libSDL3 needs only V_1.0.0. Preloading the
      # sandbox's own libxkbcommon fixes the launcher. The raw hidraw path still fails in plugplay
      # (0xe000020b), so SDL is preferred: the pad shows up as an Xbox controller (Xbox glyphs).
      environment.systemPackages = [
        (pkgs.epic-games-launcher.override {
          extraEnv = {
            LD_PRELOAD = "/usr/lib64/libxkbcommon.so.0";
            PROTON_PREFER_SDL = "1";
          };
        })
      ];

      systemd.services.usb-oc.enable = lib.mkForce false;

      warnings = lib.optional (!hasNvidia) ''
        easy-anti-cheat: nixpkgs has no NVIDIA userspace matching CachyOS's signed module, so the EAC
        session runs without NVIDIA: the monitors wired to the eGPU stay off there. Pin the driver in
        the specialisation or wait for nix-cachyos-kernel to follow.
      '';

      # Fallback only: without the signed module the NVIDIA driver cannot be used at all.
      services.xserver.videoDrivers = lib.mkIf (!hasNvidia) (lib.mkForce [ "modesetting" ]);
      hardware.nvidia.powerManagement.enable = lib.mkIf (!hasNvidia) (lib.mkForce false);
    };
  };
}
