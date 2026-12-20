param(
    [string]$Godot = "godot",
    [string]$Address = "127.0.0.1",
    [ValidateRange(1024,65535)][int]$Port = 32271
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.server-build'))) {
    throw "Run this launcher in the generated server directory."
}
& $Godot --headless --path $PSScriptRoot --import
if ($LASTEXITCODE -ne 0) {throw "Server import failed"}
& $Godot --headless --path $PSScriptRoot -- --world-server="${Address}:$Port"
exit $LASTEXITCODE
