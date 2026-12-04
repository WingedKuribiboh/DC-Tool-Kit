# IT Toolkit Drive

Ventoy multiboot external USB drive (SSD/HDD). Boot it for installers/rescue ISOs; open it in Windows for tools and scripts.

## Building the installer packages
The repo is packed into two self-extracting installers in `dist\`. Each one asks for the target (the Ventoy drive root), extracts the toolkit, hides `programs\`, `system\` and `ventoy\`, renames the drive (default `DC-TOOLKIT`) and gives it the toolkit icon.

| Package | Run it on | How |
|---|---|---|
| `DC-Tool-Kit-<version>-windows.exe` | Windows | Double-click, pick the drive, click Extract. Silent: `DC-Tool-Kit-<version>-windows.exe /target:E:\ /silent`. `/nolabel` skips the rename. |
| `DC-Tool-Kit-<version>-mac.zip` | macOS | Double-click the zip to unzip it, then open `DC Tool Kit Installer.app` and pick the drive. From Terminal: `bash "DC Tool Kit Installer.app/Contents/Resources/main.sh" /Volumes/DRIVE` (add `--nolabel` to skip the rename). The app is only built on a Mac (`build.sh`); a package built on Windows holds `DC-Tool-Kit-<version>-mac.command` instead (zipped, because a bare `.command` loses its run permission when downloaded or copied through Windows). It is unsigned, so the first time macOS may block it: right-click > Open, or on macOS 15+ System Settings > Privacy & Security > Open Anyway. |

Build on a Mac (or Linux):
1. Install mono once for the C# compiler (`brew install mono`) and the Xcode command line tools for Swift (`xcode-select --install`).
2. From the repo root run `./build.sh`. Options: `--version 1.2.0` (default: today's date), `--label NAME` (drive name, default `DC-TOOLKIT`), `--no-compile` (reuse the committed launchers and extractor stub; `UpdateToolkit.exe` and `UpdateToolkit.app` are still compiled).

Build on Windows:
1. Double-click `build.bat`, or run `powershell -ExecutionPolicy Bypass -File build.ps1`. Options: `-Version 1.2.0`, `-Label NAME`, `-NoCompile`. It uses the `csc.exe` that ships with Windows (.NET Framework 4.x); no SDK needed. Swift does not run there, so a Windows-built package has no `UpdateToolkit.app` (Mac users still get `system/Update/UpdateToolkit.command`); build on a Mac to include it.

Both scripts do the same steps and both produce both packages:
1. Compile `UpdateToolkit.exe` (from `src\UpdateToolkit`) and, on a Mac, `UpdateToolkit.app` (from `src\UpdateToolkitMac`) into `dist\build\` - always; neither is stored in the repo. Unless `--no-compile`/`-NoCompile`, also rebuild the `Tools\` launchers from `src\Launchers\launchers.txt` and the Windows extractor stub `src\SelfExtractor\SelfExtractor.exe`.
2. Zip everything listed in `src\SelfExtractor\payload.txt` (`README.md`, `ISO`, `Tools`, `programs`, `system`, `ventoy`). ISOs, `.DS_Store`/`._*` files, `__pycache__`, `*.pdb`, logs and `key.txt` are left out; the empty `ISO\` folders are kept. The build also adds the drive-root files: `autorun.inf` (drive name + icon on Windows), `DCToolKit.ico` and `.VolumeIcon.icns` (drive icon on a Mac), plus the freshly built `UpdateToolkit.exe`, `UpdateToolkit.app` and Browser Health (into `Tools\Malware Scans\`). `UpdateToolkit.exe` and the Windows installer get the same icon.
3. Windows package = `SelfExtractor.exe` + zip + a 16-byte trailer (zip offset + `DCTKSFX1`). Mac package = `src\SelfExtractor\mac-header.sh` + zip.

Notes:
- Installing over an older toolkit: both installers first delete the old version's files (`Tools`, `system`, `ventoy`, `src`, the updaters, `README.md`, drive icon files and anything else an older layout put at the root), so nothing stale is left. Only `ISO\` (with any downloaded ISOs) and `programs\` stay, plus `system\Update\ver.log`, which records the installed versions so nothing is downloaded again. A very old `src\Programs` folder is moved to `programs\`. Cleanup runs only when the target already contains a toolkit, never deletes files it does not recognise, and is skipped for a git checkout.
- Icon: `src\Icon\` holds a placeholder (`DCToolKit.png` source, `DCToolKit.ico` for Windows, `DCToolKit.icns` for macOS). To replace it, overwrite all three with the same names; on a Mac you can make the `.icns` from a 1024x1024 PNG with `sips`/`iconutil`.
- Drive name: set with `--label` / `-Label` (written to `autorun.inf`). FAT32 allows 11 characters, exFAT 15; longer names are cut. Ventoy finds its partitions by position, not by name, so renaming is safe. On Windows the rename may show a UAC prompt (it uses `label.exe`); if it is declined the drive keeps its name but `autorun.inf` still shows the label in Explorer.
- The Mac installer deletes the `._*` files macOS writes on FAT/exFAT drives (except `._.` at the root, which holds the volume-icon flag).
- Hidden items: Windows sets the Hidden attribute; the Mac sets `chflags hidden`, which on a FAT/exFAT drive is the same Hidden attribute, so Windows hides them too. Show them with *View > Hidden items* (Windows) or Cmd+Shift+. (Finder).
- The packages are unsigned. Windows SmartScreen: *More info > Run anyway*. macOS: if the `.command` was downloaded, right-click > Open (or `xattr -d com.apple.quarantine <file>`); if it lost its execute bit, run it with `bash` as above.
- `dist\` is git-ignored. The Windows package is about the size of `programs\` (Macrium alone is ~180 MB).

## Getting the programs and ISOs
The ISOs and most portable programs are **not stored in this repo**. They are downloaded by the update tool:

- Windows: run `UpdateToolkit.exe all` at the drive root (GUI), or the scripts directly: `system\Update\Update-Isos.cmd` for the ISOs and `system\Update\Update-Tools.cmd` for the programs.
- macOS: double-click `UpdateToolkit.app` at the drive root - the same window as the Windows updater (Update All / ISOs / Tools, Cancel, check only, force re-download, progress bars, coloured log, Open ver.log, Change... drive). Args: `open UpdateToolkit.app --args all|isos|tools [/check] [/force] [/root:/Volumes/X]`. The first run may ask to allow access to removable volumes - click Allow.
- macOS without a window: `system/Update/UpdateToolkit.command` (hidden folder) opens Terminal with a menu (update everything / ISOs / programs / check only), or takes the same arguments: `UpdateToolkit.command all|isos|tools [--list] [--force] [entry ...]`. It runs the same Python updaters and shares `ver.log`, so a drive can be updated from either OS. It keeps the Mac awake while downloading and removes the `._*` files macOS leaves on the drive.
  - Python on the Mac: it uses `python3` (3.8+) from Homebrew, python.org or the Xcode command line tools. If none is installed it downloads a portable Python (python-build-standalone 3.12, ~25 MB, SHA-256 checked) into `~/Library/Caches/DCToolKit` once - not onto the drive, because exFAT cannot store its symlinks.
  - NSIS installers (7-Zip) are unpacked with 7-Zip's own macOS `7zz`, fetched once into `system/Update/.bin`.
  - If the downloaded package's `.command` is blocked by Gatekeeper: right-click > Open.
- Run it after extracting a package (or copying the repo) to the drive, before using the `Tools\` launchers (a launcher shows "Program not found" until its program is in `programs\`).
- Exceptions that the updater does not download: DDU, FurMark, JRT, MiniTool Partition Wizard and rkill are kept in the repo; Macrium Reflect (`programs\reflect_setup_x64.exe`, over GitHub's 100 MB limit and git-ignored) must be added by hand before building.

## Layout
`programs\`, `system\`, `ventoy\` and the drive icon files are hidden on the drive.

| Path | Contents |
|---|---|
| `UpdateToolkit.exe` | GUI updater for ISOs and programs (Windows) |
| `UpdateToolkit.app` | The same updater for macOS (window) |
| `ISO\1-Windows Install` | `Win11_x64.iso`, `Win11_arm.iso` (ARM64 = Snapdragon only) |
| `ISO\2-Linux Install` | `ubuntu.iso`, `Fedora.iso` (live/install) |
| `ISO\3-Repair` | Hiren's BootCD PE (`HBCD_PE_x64.iso`), Memtest86+, SystemRescue, ShredOS (secure wipe - destructive) |
| `Tools\` | Click-to-run launchers and tools (see below) |
| `programs\` (hidden) | The actual programs the launchers point to: the downloaded portable programs and the toolkit's own tools (`BitLocker\`, `BrowserHealth\`, `NetUserManager\`, `UefiRebuilder\`, `Winget\`) |
| `system\` (hidden) | `Update\` (ISO / tool updater scripts, `UpdateToolkit.command` for the Mac Terminal, portable Python, `ver.log`) and `LauncherMaker_v2.exe` |
| `ventoy\ventoy.json` (hidden) | Boot menu names, tooltips, theme (`ventoy\theme\bsol`), and the auto-install template for the Windows 11 ISOs |
| `ventoy\script\autounattend.xml` (hidden) | Windows 11 answer file (see *Windows 11 unattended setup* below) |
| `Reports` | Output from scripts, one folder per machine |
| `autorun.inf`, `DCToolKit.ico`, `.VolumeIcon.icns` (hidden) | Drive name and icon (Windows / macOS) |
| `system\key.txt` (created on demand) | BitLocker recovery key hand-off file; wiped after use |
| `src\` (repo only, not packaged) | Source and build scripts for the tools, plus dev-only tools (`ITToolkit`, `EFI-Breaker`) |
| `build.sh`, `build.ps1`, `build.bat` (repo only) | Package builders (see above) |

### Tools
Everything in `Tools\` is a launcher; the programs themselves, including the toolkit's own tools, are in `programs\`. Each launcher `.exe` is a small stub that starts a program in `programs\` at a fixed path (it finds the toolkit root by walking up to the folder that contains `programs\`), so keep that layout intact. The `.app` launchers do the same for the Mac apps (`src\MacLaunchers`).

| Folder | Contents |
|---|---|
| `Tools\` | **UefiRebuilder.exe** - rebuilds the EFI system partition / boot files. **Winget Installer.exe** - starts `programs\Winget\Winget-Installer.cmd`: checkbox list of common programs (browsers, Zoom, VLC, Office, Google Earth Pro, Google Drive, Dropbox) installed with winget; also opens by itself at the first login after the Windows 11 unattended install; logs to `C:\ProgramData\DC-Toolkit\winget.log`. **NetUserManager.exe** - GUI for `net user`: change a local user's password, rename them, add/remove admin rights, create users (asks for admin) |
| `Tools\BitLocker` | **BitLocker Unlock.exe** - GUI to unlock with a recovery password and decrypt ; the password can be typed in or read from `system\key.txt`, **Save key.txt** writes that file (works without admin) and **Clear key.txt** overwrites and deletes it. **BitLocker Key Entry.app** - macOS app that asks for the recovery password and writes `system/key.txt` to the drive |
| `Tools\Storage` | Hard Disk Sentinel, Macrium Reflect (installer), MiniTool Partition Wizard (installer), Rufus, Samsung Magician (installer), WinDirStat |
| `Tools\Malware Scans` | Adlice Protect (RogueKiller), AdwCleaner, Autoruns, Junkware Removal Tool, Malwarebytes (installer), Revo Uninstaller, rkill; **Browser Health.exe** (Windows) and **Browser Health.app** (macOS), which check every detected browser for extensions, search engines, notification permissions and replaced new tab / home / startup pages, and clean them up (the programs are built into the packages; see *Browser Health* under *Use*) |
| `Tools\Stress Test` | FurMark, FurMark (GUI), Prime95 |
| `Tools\Utilities` | 7-Zip File Manager, Display Driver Uninstaller (run in Safe Mode), Everything, Notepad++, PuTTY |

`programs\` also holds the full Sysinternals Suite (no launcher; run from there).

## Source (`src\`)
- **Launchers** - `Launcher.cs` + `launchers.txt` (launcher name | target under `programs\` | icon in `src\Icons\`, blank for the toolkit icon). To add or change a launcher, edit `launchers.txt` and run `src/Launchers/build.sh` (Mac, mono) or `src\Launchers\build.bat` (Windows); `build.sh`/`build.ps1` also do this. Replaces `system\LauncherMaker_v2.exe`, which is kept for reference.
- **BrowserHealth** (Windows, C# WinForms) and **BrowserHealthMac** (Swift/AppKit) - source for Browser Health. `Core.cs` and `Core.swift` hold the same scan and clean-up logic, so change both. Neither build is committed: `build.sh`/`build.ps1` pack them into `programs\BrowserHealth\` (the `.app` and its `Tools\Malware Scans\Browser Health.app` launcher only on a Mac). Test copies: `src/BrowserHealth/build.sh` or `build.bat`, and `src/BrowserHealthMac/build.sh`. `/home:DIR` (Mac: `--home DIR`) points the tool at a copied or test user folder.
- **UpdateToolkitMac** - `main.swift` + `Info.plist` for `UpdateToolkit.app` (Swift/AppKit, no Xcode project). Not committed as an app: the top-level `build.sh` builds it into every package. `src/UpdateToolkitMac/build.sh [out.app]` (Xcode command line tools) builds a universal, ad-hoc signed test copy, by default in `dist/build/`.
- **SelfExtractor** - Windows extractor stub (`SelfExtractor.cs`), Mac extractor header (`mac-header.sh`) and the package list (`payload.txt`).
- **Icons** - one `.ico` per launcher, named in the third column of `Launchers\launchers.txt` and compiled into the launcher `.exe`.
- **Icon** - placeholder toolkit icon (`DCToolKit.png`, `.ico`, `.icns`) used for the drive, `UpdateToolkit.exe` and the Windows installer.
- **UpdateToolkit** (`UpdateToolkit.cs`; not committed as an exe - `build.sh`/`build.ps1` compile it into every package, and `build.bat` here builds a git-ignored test copy next to the source) - GUI with progress bars for the two updaters in `system\Update`. Args: `all|isos|tools` to start immediately, `/check` (download nothing), `/force`, `/root:X:\`.
- **BitLockerTool** - source for `programs\BitLocker\BitLocker Unlock.exe` (its `build.bat` writes there) and the script version `Unlock-And-Disable.ps1`.
- **BitLockerKeyEntry** - `launcher.c` + `build.sh` (Mac with Xcode command line tools): rebuilds the main executable of `programs/BitLocker/BitLocker Key Entry.app`, ad-hoc signs it and rebuilds its `Tools/BitLocker` launcher. The app's logic is `Contents/Resources/main.sh` inside the bundle in `programs/`.
- **MacLaunchers** - `build.sh` + `main.sh` template for the `.app` launchers in `Tools\` that open apps in `programs\`.
- **net-user-gui** - source for `programs\NetUserManager\NetUserManager.exe` (`NetUserManager.cs`, WinForms, .NET Framework 4.8). `build.sh`/`build.ps1` rebuild it there (unless `--no-compile`/`-NoCompile`); on its own run `src/net-user-gui/build.sh` (Mac, mono) or `src\net-user-gui\build.bat` (Windows).
- **UefiRebuilder** - SDK-style project (`dotnet build -c Release src/UefiRebuilder`, works on Windows or Mac); copy the built exe to `programs\UefiRebuilder\UefiRebuilder.exe`.
- **ITToolkit** (`ITToolkit\ITToolkit.exe`, `build.bat`) - DISM / SFC / CHKDSK repair, disk health, network diagnostics, UEFI/boot tools and system info. Not in the packages; copy it to the drive by hand if needed. Command line: `/target`, `/source` (e.g. `wim:E:\sources\install.wim:1`), `/scratch`, `/run:<id>[,<id>]`, `/log`, `/exit`, `/list`, `/help`.
- **EFI-Breaker** - deliberately breaks UEFI boot on a test machine/VM to practise repairs. Dev/test only; not in the packages.

`build.bat` files use the `csc.exe` that ships with Windows (.NET Framework 4.x, no SDK).

## Use
- Boot: pick the drive in the BIOS/UEFI boot menu; ISOs are listed by folder.
- Adding an ISO: drop it in the right `ISO\` subfolder, then add an `alias` and `tip` entry for it in `ventoy\ventoy.json`.
- Keep ISOs current: `system\Update\Update-Isos.cmd` (`--list` to only check, or name one entry, e.g. `ubuntu`). Covers Windows 11, Ubuntu, Fedora, Hiren's, ShredOS, Memtest86+, SystemRescue; keeps the filenames above. Uses an installed Python (3.8+) or the portable one in `system\Update\python`.
- Keep portable programs current: `system\Update\Update-Tools.cmd` (same options). Updates 7-Zip, WinDirStat, Revo, HD Sentinel, Adlice, Malwarebytes, Notepad++, AdwCleaner, Sysinternals, Everything, PuTTY, Prime95, Rufus, Samsung Magician in place. DDU, FurMark, JRT, MiniTool, Macrium and rkill are not auto-updated.
- HTTPS: the updaters trust the Windows certificate store plus `system\Update\cacert.pem` (Mozilla's CA bundle from curl.se, refreshed by `build.sh`/`build.ps1`). This avoids `CERTIFICATE_VERIFY_FAILED` on PCs whose root store is not fully populated.
- Windows 11 ISOs: Microsoft's bot protection ("Sentinel") can reject the automated download. Then download them by hand from https://www.microsoft.com/software-download/windows11 and save them as `ISO\1-Windows Install\Win11_x64.iso` / `Win11_arm.iso`.
- Windows 11 unattended setup: Ventoy's `auto_install` plugin (`ventoy\ventoy.json`) applies `ventoy\script\autounattend.xml` to `Win11_x64.iso` and `Win11_arm.iso` (amd64 and arm64). It:
  - accepts the licence agreement; Setup still asks for the product key, the language and the disk;
  - skips the network requirement (`HideWirelessSetupInOOBE`, plus the `BypassNRO` registry key as a fallback, which recent builds may ignore);
  - skips the Microsoft account and local account screens and creates a local admin `User` with **no password**, which signs in automatically once; after that, press Enter at the login screen;
  - skips the region and keyboard layout screens by setting English (US): keyboard `0409:00000409`, locale `en-US`. For another layout, change `InputLocale` (and the locales) in both `International-Core` blocks, e.g. UK = `0809:00000809` / `en-GB`;
  - skips the privacy screen (`ProtectYourPC` = 3);
  - at the first login (`FirstLogonCommands`) looks for `programs\Winget\WingetInstaller.ps1` on any drive and opens the winget installer (tick programs, or a whole group, and install them in one go; list is `$Catalog` in the script). Keep the stick plugged in until the first login; it waits up to 5 minutes for winget to appear and needs internet. Run it any time with `programs\Winget\Winget-Installer.cmd`.

  To change the account name, edit `<Name>` and `<Username>` in both `Shell-Setup` blocks. The file needs its `windowsPE` section: without it Setup does not copy the answer file into the installed system and nothing after the first reboot is applied. If it seems ignored: the ISO filenames must match `ventoy.json` exactly, boot in Ventoy's normal mode (not WIMBOOT/memdisk), pick the template (not "Boot without auto installation template") if Ventoy asks, and check that `C:\Windows\Panther\unattend.xml` exists on the installed machine.
- Versions are tracked in `system\Update\ver.log` (`[ISO]`, `[Tools]`, `[Skipped]`).
- BitLocker: on a Mac, plug in the drive and open `Tools/BitLocker/BitLocker Key Entry.app`. It asks for the 48-digit recovery password (dashes optional) and checks it, then writes it to `system/key.txt` on the drive and offers to eject it. On Windows, run `Tools\BitLocker\BitLocker Unlock.exe`, type the password and click **Save key.txt** (decline the admin prompt if you only want to save the key), or paste it into `system\key.txt` (e.g. `E:\system\key.txt`; `system` is hidden) by hand. You can also skip key.txt and type the password straight into BitLocker Unlock.exe on the locked machine. Then run `Tools\BitLocker\BitLocker Unlock.exe` on the locked machine. `system\key.txt` is overwritten and emptied right after the unlock attempt.
  - The app is unsigned (ad-hoc). Run from the drive it opens normally; if it was downloaded (e.g. a GitHub zip) macOS blocks it - right-click > Open, or run `xattr -dr com.apple.quarantine "BitLocker Key Entry.app"`. The Mac package clears this flag for you.

## Browser Health
Open `Tools\Malware Scans\Browser Health.exe` (Windows) or `Tools\Malware Scans\Browser Health.app` (Mac) on the machine being checked, signed in as the affected user - it only sees that user's browsers.

| Browsers | Windows | macOS |
|---|---|---|
| Chrome, Chrome Beta, Edge, Brave, Vivaldi, Chromium, Opera, Opera GX (every profile) | yes | yes |
| Arc | no | yes |
| Firefox (every profile) | yes | yes |
| Safari | - | yes (needs Full Disk Access) |

| Tab | Shows | Actions |
|---|---|---|
| Extensions | name, ID, version, enabled/disabled, whether a policy or another program installed it | **Remove selected** |
| Search Engines | all engines; the current default is bold and marked `DEFAULT` | **Remove selected**, **Change default**, **Reset default to built-in** |
| Notifications | sites allowed to send notifications | **Remove permission**, **Block selected** |
| Home & New Tab Pages | home and startup pages, extensions replacing the new tab page | **Change**, **Remove selected** |

The **Browser** and **Profile** drop-downs narrow every tab to one browser or one profile.

- The browser must be closed to make changes; the tool offers to close it. **Rescan** after reopening the browser to check nothing came back (sync, policies and bundled software can restore items).
- Browsers tamper-protect the default search engine (and Chromium browsers the home and startup pages), and the tool does not forge those signatures. **Change default** and Chromium **Change** open the browser's settings for you to make the change, then rescan to confirm it. Firefox and Safari home pages are written directly; **Reset default to built-in** works without opening the browser.
- Safari: search engines cannot be deleted; deleting a Safari extension moves the app that contains it to the Trash.
- Every changed or deleted file is first copied to the machine itself (never to the drive): `%LOCALAPPDATA%\DC-Toolkit\BrowserHealthBackup` or `~/Library/Application Support/DCToolKit/BrowserHealthBackup` (**Open backups**). Backups contain browser data; delete them once the job is done.
- Report only (changes nothing): `"Browser Health.exe" /scan /out:report.txt`, or on a Mac `"Browser Health.app/Contents/MacOS/BrowserHealth" --scan`. A saved report lists the client's sites and extensions, so do not keep it on the drive.

## Rules
- No customer data, passwords or BitLocker keys on this drive. If you must copy something off a customer machine, delete it afterward.
- ShredOS erases entire disks. Verify the target.
- `Tools\` launchers depend on exact paths in `programs\`; the updaters preserve them, so don't rename folders there.

## Housekeeping
- `.DS_Store`, `*.pdb`, `dist\` and FurMark's `_geexlab_log.txt` are git-ignored; delete them if they show up.
- macOS leaves `._*` files and `.Spotlight-V100`, `.fseventsd`, `.Trashes` on the drive. Ventoy ignores `._*` (`VTOY_FILT_DOT_UNDERSCORE_FILE`); they are safe to delete.
- `src\UpdateToolkit\error.txt` is a stale log from a bad `/root` argument and can be deleted.
