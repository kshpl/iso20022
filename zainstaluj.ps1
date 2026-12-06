# Cash Position – instalacja i aktualizacja (Windows PowerShell 5.1 lub PowerShell 7).
# Połóż ten plik obok cash_position-*.whl (np. w C:\CashPosition) i uruchom w PowerShell:
#     cd C:\CashPosition
#     .\zainstaluj.ps1
# Proxy: przed uruchomieniem  $env:PIP_PROXY = 'http://adres:port'
# Jeśli zasady firmy blokują skrypty .ps1, użyj zainstaluj.bat.

# 'Continue': ostrzeżenia pip na stderr nie przerywają instalacji (w ISE/VS Code PowerShell 5.1 traktuje je
# jak błędy); o błędach decyduje kod wyjścia ($LASTEXITCODE) sprawdzany po każdym kroku.
$ErrorActionPreference = 'Continue'
Set-Location -LiteralPath $PSScriptRoot

function Ask([string]$question) {
    do { $a = (Read-Host "$question [T/N]").Trim().ToUpper() } until ($a -in 'T', 'N', 'Y')
    return $a -ne 'N'
}

# 1. Najnowszy plik wheel w tym folderze
$whl = Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'cash_position-*.whl' |
       Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $whl) { throw "Nie znaleziono pliku cash_position-*.whl w $PSScriptRoot" }
Write-Host "Pakiet: $($whl.Name)"

# 2. Środowisko Python: najpierw pytamy o istniejące (aktywne, ten folder, podfoldery), nowe tylko za zgodą
$candidates = @()
if ($env:VIRTUAL_ENV) { $candidates += $env:VIRTUAL_ENV }
if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'pyvenv.cfg')) { $candidates += $PSScriptRoot }
foreach ($n in '.venv', 'venv', 'env') { $candidates += (Join-Path $PSScriptRoot $n) }
Get-ChildItem -LiteralPath $PSScriptRoot -Directory -Force -ErrorAction SilentlyContinue |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'pyvenv.cfg') } |
    ForEach-Object { $candidates += $_.FullName }

$py = $null
$seen = @{}
foreach ($c in $candidates) {
    $exe = Join-Path $c 'Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $exe)) { continue }
    $key = (Resolve-Path -LiteralPath $c).Path.TrimEnd('\').ToLower()
    if ($seen.ContainsKey($key)) { continue }
    $seen[$key] = $true
    Write-Host ''
    Write-Host "Znaleziono środowisko Python: $c"
    if (Ask 'Zainstalować Cash Position w tym środowisku?') { $py = $exe; break }
}

if (-not $py) {
    Write-Host ''
    if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'pyvenv.cfg')) {
        Write-Host 'UWAGA: ten folder sam jest środowiskiem Python – nowe .venv powstanie w jego środku.' -ForegroundColor Yellow
    }
    $venv = Join-Path $PSScriptRoot '.venv'
    if (Test-Path -LiteralPath $venv) {
        throw 'Folder .venv już istnieje, ale nie został wybrany (albo jest uszkodzony). Usuń go ręcznie, jeśli ma powstać od nowa.'
    }
    if (-not (Ask 'Utworzyć nowe środowisko .venv w tym folderze?')) {
        Write-Host 'Przerwano – nic nie zostało zainstalowane.'
        return
    }
    Write-Host 'Tworzę środowisko .venv ...'
    $py = Join-Path $venv 'Scripts\python.exe'
    if (Get-Command py -ErrorAction SilentlyContinue) {
        foreach ($v in '3.13', '3.12', '3.11', '3.10', '3.14', '3') {
            if (Test-Path -LiteralPath $py) { break }
            & py "-$v" -m venv .venv 2>$null
        }
    }
    if (-not (Test-Path -LiteralPath $py) -and (Get-Command python -ErrorAction SilentlyContinue)) {
        & python -m venv .venv
    }
    if (-not (Test-Path -LiteralPath $py)) { throw 'Nie udało się utworzyć .venv – zainstaluj Python 3.10–3.13 (python.org).' }
}
Write-Host "Środowisko: $py"
& $py -c "import sys; sys.exit(sys.version_info < (3, 10))"
if ($LASTEXITCODE -ne 0) { throw 'To środowisko ma za stary Python (wymagany 3.10+). Wybierz inne albo utwórz nowe .venv.' }

# 3. Zależności (pierwszy raz z internetu) i sama aplikacja (zawsze na nowo)
& $py -m pip install --disable-pip-version-check "$($whl.FullName)[desktop]"
if ($LASTEXITCODE -ne 0) { throw 'pip: błąd instalacji zależności' }
& $py -m pip install --disable-pip-version-check --force-reinstall --no-deps $whl.FullName
if ($LASTEXITCODE -ne 0) { throw 'pip: błąd instalacji aplikacji' }

# 4. Skrypty uruchomieniowe w tym folderze (cashpos.bat, cashpos-konsola.bat, cashpos-www.bat, cashpos-raport.bat, cashpos.ps1)
& $py -m cash_position skrypty --bez-instalatora --folder $PSScriptRoot
if ($LASTEXITCODE -ne 0) { throw 'Nie udało się zapisać skryptów' }

Write-Host ''
Write-Host 'Gotowe. Uruchom cashpos.bat (albo cashpos-konsola.bat, gdy coś nie działa).' -ForegroundColor Green
