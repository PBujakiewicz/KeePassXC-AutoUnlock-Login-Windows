# KeePassXC Auto Unlock on Windows Login

Unlocks your KeePassXC database automatically when you log in to Windows. The database password is kept in Windows Credential Manager, not in any file.

## Security

Windows Credential Manager encrypts the password with your Windows account, so other user accounts cannot read it. It does not restrict access per program: any program running under your Windows account can read the saved password. The database is therefore only as safe as your Windows account password.

## Installation

1. Download or clone this repository to a folder that will stay in place (the login shortcut points to it).
2. Double-click `Install.bat`.
3. Fill in the window:
   - **KeePassXC executable** - usually found automatically.
   - **Database file** - your `.kdbx` file.
   - **Key file** (optional) - only if your database uses one.
   - **YubiKey slot** (optional) - only if your database uses challenge-response, e.g. `2` or `2:1234567`.
   - **Database password** - saved in Windows Credential Manager as `KeePassXCPassword`.
   - **Unlock automatically at Windows login** - adds a shortcut to your Startup folder.
4. Click **Install**.

To change any setting later, run `Install.bat` again. Leave the password empty to keep the saved one.

## Testing / troubleshooting

To test the unlock without logging out, double-click `scripts\Test-AutoUnlock.bat`. It runs the same script as the Windows login shortcut, and its window shows any error message.

- The console window stays open while KeePassXC is running. That is expected. At Windows login it starts minimized.
- The script stops with an error if KeePassXC is already running. Close it, including the tray icon, and try again.
- Turn off **Automatically launch KeePassXC at system startup** in KeePassXC settings. Otherwise KeePassXC may start before this script and the script stops with the error above.
- If KeePassXC is set to start minimized, the database is unlocked but the window stays hidden. Open it from the tray icon.

## Uninstall

1. Double-click `Uninstall.bat`. It removes the Windows login shortcut and the saved password.
2. Delete this folder.

To only turn off unlocking at login and keep the password, run `Install.bat`, untick **Unlock automatically at Windows login** and click **Install**.

## Upgrading from an older version

Older versions kept the settings inside `keePassXC-AutoUnlock-Login-Windows.ps1` and needed the `CredentialManager` PowerShell module. Neither is needed anymore. Run `Install.bat` once to create `scripts\config.json` and point the login shortcut to the new script location. A password you already saved as `KeePassXCPassword` is reused.
