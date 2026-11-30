# Storage

All in `Tools\Storage\`.

| Tool | What it does |
|---|---|
| **Hard Disk Sentinel** | Checks disk health (SMART), temperature and expected lifetime for HDDs and SSDs. Start here for slow or failing drives. |
| **Macrium Reflect** *(installer)* | Clones a disk or makes a full backup image. Use it for drive upgrades (HDD to SSD). |
| **MiniTool Partition Wizard** *(installer)* | Resize, move, create, delete and convert partitions (MBR/GPT). |
| **Rufus** | Writes an ISO to a USB drive to make it bootable. |
| **Samsung Magician** *(installer)* | Samsung SSD tool: health, firmware updates, secure erase. Samsung drives only. |
| **WinDirStat** | Shows what is using the disk space, as a map. |

## Common jobs
- **Is the drive dying?** Hard Disk Sentinel. Anything other than *Excellent/Good* health, or reallocated/pending sectors, means back up and replace.
- **Clone to a new SSD:** Macrium Reflect > *Clone this disk*. If the clone will not boot, use [[UefiRebuilder]].
- **Disk full:** WinDirStat.

> [!warning]
> Partition changes and clones can destroy data if you pick the wrong disk. Check the disk size and model before you click apply. Back up first when you can.

> [!note]
> Do not use Rufus on the toolkit drive itself. It would erase the drive. See [[Drive Structure - DO NOT MODIFY]].

Back to [[Tools]].
