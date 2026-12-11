@echo off
"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" reverse tcp:5000 tcp:5000
cd /d "%~dp0backend"
call venv\Scripts\activate.bat
python run.py
pause
