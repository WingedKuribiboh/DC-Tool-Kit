# ISOs (Boot Menu)

The drive is a **Ventoy** multiboot drive. Boot a machine from it and you get a menu of every ISO in the `ISO\` folder, sorted into three groups. Move the highlight onto an entry to see a yellow tip at the bottom of the screen.

## How to boot from the drive
1. Plug in the drive and power on (or restart) the machine.
2. Open the one-time boot menu. Common keys: **F12** (Dell, Lenovo), **F9** (HP), **F8** / **F11** (ASUS, MSI), **Esc** (some HP/ASUS). Or Shift + Restart in Windows > *Use a device*. Full list by brand: [[BIOS boot menu]].
3. Pick the USB drive (the UEFI entry if it is listed twice).
4. Pick a group, then an ISO.

> [!tip] Secure Boot
> If the machine refuses to boot the drive, Ventoy may show an *Enroll key* screen the first time. Follow it once, or turn Secure Boot off in the BIOS for the job and turn it back on afterwards.

## 1 - Windows Installers
| Menu name | File | Use |
|---|---|---|
| Windows 11 - x64 (Intel / AMD) | `Win11_x64.iso` | Clean install or in-place repair of Windows 11 on normal Intel/AMD PCs. |
| Windows 11 - ARM64 (Snapdragon only) | `Win11_arm.iso` | Only for ARM laptops (Snapdragon). **Will not boot on Intel/AMD.** |

Both Windows ISOs use the **automatic setup** described in [[Features#Windows 11 automatic setup]]. If Ventoy asks, choose the auto-install template, not *Boot without auto installation template*.

## 2 - Linux Installers / Live
| Menu name | File | Use |
|---|---|---|
| Ubuntu Desktop - Live / Install | `ubuntu.iso` | Live desktop: try it without installing, copy files off a dead Windows install, or install Ubuntu. |
| Fedora Workstation - Live / Install | `Fedora.iso` | Live desktop: recover files, or install Fedora. |

Choose *Try* / *Start live* to use it without changing the machine.

## 3 - Repair & Recovery
| Menu name | File | Use |
|---|---|---|
| Hiren's BootCD PE | `HBCD_PE_x64.iso` | A Windows desktop that runs from the USB. Password reset, disk and partition tools, backup/imaging, malware scanning, driver tools. Best place to run [[UefiRebuilder]] and other toolkit tools on a PC that will not boot. Needs a 64-bit UEFI PC. |
| Memtest86+ | `Memtest86plus.iso` | RAM test. Let it run at least 1-2 full passes. Any error means a bad RAM stick or slot. Does not change anything. |
| systemrescue.iso (shown by file name) | `systemrescue.iso` | Linux rescue system: disk repair, partitioning (GParted), file recovery, command-line tools. See [[SystemRescue]]. |
| ShredOS | `shredos.iso` | **Secure disk wipe.** See warning below. |

> [!danger] ShredOS destroys data permanently
> ShredOS wipes **whole drives** with no undo. Only use it to decommission a drive, with approval. Unplug every drive you are not wiping (including the toolkit drive once ShredOS has loaded, if you can) and double-check the model and size of the target.

## Adding or changing ISOs
Do not ~~add,~~ rename or remove ISOs yourself. The file names above are what the boot menu and the updater look for. To get newer versions run the updater (see [[Updating]]). If a new ISO is needed on the drive~~, ask whoever maintains the toolkit~~. See [[Drive Structure - DO NOT MODIFY]].

Back to [[index|Welcome]].
