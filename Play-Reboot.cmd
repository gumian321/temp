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
if /i "%~1"=="--hunt-deep" (
  start "" "%engine%" --path "%~dp0." res://reboot.tscn -- --hunt-deep
) else if /i "%~1"=="--hunt" (
  start "" "%engine%" --path "%~dp0." res://reboot.tscn -- --hunt
) else if /i "%~1"=="--skill-range" (
  start "" "%engine%" --path "%~dp0." res://reboot.tscn -- --skill-range
) else if /i "%~1"=="--survival" (
  start "" "%engine%" --path "%~dp0." res://reboot.tscn -- --survival
) else if /i "%~1"=="--classic-survival" (
  start "" "%engine%" --path "%~dp0." res://reboot.tscn -- --classic-survival
) else if /i "%~1"=="--four-pillars" (
  start "" "%engine%" --path "%~dp0." res://reboot.tscn -- --four-pillars
) else (
  start "" "%engine%" --path "%~dp0." res://reboot.tscn
)
