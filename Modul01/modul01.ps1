<#
.SYNOPSIS
  Installiert Visual Studio Code maschinenweit (silent).
  - Primär: winget
  - Fallback: MSI aus Fileshare
#>

$ErrorActionPreference = 'Stop'

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdmin)) { exit 0 }  # GPO-Startskript läuft als SYSTEM → ok

# Prüfen, ob VS Code bereits installiert ist
$installed = Get-ItemProperty HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*,
                               HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\* `
              -ErrorAction SilentlyContinue |
             Where-Object { $_.DisplayName -like "Microsoft Visual Studio Code*" }

if ($installed) { exit 0 }

# Installation via winget versuchen
$winget = "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller*"
$haveWinget = (Get-ChildItem $winget -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0

try {
    if ($haveWinget) {
        # Silent, maschinenweit
        winget install --id Microsoft.VisualStudioCode --silent --scope machine --accept-package-agreements --accept-source-agreements
        Start-Sleep -Seconds 5
    }
}
catch { Write-EventLog -LogName Application -Source "Application Error" -EventId 1000 -EntryType Warning -Message "winget install VSCode failed: $_" }

# Fallback: MSI (Pfad anpassen!)
$codeExe = "${env:ProgramFiles}\Microsoft VS Code\Code.exe"
if (-not (Test-Path $codeExe)) {
    $MsiPath = "\\fileserver\software\VSCode\VSCodeSetup-x64.msi"   # ANPASSEN
    if (Test-Path $MsiPath) {
        Start-Process msiexec.exe -ArgumentList "/i `"$MsiPath`" /qn /norestart ALLUSERS=1" -Wait
    }
}

# Optional: Pfad in PATH sicherstellen (meist bereits vorhanden)
if (Test-Path $codeExe) {
    Write-Host "VS Code installiert."
    exit 0
} else {
    Write-EventLog -LogName Application -Source "Application Error" -EventId 1001 -EntryType Error -Message "VS Code Installation fehlgeschlagen."
    exit 1
}