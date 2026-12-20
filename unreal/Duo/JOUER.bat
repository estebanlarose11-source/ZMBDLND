@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
if not exist "%~dp0ZMBLAND.exe" (
 echo Lance CREER-LE-JEU.bat sur le PC de developpement ou recupere tout le dossier Windows.
 pause
 exit /b 1
)
title ZMBLAND - La Breche
echo 1. Solo
echo 2. Heberger un duo LAN experimental
echo 3. Rejoindre un duo LAN
echo 4. Quitter
choice /c 1234 /n /m "Ton choix ? "
if errorlevel 4 exit /b
if errorlevel 3 goto join
if errorlevel 2 goto host
set "URL="
goto run
:host
echo Note ton IPv4 Ethernet ou Wi-Fi et donne-la au collegue sur le meme reseau prive.
powershell.exe -NoProfile -Command "Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -match '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)' } | Format-Table InterfaceAlias,IPAddress"
echo Autorise le jeu sur reseau prive seulement. Pas de redirection de port.
pause
set "URL=/Game/ZMB/Cartes/L_LaBreche?listen"
choice /c ON /n /m "Reprendre le dernier refuge duo si disponible ? O/N "
if errorlevel 2 goto run
set "URL=/Game/ZMB/Cartes/L_LaBreche?listen?DuoResume"
goto run
:join
set "ADDR="
set /p "ADDR=IPv4 locale de l'hote sans port : "
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $v=$env:ADDR; if ($v -cnotmatch '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)' -or $v -notmatch '^[0-9]{1,3}(\.[0-9]{1,3}){3}$' -or ([ipaddress]$v).ToString() -ne $v) { exit 1 }" 
if errorlevel 1 (
 echo IP invalide. Exemple 192.168.1.15
 goto join
)
set "URL=%ADDR%:7777"
:run
start "" "%~dp0ZMBLAND.exe" %URL% -port=7777 -windowed -ResX=1280 -ResY=720 -ExecCmds="sg.ShadowQuality 0,sg.GlobalIlluminationQuality 0,sg.ReflectionQuality 0,sg.TextureQuality 1,sg.EffectsQuality 0,r.ScreenPercentage 75,t.MaxFPS 45"
