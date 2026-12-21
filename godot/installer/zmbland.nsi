; Installateur Windows de ZMBLAND · La Brèche (version démo)
; Fabriqué par godot/tools/windows.sh : makensis installer/zmbland.nsi  →  build/ZMBLAND-demo-installation.exe
Unicode true
!include "MUI2.nsh"

!define NAME "ZMBLAND"
!define FULL "ZMBLAND · La Brèche (démo)"
!ifndef VERSION
  !define VERSION "0.1.0"
!endif
!ifndef SRC
  !define SRC "..\..\build\windows"
!endif

Name "${FULL}"
OutFile "..\..\build\ZMBLAND-demo-installation.exe"
InstallDir "$LOCALAPPDATA\Programs\ZMBLAND"
InstallDirRegKey HKCU "Software\ZMBLAND" "dossier"
RequestExecutionLevel user
; depuis la version 7 : zlib (LZMA mettait plus d'une heure sur 1,3 Go) ; les textures du décor (1,9 Go) ne sont pas dans
; l'installateur (un fichier de plus de 2 Go ne passe ni sur GitHub ni dans makensis) : il les télécharge depuis GitHub
SetCompressor zlib
!ifndef TEXSIZE
  !error "TEXSIZE (taille de ZMBLAND_textures.pck en octets) manque : passer par tools/windows.sh"
!endif
; adresse finale du fichier (sans la redirection de github.com : certains curl de Windows la suivent mal en reprise)
!define TEXURL "https://media.githubusercontent.com/media/estebanlarose11-source/ZMBDLND/main/telechargement/ZMBLAND_textures.pck"
!define TEXPAGE "https://github.com/estebanlarose11-source/ZMBDLND/raw/main/telechargement/ZMBLAND_textures.pck"
BrandingText "ZMBLAND"
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "ZMBLAND"
VIAddVersionKey "FileDescription" "Installation de ZMBLAND (démo)"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "ZMBLAND"

!define MUI_ICON "zmbland.ico"
!define MUI_UNICON "zmbland.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "ZMBLAND · La Brèche"
!define MUI_WELCOMEPAGE_TEXT "Version de démonstration pour PC.$\r$\n$\r$\nUn complexe de confinement, des zombies, une menace qui monte sans arrêt.$\r$\n$\r$\nPour un PC avec une carte graphique, lance « ZMBLAND ». Pour un PC portable sans carte graphique, lance « ZMBLAND (PC léger) ».$\r$\n$\r$\nClique sur Suivant pour continuer."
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
  ; les textures du décor : téléchargées. Déjà là et complètes (réinstallation) : rien à faire. Sinon trois moyens
  ; l'un après l'autre : curl (Windows 10 et 11), puis BITS (le service de téléchargement de Windows), puis PowerShell.
  Call TexTaille
  StrCmp $2 "${TEXSIZE}" tex_ok
  IntCmp $2 ${TEXSIZE} tex_garde tex_garde 0
  Delete "$INSTDIR\ZMBLAND_textures.pck"           ; plus gros que prévu : abîmé
  tex_garde:                                        ; plus petit : un essai interrompu, curl le reprend
  StrCpy $5 "$SYSDIR\curl.exe"
  IfFileExists "$WINDIR\Sysnative\curl.exe" 0 +2
    StrCpy $5 "$WINDIR\Sysnative\curl.exe"
  StrCpy $3 0
  tex_curl:
    IntOp $3 $3 + 1
    DetailPrint "Téléchargement des textures du jeu (1,8 Go), essai $3 sur 4…"
    IfFileExists "$5" 0 tex_bits
    ExecWait '"$5" -L --fail --retry 5 --retry-delay 3 -C - --progress-bar -o "$INSTDIR\ZMBLAND_textures.pck" "${TEXURL}"' $0
    Call TexVerifie
    StrCmp $4 "ok" tex_ok
    IntCmp $3 2 tex_bits tex_curl tex_bits
  tex_bits:
    StrCpy $3 3
    DetailPrint "Téléchargement des textures du jeu (1,8 Go), essai 3 sur 4 (service de téléchargement de Windows)…"
    Delete "$INSTDIR\ZMBLAND_textures.pck"
    ExecWait `powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Import-Module BitsTransfer; Start-BitsTransfer -Source '${TEXURL}' -Destination '$INSTDIR\ZMBLAND_textures.pck' -DisplayName 'ZMBLAND : textures du jeu (1,8 Go)'"` $0
    Call TexVerifie
    StrCmp $4 "ok" tex_ok
    StrCpy $3 4
    DetailPrint "Téléchargement des textures du jeu (1,8 Go), essai 4 sur 4 (PowerShell)…"
    Delete "$INSTDIR\ZMBLAND_textures.pck"
    ExecWait `powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; Write-Host 'Téléchargement des textures du jeu (1,8 Go), patiente quelques minutes...'; (New-Object Net.WebClient).DownloadFile('${TEXURL}', '$INSTDIR\ZMBLAND_textures.pck')"` $0
    Call TexVerifie
    StrCmp $4 "ok" tex_ok
    MessageBox MB_ICONEXCLAMATION|MB_OK "Les textures du jeu n'ont pas pu être téléchargées (dernier code : $0, reçu : $2 octets sur ${TEXSIZE}).$\r$\n$\r$\nRelance l'installation (elle reprend où elle s'est arrêtée), ou télécharge ce fichier avec ton navigateur et mets-le dans $INSTDIR :$\r$\n${TEXPAGE}"
  tex_ok:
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

;  $2 = taille de ZMBLAND_textures.pck (0 s'il n'y est pas)
Function TexTaille
  StrCpy $2 0
  ClearErrors
  FileOpen $1 "$INSTDIR\ZMBLAND_textures.pck" r
  IfErrors +3
  FileSeek $1 0 END $2
  FileClose $1
FunctionEnd

;  après un essai : $4 = "ok" si le fichier a la bonne taille ; trop gros (abîmé) : effacé
Function TexVerifie
  Call TexTaille
  DetailPrint "  code $0 · $2 octets sur ${TEXSIZE}"
  StrCpy $4 ""
  StrCmp $2 "${TEXSIZE}" 0 pas_bon
    StrCpy $4 "ok"
    Return
  pas_bon:
  IntCmp $2 ${TEXSIZE} garde garde 0
  Delete "$INSTDIR\ZMBLAND_textures.pck"
  garde:
FunctionEnd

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
