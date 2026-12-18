@echo off
rem Makes the 2D sprites from the 3D figures and props (double-click this file).
rem It finds Blender by itself. Takes a few minutes. Close Godot first, or let it re-import after.
setlocal
cd /d "%~dp0..\.."
set "BLENDER="
for /d %%D in ("C:\Program Files\Blender Foundation\Blender*") do if exist "%%D\blender.exe" set "BLENDER=%%D\blender.exe"
if not defined BLENDER (
  echo Blender was not found in "C:\Program Files\Blender Foundation".
  echo Install Blender, or edit this file and put the path to blender.exe here.
  pause
  exit /b 1
)
echo Using %BLENDER%
"%BLENDER%" -b --factory-startup -P tools\sprites\render_sprites.py -- %*
echo.
echo Done. Open the 2D project (2d\project.godot) in Godot to see the new sprites.
pause
