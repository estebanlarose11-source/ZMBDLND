@echo off
setlocal EnableExtensions DisableDelayedExpansion
title ZMBLAND - La Breche - Creation Windows UE 5.6
set "SELF=%~f0"
set "HERE=%~dp0"
set "ROOT="
set "RANDOM_SEED=%RANDOM%-%RANDOM%"
set "UE="
set "LOG=%TEMP%\ZMBLAND-lancement-%RANDOM%-%RANDOM%.log"
echo ZMBLAND - La Breche - Test 1280x720 > "%LOG%"
echo [1/5] Recherche du projet UE5...
if not "%~1"=="" if /i "%~nx1"=="ZMBLAND.uproject" set "ROOT=%~dp1."
if not defined ROOT call :findproject
if not defined ROOT (
 echo Projet introuvable. Choisis unreal\ZMBLAND\ZMBLAND.uproject dans la branche ue5.
 for /f "usebackq delims=" %%A in (`powershell.exe -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms; $p=New-Object Windows.Forms.OpenFileDialog; $p.Filter='ZMBLAND|ZMBLAND.uproject'; if($p.ShowDialog() -eq 'OK'){[IO.Path]::GetDirectoryName($p.FileName)}"`) do set "ROOT=%%A"
)
if not defined ROOT goto missing
pushd "%ROOT%" || goto missing
set "ROOT=%CD%"
set "ZMBROOT=%CD%"
set "PROJ=%ROOT%\ZMBLAND.uproject"
if not exist "%PROJ%" goto missing
if not exist "Source\ZMBLANDEditor.Target.cs" goto missing
if not exist "Source\ZMBLAND\Joueur\ZDuo.cpp" goto missing
findstr /c:"ServerSupport" "Source\ZMBLAND\Joueur\ZPlayerCharacter.h" >nul || goto missing
if not exist "%HERE%JOUER.bat" goto missing
if not exist "Content\Python\zmb_import_carte.py" goto missing
echo Projet : "%PROJ%"
echo Projet : "%PROJ%" >> "%LOG%"
if not exist "Content\Data\julien.json" echo Note : les derniers dialogues manquent. Verifie Pull origin sur ue5.
tasklist /FI "IMAGENAME eq UnrealEditor.exe" /NH | findstr /I /L "UnrealEditor.exe" >nul
if not errorlevel 1 (
 echo Ferme Unreal Editor apres avoir sauvegarde, puis relance ce fichier.
 goto fail
)
echo [2/5] Verification Unreal Engine 5.6 et outils C++...
for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\EpicGames\Unreal Engine\5.6" /v InstalledDirectory 2^>nul') do set "UE=%%B"
if not exist "%UE%\Engine\Binaries\Win64\UnrealEditor.exe" set "UE=%ProgramFiles%\Epic Games\UE_5.6"
if not exist "%UE%\Engine\Binaries\Win64\UnrealEditor.exe" (
 echo Selectionne UnrealEditor.exe dans UE_5.6\Engine\Binaries\Win64.
 for /f "usebackq delims=" %%A in (`powershell.exe -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms; $p=New-Object Windows.Forms.OpenFileDialog; $p.Filter='Unreal Editor|UnrealEditor.exe'; if($p.ShowDialog() -eq 'OK'){[IO.Path]::GetFullPath([IO.Path]::Combine([IO.Path]::GetDirectoryName($p.FileName),'../../..'))}"`) do set "UE=%%A"
)
set "EDITOR=%UE%\Engine\Binaries\Win64\UnrealEditor.exe"
if not exist "%EDITOR%" goto engine
if not exist "%UE%\Engine\Build\BatchFiles\Build.bat" goto engine
powershell.exe -NoProfile -Command "$v=Get-Content -LiteralPath (Join-Path $env:UE 'Engine\Build\Build.version') -Raw | ConvertFrom-Json; if($v.MajorVersion -ne 5 -or $v.MinorVersion -ne 6){exit 1}"
if errorlevel 1 goto engine
echo Unreal : "%UE%" >> "%LOG%"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if exist "%VSWHERE%" (
 "%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath > "%LOG%.vs"
 type "%LOG%.vs"
 type "%LOG%.vs" >> "%LOG%"
 for %%A in ("%LOG%.vs") do if %%~zA EQU 0 goto visual
)
echo Carte graphique et pilote actuels :
powershell.exe -NoProfile -Command "Get-CimInstance Win32_VideoController | Format-Table Name,DriverVersion"
if not exist "%UE%\Engine\Build\BatchFiles\RunUAT.bat" goto engine
echo [3/5] Compilation C++ en cours. Laisse la fenetre ouverte.
echo Journal : "%LOG%"
setlocal
call "%UE%\Engine\Build\BatchFiles\Build.bat" ZMBLANDEditor Win64 Development -Project="%PROJ%" -WaitMutex -NoHotReloadFromIDE -MaxParallelActions=2 >> "%LOG%" 2>&1
if errorlevel 1 goto buildfail
endlocal
cd /d "%ROOT%"
set "MAP=%ROOT%\Content\ZMB\Cartes\L_LaBreche.umap"
set "OPTS=-windowed -ResX=1280 -ResY=720 -NoSplash"
set "LOW=sg.ViewDistanceQuality 1,sg.AntiAliasingQuality 1,sg.ShadowQuality 0,sg.GlobalIlluminationQuality 0,sg.ReflectionQuality 0,sg.PostProcessQuality 0,sg.TextureQuality 1,sg.EffectsQuality 0,sg.FoliageQuality 0,r.ScreenPercentage 75,t.MaxFPS 45"
if exist "%MAP%" goto existing
if not exist "..\Import\Carte\layout_ue.json" goto missing
echo [4/5] Premiere creation de la carte et import. Unreal va ouvrir puis fermer son editeur.
echo Les shaders et les modeles peuvent prendre du temps. Ne ferme pas les fenetres.
if not exist "Saved" mkdir "Saved"
if not exist "Saved\Logs" mkdir "Saved\Logs"
set "JOB=%ROOT%\Saved\zmb_start_%RANDOM_SEED%.py"
set "REPORT=%ROOT%\Saved\Logs\ZMBLAND-import.log"
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $s=[IO.File]::ReadAllText($env:SELF); $i=$s.LastIndexOf('#PYTHON_START'); if($i -lt 0){exit 1}; [IO.File]::WriteAllText($env:JOB,$s.Substring($i+13),[Text.Encoding]::ASCII)"
if errorlevel 1 goto importfail
start "" /wait "%EDITOR%" "%PROJ%" /Engine/Maps/Entry %OPTS% -ExecutePythonScript="%JOB%" -abslog="%REPORT%" -ExecCmds="%LOW%"
if errorlevel 1 goto importfail
if not exist "%JOB%.ok" goto importfail
if not exist "%MAP%" goto importfail
if exist "%JOB%.warn" type "%JOB%.warn"
goto play
:existing
echo [4/5] Carte existante conservee. Aucun reimport automatique.
if not exist "Saved\zmb_import_carte.txt" (
 echo Import complet non confirme. La carte peut etre une maquette grise.
 echo Sauvegarde le projet et termine l import avec Content\Python\zmb_import_carte.py dans Outils.
 goto fail
)
:play
echo [5/5] Creation Windows. Le premier traitement des shaders peut etre long.
set "DEST=%LOCALAPPDATA%\ZMBLAND-Builds\Test-%RANDOM_SEED%"
if exist "%DEST%" goto packfail
mkdir "%DEST%" || goto packfail
echo Journal : "%LOG%"
setlocal
call "%UE%\Engine\Build\BatchFiles\RunUAT.bat" BuildCookRun -project="%PROJ%" -noP4 -platform=Win64 -clientconfig=Development -build -cook -map=/Game/ZMB/Cartes/L_LaBreche -stage -pak -iostore -prereqs -package -archive -archivedirectory="%DEST%" -unattended -utf8output -ubtargs="-MaxParallelActions=2" >> "%LOG%" 2>&1
if errorlevel 1 goto packfail
endlocal
set "OUT=%DEST%\Windows"
if not exist "%OUT%\ZMBLAND.exe" goto packfail
if not exist "%OUT%\ZMBLAND\Content\Paks\*.pak" goto packfail
if not exist "%OUT%\ZMBLAND\Content\Paks\*.ucas" goto packfail
copy /y "%HERE%JOUER.bat" "%OUT%\JOUER.bat" >nul || goto packfail
copy /y "%HERE%GUIDE.txt" "%OUT%\GUIDE.txt" >nul || goto packfail
if exist "%HERE%CAPTURES.bat" copy /y "%HERE%CAPTURES.bat" "%OUT%\CAPTURES.bat" >nul
echo Jeu cree. Partage tout le dossier Windows :
echo "%OUT%"
start "" explorer.exe "%DEST%"
start "" "%OUT%\JOUER.bat"
exit /b 0
:packfail
echo Echec de creation ou archive incomplete. Ne pas partager.
powershell.exe -NoProfile -Command "Get-Content -LiteralPath $env:LOG -Tail 24"
goto fail
:findproject
for %%A in ("%HERE%.." "%HERE%..\ZMBLAND" "%HERE%." "%HERE%ZMBLAND" "%HERE%unreal\ZMBLAND" "%USERPROFILE%\Documents\GitHub\ZMBDLND\unreal\ZMBLAND" "%OneDrive%\Documents\GitHub\ZMBDLND\unreal\ZMBLAND") do if exist "%%~fA\ZMBLAND.uproject" (
 set "ROOT=%%~fA"
 exit /b 0
)
exit /b 0
:missing
echo Projet incomplet. Dans GitHub Desktop, verifie ZMBDLND, branche ue5, puis Fetch et Pull origin.
echo Garde le dossier unreal entier avec Import et ZMBLAND. Tu peux glisser ZMBLAND.uproject sur ce BAT.
goto fail
:engine
echo Unreal Engine 5.6 introuvable ou version incorrecte. Verifie son installation dans Epic Games Launcher.
goto fail
:visual
echo Outils C++ absents. Visual Studio Installer - Modifier - Developpement de jeux en C++.
echo Installer MSVC v143 x64/x86 et le SDK Windows 10 ou 11 avec Visual Studio 2022.
goto fail
:buildfail
echo Echec de compilation. Dernieres lignes :
powershell.exe -NoProfile -Command "Get-Content -LiteralPath $env:LOG -Tail 22"
echo Verifie MSVC v143 et le SDK Windows dans Visual Studio Installer si demandes.
goto fail
:importfail
echo Import interrompu ou incomplet. Consulte :
echo "%REPORT%"
if exist "%JOB%.error" type "%JOB%.error"
echo Si une carte grise existe, ouvre le projet, puis Outils - Executer un script Python.
echo Apres sauvegarde, lance Content\Python\zmb_import_carte.py pour terminer.
goto fail
:gamefail
echo Echec du jeu. Consulte "%ROOT%\Saved\Logs\ZMBLAND-test.log"
:fail
echo Journal du lanceur : "%LOG%"
pause
exit /b 1
#PYTHON_START
import os, sys, traceback
from pathlib import Path
import unreal
job = Path(os.environ["JOB"])
root = Path(os.environ["ZMBROOT"])
def note(ext, message):
    Path(str(job)+ext).write_text(message, encoding="utf-8")
try:
    sys.path.insert(0,str(root/"Content"/"Python"))
    if Path(os.environ["MAP"]).exists():
        raise RuntimeError("La carte existe deja. Aucun changement.")
    import json
    base = root.parent/"Import"/"Carte"
    parts = json.loads((base/"layout_ue.json").read_text(encoding="utf-8-sig"))["morceaux"]
    if not parts:
        raise RuntimeError("Aucun morceau de carte.")
    for item in parts:
        mesh = base/item["fichier"]
        with mesh.open("rb") as f:
            if f.read(4) != b"glTF":
                raise RuntimeError("GLB absent ou incomplet, verifier Git LFS : "+str(mesh))
    import zmb_setup_projet, zmb_import_carte
    zmb_setup_projet.run()
    report = root/"Saved"/"zmb_import_carte.txt"
    previous = report.stat().st_mtime_ns if report.exists() else None
    zmb_import_carte.run()
    if not report.exists() or report.stat().st_mtime_ns == previous or not Path(os.environ["MAP"]).exists():
        raise RuntimeError("Carte non sauvegardee ou import annule.")
    try:
        import zmb_import_sons
        zmb_import_sons.main()
    except Exception:
        unreal.log_warning(traceback.format_exc())
        note(".warn","Sons incomplets. Voir le journal d'import.")
    note(".ok","OK")
except Exception:
    note(".error",traceback.format_exc())
    raise
