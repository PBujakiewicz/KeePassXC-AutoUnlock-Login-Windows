@echo off
set "SHORTCUT=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\KeePassXC-AutoUnlock-Login.lnk"

if exist "%SHORTCUT%" (
    del "%SHORTCUT%" && echo Removed the Windows login shortcut.
) else (
    echo Windows login shortcut not found, nothing to remove.
)

cmdkey /delete:KeePassXCPassword >NUL 2>&1 && echo Removed the saved password. || echo Saved password not found, nothing to remove.

pause
