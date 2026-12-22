; L'installation en plusieurs morceaux, quand un seul fichier est trop gros pour être envoyé.
; tools/morceaux.sh coupe build/TheLastBreath-installation.exe : le premier morceau est dans ce programme, les autres
; (TheLastBreath-2.bin, TheLastBreath-3.bin…) se mettent à côté. Il vérifie qu'ils sont là, les recolle et lance l'installation.
Unicode true
Target amd64-unicode
!include "LogicLib.nsh"
!include "FileFunc.nsh"
!include "${LISTE}"
Name "The Last Breath"
OutFile "${SORTIE}"
RequestExecutionLevel user
SetCompress off
CRCCheck on
BrandingText "The Last Breath"
Icon "jeu.ico"
Caption "The Last Breath · préparation"
SubCaption 3 " "
ShowInstDetails nevershow
LoadLanguageFile "${NSISDIR}\Contrib\Language files\French.nlf"
Page instfiles
Var manque

!macro VERIFIE N TAILLE
  StrCpy $0 ""
  ${If} ${FileExists} "$EXEDIR\TheLastBreath-${N}.bin"
    ${GetSize} "$EXEDIR" "/M=TheLastBreath-${N}.bin /S=0K /G=0" $0 $1 $2
  ${EndIf}
  ${If} $0 != "${TAILLE}"
    StrCpy $manque "$manque$\r$\n   TheLastBreath-${N}.bin"
  ${EndIf}
!macroend

Function .onInit
  StrCpy $manque ""
  !insertmacro VERIFIE_TOUT
  ${If} $manque != ""
    MessageBox MB_OK|MB_ICONEXCLAMATION "Il manque un morceau, ou il n'est pas téléchargé en entier :$manque$\r$\n$\r$\nMets tous les fichiers TheLastBreath dans le même dossier (par exemple Téléchargements), sans changer leur nom, puis relance ce programme."
    Abort
  ${EndIf}
FunctionEnd

AutoCloseWindow true

Section
  SetDetailsPrint textonly
  DetailPrint "Préparation de l'installation, une minute environ…"
  SetOutPath "$PLUGINSDIR"
  File "/oname=1.bin" "${PREMIER}"
  nsExec::Exec '"$SYSDIR\cmd.exe" /c copy /b /y "$PLUGINSDIR\1.bin"${SUITE} "$PLUGINSDIR\TheLastBreath-installation.exe"'
  Pop $0
  Delete "$PLUGINSDIR\1.bin"
  ${If} $0 != 0
    MessageBox MB_OK|MB_ICONSTOP "Impossible de préparer l'installation. Il faut environ 5 Go libres sur le disque."
    Abort
  ${EndIf}
  HideWindow
  ExecWait '"$PLUGINSDIR\TheLastBreath-installation.exe"'
  SetOutPath "$TEMP"
  Delete "$PLUGINSDIR\TheLastBreath-installation.exe"
SectionEnd
