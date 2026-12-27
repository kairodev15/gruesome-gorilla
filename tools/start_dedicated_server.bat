@echo off
title Gruesome Gorilla - 20-Player Dedicated Server
setlocal

REM Update GODOT_EXE below if Godot 4 is installed somewhere else or not in PATH.
set "GODOT_EXE=godot4"
where %GODOT_EXE% >nul 2>nul
if errorlevel 1 (
    set "GODOT_EXE=godot"
)
where %GODOT_EXE% >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Could not find godot4 or godot on PATH.
    echo Download Godot 4.3 or 4.4 from https://godotengine.org/download/windows/
    echo or edit GODOT_EXE in this .bat file to point to your Godot .exe.
    pause
    exit /b 1
)

set "PORT=7777"
if not "%~1"=="" set "PORT=%~1"

echo Starting Gruesome Gorilla 20-player dedicated server on UDP port %PORT%...
echo Forward UDP port %PORT% (or tunnel with playit.gg) so Meta Quest players can join online!
"%GODOT_EXE%" --headless --path "%~dp0.." -- --server --port=%PORT%
pause
