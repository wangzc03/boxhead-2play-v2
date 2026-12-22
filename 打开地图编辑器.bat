@echo off
rem @GeneratedBy:AI Launch Standalone Boxhead V2 Map Editor
cd /d "%~dp0"
where pythonw >nul 2>nul
if %errorlevel%==0 (
    start "" pythonw "%~dp0tools\map_editor\editor_app.py"
) else (
    python "%~dp0tools\map_editor\editor_app.py"
)
