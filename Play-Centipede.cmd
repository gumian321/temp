@echo off
setlocal
set "engine=D:\godot\Godot_v4.6.3-stable_win64.exe"
if not exist "%engine%" set "engine=godot"
"%engine%" --headless --path "%~dp0." --import
if errorlevel 1 (
  echo Open project.godot with Godot 4.6.3 to play.
  pause
  exit /b 1
)
if "%~1"=="" (
  start "" "%engine%" --path "%~dp0."
) else (
  start "" "%engine%" --path "%~dp0." -- %*
)
