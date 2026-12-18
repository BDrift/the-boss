@echo off
rem Opens the 2D game in the Godot editor. Press F5 in Godot to play.
set GODOT=C:\Users\zaaro\Desktop\Godot\Godot_v4.8-stable_win64.exe
if not exist "%GODOT%" (
  echo Godot was not found at %GODOT%
  echo Open Godot 4.8, click Import and pick project.godot in this folder.
  pause
  exit /b
)
start "" "%GODOT%" --path "%~dp0." --editor
