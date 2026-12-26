@echo off
setlocal
rem Runs once at the first logon. It opens the app at once and changes nothing that the user did not ask for.
rem 1. Protect the app folder, remove the temporary setup password, turn automatic sign-in off.
rem 2. Open the app.
rem 3. Behind the open app: network drivers and own files (only when the user added them), the app shortcuts and its taskbar pin.
set "LOG=C:\RaspberryX\firstlogon.log"
set "WINLOGON=HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
echo [%DATE% %TIME%] First logon setup > "%LOG%"
rem Windows Setup copied the folder from the ISO, where every file is read-only.
attrib.exe -R "C:\RaspberryX\*" /S /D >> "%LOG%" 2>&1
rem Only administrators may change C:\RaspberryX. The app opens with administrator rights without a
rem prompt, so no other program may be able to replace its files. Users can read and run them.
icacls.exe "C:\RaspberryX" /setowner "*S-1-5-32-544" /T /C /Q >> "%LOG%" 2>&1
icacls.exe "C:\RaspberryX" /inheritance:r /grant:r "*S-1-5-18:(OI)(CI)F" "*S-1-5-32-544:(OI)(CI)F" "*S-1-5-32-545:(OI)(CI)RX" /C /Q >> "%LOG%" 2>&1
icacls.exe "C:\RaspberryX\*" /reset /T /C /Q >> "%LOG%" 2>&1
rem The user can choose the name of the account. Only on a Windows from our ISO, never on another PC.
set "OURS="
if /i "%USERNAME%"=="RASPBERRY X" set "OURS=1"
reg.exe query "HKLM\SOFTWARE\Raspberry X OS" /v InstalledFromIso >nul 2>&1 && set "OURS=1"
findstr.exe /m /c:"RaspberryX\FirstLogonSetup.cmd" "%SystemRoot%\System32\Sysprep\unattend.xml" >nul 2>&1 && set "OURS=1"
if defined OURS net.exe user "%USERNAME%" "" >> "%LOG%" 2>&1
echo net_user_exit=%ERRORLEVEL% >> "%LOG%"
reg.exe add "%WINLOGON%" /v AutoAdminLogon /t REG_SZ /d 0 /f >> "%LOG%" 2>&1
reg.exe delete "%WINLOGON%" /v AutoLogonCount /f >> "%LOG%" 2>&1
reg.exe delete "%WINLOGON%" /v DefaultPassword /f >> "%LOG%" 2>&1
rem Windows Setup marks the PC as Raspberry X OS. This is the second try.
if defined OURS reg.exe add "HKLM\SOFTWARE\Raspberry X OS" /v InstalledFromIso /t REG_DWORD /d 1 /f >> "%LOG%" 2>&1
rem The rights of the folder and the password are done, so the app can open now.
start "" "C:\RaspberryX\RaspberryX.exe" --first-run
echo [%TIME%] app_opened >> "%LOG%"
rem Network drivers of the PC that made the ISO, if the user wanted them.
if exist "C:\RaspberryX\Drivers" (
  pnputil.exe /add-driver "C:\RaspberryX\Drivers\*.inf" /subdirs /install >> "%LOG%" 2>&1
  rmdir /s /q "C:\RaspberryX\Drivers"
)
rem Own files that the user added to the ISO go to the desktop.
if exist "C:\RaspberryX\Files" (
  robocopy.exe "C:\RaspberryX\Files" "%USERPROFILE%\Desktop" /E /MOVE /R:1 /W:1 /NFL /NDL /NP >> "%LOG%" 2>&1
  if not errorlevel 8 if exist "C:\RaspberryX\Files" rmdir /s /q "C:\RaspberryX\Files"
)
if exist "C:\RaspberryX\FirstLogonCleanup.ps1" (
  rem The script writes to the log itself, so the log must not be held open here.
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\RaspberryX\FirstLogonCleanup.ps1" >nul 2>&1
  if errorlevel 1 echo cleanup_failed >> "%LOG%"
) else (
  echo cleanup_script_missing >> "%LOG%"
)
echo [%TIME%] done >> "%LOG%"
exit /b 0
