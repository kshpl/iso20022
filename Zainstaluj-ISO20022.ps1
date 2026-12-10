[CmdletBinding()]
param(
    [string]$WheelPath,
    [switch]$BrowserOnly
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

if ($WheelPath) {
    $wheel = Get-Item -LiteralPath $WheelPath
    if ($wheel.PSIsContainer -or $wheel.Name -notlike 'iso_20022_manager-*.whl') {
        throw 'Wskaz plik iso_20022_manager-*.whl.'
    }
} else {
    $wheels = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'iso_20022_manager-*.whl' -File)
    if ($wheels.Count -ne 1) {
        throw 'Umiesc jeden plik iso_20022_manager-*.whl obok skryptu lub wskaz go parametrem -WheelPath.'
    }
    $wheel = $wheels[0]
}

$venvPython = $null
foreach ($name in '.venv', 'iso-manager-env') {
    $venv = Join-Path $PSScriptRoot $name
    $candidate = Join-Path $venv 'Scripts/python.exe'
    if ((Test-Path -LiteralPath (Join-Path $venv 'pyvenv.cfg') -PathType Leaf) -and
        (Test-Path -LiteralPath $candidate -PathType Leaf)) {
        $venvPython = $candidate
        break
    }
}

$checkVersion = 'import sys; sys.exit(0 if sys.version_info >= (3, 12) else 1)'
if (-not $venvPython) {
    $venv = Join-Path $PSScriptRoot '.venv'
    if (Test-Path -LiteralPath $venv) {
        throw 'Obok skryptu jest niekompletne .venv. Przenies je przed ponowna instalacja lub uruchom skrypt w katalogu z dzialajacym srodowiskiem.'
    }
    foreach ($name in 'py.exe', 'python.exe') {
        $python = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $python) {
            continue
        }
        $selector = @()
        if ($name -eq 'py.exe') {
            $selector = @('-3')
        }
        try {
            & $python.Source @selector -I -c $checkVersion *> $null
            if ($LASTEXITCODE -ne 0) {
                continue
            }
        } catch {
            continue
        }

        Write-Host "Tworzenie srodowiska: $venv"
        & $python.Source @selector -I -m venv $venv
        if ($LASTEXITCODE -ne 0) {
            throw 'Tworzenie srodowiska nie powiodlo sie.'
        }
        $venvPython = Join-Path $venv 'Scripts/python.exe'
        break
    }
    if (-not $venvPython) {
        throw 'Nie znaleziono Pythona 3.12 lub nowszego. Zainstaluj go i uruchom skrypt ponownie.'
    }
} else {
    Write-Host "Uzywam srodowiska: $venv"
}

$checkVenv = 'import sys; sys.exit(0 if sys.version_info >= (3, 12) and sys.prefix != sys.base_prefix else 1)'
& $venvPython -I -c $checkVenv
if ($LASTEXITCODE -ne 0) {
    throw 'Srodowisko wymaga sprawnego Pythona 3.12 lub nowszego.'
}

& $venvPython -I -c "from importlib.util import find_spec; import sys; sys.exit(find_spec('iso_20022_manager') is None)"
$reinstall = $LASTEXITCODE -eq 0
$target = $wheel.FullName
if (-not $BrowserOnly) {
    $target += '[desktop]'
}
& $venvPython -I -m pip --require-virtualenv install --no-input $target
if ($LASTEXITCODE -ne 0) {
    throw 'Instalacja wheelu lub jego zaleznosci nie powiodla sie. Sprawdz komunikat pip powyzej.'
}
if ($reinstall) {
    # Kolejne buildy moga miec ten sam numer wersji.
    & $venvPython -I -m pip --require-virtualenv install --no-input --force-reinstall --no-deps $wheel.FullName
    if ($LASTEXITCODE -ne 0) {
        throw 'Ponowna instalacja wheelu nie powiodla sie. Sprawdz komunikat pip powyzej.'
    }
}

foreach ($name in 'Uruchom-ISO20022.bat', 'Zbuduj-ISO20022.bat') {
    $scriptPath = Join-Path $PSScriptRoot $name
    & $venvPython -I -c "from importlib.resources import files; from pathlib import Path; import sys; Path(sys.argv[1]).write_bytes(files('iso_20022_manager').joinpath('resources/windows', sys.argv[2]).read_bytes())" $scriptPath $name
    if ($LASTEXITCODE -ne 0) {
        throw "Nie udalo sie zapisac skryptu BAT z wheelu: $name"
    }
}

Write-Host "Zainstalowano ISO 20022 Manager. Skrypty BAT: $PSScriptRoot"
if ($BrowserOnly) {
    Write-Host 'Uruchom: .\Uruchom-ISO20022.bat --browser'
} else {
    Write-Host 'Uruchom: .\Uruchom-ISO20022.bat'
}
Write-Host 'Opcjonalna budowa pojedynczego EXE: .\Zbuduj-ISO20022.bat'
