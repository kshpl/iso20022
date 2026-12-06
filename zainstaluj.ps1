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

# 1. Najnowszy plik wheel w tym folderze
$whl = Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'cash_position-*.whl' |
       Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $whl) { throw "Nie znaleziono pliku cash_position-*.whl w $PSScriptRoot" }
Write-Host "Pakiet: $($whl.Name)"

# 2. Środowisko .venv (tworzone tylko za pierwszym razem; preferowany Python 3.13)
$py = Join-Path $PSScriptRoot '.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $py)) {
    Write-Host 'Tworzę środowisko .venv ...'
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
& $py -c "import sys; sys.exit(sys.version_info < (3, 10))"
if ($LASTEXITCODE -ne 0) { throw 'Folder .venv ma za stary Python (wymagany 3.10+). Usuń .venv, zainstaluj nowszy Python i uruchom ponownie.' }

# 3. Zależności (pierwszy raz z internetu) i sama aplikacja (zawsze na nowo)
& $py -m pip install --disable-pip-version-check "$($whl.FullName)[desktop]"
if ($LASTEXITCODE -ne 0) { throw 'pip: błąd instalacji zależności' }
& $py -m pip install --disable-pip-version-check --force-reinstall --no-deps $whl.FullName
if ($LASTEXITCODE -ne 0) { throw 'pip: błąd instalacji aplikacji' }

# 4. Skrypty uruchomieniowe obok (cashpos.bat, cashpos-konsola.bat, cashpos-www.bat, cashpos-raport.bat, cashpos.ps1)
& $py -m cash_position skrypty --bez-instalatora
if ($LASTEXITCODE -ne 0) { throw 'Nie udało się zapisać skryptów' }

Write-Host ''
Write-Host 'Gotowe. Uruchom cashpos.bat (albo cashpos-konsola.bat, gdy coś nie działa).' -ForegroundColor Green
