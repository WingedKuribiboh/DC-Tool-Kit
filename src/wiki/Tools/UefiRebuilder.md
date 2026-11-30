# UEFI Partition Rebuilder

`Tools\UefiRebuilder.exe` fixes Windows that will not boot because the **EFI system partition** (the small boot partition) is damaged, empty or deleted. It formats that partition and writes fresh Windows boot files to it with `bcdboot`.

> [!danger] This formats a partition
> Step 4 **erases** the partition you pick. Pick the EFI partition (small, FAT32, usually 100-500 MB), never the Windows partition. Any other boot loaders on it (for example Linux) will be lost.

## When to use it
- "No bootable device", "Boot device not found" or a BCD error, but the Windows partition and files are still there.
- After cloning a disk when the clone will not boot.

## Where to run it
Windows on the machine will not boot, so run it from a recovery environment:
- Boot the drive and choose **Hiren's BootCD PE** (see [[ISOs]]). When its desktop loads, open the toolkit drive in File Explorer and run `Tools\UefiRebuilder.exe`.
- It also works on a working Windows PC with the broken disk attached.

## Procedure
1. Start the tool. The log shows the firmware type (should be **UEFI**) and whether it is running in WinPE.
2. **1. Windows folder:** pick the installed Windows, usually `C:\Windows`. It finds it by itself; use *Browse...* if not. It ignores the WinPE you booted from (`X:\Windows`).
3. **2. Boot disk:** pick the disk Windows is on. Click *Refresh* if disks are missing.
4. **3. EFI partition:** pick the EFI / System partition on that disk (FAT32, hidden/System).
5. Click **4. Format & Rebuild EFI Partition**, read the warning and confirm.
6. Wait for *"Rebuild completed successfully."* Remove the toolkit drive and reboot.
7. Use *Save log...* if you need a record for the ticket.

## Troubleshooting
- **"No installed Windows found"**: the Windows drive is probably BitLocker-locked. Unlock it first (see [[BitUnlocker]], or `manage-bde -unlock C: -rp <recovery password>`), then use *Browse*.
- **No EFI partition listed**: the disk may be MBR/Legacy, or the partition was deleted. Create a new FAT32 EFI partition (about 300 MB) first, for example with MiniTool Partition Wizard in Hiren's, then run this tool.
- **Still not booting**: check the BIOS boot order and that the BIOS is in UEFI mode.

Back to [[Tools]].
