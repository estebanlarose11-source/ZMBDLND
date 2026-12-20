@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
set "HERE=%~dp0"
if not exist "%~dp0ZMBLAND.exe" (
 echo Lance CREER-LE-JEU.bat sur le PC de developpement ou recupere tout le dossier Windows.
 pause
 exit /b 1
)
title ZMBLAND - Tour de captures
echo Le jeu va se lancer en 1920x1080, passer par les lieux du jeu et les ecrans,
echo prendre une image a chaque fois, puis se fermer tout seul (2 a 3 minutes).
echo Ne touche ni la souris ni le clavier pendant le tour.
pause
start "" /wait "%~dp0ZMBLAND.exe" -zmbcaptures -windowed -ResX=1920 -ResY=1080
echo Recherche du dossier des images...
powershell.exe -NoProfile -Command "$roots=@($env:HERE,(Join-Path $env:LOCALAPPDATA 'ZMBLAND')) | Where-Object { Test-Path -LiteralPath $_ }; $d=Get-ChildItem -LiteralPath $roots -Recurse -Directory -Filter ZMB_Captures -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1; if($d){Write-Host $d.FullName; Start-Process explorer.exe $d.FullName}else{Write-Host 'Dossier ZMB_Captures introuvable : regarde dans Saved\Screenshots'}"
echo Envoie ces images a Claude (ou mets-les sur GitHub dans unreal/Captures).
pause
