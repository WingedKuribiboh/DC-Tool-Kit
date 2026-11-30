<#
  Unlock-And-Disable.ps1 - unlock a BitLocker volume with its recovery password, then decrypt it.
  Run as admin.

  Workflow: on another machine, paste the 48-digit recovery password into key.txt in the stick's system folder (e.g. E:\system\key.txt;
  on a Mac, Tools/BitLocker/BitLocker Key Entry.app writes it for you),
  then run this on the locked machine. key.txt is wiped when the script finishes, pass or fail.
  If key.txt is empty you are asked to type the password instead.
  Usage: .\Unlock-And-Disable.ps1 [-Drive C:]
         .\Unlock-And-Disable.ps1 -SaveKey     # prompt for the password and only write key.txt (no admin needed)
#>
param([string]$Drive = 'C:', [switch]$SaveKey)

$keyFile = Join-Path ([IO.Path]::GetPathRoot($PSScriptRoot)) 'system\key.txt'   # same file the GUI (Tools\BitLocker) uses

# Same rules as the GUI: 48 digits in 8 groups of 6, each divisible by 11 and below 720896. Dashes/spaces optional.
# Returns the dashed form, or $null (with a warning) if it isn't valid.
function ConvertTo-RecoveryPassword([string]$Text) {
    $d = $Text -replace '[\s-]', ''
    if ($d -notmatch '^\d{48}$') { Write-Warning "A recovery password is 48 digits (8 groups of 6)."; return $null }
    $groups = for ($i = 0; $i -lt 8; $i++) { $d.Substring($i * 6, 6) }
    for ($i = 0; $i -lt 8; $i++) {
        $n = [int]$groups[$i]
        if ($n % 11 -ne 0 -or $n -ge 720896) { Write-Warning "Group $($i + 1) ($($groups[$i])) is not valid. Check for a typo."; return $null }
    }
    $groups -join '-'
}

function Read-RecoveryPassword {
    while ($true) {
        $t = Read-Host 'Enter the 48-digit recovery password (blank to cancel)'
        if (-not $t) { return $null }
        $k = ConvertTo-RecoveryPassword $t
        if ($k) { return $k }
    }
}

if ($SaveKey) {
    $k = Read-RecoveryPassword
    if (-not $k) { return }
    $dir = Split-Path $keyFile
    if (-not (Test-Path $dir)) { (New-Item $dir -ItemType Directory).Attributes += 'Hidden' }
    if (Test-Path $keyFile) { Set-ItemProperty $keyFile -Name IsReadOnly -Value $false }
    [IO.File]::WriteAllText($keyFile, "$k`r`n", [Text.Encoding]::ASCII)
    if ((Get-Content $keyFile -Raw).Trim() -ne $k) { Write-Warning "key.txt reads back differently. Check the stick."; return }
    Write-Host "Saved $keyFile (ends in $($k.Substring($k.Length - 6)))." -ForegroundColor Green
    return
}

if (-not (Test-Path $keyFile)) { New-Item $keyFile -ItemType File -Force | Out-Null }

try {
    $key = Get-Content $keyFile -Raw -ErrorAction SilentlyContinue
    $key = if ($key -and $key.Trim()) { ConvertTo-RecoveryPassword $key } else { $null }
    if (-not $key) {
        Write-Host "No valid recovery password in key.txt." -ForegroundColor Yellow
        $key = Read-RecoveryPassword
        if (-not $key) { return }
    }

    manage-bde -unlock $Drive -RecoveryPassword $key
    if ($LASTEXITCODE -ne 0) { Write-Warning "Unlock failed (or volume was already unlocked). Check the key."; }

    Read-Host "Press Enter to START DECRYPTION of $Drive (Ctrl+C to abort)" | Out-Null
    manage-bde -off $Drive
    manage-bde -status $Drive
}
finally {
    # Overwrite, then truncate. Flash storage can't guarantee old blocks are gone, so keep the drive physically controlled.
    if (Test-Path $keyFile) {
        $len = (Get-Item $keyFile).Length
        if ($len -gt 0) { [IO.File]::WriteAllBytes($keyFile, (New-Object byte[] $len)) }
        Clear-Content $keyFile
        Write-Host "key.txt cleared." -ForegroundColor Green
    }
}
