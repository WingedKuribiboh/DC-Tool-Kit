# Browser Health

~~Checks every browser on a machine for unwanted extensions, search engines, notification spam and hijacked new tab pages, and cleans them up.~~

`Tools\Malware Scans\Browser Health.exe` (Windows) / `Tools\Malware Scans\Browser Health.app` (Mac). Nothing needs installing. Typical jobs: pop-up "virus" notifications, searches going to a strange site, a new tab page the client did not choose.

## How to use
1. Sign in as the affected user. The tool only checks the account it is run from.
2. Open Browser Health. It scans straight away and lists the browsers it found. **Rescan** checks again.
3. Pick a browser in the **Browser** menu, then a profile in the **Profile** menu, or leave them on *All*.
4. Go through the four tabs. Click a row to read its details and any warning at the bottom.
5. Select the rows (Ctrl/Cmd-click for several) and press the button for that tab.
6. Confirm. If the browser is open, let the tool close it (save the client's work first).
7. Open the browser, then **Rescan** to make sure nothing came back.
8. When the job is done, press **Open backups** and delete the backups.

## What it checks and what you can do
| Tab | What it checks | What you can do |
|---|---|---|
| Extensions | Every extension in every profile: name, version, enabled or disabled | **Remove selected** |
| Search Engines | Every search engine. The **current default** is in bold, marked `DEFAULT` | **Remove selected**, **Change default**, **Reset default to built-in** |
| Notifications | Websites allowed to send notifications | **Remove permission** (the site may ask again), **Block selected** (it cannot ask again) |
| Home & New Tab Pages | Home pages, startup pages and extensions that replace the new tab page | **Change**, **Remove selected** |

## Browsers
- **Windows:** Chrome, Chrome Beta, Edge, Brave, Vivaldi, Chromium, Opera, Opera GX, Firefox.
- **Mac:** the same, plus Arc and Safari.

## Changing the default search engine
Browsers protect this setting, so you make the change in the browser and the tool checks it.
1. On **Search Engines**, select the engine that should be the default and press **Change default**.
2. The browser's search settings open. Set that engine as the default.
3. Go back to Browser Health and press **OK** / **Check Now**. It rescans and confirms the change.

**Reset default to built-in** removes a hijacked default straight away, without opening the browser.

## Changing a home page
Select the row and press **Change**, then type the new address.
- **Firefox and Safari:** the tool sets it for you.
- **Chrome, Edge and the other Chromium browsers:** the tool copies the address and opens the settings page. Paste it there, then let the tool check.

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

Back to [[Browser Tools]] · [[Tools]].
