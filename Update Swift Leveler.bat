@echo off
rem Swift Leveler updater: put this file in World of Warcraft\_forever_\Interface\AddOns and
rem double-click it. It downloads the newest Swift Leveler from GitHub
rem (github.com/MasterVenom2010/SwiftLeveler) and replaces the Swift Leveler folders here.
rem Freedoom Arcade is updated too if you already have it. Nothing else is touched.
title Swift Leveler updater
cd /d "%~dp0"
for %%I in ("%~dp0.") do set "HERE=%%~nxI"
if /i not "%HERE%"=="AddOns" (
  echo.
  echo  This file has to be in your AddOns folder:
  echo  World of Warcraft\_forever_\Interface\AddOns
  echo  Move it there and double-click it again.
  echo.
  pause
  exit /b 1
)
echo.
echo  Downloading the newest Swift Leveler from GitHub...
echo.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference = 'Stop'; try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $here = (Get-Location).Path; $tmp = Join-Path $env:TEMP ('SwiftLevelerUpdate_' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $tmp | Out-Null; $zip = Join-Path $tmp 'sl.zip'; $ProgressPreference = 'SilentlyContinue'; Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/MasterVenom2010/SwiftLeveler/archive/refs/heads/polestar-guides.zip' -OutFile $zip; Expand-Archive -Path $zip -DestinationPath $tmp -Force; $src = Get-ChildItem -Path $tmp -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'SwiftLeveler\SwiftLeveler.toc') } | Select-Object -First 1; if (-not $src) { throw 'The download did not contain Swift Leveler.' }; $names = @('SwiftLeveler', 'SwiftLeveler_Nav', 'SwiftLeveler_Nav_EK', 'SwiftLeveler_Nav_Kalimdor'); foreach ($f in @('FreedoomArcade', 'FreedoomArcade_E1', 'FreedoomArcade_E2', 'FreedoomArcade_E3', 'FreedoomArcade_E4')) { if (Test-Path (Join-Path $here $f)) { $names += $f } }; foreach ($n in $names) { $from = Join-Path $src.FullName $n; if (-not (Test-Path $from)) { continue }; $to = Join-Path $here $n; if (Test-Path $to) { Remove-Item -Path $to -Recurse -Force }; Copy-Item -Path $from -Destination $to -Recurse; Write-Host ('  updated ' + $n) }; $toc = Get-Content (Join-Path $here 'SwiftLeveler\SwiftLeveler.toc'); $ver = ($toc | Where-Object { $_ -like '## Version:*' } | Select-Object -First 1) -replace '## Version:\s*', ''; Write-Host ''; Write-Host ('  Swift Leveler ' + $ver + ' is installed.') -ForegroundColor Green; Write-Host '  Now close World of Warcraft completely and start it again (a /reload is not enough after an update).'; Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue } catch { Write-Host ''; Write-Host ('  Update failed: ' + $_.Exception.Message) -ForegroundColor Red; Write-Host '  If it says access is denied: right-click this file and choose Run as administrator.'; exit 1 }"
echo.
pause
