# Unlocks the KeePassXC database using the settings from config.json (created by Install.bat)
# and the password stored in Windows Credential Manager as "KeePassXCPassword".

. (Join-Path $PSScriptRoot 'CredentialStore.ps1')

$configPath = Join-Path $PSScriptRoot 'config.json'
if (-not (Test-Path -LiteralPath $configPath)) {
    Write-Output "Error: $configPath not found. Run Install.bat first."
    exit 1
}
$config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json

$keepassPath = $config.keepassPath
$databasePath = $config.databasePath
$keyFilePath = $config.keyFilePath
$yubiKeySlot = $config.yubiKeySlot

try {
    $pass = [KeePassXCCredential]::Read('KeePassXCPassword')
} catch {
    Write-Output "Error: There was an issue retrieving the password. $($_.Exception.Message)"
    exit 1
}
if ($null -eq $pass) {
    Write-Output "Error: Unable to retrieve the password! Run Install.bat to save it."
    exit 1
}

if (-not $keepassPath -or -not (Test-Path -LiteralPath $keepassPath)) {
    Write-Output "Error: KeePassXC executable not found at $keepassPath"
    exit 1
}

if (-not $databasePath -or -not (Test-Path -LiteralPath $databasePath)) {
    Write-Output "Error: Database file not found at $databasePath"
    exit 1
}

if ($keyFilePath -and -not (Test-Path -LiteralPath $keyFilePath)) {
    Write-Output "Error: Key file not found at $keyFilePath"
    exit 1
}

# A running instance takes over the database path but ignores the password from stdin.
if (Get-Process -Name KeePassXC -ErrorAction SilentlyContinue) {
    Write-Output "Error: KeePassXC is already running. Close it (including the tray icon) and try again."
    exit 1
}

# Pass the password to KeePassXC via standard input and open the specified database
$OutputEncoding = [System.Text.Encoding]::UTF8

$arguments = @("--pw-stdin", "$databasePath")

if ($keyFilePath) {
    $arguments += @("--keyfile", "$keyFilePath")
}

if ($yubiKeySlot) {
    $arguments += @("--yubikey", "$yubiKeySlot")
}

Write-Output "Starting KeePassXC... (this window closes when KeePassXC exits)"
$pass | & $keepassPath @arguments

# Clear the password from memory after use
$pass = $null
[System.GC]::Collect()
