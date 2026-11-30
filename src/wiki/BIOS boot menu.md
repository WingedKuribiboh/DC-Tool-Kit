# BIOS Boot Menu

To boot from the toolkit drive you need the machine's **one-time boot menu**. It lets you pick the USB drive for this boot only, without changing the normal boot order. This page lists the keys for each brand and what to try when the menu will not open.

## How to open it
1. Plug the toolkit drive in **before** powering on.
2. Shut the machine down fully (see *Fast Startup* below), then power it on.
3. Right away, **tap** the boot menu key about once a second until the menu shows. Don't just hold it down.
4. Pick the USB drive. If it is listed twice, pick the **UEFI** entry (for example *UEFI: SanDisk ...*).
5. The Ventoy menu loads. Continue on [[ISOs]].

> [!tip] Laptops with an Fn key
> On many laptops the F-keys control volume and brightness by default. If the key does nothing, try **Fn + the key** (for example Fn + F12).

## Boot menu keys by brand
| Brand | One-time boot menu | BIOS / UEFI setup | Notes |
|---|---|---|---|
| **Dell** | F12 | F2 | |
| **HP** | F9 | F10 | Or press **Esc** for the startup menu, then F9. |
| **Lenovo ThinkPad / ThinkCentre** | F12 | F1 | Older ThinkPads: press Enter at the logo, then F12. |
| **Lenovo IdeaPad / Yoga / Legion** | F12 (Fn + F12) | F2 (Fn + F2) | Or use the **Novo button**: a small pinhole or button on the side, pressed with the machine off. It opens a menu with *Boot Menu*. |
| **ASUS laptops** | Esc | F2 | |
| **ASUS desktops / motherboards** | F8 | Del | |
| **Acer** | F12 | F2 | The F12 menu is often **disabled**. Turn on *F12 Boot Menu* in the BIOS (F2) first. |
| **MSI** | F11 | Del | |
| **Gigabyte** | F12 | Del | |
| **ASRock** | F11 | F2 or Del | |
| **Microsoft Surface** | Hold **Volume Down**, press and release Power, keep holding until the logo goes away | Hold **Volume Up** + Power | No F-keys. Volume Down boots straight from USB. |
| **Toshiba / Dynabook** | F12 | F2 | |
| **Samsung** | F10 or Esc | F2 | |
| **Fujitsu** | F12 | F2 | |
| **Intel NUC** | F10 | F2 | |
| **Framework** | F12 | F2 | |
| **Supermicro (servers / workstations)** | F11 | Del | |
| **Apple Mac (Intel)** | Hold **Option (⌥)** at the chime or Apple logo | N/A | See the Mac notes below. |
| **Apple Mac (Apple Silicon M1 and later)** | N/A | N/A | **Cannot boot the toolkit drive.** |

> [!note] Unknown brand or custom-built PC
> Try **F12**, then **F11**, then **F8**, then **Esc**. Many machines show the key on the logo screen for a second, for example *"F12 Boot Options"*. For a custom-built PC, the motherboard brand is what counts (ASUS, MSI, Gigabyte, ASRock).

## From Windows, without a key
Use this when the machine boots too fast to catch the key, or the key does not work:
1. In Windows, hold **Shift** and click **Start > Power > Restart**.
2. On the blue screen choose **Use a device** and pick the USB drive (it may be called *EFI USB Device*).
3. If *Use a device* is missing, choose **Troubleshoot > Advanced options > UEFI Firmware Settings > Restart** to get into the BIOS, then pick the USB drive in its boot menu or boot override.

From an admin Command Prompt, `shutdown /r /fw /t 0` restarts the machine straight into the BIOS.

## Mac notes
- **Intel Macs:** hold **Option** while powering on and pick the orange **EFI Boot** drive.
- Intel Macs with a **T2 chip** (most 2018-2020 models) block USB booting by default. Boot to Recovery (hold **Cmd + R**), open **Utilities > Startup Security Utility**, and set *Allowed Boot Media* to **Allow booting from external or removable media**. Set *Secure Boot* to **No Security** if the drive still won't boot. Put both settings back afterwards.
- **Apple Silicon Macs** (M1, M2, M3 and later) only boot macOS-style systems. None of the ISOs on the drive will run on them. The toolkit drive can still be used on a Mac to run the updater and [[BitUnlocker]]'s key entry app.

## When the USB drive is not in the list
| Problem | Fix |
|---|---|
| The key is ignored and Windows starts | **Fast Startup** skips the key. Hold **Shift** while clicking *Shut down*, then power on again. Or use the *From Windows* steps above. |
| The menu opens but there's no USB entry | Try another USB port, ideally one directly on the machine (not a hub or dock). On desktops, use a port on the back. |
| Only a non-UEFI (legacy) entry is shown | Enter the BIOS and turn on **UEFI boot** or **USB boot**. Some machines have a *USB Boot* or *Boot from external device* setting that's off by default. |
| A Secure Boot error or a blue *Verification failed* screen | See the Secure Boot tip in [[ISOs]]. Enroll the Ventoy key once, or turn Secure Boot off for the job and back on afterwards. |
| The BIOS is password protected | You need the owner's BIOS password. Do not try to bypass it. Use *From Windows* if Windows still boots and the machine allows it. |
| *Use a device* is missing on a BitLocker machine | Have the BitLocker recovery key ready before changing BIOS settings. Turning off Secure Boot or changing the boot mode can trigger a recovery key prompt next boot. See [[BitUnlocker]]. |

> [!warning] Put the BIOS back the way you found it
> If you changed a BIOS setting (Secure Boot, boot mode, boot order, USB boot), change it back before you hand the machine back. On BitLocker machines changing these settings can make Windows ask for the recovery key.

Back to [[ISOs]] · [[index|Welcome]].
