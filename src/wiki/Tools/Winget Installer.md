# Winget Installer

`Tools\Winget Installer.exe` opens a window with a checklist of common programs and installs the ticked ones with Windows' `winget` in one go. It also opens by itself the first time you sign in after a Windows 11 install from the drive (see [[Features#Windows 11 automatic setup]]).

## What it can do
- **Tick programs** one by one, or tick a group name to tick everything under it.
- **Select all / Select none**, then **Install selected**. Programs install silently one after another; the log box shows each result.

| Group | Programs |
|---|---|
| Browsers | Google Chrome, Mozilla Firefox, DuckDuckGo Browser, Opera |
| Communication | Zoom |
| Media | VLC media player |
| Productivity | Microsoft Office, Google Earth Pro, Google Drive, Dropbox |

## Notes
- The PC needs **internet**. After a fresh install, winget can take a few minutes to appear; the tool waits up to 5 minutes.
- It asks for **administrator** rights (click *Yes* on the UAC prompt).
- Every run is logged to `C:\ProgramData\DC-Toolkit\winget.log`. If a program fails, the status bar says so; the log has winget's exit code and output.
- ~~To add a program, edit the `$Catalog` list at the top of `programs\Winget\WingetInstaller.ps1` (find ids with `winget search <name>`).~~
- ~~Install only what the client asked for.~~

Back to [[Tools]].
