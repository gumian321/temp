@echo off
setlocal
set "engine=D:\godot\Godot_v4.6.3-stable_win64.exe"
if not exist "%engine%" set "engine=godot"
pushd "%~dp0"
if not exist ".godot\imported\hunt.ogg-*.oggvorbisstr" goto import_assets
if not exist ".godot\imported\grow.wav-*.sample" goto import_assets
if not exist ".godot\imported\floor.png-*.ctex" goto import_assets
goto play

:import_assets
"%engine%" --headless --path . --import
if errorlevel 1 (
  echo Please open project.godot once with Godot 4.6.3.
  popd
  pause
  exit /b 1
)

:play
if /i "%~1"=="--check" goto check_scene
start "" "%engine%" --path "%~dp0." res://swarm180.tscn
popd
exit /b 0

:check_scene
"%engine%" --headless --path "%~dp0." res://swarm180.tscn --quit-after 4
set "result=%errorlevel%"
popd
exit /b %result%
