@echo off
rem Builds the game into dist\ using Git Bash. Usage: build.bat [windows] [linux] [android]
cd /d "%~dp0"
set "SH="
for /f "delims=" %%i in ('where git 2^>nul') do if not defined SH if exist "%%~dpi..\bin\bash.exe" set "SH=%%~dpi..\bin\bash.exe"
if not defined SH if exist "%ProgramFiles%\Git\bin\bash.exe" set "SH=%ProgramFiles%\Git\bin\bash.exe"
if not defined SH (echo Git for Windows is required: https://git-scm.com & pause & exit /b 1)
"%SH%" build.sh %*
set "ERR=%ERRORLEVEL%"
pause
exit /b %ERR%
