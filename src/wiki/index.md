---
title: Welcome
aliases:
  - Welcome
---
# DC Toolkit - Tech Handbook

> [!abstract] DC Toolkit version 1.3.0
> This handbook is for **v1.3.0**. To get the latest version, click **Update Toolkit** in the updater (see [[Updating#Updating the toolkit itself|Updating the toolkit]]).

~~The DC Toolkit is a USB drive for repairing, diagnosing and reinstalling PCs. This handbook explains what is on it and how to use it.~~

> [!danger] Do not modify the drive's structure
> Never rename, move, delete or add files and folders on the toolkit drive, and never format or repartition it. The boot menu, tools and updater depend on exact paths and **will break**. Read [[Drive Structure - DO NOT MODIFY]] before you use the drive.

## Start here
1. [[Drive Structure - DO NOT MODIFY]] - the rules, and what is where.
2. [[Features]] - what the drive can do.
3. [[Updating]] - get the latest ISOs and programs (do this first on a new drive).

## Using the drive
- **Boot from it:** [[ISOs]] - Windows and Linux installers, Hiren's BootCD PE, Memtest86+, [[SystemRescue]], ShredOS.
- **Run tools from it:** [[Tools]]
  - [[BitUnlocker]] - unlock and decrypt BitLocker drives
  - [[Browser Tools]] - which tool to use for browser problems
  - [[Browser Health]] - clean up extensions, search engines, notifications and new tab pages
  - [[User Manager]] - local users, passwords and admin rights
  - [[UefiRebuilder]] - fix a broken EFI boot partition
  - [[Winget Installer]] - install common programs on a new PC
  - [[Malware Scans]]
  - [[Storage]]
  - [[Stress Test]]
  - [[Utilities]]

## Quick fixes
| Problem                                               | Go to                                              |
| ----------------------------------------------------- | -------------------------------------------------- |
| Launcher says "Program not found"                     | [[Updating]]                                       |
| Machine asks for a BitLocker recovery key             | [[BitUnlocker]]                                    |
| Forgot local Windows password                         | [[User Manager]]                                   |
| "No bootable device" but Windows is still on the disk | [[UefiRebuilder]]                                  |
| Pop-up notifications, hijacked search or new tab page | [[Browser Tools]]                                   |
| Windows will not start and you need the client's files | [[SystemRescue#Copy files off a machine]]          |
| Machine is infected / full of adware                  | [[Malware Scans]]                                  |
| Slow or failing disk, or disk upgrade                 | [[Storage]]                                        |
| Random crashes, suspect RAM/CPU/GPU                   | [[Stress Test]], Memtest86+ in [[ISOs]]           |
| Reinstall Windows 11                                  | [[ISOs]], [[Features#Windows 11 automatic setup]] |
| GPU driver problems                                   | [[Utilities#DDU procedure]]                        |

## Rules
- **No client data, passwords or BitLocker keys on this drive.** If you must copy something off a client machine, delete it afterwards.
- **ShredOS erases entire disks.** Verify the target.
- Uninstall anything you installed for a job (Malwarebytes, Macrium, etc.) unless the client wants to keep it.
