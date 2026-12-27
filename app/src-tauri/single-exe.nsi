; Makes RaspberryX-Manager.exe: one file that opens Raspberry X Manager without installing it (user decision).
; Normal Windows: unpacks the app into a folder of Program Files, opens it, waits and removes the folder again.
; Raspberry X OS, or a PC with "Install on this PC": updates the app in C:\RaspberryX and opens it. Settings and logs there stay.
; tools\Build-App.ps1 calls this with VERSION, SOURCE (folder with the built app), ICON and OUT.
; TEST_DIR makes a test copy without administrator rights that uses that folder instead of Program Files.
Unicode true
; Not compressed, so antivirus programs can look at every file inside. Defender took the packed file for a trojan (Wacatac.C!ml).
SetCompress off
!include LogicLib.nsh
!include FileFunc.nsh

!define APP "Raspberry X Manager"
!define OS_FOLDER "C:\RaspberryX"
!define WEBVIEW "Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"

Name "${APP}"
OutFile "${OUT}"
Icon "${ICON}"
SilentInstall silent
ManifestDPIAware true
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APP}"
VIAddVersionKey "FileDescription" "${APP}"
VIAddVersionKey "CompanyName" "Raspberry X"
VIAddVersionKey "LegalCopyright" "Copyright (c) 2026 Raspberry X"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
!ifdef TEST_DIR
  RequestExecutionLevel user
!else
  RequestExecutionLevel admin
!endif

Var Params
Var Replace

; The program comes last, so a stopped update never has a new program with old tweaks.
!macro UNPACK
  ClearErrors
  SetOverwrite on
  SetOutPath "$INSTDIR"
  File "${SOURCE}\Tweaker.ps1"
  File "${SOURCE}\updates.json"
  File "${SOURCE}\raspberry-x-wallpaper.png"
  File "${SOURCE}\raspberry-x-user.png"
  File /r "${SOURCE}\Tweaks"
  File /r "${SOURCE}\Iso"
  File "${SOURCE}\RaspberryX.exe"
  ${If} ${Errors}
    MessageBox MB_OK|MB_ICONSTOP "The files could not be written to $INSTDIR. Close ${APP}, check the free space and open it again."
    Quit
  ${EndIf}
!macroend

Function UpdateRaspberryXOS
  StrCpy $INSTDIR "${OS_FOLDER}"
  ; The app that started the update is still closing. A file that is open cannot be opened for writing.
  StrCpy $1 0
  ${Do}
    ClearErrors
    FileOpen $0 "$INSTDIR\RaspberryX.exe" a
    ${IfNot} ${Errors}
      FileClose $0
      ${Break}
    ${EndIf}
    IntOp $1 $1 + 1
    ${If} $1 > 40
      MessageBox MB_OK|MB_ICONEXCLAMATION "${APP} is open. Close it and open this file again."
      Quit
    ${EndIf}
    Sleep 500
  ${Loop}
  ; Older versions had a second program for the taskbar. "--quit" brings the Windows taskbar back.
  ${If} ${FileExists} "$INSTDIR\RaspberryX-Taskbar.exe"
    ExecWait '"$INSTDIR\RaspberryX-Taskbar.exe" --quit'
    Delete "$INSTDIR\RaspberryX-Taskbar.exe"
  ${EndIf}
  ; A tweak file that the new version does not have anymore must not stay.
  RMDir /r "$INSTDIR\Tweaks"
  !insertmacro UNPACK
  ExecWait '"$INSTDIR\RaspberryX.exe" --register-launch-task'
  Exec '"$INSTDIR\RaspberryX.exe"'
  Quit
FunctionEnd

Function CleanUp
  SetOutPath "$TEMP"
  StrCpy $1 0
  ${Do}
    RMDir /r "$INSTDIR"
    ${IfNot} ${FileExists} "$INSTDIR\*.*"
      ${Break}
    ${EndIf}
    ; After an update this file itself is in there and cannot be deleted yet.
    ${If} $Replace != ""
    ${AndIfNot} ${FileExists} "$INSTDIR\RaspberryX.exe"
      ${Break}
    ${EndIf}
    IntOp $1 $1 + 1
    ${If} $1 > 10
      ${Break}
    ${EndIf}
    Sleep 300
  ${Loop}
FunctionEnd

Section
  SetRegView 64
  ${GetParameters} $Params
!ifdef TEST_DIR
  StrCpy $INSTDIR "${TEST_DIR}"
!else
  ClearErrors
  ${GetOptions} $Params "/OS" $0
  ${IfNot} ${Errors}
    Call UpdateRaspberryXOS
  ${EndIf}
  ReadRegDWORD $0 HKLM "SOFTWARE\Raspberry X OS" "InstalledFromIso"
  ; "Install on this PC" (thispc.rs) sets the other one.
  ReadRegDWORD $1 HKLM "SOFTWARE\Raspberry X OS" "InstalledOnThisPc"
  ${If} $1 == 1
    StrCpy $0 1
  ${EndIf}
  ${If} $0 == 1
  ${AndIf} ${FileExists} "${OS_FOLDER}\RaspberryX.exe"
    Call UpdateRaspberryXOS
  ${EndIf}
  ; Only administrators can change files in Program Files. The app runs with administrator rights, so Temp is not safe.
  ; launch.rs knows this folder name.
  StrCpy $INSTDIR "$PROGRAMFILES64\RaspberryX-Manager-Temp"
!endif

  ClearErrors
  ${GetOptions} $Params "/REPLACE=" $Replace
  ${If} ${Errors}
    StrCpy $Replace ""
  ${EndIf}

  ; A second start shows the window that is already open.
  System::Call 'kernel32::CreateMutex(p 0, i 0, t "RaspberryX-Manager-Single") p .r1 ?e'
  Pop $0
  ${If} $0 = 183
  ${AndIf} $Replace == ""
    FindWindow $0 "" "${APP}"
    ${If} $0 <> 0
      System::Call 'user32::IsIconic(p r0) i .r1'
      ${If} $1 <> 0
        ShowWindow $0 9
      ${EndIf}
      System::Call 'user32::SetForegroundWindow(p r0)'
    ${EndIf}
    Quit
  ${EndIf}

  ; After an update: put the new version where the user keeps the file. The old one can still be closing.
  ${If} $Replace != ""
    StrCpy $1 0
    ${Do}
      ClearErrors
      CopyFiles /SILENT "$EXEPATH" "$Replace"
      ${IfNot} ${Errors}
        ${Break}
      ${EndIf}
      IntOp $1 $1 + 1
      ${If} $1 > 20
        ${Break}
      ${EndIf}
      Sleep 300
    ${Loop}
  ${EndIf}

  ReadRegStr $0 HKLM "SOFTWARE\WOW6432Node\${WEBVIEW}" "pv"
  ${If} $0 == ""
    ReadRegStr $0 HKCU "Software\${WEBVIEW}" "pv"
  ${EndIf}
  ${If} $0 == ""
    MessageBox MB_OK|MB_ICONEXCLAMATION "${APP} needs Microsoft Edge WebView2, which is missing on this PC. Install the WebView2 Runtime from Microsoft and open this file again:$\r$\n$\r$\nhttps://developer.microsoft.com/microsoft-edge/webview2"
    Quit
  ${EndIf}

  ; Left over when the PC was turned off while the app was open.
  Call CleanUp
  !insertmacro UNPACK
  StrCpy $0 $Params 2
  ${If} $0 != "--"
    StrCpy $Params ""
  ${EndIf}
!ifdef TEST_DIR
  StrCpy $Params "--preview-pc"
!endif
  ExecWait '"$INSTDIR\RaspberryX.exe" $Params'

  ; The app checked this update and gives it its name only after the check. It cannot replace a file that is running,
  ; so it does that itself after this one has ended.
  ; With $Replace this file is the update, and it must not start itself again.
  ${If} $Replace == ""
  ${AndIf} ${FileExists} "$INSTDIR\Update\Ready.exe"
    SetOutPath "$TEMP"
    Exec '"$INSTDIR\Update\Ready.exe" /REPLACE="$EXEPATH"'
    Quit
  ${EndIf}
  Call CleanUp
  ; After an update this file runs from that folder. Windows removes the rest at the next restart.
  ${If} $Replace != ""
    RMDir /r /REBOOTOK "$INSTDIR"
  ${EndIf}
SectionEnd
