@echo off
cd /d "%~dp0"
py -3 -B -u loot_lab.py --scan
pause
