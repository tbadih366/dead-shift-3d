@echo off
setlocal
set "ROOT=%~dp0"
set "EXE=%ROOT%export\DeadShift.exe"
set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.6.2-stable_win64.exe"

if exist "%EXE%" (
  echo Starting Dead Shift...
  start "" "%EXE%"
  exit /b 0
)

echo No shipped build at export\DeadShift.exe yet.
echo.
echo ONE-TIME: In Godot -^> Project -^> Export... -^> Windows Desktop -^> Export Project...
echo Save as:  %ROOT%export\DeadShift.exe
echo First run downloads export templates ~500MB.
echo.
if exist "%GODOT%" (
  echo Opening Godot editor with this project...
  start "" "%GODOT%" --path "%ROOT%" --editor
) else (
  echo Install Godot 4.x, then open project.godot or run:  godot --path "%ROOT%" --editor
)

exit /b 0
