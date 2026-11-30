# Setup wizard: stores the database password in Windows Credential Manager,
# writes config.json and registers the unlock script to run at Windows login.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'CredentialStore.ps1')

$credentialTarget = 'KeePassXCPassword'
$configPath = Join-Path $PSScriptRoot 'config.json'
$unlockScriptPath = Join-Path $PSScriptRoot 'keePassXC-AutoUnlock-Login-Windows.ps1'
$shortcutPath = Join-Path ([Environment]::GetFolderPath('Startup')) 'KeePassXC-AutoUnlock-Login.lnk'
$title = 'KeePassXC AutoUnlock - Setup'

$config = [ordered]@{
    keepassPath  = Join-Path $env:ProgramFiles 'KeePassXC\KeePassXC.exe'
    databasePath = ''
    keyFilePath  = ''
    yubiKeySlot  = ''
}
$isFirstInstall = -not (Test-Path -LiteralPath $configPath)
if (-not $isFirstInstall) {
    try {
        $saved = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($key in @($config.Keys)) {
            if ($saved.$key) { $config[$key] = $saved.$key }
        }
    } catch {
        Write-Warning "Could not read $configPath, using defaults: $($_.Exception.Message)"
    }
}
$credentialExists = $null -ne [KeePassXCCredential]::Read($credentialTarget)

[System.Windows.Forms.Application]::EnableVisualStyles()
$form = New-Object System.Windows.Forms.Form -Property @{
    Text            = $title
    ClientSize      = New-Object System.Drawing.Size(560, 265)
    FormBorderStyle = 'FixedDialog'
    MaximizeBox     = $false
    MinimizeBox     = $false
    StartPosition   = 'CenterScreen'
}

$script:rowIndex = 0
function Add-InputRow([string]$labelText, [string]$value) {
    $top = 15 + $script:rowIndex * 35
    $script:rowIndex++
    $form.Controls.Add((New-Object System.Windows.Forms.Label -Property @{
        Text     = $labelText
        Location = New-Object System.Drawing.Point(12, ($top + 3))
        AutoSize = $true
    }))
    $textBox = New-Object System.Windows.Forms.TextBox -Property @{
        Text     = $value
        Location = New-Object System.Drawing.Point(160, $top)
        Width    = 300
    }
    $form.Controls.Add($textBox)
    return $textBox
}

function Add-BrowseButton($textBox, [string]$filter) {
    $button = New-Object System.Windows.Forms.Button -Property @{
        Text     = 'Browse...'
        Location = New-Object System.Drawing.Point(470, ($textBox.Top - 1))
        Width    = 78
    }
    $button.Add_Click({
        $dialog = New-Object System.Windows.Forms.OpenFileDialog -Property @{ Filter = $filter }
        if ($textBox.Text -and (Test-Path -LiteralPath $textBox.Text)) {
            $dialog.InitialDirectory = Split-Path -Parent $textBox.Text
        }
        if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $textBox.Text = $dialog.FileName
        }
    }.GetNewClosure())
    $form.Controls.Add($button)
}

function Add-Hint($textBox, [string]$text) {
    $form.Controls.Add((New-Object System.Windows.Forms.Label -Property @{
        Text      = $text
        Location  = New-Object System.Drawing.Point(470, ($textBox.Top + 3))
        AutoSize  = $true
        ForeColor = [System.Drawing.SystemColors]::GrayText
    }))
}

$keepassBox = Add-InputRow 'KeePassXC executable' $config.keepassPath
Add-BrowseButton $keepassBox 'KeePassXC.exe|KeePassXC.exe|Programs (*.exe)|*.exe'

$databaseBox = Add-InputRow 'Database file' $config.databasePath
Add-BrowseButton $databaseBox 'KeePass database (*.kdbx)|*.kdbx|All files (*.*)|*.*'

$keyFileBox = Add-InputRow 'Key file (optional)' $config.keyFilePath
Add-BrowseButton $keyFileBox 'All files (*.*)|*.*'

$yubiKeyBox = Add-InputRow 'YubiKey slot (optional)' $config.yubiKeySlot
Add-Hint $yubiKeyBox 'e.g. 2 or 2:1234567'

$passwordBox = Add-InputRow 'Database password' ''
$passwordBox.UseSystemPasswordChar = $true
if ($credentialExists) { Add-Hint $passwordBox 'empty = keep saved' }

$startupBox = New-Object System.Windows.Forms.CheckBox -Property @{
    Text     = 'Unlock automatically at Windows login'
    Location = New-Object System.Drawing.Point(160, (15 + $script:rowIndex * 35))
    AutoSize = $true
    Checked  = $isFirstInstall -or (Test-Path -LiteralPath $shortcutPath)
}
$form.Controls.Add($startupBox)

$installButton = New-Object System.Windows.Forms.Button -Property @{
    Text     = 'Install'
    Location = New-Object System.Drawing.Point(380, 225)
    Width    = 80
}
$cancelButton = New-Object System.Windows.Forms.Button -Property @{
    Text         = 'Cancel'
    Location     = New-Object System.Drawing.Point(470, 225)
    Width        = 78
    DialogResult = [System.Windows.Forms.DialogResult]::Cancel
}
$form.Controls.AddRange(@($installButton, $cancelButton))
$form.AcceptButton = $installButton
$form.CancelButton = $cancelButton

# Hint label widths depend on the system font, so widen the window to fit them.
$contentRight = ($form.Controls | ForEach-Object { $_.Right } | Measure-Object -Maximum).Maximum
$form.ClientSize = New-Object System.Drawing.Size([Math]::Max($form.ClientSize.Width, $contentRight + 12), $form.ClientSize.Height)
$cancelButton.Left = $form.ClientSize.Width - 12 - $cancelButton.Width
$installButton.Left = $cancelButton.Left - 10 - $installButton.Width

$installButton.Add_Click({
    $keepassPath = $keepassBox.Text.Trim()
    $databasePath = $databaseBox.Text.Trim()
    $keyFilePath = $keyFileBox.Text.Trim()
    $yubiKeySlot = $yubiKeyBox.Text.Trim()

    $errors = @()
    if (-not $keepassPath -or -not (Test-Path -LiteralPath $keepassPath -PathType Leaf)) {
        $errors += "KeePassXC executable not found: $keepassPath"
    }
    if (-not $databasePath -or -not (Test-Path -LiteralPath $databasePath -PathType Leaf)) {
        $errors += "Database file not found: $databasePath"
    }
    if ($keyFilePath -and -not (Test-Path -LiteralPath $keyFilePath -PathType Leaf)) {
        $errors += "Key file not found: $keyFilePath"
    }
    if ($yubiKeySlot -and $yubiKeySlot -notmatch '^\d+(:\d+)?$') {
        $errors += "YubiKey slot must look like 2 or 2:1234567, got: $yubiKeySlot"
    }
    if (-not $passwordBox.Text -and -not $credentialExists) {
        $errors += 'Enter the database password.'
    }
    if ($errors) {
        [System.Windows.Forms.MessageBox]::Show(($errors -join "`n"), $title, 'OK', 'Warning') | Out-Null
        return
    }

    try {
        if ($passwordBox.Text) {
            [KeePassXCCredential]::Write($credentialTarget, $passwordBox.Text)
        }

        [ordered]@{
            keepassPath  = $keepassPath
            databasePath = $databasePath
            keyFilePath  = $keyFilePath
            yubiKeySlot  = $yubiKeySlot
        } | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding UTF8

        if ($startupBox.Checked) {
            $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcutPath)
            $shortcut.TargetPath = 'powershell'
            $shortcut.Arguments = "-ExecutionPolicy Bypass -File `"$unlockScriptPath`""
            $shortcut.WorkingDirectory = $PSScriptRoot
            $shortcut.WindowStyle = 7 # minimized
            $shortcut.IconLocation = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
            $shortcut.Save()
        } elseif (Test-Path -LiteralPath $shortcutPath) {
            Remove-Item -LiteralPath $shortcutPath
        }
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Installation failed: $($_.Exception.Message)", $title, 'OK', 'Error') | Out-Null
        return
    }

    $message = if ($startupBox.Checked) {
        'Done. KeePassXC will be unlocked automatically at the next Windows login.'
    } else {
        'Done. Use scripts\Test-AutoUnlock.bat to unlock KeePassXC.'
    }
    [System.Windows.Forms.MessageBox]::Show($message, $title, 'OK', 'Information') | Out-Null
    $form.Close()
})

[void]$form.ShowDialog()
