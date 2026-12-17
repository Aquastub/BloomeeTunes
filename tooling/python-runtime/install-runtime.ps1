param(
    [string]$Destination = "build/python"
)

$ErrorActionPreference = "Stop"
if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    throw "uv is required. Install it from https://docs.astral.sh/uv/"
}

New-Item -ItemType Directory -Force -Path $Destination | Out-Null
uv python install 3.11 --install-dir $Destination
if ($LASTEXITCODE -ne 0) {
    throw "uv failed to install CPython 3.11"
}
Write-Host "CPython 3.11 installed under: $Destination"
