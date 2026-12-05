# Tools

~~Everything in the `Tools\` folder on the drive. Plug the drive into a working Windows PC (or a client machine) and run what you need from there.~~

> [!warning] Launchers need the hidden `programs\` folder
> Everything in `Tools\` is a small **launcher**. They start the real program from the hidden `programs\` folder by an exact path. If a launcher says **"Program not found"**, the program has not been downloaded yet. Run the updater (see [[Updating]]). Do not move or rename anything. See [[Drive Structure - DO NOT MODIFY]].

## Toolkit tools (made for this drive)
| Tool | Where | What it does |
|---|---|---|
| [[BitUnlocker]] | `Tools\BitLocker\` | Unlock a BitLocker drive with the recovery key and turn BitLocker off |
| [[Browser Health]] | `Tools\Malware Scans\` | Check and clean browser extensions, search engines, notification permissions and new tab pages (Windows and Mac) |
| [[User Manager]] | `Tools\NetUserManager.exe` | Reset passwords, rename users, add/remove admin, create users |
| [[UefiRebuilder]] | `Tools\UefiRebuilder.exe` | Rebuild a broken EFI boot partition so Windows boots again |
| [[Winget Installer]] | `Tools\Winget Installer.exe` | Tick common programs (browsers, Zoom, VLC, Office, ...) and install them with winget |

## Third-party tool groups
| Group | Folder | Used for |
|---|---|---|
| [[Malware Scans]] | `Tools\Malware Scans\` | Virus, adware and junkware removal, startup cleanup |
| [[Storage]] | `Tools\Storage\` | Disk health, cloning/imaging, partitions, bootable USBs, disk usage |
| [[Stress Test]] | `Tools\Stress Test\` | GPU and CPU load testing |
| [[Utilities]] | `Tools\Utilities\` | Zip files, driver removal, file search, text editing, SSH |

For pop-ups, hijacked searches and other browser trouble, start at [[Browser Tools]].

## Extra: Sysinternals Suite
The full Microsoft Sysinternals Suite is in the hidden `programs\` folder. It has no launcher: open `programs\` (show hidden items) and run the tool you need from there. Do not move it out.

## Tips
- Most tools ask for **administrator** rights. Click *Yes* on the UAC prompt.
- Items marked *(installer)* install onto the machine. Only install them on a client PC if the job needs it, and uninstall when done unless the client wants to keep it.

Back to [[index|Welcome]].
