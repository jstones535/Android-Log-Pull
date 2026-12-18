@echo off
setlocal EnableExtensions EnableDelayedExpansion
title ADB Log Puller

echo ==========================================
echo             ADB Log Puller
echo ==========================================
echo.

rem ---------------------------------------------------------------
rem  Find adb
rem ---------------------------------------------------------------
set "ADB="
where adb >nul 2>nul
if not errorlevel 1 set "ADB=adb"
if not defined ADB if defined ANDROID_HOME if exist "%ANDROID_HOME%\platform-tools\adb.exe" set "ADB=%ANDROID_HOME%\platform-tools\adb.exe"
if not defined ADB if defined ANDROID_SDK_ROOT if exist "%ANDROID_SDK_ROOT%\platform-tools\adb.exe" set "ADB=%ANDROID_SDK_ROOT%\platform-tools\adb.exe"
if not defined ADB if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
if not defined ADB (
    echo ERROR: adb was not found on this computer.
    echo Install Android SDK Platform-Tools, or add adb.exe to PATH.
    echo.
    pause
    exit /b 1
)

rem ---------------------------------------------------------------
rem  Check connected devices with "adb devices"
rem ---------------------------------------------------------------
echo Checking connected devices...
echo.
"%ADB%" devices
echo.

set "DEVCOUNT=0"
set "BADSTATE="
for /f "tokens=1,2" %%A in ('""%ADB%" devices"') do (
    if "%%B"=="device" (
        set /a DEVCOUNT+=1
        set "SERIAL!DEVCOUNT!=%%A"
    ) else if "%%B"=="unauthorized" (
        set "BADSTATE=%%A - unauthorized. Accept the USB debugging prompt on the phone."
    ) else if "%%B"=="offline" (
        set "BADSTATE=%%A - offline. Reconnect the USB cable."
    ) else if "%%B"=="recovery" (
        set "BADSTATE=%%A - recovery mode."
    ) else if "%%B"=="sideload" (
        set "BADSTATE=%%A - sideload mode."
    ) else if "%%B"=="bootloader" (
        set "BADSTATE=%%A - bootloader mode."
    ) else if "%%B"=="no" (
        set "BADSTATE=%%A - no permissions."
    )
)

if !DEVCOUNT! EQU 0 (
    if defined BADSTATE (
        echo Device found, but it is not ready:
        echo   !BADSTATE!
        echo Fix the problem above, then run this file again.
    ) else (
        echo No Android device found.
        echo Connect a phone with USB debugging turned on, then run this file again.
    )
    echo.
    pause
    exit /b 1
)

rem ---------------------------------------------------------------
rem  Choose the device (ask only when more than one is connected)
rem ---------------------------------------------------------------
if !DEVCOUNT! EQU 1 set "TARGET=!SERIAL1!"
if !DEVCOUNT! EQU 1 goto :device_ready

:pick
echo More than one device is connected. Choose one:
for /l %%i in (1,1,!DEVCOUNT!) do echo   !SERIAL%%i!
echo.
:pick_loop
set "TARGET="
set /p "TARGET=Type the serial number of the device to use: "
if not defined TARGET goto :pick_loop
set "FOUND="
for /l %%i in (1,1,!DEVCOUNT!) do if /i "!TARGET!"=="!SERIAL%%i!" set "FOUND=1"
if not defined FOUND (
    echo That serial number is not in the list. Try again.
    goto :pick_loop
)

:device_ready

rem ---------------------------------------------------------------
rem  Find the Documents folder and create "ADB Logs" inside it
rem ---------------------------------------------------------------
set "DOCS="
for /f "usebackq delims=" %%D in (`powershell -NoProfile -Command "[Environment]::GetFolderPath('MyDocuments')"`) do set "DOCS=%%D"
if not defined DOCS set "DOCS=%USERPROFILE%\Documents"
set "LOGDIR=%DOCS%\ADB Logs"
if not exist "%LOGDIR%" mkdir "%LOGDIR%" >nul 2>nul
if not exist "%LOGDIR%" (
    echo ERROR: Cannot create the folder:
    echo   "%LOGDIR%"
    echo.
    pause
    exit /b 1
)

rem ---------------------------------------------------------------
rem  Ask for a file name
rem ---------------------------------------------------------------
:ask_name
echo Logs are saved in:
echo   %LOGDIR%
echo.
set "NAME="
set /p "NAME=Enter a file name for the log: "
if not defined NAME (
    echo Please type a name.
    echo.
    goto :ask_name
)
if /i "!NAME:~-4!"==".txt" set "NAME=!NAME:~0,-4!"
if not defined NAME (
    echo Please type a name.
    echo.
    goto :ask_name
)
set "BAD="
set "T=!NAME:"=!"
if not "!T!"=="!NAME!" set "BAD=1"
set NAME| findstr /r "[<>:/\\|?*]" >nul
if not errorlevel 1 set "BAD=1"
if not defined BAD goto :name_ok
echo A file name cannot contain these characters: ^< ^> : / \ ^| ? * ^"
echo.
goto :ask_name
:name_ok
if exist "%LOGDIR%\!NAME!.txt" (
    echo "!NAME!.txt" already exists. Type a different name.
    echo.
    goto :ask_name
)
set "OUTFILE=%LOGDIR%\!NAME!.txt"

rem ---------------------------------------------------------------
rem  Get the log: adb logcat -b all -d > FILENAME.txt
rem ---------------------------------------------------------------
echo.
echo Getting the log from device !TARGET! ...
"%ADB%" -s "!TARGET!" logcat -b all -d > "!OUTFILE!"
if errorlevel 1 (
    echo.
    echo ERROR: Could not get the log from the device.
    del "!OUTFILE!" >nul 2>nul
    echo Check that the phone is still connected and unlocked.
    echo.
    pause
    exit /b 1
)
if not exist "!OUTFILE!" (
    echo.
    echo ERROR: Could not save the log file.
    echo.
    pause
    exit /b 1
)

echo.
echo Log saved to:
echo   !OUTFILE!
echo.
echo Press any key to close this window.
pause >nul
exit /b 0
