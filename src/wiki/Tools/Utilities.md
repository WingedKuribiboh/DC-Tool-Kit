# Utilities

All in `Tools\Utilities\`.

| Tool | What it does |
|---|---|
| **7-Zip File Manager** | Opens and creates zip, 7z, rar, iso and other archives. |
| **Display Driver Uninstaller (DDU)** | Completely removes GPU drivers (NVIDIA, AMD, Intel). **Run it in Safe Mode.** Then install a fresh driver. |
| **Everything** | Finds any file on the PC by name instantly. |
| **Notepad++** | Text editor for logs, configs and scripts. |
| **PuTTY** | SSH, Telnet and serial console client for network gear. |

## DDU procedure
1. Download the new graphics driver first, then disconnect from the internet (stops Windows installing its own driver).
2. Boot into Safe Mode (Shift + Restart > Troubleshoot > Advanced options > Startup Settings > 4).
3. Run DDU, choose the GPU vendor, click **Clean and restart**.
4. Install the new driver, then reconnect the internet.

Back to [[Tools]].
