@echo off
rem Swift Leveler: adds the guides from your "Swift Leveler Guides" folder. Then /reload in the game.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0AddGuides.ps1"
pause
