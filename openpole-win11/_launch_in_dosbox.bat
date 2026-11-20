@echo off
setlocal EnableExtensions

if "%~1"=="" (
    echo Usage: %~nx0 TARGET_EXE
    exit /b 64
)

set "TARGET_EXE=%~1"
set "LAUNCH_COMMAND=%TARGET_EXE%"
set "GAME_DIR=%~dp0"
if "%GAME_DIR:~-1%"=="\" set "GAME_DIR=%GAME_DIR:~0,-1%"

set "MISSING=0"
call :require_file "%TARGET_EXE%"

if /I "%TARGET_EXE%"=="OPENPOLE.EXE" (
    call :require_file "POLE.LIB"
    call :require_file "POLE.FNT"
    call :require_file "POLE.OVL"
    call :require_file "RESTART.BAT"
    set "LAUNCH_COMMAND=RESTART.BAT"
) else if /I "%TARGET_EXE%"=="OVLEDIT.EXE" (
    call :require_file "POLE.OVL"
)

if not "%MISSING%"=="0" goto :missing_files

set "DOSBOX_EXE="
for %%I in (
    "%GAME_DIR%\dosbox-x.exe"
    "%GAME_DIR%\dosbox.exe"
    "%GAME_DIR%\DOSBox-X\dosbox-x.exe"
    "%GAME_DIR%\DOSBox\DOSBox.exe"
    "%ProgramFiles%\DOSBox-X\dosbox-x.exe"
    "%ProgramFiles(x86)%\DOSBox-X\dosbox-x.exe"
    "%ProgramFiles%\DOSBox Staging\dosbox.exe"
    "%ProgramFiles(x86)%\DOSBox Staging\dosbox.exe"
    "%ProgramFiles%\DOSBox\DOSBox.exe"
    "%ProgramFiles(x86)%\DOSBox-0.74-3\DOSBox.exe"
    "%ProgramFiles(x86)%\DOSBox\DOSBox.exe"
) do (
    if not defined DOSBOX_EXE if exist %%~I set "DOSBOX_EXE=%%~I"
)

if not defined DOSBOX_EXE goto :no_dosbox

set "HOST_DRIVE="
for %%D in (P Q R S T U V W X Y Z) do (
    if not defined HOST_DRIVE if not exist "%%D:\" set "HOST_DRIVE=%%D:"
)

if not defined HOST_DRIVE (
    echo No free drive letter is available for SUBST.
    pause
    exit /b 65
)

subst %HOST_DRIVE% "%GAME_DIR%" >nul 2>&1
if errorlevel 1 (
    echo Failed to create a temporary drive mapping.
    echo Folder: %GAME_DIR%
    pause
    exit /b 66
)

echo Launching %TARGET_EXE%
echo DOSBox: %DOSBOX_EXE%
echo Host drive: %HOST_DRIVE%
echo.

set "MOUSE_SETTING=sdl sensitivity=1"
echo %DOSBOX_EXE% | findstr /I /C:"DOSBox Staging" >nul
if not errorlevel 1 set "MOUSE_SETTING=mouse mouse_sensitivity=1"

"%DOSBOX_EXE%" -set "%MOUSE_SETTING%" -c "mount c %HOST_DRIVE%\." -c "c:" -c "%LAUNCH_COMMAND%"
set "RC=%ERRORLEVEL%"

subst %HOST_DRIVE% /d >nul 2>&1
exit /b %RC%

:require_file
if not exist "%GAME_DIR%\%~1" (
    echo Missing file: %~1
    set /a MISSING+=1
)
exit /b 0

:missing_files
echo.
echo Put the missing files next to this BAT file and try again.
echo Required for the game: POLE.LIB, POLE.FNT, POLE.OVL
echo Required for the dictionary editor: POLE.OVL
pause
exit /b 2

:no_dosbox
echo DOSBox was not found.
echo Install DOSBox-X or DOSBox, or put dosbox-x.exe / dosbox.exe in this folder.
pause
exit /b 3
