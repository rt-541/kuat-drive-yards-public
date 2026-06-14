# Windows WinRM Setup Script for Ansible Management
# Run this script as Administrator on each Windows 11 client
# This configures WinRM over HTTPS for secure Ansible management
#
# Usage:
#   1. Open PowerShell as Administrator
#   2. Set-ExecutionPolicy RemoteSigned -Force
#   3. .\setup_windows_winrm.ps1

#Requires -RunAsAdministrator

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false)]
    [string]$TrustedHosts = "*",  # Use specific IPs in production

    [Parameter(Mandatory=$false)]
    [int]$MaxMemoryPerShellMB = 2048,

    [Parameter(Mandatory=$false)]
    [switch]$SkipNetworkCheck
)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Windows WinRM Setup for Ansible" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# Check PowerShell version
if ($PSVersionTable.PSVersion.Major -lt 5) {
    Write-Error "PowerShell 5.0 or higher is required. Current version: $($PSVersionTable.PSVersion)"
    exit 1
}

# Check if running as Administrator
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Error "This script must be run as Administrator"
    exit 1
}

Write-Host "[1/10] Checking system requirements..." -ForegroundColor Yellow

# Get computer information
$computerInfo = Get-ComputerInfo
Write-Host "  - Computer Name: $($computerInfo.CsName)" -ForegroundColor Green
Write-Host "  - OS: $($computerInfo.WindowsProductName)" -ForegroundColor Green
Write-Host "  - Version: $($computerInfo.WindowsVersion)" -ForegroundColor Green

# Check Windows edition
if ($computerInfo.WindowsEditionId -eq "Home") {
    Write-Warning "Windows 11 Home edition detected. Some features may be limited."
}

# Enable PSRemoting
Write-Host "`n[2/10] Enabling PowerShell Remoting..." -ForegroundColor Yellow
try {
    Enable-PSRemoting -Force -SkipNetworkProfileCheck:$SkipNetworkCheck | Out-Null
    Write-Host "  - PowerShell Remoting enabled successfully" -ForegroundColor Green
} catch {
    Write-Error "Failed to enable PSRemoting: $_"
    exit 1
}

# Configure WinRM Service
Write-Host "`n[3/10] Configuring WinRM service..." -ForegroundColor Yellow
Set-Service -Name WinRM -StartupType Automatic
Start-Service -Name WinRM
Write-Host "  - WinRM service configured and started" -ForegroundColor Green

# Create self-signed certificate for HTTPS
Write-Host "`n[4/10] Creating self-signed certificate..." -ForegroundColor Yellow
$hostname = [System.Net.Dns]::GetHostName()
$fqdn = "$hostname.$env:USERDNSDOMAIN"

try {
    $cert = New-SelfSignedCertificate `
        -DnsName $hostname, $fqdn, "localhost" `
        -CertStoreLocation "Cert:\LocalMachine\My" `
        -NotAfter (Get-Date).AddYears(5) `
        -KeyAlgorithm RSA `
        -KeyLength 4096 `
        -KeyUsage DigitalSignature, KeyEncipherment `
        -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.1")  # Server Authentication

    Write-Host "  - Certificate created successfully" -ForegroundColor Green
    Write-Host "  - Thumbprint: $($cert.Thumbprint)" -ForegroundColor Green
} catch {
    Write-Error "Failed to create certificate: $_"
    exit 1
}

# Configure HTTPS listener
Write-Host "`n[5/10] Configuring WinRM HTTPS listener..." -ForegroundColor Yellow

# Remove existing HTTPS listeners
Get-ChildItem WSMan:\localhost\Listener | Where-Object {$_.Keys -contains "Transport=HTTPS"} | Remove-Item -Recurse -Force

# Create new HTTPS listener
try {
    New-Item -Path WSMan:\localhost\Listener `
        -Transport HTTPS `
        -Address * `
        -CertificateThumbPrint $cert.Thumbprint `
        -Force | Out-Null

    Write-Host "  - HTTPS listener created successfully" -ForegroundColor Green
} catch {
    Write-Error "Failed to create HTTPS listener: $_"
    exit 1
}

# Configure firewall rules
Write-Host "`n[6/10] Configuring Windows Firewall..." -ForegroundColor Yellow

# Remove existing rule if it exists
Remove-NetFirewallRule -DisplayName "Windows Remote Management (HTTPS-In)" -ErrorAction SilentlyContinue

# Create new firewall rule
New-NetFirewallRule `
    -DisplayName "Windows Remote Management (HTTPS-In)" `
    -Direction Inbound `
    -Protocol TCP `
    -LocalPort 5986 `
    -Action Allow `
    -Profile Any `
    -Enabled True | Out-Null

Write-Host "  - Firewall rule created for port 5986" -ForegroundColor Green

# Configure WinRM settings
Write-Host "`n[7/10] Configuring WinRM settings..." -ForegroundColor Yellow

# Set WinRM service configuration
winrm set winrm/config/service '@{AllowUnencrypted="false"}'
winrm set winrm/config/service/auth '@{Basic="true"}'
winrm set winrm/config/service/auth '@{CredSSP="true"}'

# Set MaxMemoryPerShellMB
Set-Item WSMan:\localhost\Shell\MaxMemoryPerShellMB $MaxMemoryPerShellMB -Force

# Set timeouts
Set-Item WSMan:\localhost\MaxTimeoutms 1800000 -Force
Set-Item WSMan:\localhost\Shell\IdleTimeout 7200000 -Force

Write-Host "  - WinRM settings configured" -ForegroundColor Green
Write-Host "  - MaxMemoryPerShell: $MaxMemoryPerShellMB MB" -ForegroundColor Green

# Configure trusted hosts
Write-Host "`n[8/10] Configuring trusted hosts..." -ForegroundColor Yellow
Set-Item WSMan:\localhost\Client\TrustedHosts -Value $TrustedHosts -Force

if ($TrustedHosts -eq "*") {
    Write-Warning "  - Trusted hosts set to '*' (all hosts). This is convenient but less secure."
    Write-Warning "  - For production, specify specific IP addresses or hostnames."
} else {
    Write-Host "  - Trusted hosts: $TrustedHosts" -ForegroundColor Green
}

# Test WinRM configuration
Write-Host "`n[9/10] Testing WinRM configuration..." -ForegroundColor Yellow
try {
    $testResult = Test-WSMan -ComputerName localhost -UseSSL -ErrorAction Stop
    Write-Host "  - WinRM test successful" -ForegroundColor Green
} catch {
    Write-Warning "  - WinRM test failed: $_"
}

# Display configuration summary
Write-Host "`n[10/10] Configuration Summary" -ForegroundColor Yellow
Write-Host "`nWinRM Configuration:" -ForegroundColor Cyan
Get-WSManInstance -ResourceURI winrm/config/service -Enumerate | Format-List

Write-Host "`nWinRM Listeners:" -ForegroundColor Cyan
Get-WSManInstance -ResourceURI winrm/config/listener -Enumerate | Format-List

# Test connectivity from Ansible
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "Setup Complete!" -ForegroundColor Green
Write-Host "========================================`n" -ForegroundColor Cyan

Write-Host "Next Steps:" -ForegroundColor Yellow
Write-Host "1. Note your IP address: " -NoNewline
$ipAddress = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object {$_.InterfaceAlias -notmatch "Loopback"}).IPAddress
Write-Host "$ipAddress" -ForegroundColor Green

Write-Host "`n2. Add this computer to your Ansible inventory:"
Write-Host "   ansible/inventory/windows_clients.yml" -ForegroundColor Cyan

Write-Host "`n3. Test connectivity from Ansible control node:" -ForegroundColor Yellow
Write-Host "   ansible windows_clients -m win_ping" -ForegroundColor Cyan

Write-Host "`n4. Run management playbook:" -ForegroundColor Yellow
Write-Host "   ansible-playbook -i ansible/inventory/windows_clients.yml ansible/playbooks/windows_management.yml" -ForegroundColor Cyan

Write-Host "`nSecurity Recommendations:" -ForegroundColor Yellow
Write-Host "- Change the default Administrator password" -ForegroundColor White
Write-Host "- Use Ansible Vault to store credentials securely" -ForegroundColor White
Write-Host "- Replace self-signed certificate with proper CA-signed cert" -ForegroundColor White
Write-Host "- Limit TrustedHosts to specific Ansible control node IPs" -ForegroundColor White
Write-Host "- Enable Windows Firewall with appropriate rules" -ForegroundColor White

# Optional: Display WinRM endpoints
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "WinRM Endpoints:" -ForegroundColor Cyan
Write-Host "  - HTTPS: https://$($ipAddress):5986/wsman" -ForegroundColor Green
Write-Host "========================================`n" -ForegroundColor Cyan

# Create log file
$logPath = "$env:TEMP\winrm-setup-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
$logContent = @"
WinRM Setup Log
===============
Date: $(Get-Date)
Computer: $($computerInfo.CsName)
OS: $($computerInfo.WindowsProductName)
IP Address: $ipAddress
Certificate Thumbprint: $($cert.Thumbprint)
Trusted Hosts: $TrustedHosts
MaxMemoryPerShell: $MaxMemoryPerShellMB MB

Setup completed successfully.
"@

$logContent | Out-File -FilePath $logPath -Encoding UTF8
Write-Host "Setup log saved to: $logPath" -ForegroundColor Gray
