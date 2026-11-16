@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
where node >nul 2>&1
if errorlevel 1 goto no_node
node "%~dp0refresh_web_preview.js"
if errorlevel 2 goto cancelled
if errorlevel 1 goto failed
echo.
echo The preview server will keep running after this window is closed.
echo Press any key to close this window.
pause >nul
exit /b 0

:cancelled
echo.
echo Preview startup was canceled. Press any key to close this window.
pause >nul
exit /b 2

:failed
echo.
echo Export or server startup failed. Press any key to close this window.
pause >nul
exit /b 1

:no_node
echo Node.js was not found. Please install Node.js and try again.
pause >nul
exit /b 1
