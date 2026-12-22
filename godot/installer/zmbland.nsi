; Installateur Windows de ZMBLAND · La Brèche
; Fabriqué par godot/tools/windows.sh : makensis installer/zmbland.nsi  →  build/ZMBLAND-installation.exe
Unicode true
!include "MUI2.nsh"

!define NAME "ZMBLAND"
!define FULL "ZMBLAND · La Brèche"
!ifndef VERSION
  !define VERSION "1.0.0"
!endif
!ifndef SRC
  !define SRC "..\..\build\windows"
!endif

Name "${FULL}"
OutFile "..\..\build\ZMBLAND-installation.exe"
InstallDir "$LOCALAPPDATA\Programs\ZMBLAND"
InstallDirRegKey HKCU "Software\ZMBLAND" "dossier"
RequestExecutionLevel user
; un seul fichier, tout est dedans (LZMA prenait plus d'une heure : zlib)
SetCompressor zlib
BrandingText "ZMBLAND"
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "ZMBLAND"
VIAddVersionKey "FileDescription" "Installation de ZMBLAND"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "ZMBLAND"

!define MUI_ICON "zmbland.ico"
!define MUI_UNICON "zmbland.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "ZMBLAND · La Brèche"
!define MUI_WELCOMEPAGE_TEXT "Chapitre 1, version complète pour PC.$\r$\n$\r$\nUn complexe de confinement, des zombies, une menace qui monte sans arrêt.$\r$\n$\r$\nPour un PC avec une carte graphique, lance « ZMBLAND ». Pour un PC portable sans carte graphique, lance « ZMBLAND (PC léger) ».$\r$\n$\r$\nClique sur Suivant pour continuer."
!define MUI_FINISHPAGE_RUN "$INSTDIR\ZMBLAND.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Lancer ZMBLAND"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "French"

Section "Jeu" SecJeu
  SectionIn RO
  SetOutPath "$INSTDIR"
  File "${SRC}\ZMBLAND.exe"
  File "${SRC}\ZMBLAND.pck"
  File "zmbland.ico"
  Delete "$INSTDIR\ZMBLAND_textures.pck"           ; reste d'une ancienne version
  WriteUninstaller "$INSTDIR\Desinstaller.exe"
  ; raccourcis : bureau + menu Démarrer (version normale et version légère)
  CreateShortcut "$DESKTOP\ZMBLAND.lnk" "$INSTDIR\ZMBLAND.exe" "" "$INSTDIR\zmbland.ico"
  CreateDirectory "$SMPROGRAMS\ZMBLAND"
  CreateShortcut "$SMPROGRAMS\ZMBLAND\ZMBLAND.lnk" "$INSTDIR\ZMBLAND.exe" "" "$INSTDIR\zmbland.ico"
  CreateShortcut "$SMPROGRAMS\ZMBLAND\ZMBLAND (PC léger).lnk" "$INSTDIR\ZMBLAND.exe" "--rendering-method gl_compatibility -- --quality=0" "$INSTDIR\zmbland.ico"
  CreateShortcut "$DESKTOP\ZMBLAND (PC léger).lnk" "$INSTDIR\ZMBLAND.exe" "--rendering-method gl_compatibility -- --quality=0" "$INSTDIR\zmbland.ico"
  CreateShortcut "$SMPROGRAMS\ZMBLAND\Désinstaller ZMBLAND.lnk" "$INSTDIR\Desinstaller.exe"
  ; ajout / suppression de programmes de Windows
  WriteRegStr HKCU "Software\ZMBLAND" "dossier" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZMBLAND" "DisplayName" "${FULL}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZMBLAND" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZMBLAND" "Publisher" "ZMBLAND"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZMBLAND" "DisplayIcon" "$INSTDIR\zmbland.ico"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZMBLAND" "UninstallString" "$\"$INSTDIR\Desinstaller.exe$\""
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZMBLAND" "NoModify" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZMBLAND" "NoRepair" 1
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\ZMBLAND.exe"
  Delete "$INSTDIR\ZMBLAND.pck"
  Delete "$INSTDIR\ZMBLAND_textures.pck"
  Delete "$INSTDIR\zmbland.ico"
  Delete "$INSTDIR\Desinstaller.exe"
  RMDir "$INSTDIR"
  Delete "$DESKTOP\ZMBLAND.lnk"
  Delete "$DESKTOP\ZMBLAND (PC léger).lnk"
  RMDir /r "$SMPROGRAMS\ZMBLAND"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZMBLAND"
  DeleteRegKey HKCU "Software\ZMBLAND"
SectionEnd
