@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul
title ZMBLAND - Chapitre 1 - Windows
pushd "%~dp0"
set "PROJ=%~dp0ZMBLAND.uproject"
set "OUT=%USERPROFILE%\Documents\ZMBLAND-Chapitre1"
set "UE=%USERPROFILE%\Epic Games\UE_5.6"
if not exist "%UE%\Engine\Build\BatchFiles\Build.bat" set "UE=%ProgramFiles%\Epic Games\UE_5.6"
if not exist "%UE%\Engine\Build\BatchFiles\Build.bat" for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\EpicGames\Unreal Engine\5.6" /v InstalledDirectory 2^>nul') do set "UE=%%B"
set "TOOLS=%UE%\Engine\Build\BatchFiles"
if not exist "%TOOLS%\Build.bat" (
 echo Unreal Engine 5.6 introuvable.
 goto fail
)
if not exist "%PROJ%" goto fail
for %%F in ("Content\ZMB\Cartes\L_LaBreche.umap" "Content\ZMB\Armes\Gestes\xd\Gestes_xd\SkeletalMeshes\Recharger.uasset" "Content\ZMB\Personnages\Repos\ouvrier\Corps_ouvrier\StaticMeshes\Corps_ouvrier.uasset" "Content\ZMB\Armes\Vue_xd\Vue_xd\StaticMeshes\Vue_xd.uasset" "Content\ZMB\Personnages\PNJ\camille\SK_Camille_Moreau\SkeletalMeshes\SK_Camille_Moreau.uasset") do (
 if not exist %%F (
  echo Ressource manquante %%F
  goto fail
 )
)
echo [1/4] Compilation du module pour Unreal Editor
call "%TOOLS%\Build.bat" ZMBLANDEditor Win64 Development -Project="%PROJ%" -WaitMutex -NoHotReloadFromIDE -MaxParallelActions=2
if errorlevel 1 goto fail
echo [2/4] Compilation du jeu pour Windows
call "%TOOLS%\Build.bat" ZMBLAND Win64 Shipping -Project="%PROJ%" -WaitMutex -NoHotReloadFromIDE -MaxParallelActions=2
if errorlevel 1 goto fail
echo [3/4] Preparation de la carte, des sons et des materiaux
call "%TOOLS%\RunUAT.bat" BuildCookRun -project="%PROJ%" -noP4 -platform=Win64 -clientconfig=Shipping -skipbuildeditor -cook -map=/Game/ZMB/Cartes/L_LaBreche -unattended -utf8output -noCompile -noCompileUAT -additionalcookeroptions="-NoSound -NoSplash -MaxCPUCores=4"
if errorlevel 1 goto fail
echo [4/4] Creation du dossier Windows
call "%TOOLS%\RunUAT.bat" BuildCookRun -project="%PROJ%" -noP4 -platform=Win64 -clientconfig=Shipping -skipbuildeditor -skipcook -stage -pak -iostore -package -archive -archivedirectory="%OUT%" -nodebuginfo -prereqs -unattended -utf8output -noCompile -noCompileUAT
if errorlevel 1 goto fail
if not exist "%OUT%\Windows\ZMBLAND.exe" goto fail
copy /y "..\..\CREDITS.md" "%OUT%\Windows\CREDITS.md" >nul
for %%F in (Portraits Equipe) do copy /y "..\..\%%F\CREDITS.md" "%OUT%\Windows\CREDITS-%%F.md" >nul
if exist "CHAPITRE-1.md" copy /y "CHAPITRE-1.md" "%OUT%\CHAPITRE-1.md" >nul
echo Jeu disponible dans "%OUT%\Windows\ZMBLAND.exe"
popd
if /I not "%~1"=="-auto" pause
exit /b 0
:fail
echo Echec de la construction. Consulter les erreurs ci-dessus.
popd
if /I not "%~1"=="-auto" pause
exit /b 1
