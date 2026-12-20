@echo off
setlocal EnableExtensions DisableDelayedExpansion
title ZMBLAND - Recompiler et ouvrir UE 5.6
set "UE="
set "PROJ=%~dp0ZMBLAND.uproject"
if not exist "%PROJ%" (
 echo Laisse ce fichier a cote de ZMBLAND.uproject.
 goto fail
)
tasklist /FI "IMAGENAME eq UnrealEditor.exe" /NH | findstr /I /L "UnrealEditor.exe" >nul
if not errorlevel 1 (
 echo Ferme Unreal Editor apres avoir sauvegarde, puis relance ce fichier.
 goto fail
)
echo [2/5] Verification Unreal Engine 5.6 et outils C++...
for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\EpicGames\Unreal Engine\5.6" /v InstalledDirectory 2^>nul') do set "UE=%%B"
if not exist "%UE%\Engine\Binaries\Win64\UnrealEditor.exe" set "UE=%ProgramFiles%\Epic Games\UE_5.6"
if not exist "%UE%\Engine\Binaries\Win64\UnrealEditor.exe" set "UE=%USERPROFILE%\Epic Games\UE_5.6"
if not exist "%UE%\Engine\Binaries\Win64\UnrealEditor.exe" (
 echo Selectionne UnrealEditor.exe dans UE_5.6\Engine\Binaries\Win64.
 for /f "usebackq delims=" %%A in (`powershell.exe -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms; $p=New-Object Windows.Forms.OpenFileDialog; $p.Filter='Unreal Editor|UnrealEditor.exe'; if($p.ShowDialog() -eq 'OK'){[IO.Path]::GetFullPath([IO.Path]::Combine([IO.Path]::GetDirectoryName($p.FileName),'../../..'))}"`) do set "UE=%%A"
)
set "EDITOR=%UE%\Engine\Binaries\Win64\UnrealEditor.exe"
if not exist "%EDITOR%" goto engine
if not exist "%UE%\Engine\Build\BatchFiles\Build.bat" goto engine
powershell.exe -NoProfile -Command "$v=Get-Content -LiteralPath (Join-Path $env:UE 'Engine\Build\Build.version') -Raw | ConvertFrom-Json; if($v.MajorVersion -ne 5 -or $v.MinorVersion -ne 6){exit 1}"
if errorlevel 1 goto engine
echo Recompilation v2 - verification des sources
set "ZMBTOOLS=%~dp0Source\ZMBLAND\Outils\ZEditorOutils"
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; foreach($ext in '.h','.cpp'){ $f=Get-Item -LiteralPath ($env:ZMBTOOLS+$ext); if(!(Select-String -LiteralPath $f.FullName -SimpleMatch 'AttendreCompilation' -Quiet)){throw 'Sources incompletes. Verifie Pull origin sur ue5.'}; $f.LastWriteTime=Get-Date }"
if errorlevel 1 goto fail
echo Compilation de ZMBLANDEditor. Laisse cette fenetre ouverte.
call "%UE%\Engine\Build\BatchFiles\Build.bat" ZMBLANDEditor Win64 Development -Project="%PROJ%" -NoUBTMakefiles -ForceHeaderGeneration -WaitMutex -NoHotReloadFromIDE -MaxParallelActions=2
if errorlevel 1 (
 echo Echec de compilation. Prends en photo la premiere erreur ci-dessus.
 goto fail
)
echo Compilation terminee. Dans Unreal, execute ZMB_TOUT_IMPORTER.py.
start "" "%EDITOR%" "%PROJ%"
exit /b 0
:engine
echo Unreal Engine 5.6 introuvable ou version incorrecte.
:fail
pause
exit /b 1
