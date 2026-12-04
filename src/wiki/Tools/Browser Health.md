# Browser Health

~~Checks every browser on a machine for unwanted extensions, search engines, notification spam and hijacked new tab pages, and cleans them up.~~

`Tools\Malware Scans\Browser Health.exe` (Windows) / `Tools\Malware Scans\Browser Health.app` (Mac). Nothing needs installing. Typical jobs: pop-up "virus" notifications, searches going to a strange site, a new tab page the client did not choose.

## How to use
1. Sign in as the affected user. The tool only checks the account it is run from.
2. Open Browser Health. It scans straight away and lists the browsers it found. **Rescan** checks again.
3. Go through the four tabs. Click a row to read its details and any warning at the bottom.
4. Select the unwanted rows (Ctrl/Cmd-click for several) and press the button for that tab.
5. Confirm. If the browser is open, let the tool close it (save the client's work first).
6. Open the browser, then **Rescan** to make sure nothing came back.
7. When the job is done, press **Open backups** and delete the backups.

## What it checks and what you can do
| Tab | What it checks | What you can do |
|---|---|---|
| Extensions | Every extension in every profile: name, version, enabled or disabled | **Delete selected** |
| Search Engines | Every search engine. The **current default** is in bold, marked `DEFAULT` | **Delete selected**, **Reset default to built-in**, **Choose another in browser** |
| Notifications | Websites allowed to send notifications | **Block selected** |
| New Tab & Start Pages | Extensions that replace the new tab page, custom home pages and startup pages | **Remove selected** |

## Browsers
- **Windows:** Chrome, Chrome Beta, Edge, Brave, Vivaldi, Chromium, Opera, Opera GX, Firefox.
- **Mac:** the same, plus Arc and Safari.

## Changing the default search engine
Browsers protect this setting, so the tool does not pick an engine for you.
- **Reset default to built-in** removes a hijacked default and goes back to the browser's own.
- **Choose another in browser** opens the browser's search settings so you can pick one.

## Things to know
- *Installed by a policy* or *by another program*: it will come back until that program or policy is removed. Run the [[Malware Scans]].
- Browser sync can restore deleted extensions or engines. Check again after the browser has been open for a minute.
- Removing a new tab page that comes from an extension deletes the extension.
- Removing one startup page clears the whole startup page list.
- Built-in Firefox search engines are hidden, not deleted.
- **Safari (Mac):** give Browser Health *Full Disk Access* (System Settings > Privacy & Security), then Rescan. Search engines cannot be deleted. Deleting an extension moves its app to the Trash.
- The first time on a Mac, macOS may block the app: right-click > Open, or System Settings > Privacy & Security > Open Anyway.

## Report
**Save report** writes a text list of everything found. It contains the client's sites and extensions: do not leave it on the drive.

## Backups
Everything changed or deleted is copied first to the machine being worked on: `%LOCALAPPDATA%\DC-Toolkit\BrowserHealthBackup` (Windows) or `~/Library/Application Support/DCToolKit/BrowserHealthBackup` (Mac). `index.txt` there says where each file came from. To undo, close the browser and copy the file back.

Back to [[Tools]].
