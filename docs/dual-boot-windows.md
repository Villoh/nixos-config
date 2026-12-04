# Dual boot with Windows

This guide covers NixOS and Windows/AtlasOS installed on separate disks, each with its own EFI System Partition (ESP). `/boot` must be mounted to the NixOS ESP. Do not format, copy over, or modify Windows' original ESP as part of NixOS installation.

## systemd-boot (current desktop setup)

systemd-boot loads EFI binaries from its own ESP; it cannot directly launch Windows' boot manager from an ESP on another disk. Copy Windows' Microsoft boot files to the NixOS ESP so systemd-boot can auto-detect them.

Identify the Windows ESP by filesystem, label, and PARTUUID; do not guess device names, which can change between boots:

```bash
lsblk -o NAME,FSTYPE,PARTUUID,LABEL,MOUNTPOINTS
findmnt /boot
```

Confirm `/boot` is the NixOS ESP. Mount the Windows ESP read-only using its PARTUUID, then copy the Microsoft directory:

```bash
sudo mkdir -p /mnt/windows-esp
sudo mount -o ro /dev/disk/by-partuuid/<WINDOWS-ESP-PARTUUID> /mnt/windows-esp
sudo mkdir -p /boot/EFI/Microsoft
sudo cp -a /mnt/windows-esp/EFI/Microsoft/. /boot/EFI/Microsoft/
sudo umount /mnt/windows-esp
```

Do **not** create `/boot/loader/entries/windows.conf`. With the copied `EFI/Microsoft/Boot/bootmgfw.efi`, systemd-boot auto-discovers Windows on the next boot. A manual entry for the same EFI binary creates a duplicate menu option. Check `bootctl list` after reboot. If a previous manual `windows.conf` exists, remove or rename that file, but keep `/boot/EFI/Microsoft`; removing the copy makes the automatic menu option disappear.

The motherboard's NVRAM Windows Boot Manager entry remains a separate fallback and points to the original Windows ESP. The copied files on `/boot` are only for systemd-boot's menu. Windows updates that replace its boot files may require copying `EFI/Microsoft` to `/boot` again.

If Windows appears in the menu but does not boot, disable UEFI Fast Boot. This is separate from Windows Fast Startup.

### Default entry and booting Windows once

The desktop does not set `bootctl set-default @saved`. Each rebuild makes the newest NixOS generation the default, because `@saved` keeps pointing at the previously selected (older) generation. To boot Windows without changing the default, use a one-shot entry; the next boot returns to NixOS:

```bash
sudo bootctl set-oneshot auto-windows && reboot
```

`auto-windows` is the ID of the auto-discovered "Windows Boot Manager" entry. Confirm it with `bootctl list`.

If `bootctl status` still shows `Default Entry: @saved` after removing the old setting, clear the stale EFI variable with `sudo bootctl set-default ""`, then run `nh os boot .#desktop`.

## Zenbook: Windows To Go on an external SSD

The Zenbook boots Windows (AtlasOS) from a Windows To Go SSD in a USB-NVMe enclosure behind a Thunderbolt/USB4 dock. Do not use the copy-to-`/boot` method above here: it did not work. With `EFI/Microsoft` copied to the NVMe ESP, a second `Windows Boot Manager` entry for it appeared in the firmware and booting it ended in `0xc000000e` ("A required device isn't connected or can't be accessed"). It failed twice, with the SSD at 480 Mbit/s and again at 10 Gbit/s, so the link speed is not the cause. The cause was not established; the `BCD` entries were correct (partition and disk GUIDs matching the SSD). Because of this, Windows does not appear in the systemd-boot/Lanzaboote menu. If you copied it, remove the copy and the stale entry (`<NNNN>` is the number of the entry whose path is on the NVMe ESP, never the one on the SSD's ESP):

```bash
sudo rm -r /boot/EFI/Microsoft
nix shell nixpkgs#efibootmgr -c efibootmgr -v   # find the entry whose path is on the NVMe ESP
nix shell nixpkgs#efibootmgr -c sh -c 'sudo "$(command -v efibootmgr)" -B -b <NNNN>'
```

Boot Windows from its own ESP instead. The firmware already has a `Windows Boot Manager` entry that points at the SSD's ESP by PARTUUID, so it does not depend on the port or on `sda`/`sdb` letters, which change between boots. `hosts/zenbook` installs a `boot-windows` command that finds that entry by PARTUUID, refuses to continue if the SSD link is not SuperSpeed, sets `BootNext` and reboots; the boot after that returns to NixOS:

```bash
sudo boot-windows
```

The launcher entry "Restart PC into Windows (To Go)" runs the same command in Ghostty (sudo password, then reboot); the window stays open after it exits so an error such as the SuperSpeed refusal can be read.

By hand, the equivalent is:

```bash
nix shell nixpkgs#efibootmgr -c sh -c 'sudo "$(command -v efibootmgr)" -n <NNNN>' && reboot
```

The firmware boot menu (`Esc`) also lists the SSD, as `Windows Boot Manager (<model>)`. Pick that one, not the one named after the NVMe.

This works with Secure Boot on: the Windows boot manager is signed by Microsoft and `sbctl enroll-keys --microsoft` puts those certificates in `db`.

Limits seen on this machine:

- **The USB link must be SuperSpeed.** When the SSD had fallen back to the USB 2.0 branch of the dock (480 Mbit/s, bus 3 in `lsusb -t`), Windows died with `INACCESSIBLE_BOOT_DEVICE (0x7B)`; at 10 Gbit/s it boots. The link is negotiated at power-on. Before booting Windows, check that the speed reads `10000` and reseat the cable if it does not (`<dev>` is the USB device of the SSD bridge, found with `lsusb -t`):

  ```bash
  cat /sys/bus/usb/devices/<dev>/speed
  ```

- After failed boots Windows goes straight to Automatic Repair without trying to boot. Press `Enter` and choose to continue to Windows.
- **Shutdown and restart hang on a black screen** and the machine has to be powered off with the button. Cause not established (seen with and without the eGPU). The SSD holds the running system's NTFS, so avoid forced power-offs when you can, and never mount that volume read-write from Linux; mount it read-only if you need to look at it.

## GRUB with os-prober (alternative)

GRUB can probe other disks and add Windows to its menu during bootloader
installation. This replaces systemd-boot and must first be tested with Secure
Boot disabled. Bootloader selection belongs to `hosts/desktop/default.nix`,
not shared core. Edit its existing loader settings to disable systemd-boot
when enabling GRUB:

```nix
{
  boot.loader.systemd-boot.enable = false;
  boot.loader.grub.enable = true;
  boot.loader.grub.device = "nodev"; # UEFI, not MBR
  boot.loader.grub.useOSProber = true;
  boot.loader.efi.canTouchEfiVariables = true;
}
```

Review `git diff`, run `nix flake check`, then use `nh os test . -H desktop`
for runtime checks. **`test` does not install GRUB or change the boot menu**, so
it cannot verify Windows detection or booting through GRUB.

Before installing GRUB, back up the NixOS ESP and current boot configuration,
keep recovery media and the firmware Windows Boot Manager fallback available,
and obtain explicit approval for this permanent bootloader change. Only then
run `nh os boot . -H desktop` to install the selected boot configuration and
reboot with Secure Boot disabled. Check both NixOS and Windows from GRUB;
use the recovery route if either fails. Reinstall the boot configuration after
relevant Windows bootloader changes to refresh os-prober results. Never run
this permanent step automatically.

## Secure Boot

For Secure Boot with the current systemd-boot-style menu, use Lanzaboote and retain the copied Microsoft files on `/boot`. Enroll Microsoft's signing certificates so Windows remains bootable. GRUB and Limine require their own boot-entry and signing setup. See [Secure Boot on NixOS](./secure-boot.md).
