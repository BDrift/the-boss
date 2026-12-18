@echo off
rem Plays the 2D game directly in its own window (no editor).
set GODOT=C:\Users\zaaro\Desktop\Godot\Godot_v4.8-stable_win64.exe
if not exist "%GODOT%" (
  echo Godot was not found at %GODOT%
  pause
  exit /b
)
start "" "%GODOT%" --path "%~dp0."
