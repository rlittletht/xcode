@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0xcode.ps1" %*

rem @echo off
rem setlocal enabledelayedexpansion
rem mkdir .\xcode
rem mkdir .\done

rem set FNAME=%*
rem if "%2"=="" set "FNAME=%~1"
 
rem powershell d:\dev\bin\xcode.ps1 -InputFile \"%FNAME%\"
rem set "OUTNAME=!FNAME:~0,-4!.mp4"

rem echo FNAME=%FNAME%
rem echo OUT=%OUTNAME%
rem ffmpeg -i "%FNAME%" -vcodec libx265 -b:v 922k -maxrate 10M -bufsize 10M -err_detect ignore_err ".\xcode\%OUTNAME%"
rem if %ERRORLEVEL%==0 move "%FNAME%" .\done
