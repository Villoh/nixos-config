# Gaming

Gaming is split in two so that a host can offer support without every user getting
a launcher.

| Layer | Where | What it provides |
| --- | --- | --- |
| Host support | `profiles/gaming.nix` → `modules/nixos/gaming/` | 32-bit graphics and audio, Steam controller udev rules, GameMode, Gamescope and the `Steam (user profile)` session |
| User clients | `modules/home/gaming/` | Steam, Proton-GE, Lutris, Heroic, Bottles, Wine/Winetricks, ProtonUp-Qt, ProtonPlus, MangoHud, GOverlay, Ludusavi |

Only `desktop` imports the profile, and only Mikel's Home Manager profile on that
host imports the user module (`hosts/desktop/default.nix`). The Zenbook and any
other user do not inherit it.

## Rules

- `programs.steam.enable` stays `false`: it would install a global Steam client.
  The NixOS module only supplies graphics libraries and fonts.
- The Home Manager module asserts that `hardware.steam-hardware` and 32-bit
  graphics are enabled on the host.
- GameMode is a host opt-in. Mikel's groups stay `wheel`, `networkmanager`,
  `docker` and `al68`; `gamemode` is not added.
- The `Steam (user profile)` session launches the logged-in user's own Steam
  through Gamescope and reports an error if that user has none installed.

## Proton and Wine versions

Proton-GE is declared in Nix and its Steam wrapper discovers it. Anything else
(Proton-CachyOS when available, Wine runners, per-launcher settings) is managed
from ProtonUp-Qt, ProtonPlus, Lutris or Heroic inside the user session. Those are
user settings and are not pinned in NixOS.

## HDR

Hyprland HDR (`render.cm_auto_hdr = 1`, fullscreen HDR content only) needs the game to
run on Wine's Wayland driver. Checked on 2026-11-22:

- **Proton Experimental does not work for HDR.** Neither the stable build
  (`experimental-11.0-20261112`) nor the `bleeding-edge` beta
  (`experimental-bleeding-edge-11.0-479548-20261122`) ships `winewayland`: only
  `winex11` is present, and their `proton` script has no `PROTON_ENABLE_WAYLAND` or HDR
  handling. The game runs through XWayland and reports "HDR is not detected".
- **Alternative: GE-Proton.** GE-Proton11-12 ships `winewayland` and detects HDR from the
  Wayland output. In Steam, force it under Properties → Compatibility, then launch with
  `PROTON_ENABLE_WAYLAND=1 PROTON_FORCE_HDR=1 %command%` in fullscreen. `PROTON_FORCE_HDR`
  is what makes Hyprland's `cm_auto_hdr` output look like HDR to Wine. Verified working
  with God of War on the TCL 27C2A.
- Use the monitor that runs 10-bit. The Acer VG280K is on HDMI 2.0 at 8-bit (see
  `hosts/zenbook/display.lua`), so HDR does not apply there.

The [Arch wiki HDR page](https://wiki.archlinux.org/title/HDR) agrees with this setup and
adds:

- **Vulkan HDR WSI:** NVIDIA 595.58.03 and later ship `VK_EXT_swapchain_colorspace` and
  `VK_EXT_hdr_metadata`, so the host's 595.112.07 needs neither the `vk-hdr-layer` package
  nor `ENABLE_HDR_WSI=1`. Older drivers do.
- **Flags:** its example sets `PROTON_ENABLE_HDR=1` (which sets `DXVK_HDR=1`). GE-Proton11-12's
  `proton` script says HDR detection no longer needs it; `PROTON_FORCE_HDR=1` is the flag
  that matters under Hyprland's `cm_auto_hdr`.
- **Other builds with the Wayland driver:** proton-cachyos with `PROTON_ENABLE_WAYLAND=1`
  and `DXVK_HDR=1`. Not installed here.
- **Gamescope is not a good fallback on NVIDIA.** The wiki warns that NVIDIA "is known to
  have critical issues" with Gamescope HDR, and Gamescope's HDR also needs the compositor to
  support the colour-management protocols. Not tested here.
- **Desktop HDR** needs `cm = "hdr"` and `bitdepth = 10` on the monitor. It is left off
  because it looked dim and washed out (see `hosts/zenbook/display.lua`); fullscreen HDR
  content switches automatically.
- **"HDR option missing although the display supports it"** can be a panel that keeps its
  HDR block in a DisplayID 2.0 extension. Not the case here: both monitors expose it in
  the CTA-861 block (PQ and HLG, BT.2020).

## Frame stalls on an NVIDIA eGPU

Periodic stalls of the game's render thread (CPU - Render 40-66 ms every ~10 s, also in
menus, GPU idle) came from `monitor-input watch` polling `ddcutil` every 10 s. DDC/CI goes
through the NVIDIA driver and holds its lock (`os_acquire_rwlock`), which blocks the game's
render and RHI threads. Stopping the watcher removed the stalls.

- `monitor-input` now reacts to DRM uevents only. The Acer raises a uevent when it leaves
  the PC's input; the TCL does not, so use `SUPER+CTRL+G` there.
- Other timer-driven GPU queries blocked the same threads: MangoHud's `gpu_stats` (its NVML
  thread) did, and `nvidia-smi dmon` very likely does. Leave `gpu_stats` out of
  `MANGOHUD_CONFIG` and measure with `frametime,fps` only.
- These ruled out as causes (no change when toggled): Proton Experimental vs GE-Proton,
  `VKD3D_CONFIG` options, DX11 vs DX12, Reflex/DLSS, CPU core pinning, ntsync vs fsync,
  Thunderbolt bandwidth, VRAM, temperature.

## ntsync

`boot.kernelModules = [ "ntsync" ]` (`modules/nixos/gaming/steam.nix`) creates `/dev/ntsync`.
Proton 11+ and GE-Proton use it when present and fall back to fsync otherwise. Check it is
in use with `ls -l /proc/$(pgrep -x GameThread | head -1)/fd | grep -c ntsync`: a non-zero
count means the game uses it. It did not change the stalls above.

## Zenbook

The Zenbook has no gaming profile. Add `profiles/gaming.nix` and
`modules/home/gaming` deliberately if games should run on the eGPU (see
[installation-laptop](installation-laptop.md#nvidia-egpu)). The one exception is
the Easy Anti-Cheat boot path below.

## Fortnite and Easy Anti-Cheat (Zenbook)

EAC Linux v2 only accepts a boot manager and kernel signed by a key Epic recognises.
Lanzaboote signs with our own key and nixpkgs kernels are built locally, so neither passes.
`modules/nixos/gaming/easy-anti-cheat.nix` (imported by `hosts/zenbook/default.nix`) keeps
Lanzaboote as the normal boot and adds a second chain made only of files CachyOS signed,
from the `nix-cachyos-kernel` flake input (experimental upstream; pins kernel `7.3.5-2`).

| Piece | What it does |
| --- | --- |
| Specialisation `eac` | CachyOS-signed kernel, signed NVIDIA module (`620.73.04`, the nixpkgs userspace version), `lockdown=integrity`, `module.sig_enforce=1`, `services.epic-eac` and the Epic Games Launcher (`epic-games-launcher`, see below) |
| ESP install hook | After Lanzaboote's own hook, `nh os boot`/`switch` copy the chain to `/boot/EFI/cachyos-eac`, write `loader/entries/cachyos-eac.conf` and create a `CachyOS EAC` firmware entry. `BootOrder` and the default entry are not touched. A failure only warns. `nh os test` does not run it |
| `sudo boot-eac` | Boots the EAC chain **once** (`BootNext` plus `bootctl set-oneshot`); the next boot is Lanzaboote again. The launcher entry "Restart PC into Fortnite (CachyOS EAC)" runs it in Ghostty (it asks for the sudo password, then reboots; the window stays open after the command exits) |
| `easyAntiCheat.bootByDefault` | Option, **off** by default. On: `nh os boot`/`switch` put `CachyOS EAC` first in `BootOrder` and run `bootctl set-default cachyos-eac.conf`, so the EAC session is the normal boot, and `sudo boot-normal` boots Lanzaboote once on its newest generation |
| `sudo easy-anti-cheat-enroll-ca` | Dry run; `--execute` appends the CachyOS EAC CA to the Secure Boot `db`. Done once on this machine; it refuses to enrol twice |
| `sudo easy-anti-cheat-check` | Checks the running session (kernel, lockdown, enrolled CA, TPM event log). Only the EAC session should pass |
| `easy-anti-cheat-verify-sources` | Verifies hash and GPG signature of the 5 pinned CachyOS packages |

Setup, once: `sudo easy-anti-cheat-enroll-ca --execute`, then `nh os boot .#zenbook` (copies
the chain to the ESP), then `sudo boot-eac`.

### EAC session as the default boot

Set `easyAntiCheat.bootByDefault = true;` in `hosts/zenbook/default.nix`, then `nh os boot .#zenbook`
from the EAC session and reboot. The hook sets `LoaderEntryDefault` first and only then reorders
`BootOrder`; if the `CachyOS EAC` firmware entry is missing it changes nothing and warns. Lanzaboote
(`Boot0005`) stays second in `BootOrder`, so the firmware falls back to it if the CachyOS boot
manager does not start.

- You lose hibernation, `usb_oc` and `v4l2loopback` in daily use (see Limits).
- `sudo boot-normal` (also installed only with the option on) sets a one-shot entry to the newest
  `nixos-generation-N-<hash>.efi` and `BootNext` to Lanzaboote's `systemd-boot`.
- Turning the option off later does **not** undo it: `sudo bootctl set-default ""` and
  `sudo efibootmgr -o 0005,0001,000A,0000` (adapt to your list).
- Tested only with stubbed `efibootmgr`/`bootctl` on a fake ESP (ordering, missing entry, newest
  generation, specialisation skipped). **Not tested on the real firmware**: that CachyOS's
  `systemd-boot` honours `LoaderEntryDefault` over `loader.conf`, that the one-shot entry from
  Lanzaboote's loader reaches the generation, and the real file names under `EFI/Linux`.

### Rules

- **Inside the EAC session use `nh os boot` (or `nh os switch -s eac`), never `switch` to the
  normal system.** `system.switch.inhibitors` carries a value that changes with the EAC kernel
  and NVIDIA version; the blocking itself was not tested.
- After `nixup update nix-cachyos-kernel` run `easy-anti-cheat-verify-sources`, and read the
  diff first (the input follows `master`).
- If nixpkgs moves to an NVIDIA version other than the signed module's, the session falls
  back to the iGPU (nouveau blocked) and prints a warning instead of failing the rebuild; the
  eGPU monitors are then off in that session.
- Changes to the module only reach the ESP after `nh os boot` and a reboot through
  `sudo boot-eac`; a running session predicts an older generation.

### Limits (by design)

- The EAC kernel loads only modules CachyOS signed: **no `usb_oc`** (DualSense at 250 Hz),
  no `v4l2loopback`, and **no hibernation** (`resumeDevice = ""`). The normal system keeps
  all of them.
- The ESP holds the extra chain (kernel, initrd, boot manager); it was at 53 % after the
  first install.
- Verified on this machine: `easy-anti-cheat-check` passes (the TPM event log shows the boot
  verified by the CachyOS CA and not by our own key), the eGPU monitors work with the signed
  NVIDIA module, and Epic accepts the kernel (Fortnite runs). The control run of the check on
  the normal session (it must fail) was not done.

### Fortnite with Heroic (recommended)

Heroic (`modules/home/gaming/packages.nix`) runs Fortnite in the EAC session with no extra
Nix configuration. Setup, in the EAC session:

1. Heroic → **Wine Manager** → *GE-Proton* tab → download **GE-Proton-latest**. Heroic's default
   list only offers the system `wine`, which is not Proton and not usable for EAC. The NixOS
   `proton-ge-bin` is invisible to Heroic (its `compatibilitytools.d` is empty).
2. Install Fortnite from the Epic store, choose GE-Proton-latest as Wine version and untick *all
   DLCs*, *Save the World* and *LEGO Fortnite* (about 43 GiB instead of 145 GiB).
3. Game: `~/Games/Heroic/Fortnite`; prefix: `~/Games/Heroic/Prefixes/Fortnite` (created by
   GE-Proton-latest, prefix version `11.0-100`). Settings:
   `pfx/drive_c/users/steamuser/AppData/Local/FortniteGame/Saved/Config/WindowsClient/GameUserSettings.ini`.

Checked on this machine: the DualSense works in the menu **with PlayStation glyphs**, and the
Epic service `/usr/local/bin/easyanticheat_eos` is running for the game. The log shows a match
join passing its `Anticheat` step. Not checked: playing a full match, haptics, adaptive
triggers, gyro. `GE-Proton-latest` is an alias that moves: pin a specific version in the game's
Wine settings once it works.

`services.epic-eac` (Epic's installer and service) must stay enabled: it provides the system
service and socket that every launcher uses. `easyanticheat_eos` in `/usr/local/bin` dates
from 2026-12-04 18:19, before Heroic was used; which program ran Epic's installer was not checked.

### Fortnite settings on the eGPU

The RTX 3080 has 10 GB. At 4K with Epic quality, D3D12 crashed with "Out of video memory".
With shadows 1, global illumination 0, reflections 0, textures 1 and DLSS Quality it runs at
about 100 fps using ~7 of 10 GiB. `-dx11` was not needed. The `NVRM ... paramsStatus=0x19`
kernel lines are `NV_ERR_INSERT_DUPLICATE_NAME` noise, not out-of-memory. A fresh prefix starts
with default (higher) values, so re-apply them; back up `Saved/Config` before deleting a prefix.

### Epic Games Launcher in the EAC session (alternative)

The specialisation also installs `epic-games-launcher` (new EGLv2; data in
`~/.local/share/com.epicgames.eglv2`, own GE-Proton10-34). It works, with two caveats:

- **DualSense:** GE-Proton10-34 puts its own `libxkbcommon` first in `LD_LIBRARY_PATH` (the file is
  `libxkbcommon.so.0.9.2`, which provides symbols up to `V_1.9.0`), while the nixpkgs `libSDL3`
  that `winebus` loads in the launcher's FHS sandbox needs `V_1.10.0`. `winebus` logged `Failed loading SDL3
  library`, the service died (error 1053) and no controller reached the game. The module starts
  the launcher with `LD_PRELOAD=/usr/lib64/libxkbcommon.so.0` and `PROTON_PREFER_SDL=1`
  (`epic-games-launcher.override { extraEnv = ... }`). The pad then arrives as a generic SDL
  gamepad (`is_gamepad 1`) and the game shows **Xbox glyphs**.
- Without `PROTON_PREFER_SDL=1` it fails even with the preload: the raw `hidraw` path breaks in
  `plugplay` (`Failed to create or open device ... 0xe000020b`), also in a fresh prefix.
- Heroic does not show this problem because `umu` runs Proton inside Steam Linux Runtime 4
  (`~/.local/share/umu/steamrt4`): `winebus` loads that runtime's `libSDL3`, which needs
  `libxkbcommon` only up to `V_1.0.0`, and the pad arrives as a raw DualSense (PlayStation
  glyphs). Measured on the running `winebus` process (mapped libraries, environment), with
  `objdump -T`, and in Heroic's prefix registry: the DualSense node
  `USB\VID_054C&PID_0CE6&MI_03\256&4C:...` is complete (`HIDClass`, `Service=winehid`, a `HID\`
  child) with neither `PROTON_PREFER_SDL` nor `PROTON_DISABLE_HIDRAW` set. That is the same device
  ID that failed with `0xe000020b` in the Epic launcher's GE-Proton10-34, so the ID itself (colons
  included) is not the problem; the hidraw failure looks specific to that older Proton or its
  sandbox (not verified).
