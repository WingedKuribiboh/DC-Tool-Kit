# BitLocker Unlock

Two tools in `Tools\BitLocker\`:

| Tool | Runs on | Purpose |
|---|---|---|
| `BitLocker Unlock.exe` | The locked Windows machine | Unlocks a BitLocker drive with the recovery password, then fully decrypts it (turns BitLocker off) |
| `BitLocker Key Entry.app` | A Mac | Lets you type the recovery password and saves it to `system/key.txt` on the drive |

## How it works
The recovery password is passed to the locked machine through a file called **`key.txt` in the drive's `system` folder** (for example `E:\system\key.txt`). The `system` folder is hidden: type the path into Explorer's address bar, or turn on *View > Hidden items*. `BitLocker Unlock.exe` reads it, unlocks the drive, and then **empties `key.txt`** straight away.

## Procedure
1. Get the client's **48-digit recovery password** (8 groups of 6 digits, for example from their Microsoft account at aka.ms/myrecoverykey).
2. Put it on the drive:
   - **On Windows:** create or open `system\key.txt` on the drive and paste the password in. Dashes are fine. Save it.
   - **On a Mac:** open `Tools/BitLocker/BitLocker Key Entry.app` and type the password (dashes optional). It checks the format, saves it to `system/key.txt` on the drive, then offers to eject the drive.
3. Plug the drive into the locked machine and run `Tools\BitLocker\BitLocker Unlock.exe`. Accept the admin prompt.
4. The window shows where it found `key.txt` and the last 6 digits of the password. Choose the **Drive to unlock** (click *Refresh* if it is missing).
5. Click **Decrypt!** and confirm.
6. The tool unlocks the drive, wipes `key.txt`, then starts decryption and shows progress.

## Notes
- Decryption keeps running in the background if you close the window. Check it with `manage-bde -status` in an admin Command Prompt.
- The recovery password is never written to the log.
- *"key.txt not found"*: the file is not in the `system` folder of the drive the tool was run from, or it has the wrong name (watch for `key.txt.txt` when file extensions are hidden).
- *"not a recovery password"*: check it is 48 digits in 8 groups of 6.
- If macOS blocks the Mac app (only happens when it was downloaded rather than run from the drive): right-click > **Open**.

> [!danger] Do not leave keys on the drive
> Never keep recovery passwords on the drive. If the unlock failed and `key.txt` still has the key in it, delete it. See the rules on [[index|Welcome]].

Back to [[Tools]].
