# ⚠️ Drive Structure - DO NOT MODIFY

> [!danger] Do not change the drive's structure
> **Do not rename, move, delete or add files or folders on the toolkit drive.** Do not format it, repartition it, or write an ISO to it with Rufus or similar.
>
> The boot menu, the launchers and the updater all find their files by **exact name and path**. Changing anything will break them, often without an obvious error:
> - Tools stop opening ("Program not found").
> - ISOs disappear from the boot menu or lose their automatic setup.
> - The updater re-downloads everything or cannot find where things go.
> - Reformatting or repartitioning removes Ventoy and the drive no longer boots at all.

## The layout (for reference only)
| Path | What it is | Visible? |
|---|---|---|
| `UpdateToolkit.exe` / `UpdateToolkit.app` | The updater (Windows / Mac) | Yes |
| `ISO\1-Windows Install\` | Windows 11 ISOs | Yes |
| `ISO\2-Linux Install\` | Ubuntu and Fedora ISOs | Yes |
| `ISO\3-Repair\` | Hiren's, Memtest86+, SystemRescue, ShredOS | Yes |
| `Tools\` | Launchers and toolkit tools | Yes |
| `README.md` | Technical notes | Yes |
| `programs\` | The real programs the launchers start | Hidden |
| `system\` | Updater scripts, portable Python, `ver.log` | Hidden |
| `ventoy\` | Boot menu settings, theme, Windows answer file | Hidden |
| `autorun.inf`, `DCToolKit.ico`, `.VolumeIcon.icns` | Drive name and icon | Hidden |
| `system\key.txt` | Temporary BitLocker key hand-off, wiped after use (see [[BitUnlocker]]) | Only when in use |

Hidden folders are hidden on purpose. Leave them hidden.

## What you CAN do
- Run anything in `Tools\` and boot anything in `ISO\`.
- Run the updater ([[Updating]]) as often as you like.
- ~~Create `key.txt` at the root for a BitLocker unlock (it is wiped afterwards).~~
- Rename the drive's label (the name shown in Explorer/Finder). Ventoy does not care about the name.

## What you must NOT do
- Rename or move any file or folder, including ISOs (the boot menu and updater need the exact names).
- Delete anything to "clean up" or make space.
- ~~Add your own ISOs, programs or files. Ask the toolkit maintainer to add them properly.~~
- Store client data, passwords or keys on the drive. ^[An Encrypted Storage is Planned]
- Unhide and edit files in `programs\`, `system\` or `ventoy\`.
- Format, repartition, or use Rufus/balenaEtcher on this drive.
- Unplug the drive while the updater is running.

## If something is broken
1. Run the updater with **force re-download** (see [[Updating]]). This fixes most missing or damaged programs and ISOs.
2. If that does not fix it, reinstall the toolkit with the latest installer (`DC-Tool-Kit-<version>-windows.exe` or `-mac.zip`) pointed at the drive. It keeps your ISOs and replaces everything else with a clean copy.
3. If the drive will not boot at all, Ventoy itself needs to be reinstalled. ~~Hand the drive to the toolkit maintainer.~~

Back to [[index|Welcome]].
