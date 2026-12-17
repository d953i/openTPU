@echo off
rem Step 1 (once), without Vivado: write the openTPU image to an FK35's flash with openFPGALoader over the card's
rem built-in JTAG (a micro-USB cable from the card's USB port to the PC) and bring the card back in Windows
rem (boards\sqrl-fk\scripts\fk_flash_ofl.ps1). Once before: the WinUSB driver on the card's JTAG with Zadig
rem (boards\sqrl-fk\openfpgaloader\README.md). Asks for administrator rights. Afterwards restart the PC fully.
rem Options pass through: 1-flash-fk35-openfpgaloader.cmd -Serial <USB serial>   (with several cards: picks one)
net session >nul 2>&1 && goto :admin
if "%~1"=="" (powershell -NoProfile -Command "Start-Process -Verb RunAs -FilePath '%~f0'") else (powershell -NoProfile -Command "Start-Process -Verb RunAs -FilePath '%~f0' -ArgumentList '%*'")
exit /b
:admin
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\scripts\fk_flash_ofl.ps1" -Board fk35 %*
if errorlevel 1 (echo. & echo The flash did not finish: see the message above.) else (echo. & echo Done. Shut the PC down, start it again, then run 2-install-driver.cmd.)
pause
