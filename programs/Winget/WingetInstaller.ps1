# DC Tool Kit - winget installer (issue #21).
# Checkbox list of common programs, grouped; installs the ticked ones with winget in one go.
# Started at the first login after a Ventoy Windows 11 install (FirstLogonCommands in
# ventoy\script\autounattend.xml) and runnable by hand: programs\Winget\Winget-Installer.cmd
# To add a program: add a line to $Catalog (Group, Label, winget id; find ids with `winget search <name>`).
param([switch]$NoWaitForWinget)
$ErrorActionPreference = 'Continue'

# Installers like Chrome's need admin rights; relaunch elevated if started without them.
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    try {
        Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$PSCommandPath`""
        exit
    } catch { }   # UAC declined: carry on unelevated
}

# Full log of every run: C:\ProgramData\DC-Toolkit\winget.log
$LogDir = Join-Path $env:ProgramData 'DC-Toolkit'
New-Item -ItemType Directory -Force $LogDir | Out-Null
$LogFile = Join-Path $LogDir 'winget.log'
Add-Content $LogFile "`r`n=== $(Get-Date -Format 's') admin=$isAdmin user=$env:USERNAME ==="

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Catalog = @(
    @{ Group = 'Browsers';      Label = 'Google Chrome';        Id = 'Google.Chrome' }
    @{ Group = 'Browsers';      Label = 'Mozilla Firefox';      Id = 'Mozilla.Firefox' }
    @{ Group = 'Browsers';      Label = 'DuckDuckGo Browser';   Id = 'DuckDuckGo.DesktopBrowser' }
    @{ Group = 'Browsers';      Label = 'Opera';                Id = 'Opera.Opera' }
    @{ Group = 'Communication'; Label = 'Zoom';                 Id = 'Zoom.Zoom' }
    @{ Group = 'Media';         Label = 'VLC media player';     Id = 'VideoLAN.VLC' }
    @{ Group = 'Productivity';  Label = 'Microsoft Office';     Id = 'Microsoft.Office' }
    @{ Group = 'Productivity';  Label = 'Google Earth Pro';     Id = 'Google.EarthPro' }
    @{ Group = 'Productivity';  Label = 'Google Drive';         Id = 'Google.GoogleDrive' }
    @{ Group = 'Productivity';  Label = 'Dropbox';              Id = 'Dropbox.Dropbox' }
)

function Get-Winget {
    $c = Get-Command winget.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $p = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path $p) { return $p }
    return $null
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'DC Tool Kit - Install programs (winget)'
$form.StartPosition = 'CenterScreen'
$form.ClientSize = New-Object System.Drawing.Size(560, 560)
$form.MinimumSize = New-Object System.Drawing.Size(480, 480)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

$status = New-Object System.Windows.Forms.Label
$status.Dock = 'Bottom'; $status.Height = 28; $status.Padding = '8,6,8,0'
$status.Text = 'Tick the programs to install.'

$log = New-Object System.Windows.Forms.TextBox
$log.Multiline = $true; $log.ReadOnly = $true; $log.ScrollBars = 'Vertical'
$log.Dock = 'Bottom'; $log.Height = 130; $log.Font = New-Object System.Drawing.Font('Consolas', 9)

$buttons = New-Object System.Windows.Forms.FlowLayoutPanel
$buttons.Dock = 'Bottom'; $buttons.Height = 44; $buttons.Padding = '8,6,8,6'
$install = New-Object System.Windows.Forms.Button
$install.Text = 'Install selected'; $install.AutoSize = $true
$selAll = New-Object System.Windows.Forms.Button
$selAll.Text = 'Select all'; $selAll.AutoSize = $true
$selNone = New-Object System.Windows.Forms.Button
$selNone.Text = 'Select none'; $selNone.AutoSize = $true
$close = New-Object System.Windows.Forms.Button
$close.Text = 'Close'; $close.AutoSize = $true
$buttons.Controls.AddRange(@($install, $selAll, $selNone, $close))

$list = New-Object System.Windows.Forms.FlowLayoutPanel
$list.Dock = 'Fill'; $list.FlowDirection = 'TopDown'; $list.WrapContents = $false
$list.AutoScroll = $true; $list.Padding = '8,8,8,8'

# One header per group with a "whole group" checkbox; items sit under it.
$boxes = @()
$script:groupBoxes = @{}
foreach ($group in ($Catalog | ForEach-Object { $_.Group } | Select-Object -Unique)) {
    $gb = New-Object System.Windows.Forms.CheckBox
    $gb.Text = $group; $gb.AutoSize = $true; $gb.Margin = '0,10,0,2'
    $gb.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
    $list.Controls.Add($gb)
    $members = @()
    foreach ($app in ($Catalog | Where-Object { $_.Group -eq $group })) {
        $cb = New-Object System.Windows.Forms.CheckBox
        $cb.Text = "$($app.Label)   ($($app.Id))"; $cb.AutoSize = $true; $cb.Margin = '24,0,0,0'
        $cb.Tag = $app
        $list.Controls.Add($cb); $boxes += $cb; $members += $cb
    }
    $script:groupBoxes[$gb] = $members
    $gb.Add_Click({ param($s, $e) foreach ($m in $script:groupBoxes[$s]) { $m.Checked = $s.Checked } })
}

$form.Controls.Add($list)
$form.Controls.Add($buttons)
$form.Controls.Add($log)
$form.Controls.Add($status)
$list.BringToFront()

$selAll.Add_Click({ foreach ($b in $boxes) { $b.Checked = $true }; foreach ($g in $script:groupBoxes.Keys) { $g.Checked = $true } })
$selNone.Add_Click({ foreach ($b in $boxes) { $b.Checked = $false }; foreach ($g in $script:groupBoxes.Keys) { $g.Checked = $false } })
$close.Add_Click({ $form.Close() })

function Write-Log([string]$text) {
    $log.AppendText($text + [Environment]::NewLine)
    Add-Content $LogFile $text
    [System.Windows.Forms.Application]::DoEvents()
}

$install.Add_Click({
    $picked = @($boxes | Where-Object { $_.Checked } | ForEach-Object { $_.Tag })
    if (-not $picked) { $status.Text = 'Nothing ticked.'; return }
    $install.Enabled = $false; $selAll.Enabled = $false; $selNone.Enabled = $false; $list.Enabled = $false

    # winget is registered by App Installer a few minutes after the first login on a new install.
    $winget = Get-Winget
    $deadline = (Get-Date).AddMinutes(5)
    while (-not $winget -and -not $NoWaitForWinget -and (Get-Date) -lt $deadline) {
        $status.Text = 'Waiting for winget to become available...'
        [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Seconds 3
        $winget = Get-Winget
    }
    if (-not $winget) {
        $status.Text = 'winget not found. Install "App Installer" from the Microsoft Store, then try again.'
        $install.Enabled = $true; $selAll.Enabled = $true; $selNone.Enabled = $true; $list.Enabled = $true
        return
    }

    $failed = @(); $i = 0
    foreach ($app in $picked) {
        $i++
        $status.Text = "Installing $($app.Label) ($i of $($picked.Count))..."
        Write-Log "== $($app.Label) [$($app.Id)]"
        $out = & $winget install --id $app.Id --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1
        $code = $LASTEXITCODE
        foreach ($l in ($out | Out-String -Stream | Where-Object { $_.Trim() -and $_ -notmatch '^[\s\-\\|/]+$' })) { Write-Log $l }
        Write-Log "exit code: $code"
        # 0 = installed; 0x8A150061 = already installed / no newer version
        if ($code -ne 0 -and $code -ne -1978335189) { $failed += $app.Label; Write-Log "FAILED (exit $code)" }
        else { Write-Log 'OK' }
    }
    if ($failed) { $status.Text = 'Done. Failed: ' + ($failed -join ', ') + "  (log: $LogFile)" }
    else { $status.Text = "Done. $($picked.Count) program(s) installed." }
    $install.Enabled = $true; $selAll.Enabled = $true; $selNone.Enabled = $true; $list.Enabled = $true
})

[void]$form.ShowDialog()
