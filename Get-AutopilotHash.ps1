
#Requires -RunAsAdministrator
# Get-AutopilotHash.ps1
# Purpose: Install and run Get-WindowsAutopilotInfo, with prompts suppressed (NuGet, Gallery trust).
# Author: Iarlaith's USB utility

$ErrorActionPreference = 'Stop'

# ── Auto-elevate if somehow not running as admin ───────────────────────────
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Warning "Not running as Administrator. Attempting to re-launch elevated..."
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

Write-Host "== Ensuring TLS 1.2 is enabled ==" -ForegroundColor Cyan
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

Write-Host "== Setting Execution Policy for this process ==" -ForegroundColor Cyan
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned -Force

# Ensure PowerShellGet / NuGet provider are available and trusted
Write-Host "== Installing NuGet package provider (silently) ==" -ForegroundColor Cyan
Try {
    Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser
} Catch {
    Write-Warning "NuGet provider installation encountered an issue: $($_.Exception.Message)"
    Write-Warning "Attempting bootstrap via PowerShellGet..."
}

Write-Host "== Ensuring PowerShellGet is available/up to date ==" -ForegroundColor Cyan
Try {
    Install-Module -Name PowerShellGet -Force -Scope CurrentUser -AllowClobber -ErrorAction SilentlyContinue
} Catch {
    Write-Warning "PowerShellGet installation/update failed or is already sufficient."
}

Write-Host "== Trusting PSGallery to avoid confirmation prompts ==" -ForegroundColor Cyan
Try {
    $gallery = Get-PSRepository -Name 'PSGallery' -ErrorAction SilentlyContinue
    if ($null -eq $gallery) {
        Register-PSRepository -Default
    }
    Set-PSRepository -Name 'PSGallery' -InstallationPolicy Trusted
} Catch {
    Write-Warning "Could not set PSGallery to Trusted: $($_.Exception.Message)"
}

Write-Host "== Installing Get-WindowsAutopilotInfo script ==" -ForegroundColor Cyan
Install-Script -Name Get-WindowsAutopilotInfo -Force -Scope CurrentUser

# Install the autopilot script
Write-Host "== Locating installed script and running -Online ==" -ForegroundColor Cyan
$installed = $null
Try {
    $installed = Get-InstalledScript -Name Get-WindowsAutopilotInfo -ErrorAction Stop
} Catch {
    Write-Warning "Get-InstalledScript failed; attempting Get-Command resolution."
}

if ($installed -and (Test-Path $installed.InstalledLocation)) {
    $scriptPath = Join-Path $installed.InstalledLocation 'Get-WindowsAutopilotInfo.ps1'
} else {
    $cmd = Get-Command Get-WindowsAutopilotInfo.ps1 -ErrorAction SilentlyContinue
    if ($cmd) {
        $scriptPath = $cmd.Source
    } else {
        # Fallback to typical user scripts path
        $scriptPath = Join-Path $env:USERPROFILE 'Documents\WindowsPowerShell\Scripts\Get-WindowsAutopilotInfo.ps1'
    }
}

if (-not (Test-Path $scriptPath)) {
    throw "Could not find Get-WindowsAutopilotInfo.ps1 at expected locations."
}

Write-Host "== Running: $scriptPath -Online ==" -ForegroundColor Green
& $scriptPath -Online

Write-Host "== Done. If this is an offline device, you can rerun with '-OutputFile AutoPilotHWID.csv' and upload later. ==" -ForegroundColor Green

# Keep window open so the user can see the result
Write-Host "`nPress any key to exit..." -ForegroundColor Yellow
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
