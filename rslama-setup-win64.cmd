@echo off
title rslama Setup Wizard
echo.
echo   Starting rslama Installer (https://github.com/XsoraS/rslama)...
echo.
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/XsoraS/rslama/main/install.ps1 | iex"
pause
