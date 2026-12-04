# Features

~~What the DC Toolkit drive can do, at a glance.~~

## One drive, two uses
- **Boot it** (from the [[BIOS boot menu]] to install Windows or Linux, test RAM, wipe disks, or get a rescue desktop. See [[ISOs]].
- **Open it** ~~in Windows~~ to run repair, diagnostic and cleanup tools straight from the USB. Nothing needs installing except the items marked *(installer)*. See [[Tools]].

## Boot menu (Ventoy)
- All ISOs in one menu, grouped into *Windows Installers*, *Linux Installers / Live* and *Repair & Recovery*.
- Friendly names and a yellow tip for each entry explaining what it is for.
- Dangerous entries are labelled clearly (ShredOS).
- Works on UEFI and most legacy BIOS machines.

## Windows 11 automatic setup
Booting either Windows 11 ISO applies an answer file that skips most of the setup screens:
- Accepts the licence agreement. Setup **still asks** for the product key, the language and the disk to install on.
- Skips the "connect to a network" requirement.
- Skips the Microsoft account screen and creates a local administrator account called **`User` with no password**. It signs in automatically the first time; after that, just press Enter at the login screen.
- Sets English (US) region and keyboard, and skips the privacy questions.
- At the first sign-in, opens the [[Winget Installer]] so you can tick the programs the client needs. Keep the drive plugged in until then, and have internet ready.

> [!tip]
> Set a password on the `User` account (or create the client's own account with [[User Manager]]) before handing the machine back, if the client wants one.

If the automatic setup does not happen: make sure you picked the auto-install template when Ventoy asked, and that the ISO has its exact name (`Win11_x64.iso` / `Win11_arm.iso`).

## Built-in toolkit tools
- [[BitUnlocker]] - unlock and decrypt BitLocker drives with a recovery key, including a Mac app to enter the key.
- [[Browser Health]] - check and clean up every browser on a Windows PC or Mac.
- [[User Manager]] - local account passwords, admin rights, new users, all in a window.
- [[UefiRebuilder]] - rebuild a broken EFI boot partition.
- [[Winget Installer]] - checklist installer for common programs; also opens at the first sign-in after a Windows 11 install.

## Third-party tools
About 25 portable tools for [[Malware Scans]], [[Storage]], [[Stress Test]] and [[Utilities]], plus the full Sysinternals Suite.

## One-click updates
`UpdateToolkit.exe` (Windows) and `UpdateToolkit.app` (Mac) download the latest ISOs and programs from the official websites, check them, and keep track of versions. Either OS can update the same drive. See [[Updating]].

## Clean drive view
The working folders (`programs\`, `system\`, `ventoy\`) are hidden so techs only see `ISO\`, `Tools\` and the updater. The drive shows up with the toolkit name and icon on Windows and Mac.

## Rules for using the drive
- **No client data, passwords or BitLocker keys on this drive.** If you must copy something off a client machine, delete it afterwards.
- ShredOS erases entire disks. Verify the target.
- Do not change the drive's folders or files. See [[Drive Structure - DO NOT MODIFY]].

Back to [[index|Welcome]].
