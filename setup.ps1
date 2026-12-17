param(
    [string]$VenvDir = (Join-Path $PSScriptRoot '.venv'),
    [switch]$NoActivate
)

if ($MyInvocation.InvocationName -ne '.') {
    throw "Dot-source setup from the platform root: . .\setup.ps1"
}

$ErrorActionPreference = "Stop"
Push-Location $PSScriptRoot
try {
    $changes = git status --porcelain --untracked-files=all --ignore-submodules=all
    if ($LASTEXITCODE -ne 0) {
        throw "Checking for local changes failed with exit code $LASTEXITCODE"
    }

    if (-not $changes) {
        $changes = git submodule foreach --quiet --recursive 'git status --porcelain --untracked-files=all --ignore-submodules=all'
        if ($LASTEXITCODE -ne 0) {
            throw "Checking submodule working trees for local changes failed with exit code $LASTEXITCODE"
        }
    }

    if ($changes) {
        Write-Warning "Local changes detected; skipping submodule updates."
        $submodules = git submodule status --recursive
        if ($LASTEXITCODE -ne 0) {
            throw "Checking submodule status failed with exit code $LASTEXITCODE"
        }
        if (@($submodules | Where-Object { $_ -match '^-' }).Count -gt 0) {
            throw "A required submodule is not initialised. Initialise it after addressing local changes."
        }
    }
    else {
        git submodule update --init --recursive --remote
        if ($LASTEXITCODE -ne 0) {
            throw "git submodule update failed with exit code $LASTEXITCODE"
        }
    }

    $devSetup = Join-Path (Join-Path (Join-Path $PSScriptRoot 'LondonDataServices.DataPlatformTooling') 'scripts') 'setup-dev-env.ps1'
    if (-not (Test-Path -LiteralPath $devSetup -PathType Leaf)) {
        throw "Platform tooling is missing: $devSetup"
    }
    . $devSetup -VenvDir $VenvDir
}
finally {
    Pop-Location
}

if (-not $NoActivate) {
    $binName = if ([System.IO.Path]::DirectorySeparatorChar -eq '\') { 'Scripts' } else { 'bin' }
    . (Join-Path (Join-Path $VenvDir $binName) 'Activate.ps1')
    Write-Host "Virtual environment is active in this shell." -ForegroundColor Green
}
