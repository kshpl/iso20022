@echo off
setlocal DisableDelayedExpansion

set "ISO20022_PYTHON="
if defined VIRTUAL_ENV if exist "%VIRTUAL_ENV%\pyvenv.cfg" if exist "%VIRTUAL_ENV%\Scripts\python.exe" set "ISO20022_PYTHON=%VIRTUAL_ENV%\Scripts\python.exe"
if not defined ISO20022_PYTHON if exist "%~dp0.venv\pyvenv.cfg" if exist "%~dp0.venv\Scripts\python.exe" set "ISO20022_PYTHON=%~dp0.venv\Scripts\python.exe"
if not defined ISO20022_PYTHON if exist "%~dp0iso-manager-env\pyvenv.cfg" if exist "%~dp0iso-manager-env\Scripts\python.exe" set "ISO20022_PYTHON=%~dp0iso-manager-env\Scripts\python.exe"
if not defined ISO20022_PYTHON (
    echo Uruchom Zainstaluj-ISO20022.ps1 lub aktywuj venv z zainstalowana aplikacja.
    goto failed
)

"%ISO20022_PYTHON%" -I -m iso_20022_manager._build_exe --help >nul 2>&1
if errorlevel 1 (
    echo Zainstaluj aktualny wheel ISO 20022 w wybranym srodowisku.
    goto failed
)

"%ISO20022_PYTHON%" -I -m pip --disable-pip-version-check --require-virtualenv install --no-input "iso-20022-manager[exe]"
if errorlevel 1 goto failed

"%ISO20022_PYTHON%" -I -m iso_20022_manager._build_exe "%~dp0exe"
if errorlevel 1 goto failed
exit /b 0

:failed
echo Nie utworzono nowego pliku ISO20022.exe.
pause
exit /b 1
