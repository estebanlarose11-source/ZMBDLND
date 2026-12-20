@echo off
setlocal EnableExtensions DisableDelayedExpansion
title ZMBLAND - Ouverture legere UE 5.6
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
echo Verification Unreal Engine 5.6 et outils C++...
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
set "LOW=sg.ViewDistanceQuality 1,sg.AntiAliasingQuality 1,sg.ShadowQuality 0,sg.GlobalIlluminationQuality 0,sg.ReflectionQuality 0,sg.PostProcessQuality 0,sg.TextureQuality 1,sg.EffectsQuality 0,sg.FoliageQuality 0,r.ScreenPercentage 75,r.Shadow.Virtual.Enable 0,r.Lumen.DiffuseIndirect.Allow 0,r.Lumen.Reflections.Allow 0,r.Streaming.PoolSize 700,r.Streaming.LimitPoolSizeToVRAM 1,r.Streaming.MipBias 2,t.MaxFPS 30"
echo Demarrage sur un niveau vide. Ouvre L_LaBreche apres le demarrage.
start "" "%EDITOR%" "%PROJ%" /Engine/Maps/Entry -windowed -ResX=1280 -ResY=720 -NoSplash -ExecCmds="%LOW%"
if errorlevel 1 goto fail
exit /b 0
:engine
echo Unreal Engine 5.6 introuvable ou version incorrecte.
:fail
pause
exit /b 1
