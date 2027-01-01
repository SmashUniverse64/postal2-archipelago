@echo off
setlocal
cd /d "%~dp0" || exit /b 1
py -3 -B run.py
if errorlevel 1 pause
