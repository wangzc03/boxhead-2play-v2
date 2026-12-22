@echo off
rem @GeneratedBy:AI Launch Boxhead 2Play Rooms V2 (Godot 4.7.2)
cd /d "%~dp0game"
set "GODOT_EXE=%~dp0tools\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT_EXE%" (
    set "GODOT_EXE=%~dp0..\zombie\tools\godot\Godot_v4.7.2-stable_win64.exe"
)
if not exist "%GODOT_EXE%" (
    echo [ERROR] Could not find Godot_v4.7.2-stable_win64.exe
    pause
    exit /b 1
)
start "" "%GODOT_EXE%" --path "%~dp0game"
