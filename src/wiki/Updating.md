# Updating the Drive

The ISOs and most programs are downloaded from their official websites by the **updater**. Run it:
- when you first set up a drive,
- about **once a month**, or before a job that needs the latest Windows ISO,
- whenever a launcher says **"Program not found"**.

The updater only downloads what changed. It remembers installed versions in `system\Update\ver.log`, so running it again is quick.

> [!info] What you need
> - A PC or Mac with a fast internet connection. A full first run downloads **several GB** (the Windows ISOs alone are about 5-7 GB each).
> - The toolkit drive plugged in with enough free space.
> - Do not unplug the drive while it is downloading.

## On Windows
1. Plug in the drive and open it in File Explorer.
2. Double-click **`UpdateToolkit.exe`** at the root of the drive.
3. Choose what to update:
   - **Update All** - ISOs and programs (normal choice)
   - **ISOs** - only the boot ISOs
   - **Tools** - only the programs in `Tools\`
   - **Update Toolkit** - a new version of the toolkit itself (see below)
4. Optional tick boxes: **check only** (shows what is out of date, downloads nothing) and **force re-download** (downloads everything again, use if a file is broken).
5. Watch the progress bars and log. Wait for it to say it has finished, then close it.
6. Safely eject the drive.

If Windows SmartScreen blocks it: *More info > Run anyway*.

## On a Mac
1. Plug in the drive.
2. Double-click **`UpdateToolkit.app`** at the root of the drive. It is the same window as the Windows version.
3. The first time, macOS may ask to allow access to removable volumes: click **Allow**.
4. Pick **Update All**, wait for it to finish, then eject the drive.

~~If there is no `UpdateToolkit.app`, use the Terminal version instead: show hidden files (Cmd + Shift + .), open `system/Update/` and double-click `UpdateToolkit.command`, then pick *update everything* from the menu.~~

## Things the updater does NOT update
These are kept as they are and only change when a new toolkit version is installed:
- Display Driver Uninstaller (DDU), FurMark, Junkware Removal Tool, MiniTool Partition Wizard, rkill, Macrium Reflect.

## Known problems
| Problem                                                                 | Fix                                                                                                                                                                      |
| ----------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Windows 11 ISO fails to download (Microsoft blocks automated downloads) | Download it by hand from microsoft.com/software-download/windows11 and save it as `ISO\1-Windows Install\Win11_x64.iso` (or `Win11_arm.iso`). Use **exactly** that name. |
| `CERTIFICATE_VERIFY_FAILED`                                             | Usually the PC's date/time is wrong. Fix the clock and try again.                                                                                                        |
| One program or ISO keeps failing                                        | Run it again with **force re-download**. If it still fails, report it to the toolkit maintainer.                                                                         |
| ~~Drive is full~~                                                           | ~~Use a bigger drive (64 GB or more is recommended). Do not delete toolkit files to make space.~~                                                                            |

## Installing a new toolkit version
Open the updater and click **Update Toolkit**. It checks GitHub for the latest release and, if it is newer, downloads and verifies the installer. On Windows the installer then opens with your drive filled in: click **Extract**. On a Mac click **Install**; the updater reopens when it is done.

> [!note] For the maintainer
> Before building a release, set `system/Update/VERSION` to the release tag (for example `v1.3.0`).

### By hand
New versions come as an installer: `DC-Tool-Kit-<version>-windows.exe` (Windows) or `DC-Tool-Kit-<version>-mac.zip` (Mac).

**Download the latest version:** [github.com/WingedKuribiboh/DC-Tool-Kit/releases/latest](https://github.com/WingedKuribiboh/DC-Tool-Kit/releases/latest) - under **Assets**, download the file for your system.

1. Run the installer and choose the toolkit drive (its root, for example `E:\`).
2. It removes the old toolkit files and puts the new ones in place. Your downloaded ISOs, programs and `ver.log` are kept.
3. Run the updater afterwards to fetch anything new.

On a Mac, double-click the `.zip` first to unzip it, then open **DC Tool Kit Installer** that comes out. If macOS says it cannot verify the developer, go to **System Settings > Privacy & Security** and click **Open Anyway** (on older macOS: right-click the file > Open).

> [!warning]
> Always update with the updater or the installer. Never copy, move or delete files by hand. See [[Drive Structure - DO NOT MODIFY]].

Back to [[index|Welcome]].
