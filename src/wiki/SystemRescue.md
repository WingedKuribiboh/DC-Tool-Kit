# SystemRescue

A Linux rescue system that runs from the toolkit drive. Use it when Windows will not start, to copy files off a machine, check or clone a failing disk, or fix partitions. It does not install anything on the machine.

`ISO\3-Repair\systemrescue.iso` (Intel / AMD 64-bit). The [[Updating|updater]] downloads it.

> [!danger] These tools can destroy data
> You are logged in as **root**: nothing asks "are you sure" for most commands. Run `lsblk` and check the size and model of a disk **every time** before you write to it. Device names such as `/dev/sda` can change between boots.

## Start it
1. Boot the machine from the toolkit drive (see [[ISOs#How to boot from the drive]]).
2. Pick **3 - Repair & Recovery**, then `systemrescue.iso`.
3. In the SystemRescue menu, take the default entry. Choose a **copy to RAM** entry if you want it to run from memory.
4. You get a text prompt, already logged in. Type `startx` and press Enter for the desktop.

If it will not boot, turn **Secure Boot** off for the job and turn it back on afterwards.

## First things to do
| Task | How |
|---|---|
| Change keyboard layout | `setkmap` |
| Connect to Wi-Fi or a network | Network icon on the desktop, or `nmtui` |
| List disks and partitions | `lsblk -o NAME,SIZE,FSTYPE,LABEL,MODEL` |
| Shut down / restart | `poweroff` / `reboot` |

In the commands below, replace `sdX` with the disk and `sdXN` with the partition you found with `lsblk`. NVMe disks look like `nvme0n1` (disk) and `nvme0n1p3` (partition).

## Copy files off a machine
1. Plug in a **separate** USB drive for the client's files. Do not save them to the toolkit drive.
2. Start the desktop (`startx`). Find both drives with `lsblk`.
3. Mount the Windows partition **read-only**, and the destination:
   ```bash
   mkdir -p /mnt/win /mnt/dest
   mount -o ro /dev/sdXN /mnt/win
   mount /dev/sdYN /mnt/dest
   ```
4. Copy with the file manager, or:
   ```bash
   rsync -rt --info=progress2 /mnt/win/Users/NAME/ /mnt/dest/NAME/
   ```
5. Run `sync`, then `umount /mnt/dest` before you unplug it.

## Open a BitLocker drive
You need the 48-digit recovery key (see [[BitUnlocker]]).
```bash
cryptsetup open --type bitlk /dev/sdXN bitlocker
mkdir -p /mnt/win
mount -o ro /dev/mapper/bitlocker /mnt/win
```
Enter the recovery key, with the dashes, when asked. This does not decrypt the drive on disk. When done: `umount /mnt/win`, then `cryptsetup close bitlocker`.

## Check disk health
```bash
smartctl -a /dev/sdX
```
Worry about a failed overall health result, or reallocated, pending or uncorrectable sectors above zero (NVMe: *Media and Data Integrity Errors*). Copy the data off before doing anything else.

## Clone or image a failing disk
Use `ddrescue`. It copies the good areas first and keeps a **map file**, so it can stop and continue.
```bash
ddrescue -f -n /dev/sdX /dev/sdY /mnt/dest/rescue.map
ddrescue -f -d -r3 /dev/sdX /dev/sdY /mnt/dest/rescue.map
```
- `sdX` is the **source** (failing disk). `sdY` is the **destination** and is **completely overwritten**.
- The destination must be at least as large as the source.
- Keep the map file on a third drive (mounted at `/mnt/dest`), not in memory, or it is lost at reboot.
- Run the first command, then the second to retry the bad areas.

## Partitions and lost files
| Tool | How to start | Use it to |
|---|---|---|
| **GParted** | Icon on the desktop, or `gparted` | Resize, create, move and format partitions. Nothing changes until you press **Apply**. Back up first. |
| **TestDisk** | `testdisk` | Find and restore deleted or lost partitions, repair boot sectors. |
| **PhotoRec** | `photorec` | Recover deleted files. Save the results to a **different** drive. File names are usually lost. |
| **ntfsfix** | `ntfsfix /dev/sdXN` | Clear simple NTFS errors so the partition mounts. It is not a replacement for `chkdsk /f` in Windows. |

For a broken Windows EFI boot partition, use [[UefiRebuilder]] from Hiren's BootCD PE instead.

## Common problems
| Problem | Fix |
|---|---|
| Windows partition will not mount, or only read-only | Windows was hibernated or *Fast Startup* is on. Mount with `-o ro` to copy files. To write, boot Windows and do a full shutdown (hold **Shift** while clicking *Shut down*). |
| `unknown filesystem type 'BitLocker'` | The partition is encrypted. See *Open a BitLocker drive* above. |
| The internal disk is not listed | In the BIOS, check the storage mode. Intel **RST / RAID** mode can hide NVMe disks. Changing it can stop Windows booting, so change it back afterwards. |
| Desktop does not start | Reboot and choose a boot entry with safe graphics options, or work from the text prompt. |

More help: [system-rescue.org](https://www.system-rescue.org/).

Back to [[ISOs]] · [[index|Welcome]].
