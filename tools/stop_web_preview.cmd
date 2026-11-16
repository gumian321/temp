@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
where node >nul 2>&1
if errorlevel 1 goto no_node
node "%~dp0refresh_web_preview.js" stop
if errorlevel 1 goto failed
echo.
echo Press any key to close this window.
pause >nul
exit /b 0

:failed
echo.
echo Failed to stop the server. Press any key to close this window.
pause >nul
exit /b 1

:no_node
echo Node.js was not found. Please install Node.js and try again.
pause >nul
exit /b 1
