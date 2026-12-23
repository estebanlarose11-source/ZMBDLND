; Installateur Windows de The Last Breath
; Fabriqué par godot/tools/windows.sh : makensis installer/jeu.nsi  →  build/TheLastBreath-installation.exe
Unicode true
Target amd64-unicode
!include "MUI2.nsh"
!include "LogicLib.nsh"

!define NAME "The Last Breath"
!define FULL "The Last Breath"
!ifndef VERSION
  !define VERSION "1.0.0"
!endif
!ifndef SRC
  !define SRC "..\..\build\windows"
!endif

Name "${FULL}"
OutFile "..\..\build\TheLastBreath-installation.exe"
InstallDir "$LOCALAPPDATA\Programs\The Last Breath"
InstallDirRegKey HKCU "Software\The Last Breath" "dossier"
RequestExecutionLevel user
; un seul fichier, tout est dedans (LZMA prenait plus d'une heure : zlib)
SetCompressor zlib
BrandingText "The Last Breath"
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "The Last Breath"
VIAddVersionKey "FileDescription" "Installation de The Last Breath"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "The Last Breath"

!define MUI_ICON "jeu.ico"
!define MUI_UNICON "jeu.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "The Last Breath"
!define MUI_WELCOMEPAGE_TEXT "Chapitre 1 « La Brèche » et chapitre 2 « Le Pont aérien ».$\r$\n$\r$\nOn passe d'un chapitre à l'autre dans le menu du jeu. « The Last Breath (chapitre 2) » commence directement à l'aéroport.$\r$\n$\r$\nLance « The Last Breath » : le jeu se règle tout seul selon ta carte graphique. « The Last Breath (PC léger) » : images plus simples, pour une GTX 960 et au-dessus, si tu veux le plus de fluidité possible.$\r$\n$\r$\nClique sur Suivant pour continuer."
!define MUI_FINISHPAGE_RUN "$INSTDIR\TheLastBreath.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Lancer The Last Breath"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "French"

; Le jeu s'appelait ZMBLAND jusqu'à la version 13 : ses fichiers et ses raccourcis s'en vont (4 Go de rendus),
; les parties sauvegardées sont ailleurs et restent.
!macro ANCIENNE_VERSION
  ReadRegStr $0 HKCU "Software\ZMBLAND" "dossier"
  ${If} $0 != ""
    Delete "$0\ZMBLAND.exe"
    Delete "$0\ZMBLAND.pck"
    Delete "$0\ZMBLAND_textures.pck"
    Delete "$0\zmbland.ico"
    Delete "$0\Desinstaller.exe"
    RMDir "$0"
    Delete "$DESKTOP\ZMBLAND.lnk"
    Delete "$DESKTOP\ZMBLAND (PC léger).lnk"
    Delete "$SMPROGRAMS\ZMBLAND\ZMBLAND.lnk"
    Delete "$SMPROGRAMS\ZMBLAND\ZMBLAND (PC léger).lnk"
    Delete "$SMPROGRAMS\ZMBLAND\Désinstaller ZMBLAND.lnk"
    RMDir "$SMPROGRAMS\ZMBLAND"
    DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZMBLAND"
    DeleteRegKey HKCU "Software\ZMBLAND"
  ${EndIf}
!macroend

Section "Jeu" SecJeu
  SectionIn RO
  !insertmacro ANCIENNE_VERSION
  SetOutPath "$INSTDIR"
  File "${SRC}\TheLastBreath.exe"
  File "${SRC}\TheLastBreath.pck"
  File "${SRC}\TheLastBreath-hd1.bin"
  File "${SRC}\TheLastBreath-hd2.bin"
  File "jeu.ico"
  File "/oname=reglages-exemple.json" "..\data\reglages.json"      ; copié sous le nom reglages.json, il change les réglages du jeu (g.gd)
  Delete "$INSTDIR\TheLastBreath_textures.pck"      ; jusqu'à la version 15
  WriteUninstaller "$INSTDIR\Desinstaller.exe"
  ; raccourcis : bureau + menu Démarrer (version normale et version légère)
  CreateShortcut "$DESKTOP\The Last Breath.lnk" "$INSTDIR\TheLastBreath.exe" "" "$INSTDIR\jeu.ico"
  CreateDirectory "$SMPROGRAMS\The Last Breath"
  CreateShortcut "$SMPROGRAMS\The Last Breath\The Last Breath.lnk" "$INSTDIR\TheLastBreath.exe" "" "$INSTDIR\jeu.ico"
  CreateShortcut "$SMPROGRAMS\The Last Breath\The Last Breath (chapitre 2).lnk" "$INSTDIR\TheLastBreath.exe" "-- --chapitre=2" "$INSTDIR\jeu.ico"
  CreateShortcut "$DESKTOP\The Last Breath (chapitre 2).lnk" "$INSTDIR\TheLastBreath.exe" "-- --chapitre=2" "$INSTDIR\jeu.ico"
  CreateShortcut "$SMPROGRAMS\The Last Breath\The Last Breath (PC léger).lnk" "$INSTDIR\TheLastBreath.exe" "--rendering-method gl_compatibility -- --quality=0" "$INSTDIR\jeu.ico"
  CreateShortcut "$DESKTOP\The Last Breath (PC léger).lnk" "$INSTDIR\TheLastBreath.exe" "--rendering-method gl_compatibility -- --quality=0" "$INSTDIR\jeu.ico"
  CreateShortcut "$SMPROGRAMS\The Last Breath\Désinstaller The Last Breath.lnk" "$INSTDIR\Desinstaller.exe"
  ; ajout / suppression de programmes de Windows
  WriteRegStr HKCU "Software\The Last Breath" "dossier" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\The Last Breath" "DisplayName" "${FULL}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\The Last Breath" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\The Last Breath" "Publisher" "The Last Breath"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\The Last Breath" "DisplayIcon" "$INSTDIR\jeu.ico"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\The Last Breath" "UninstallString" "$\"$INSTDIR\Desinstaller.exe$\""
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\The Last Breath" "NoModify" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\The Last Breath" "NoRepair" 1
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\TheLastBreath.exe"
  Delete "$INSTDIR\TheLastBreath.pck"
  Delete "$INSTDIR\TheLastBreath_textures.pck"
  Delete "$INSTDIR\TheLastBreath-hd1.bin"
  Delete "$INSTDIR\TheLastBreath-hd2.bin"
  Delete "$INSTDIR\jeu.ico"
  Delete "$INSTDIR\reglages-exemple.json"
  Delete "$INSTDIR\Desinstaller.exe"
  RMDir "$INSTDIR"
  Delete "$DESKTOP\The Last Breath.lnk"
  Delete "$DESKTOP\The Last Breath (PC léger).lnk"
  Delete "$DESKTOP\The Last Breath (chapitre 2).lnk"
  RMDir /r "$SMPROGRAMS\The Last Breath"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\The Last Breath"
  DeleteRegKey HKCU "Software\The Last Breath"
SectionEnd
