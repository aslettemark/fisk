[CmdletBinding()]
param(
    [ValidateRange(1, [int]::MaxValue)]
    [int]$Depth = 7,

    [ValidateNotNullOrEmpty()]
    [string]$Output = 'flamegraph.svg'
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

if (-not (Get-Command cargo -CommandType Application -ErrorAction SilentlyContinue)) {
    throw 'Cargo is not on PATH. Install Rust with rustup and add %USERPROFILE%\.cargo\bin to PATH.'
}

if (-not (Get-Command cargo-flamegraph -CommandType Application -ErrorAction SilentlyContinue)) {
    throw 'cargo-flamegraph is not installed. Run: cargo install flamegraph --locked'
}

$identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
$principal = [System.Security.Principal.WindowsPrincipal]::new($identity)
if (-not $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Windows ETW profiling requires Administrator privileges. Open PowerShell with Run as administrator and rerun this script.'
}

# Blondie stops an existing NT Kernel Logger session before recording.
$sessionStatus = & logman.exe query 'NT Kernel Logger' -ets 2>&1
$sessionExitCode = $LASTEXITCODE
if ($sessionExitCode -eq 0) {
    throw 'The NT Kernel Logger ETW session is already active. Finish the other profiling session before running this script.'
}
if ($sessionExitCode -ne -2144337918) { # 0x80300002: data collector set not found.
    throw "Unable to check the NT Kernel Logger session (exit code $sessionExitCode): $($sessionStatus -join [Environment]::NewLine)"
}

Push-Location $PSScriptRoot
try {
    & cargo flamegraph --bin fisk --output $Output -- bench -d $Depth
    if ($LASTEXITCODE -ne 0) {
        throw "cargo flamegraph failed with exit code $LASTEXITCODE."
    }

    Write-Host "Flamegraph written to $((Resolve-Path -LiteralPath $Output).Path). Open it in a browser."
}
finally {
    Pop-Location
}
