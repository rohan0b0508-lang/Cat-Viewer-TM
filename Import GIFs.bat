@echo off
setlocal
cd /d "%~dp0"

where py >nul 2>nul
if not errorlevel 1 goto use_launcher

where python >nul 2>nul
if errorlevel 1 goto missing_python
python tools\convert_gifs.py assets CatFrames
set "import_status=%errorlevel%"
goto finished

:use_launcher
py -3 tools\convert_gifs.py assets CatFrames
set "import_status=%errorlevel%"
goto finished

:missing_python
echo Python 3 was not found. Install Python from https://www.python.org/downloads/windows/
set "import_status=1"

:finished
if not "%import_status%"=="0" echo GIF import failed. Check the error above.
echo.
pause
exit /b %import_status%
