$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'workers\task.ps1'), [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw $errors[0] }
foreach ($name in @('Find-GeometryDash','Install-GeometryDash','Test-Geode','Install-Geode')) {
    $definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $true)
    . ([scriptblock]::Create($definition.Extent.Text))
}
$fixture = Join-Path $root ('tmp\gaming-' + [Guid]::NewGuid().ToString('N'))
$steam = Join-Path $fixture 'Steam'
$library = Join-Path $fixture 'Other Library'
$game = Join-Path $library 'steamapps\common\Geometry Dash'
$manifest = Join-Path $library 'steamapps\appmanifest_322170.acf'
function Get-SteamRoots { return $steam }
function Get-Process($Name, $ErrorAction) { if ($running) { return $true } }
function Start-Sleep($Seconds) { Set-Content -LiteralPath $manifest -Value '"StateFlags" "4" "installdir" "Geometry Dash"' }
function Start-Process($FilePath, [switch]$Wait, [switch]$PassThru) {
    $script:launched += $FilePath
    if ($Wait -and $PassThru) { return [pscustomobject]@{ExitCode=0} }
}
function Get-VerifiedInstaller($Url, $Name, $Sha256) {
    if ($Url -notlike 'https://github.com/geode-sdk/geode/releases/download/*/*-win.exe' -or $Sha256 -notmatch '^[a-f0-9]{64}$') { throw 'Unexpected Geode source.' }
    return (New-Item -Path (Join-Path $fixture $Name) -ItemType File).FullName
}
$script:launched = @()
try {
    New-Item -ItemType Directory -Path (Join-Path $steam 'steamapps'), $game -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $steam 'steamapps\libraryfolders.vdf') -Value ('"path" "' + $library.Replace('\','\\') + '"')
    Set-Content -LiteralPath $manifest -Value '"StateFlags" "2" "installdir" "Geometry Dash"'
    New-Item -Path (Join-Path $game 'GeometryDash.exe') -ItemType File | Out-Null
    if (Find-GeometryDash) { throw 'Incomplete Steam download was treated as installed.' }
    try { Install-Geode; throw 'Missing prerequisite was ignored.' } catch { if ($_.Exception.Message -notlike 'Finish installing*') { throw } }
    Install-GeometryDash
    if ($launched.Count -ne 1 -or $launched[0] -ne 'steam://install/322170' -or (Find-GeometryDash) -ne $game) { throw 'Steam installation or library detection failed.' }
    $running = $true
    try { Install-Geode; throw 'Running game was ignored.' } catch { if ($_.Exception.Message -notlike 'Close Geometry Dash*') { throw } }
    $running = $false
    Install-Geode
    if ($launched.Count -ne 2 -or $launched[1] -notlike '*geode-installer-*-win.exe') { throw 'Unexpected installer launch.' }
    New-Item -Path (Join-Path $game 'Geode.dll') -ItemType File | Out-Null
    if (Test-Geode) { throw 'Partial Geode installation passed.' }
    New-Item -Path (Join-Path $game 'XInput1_4.dll') -ItemType File | Out-Null
    if (!(Test-Geode)) { throw 'Installed Geode was not detected.' }
    Remove-Item -LiteralPath (Join-Path $game 'GeometryDash.exe')
    if (Test-Geode) { throw 'Stale Geode files passed without the game.' }
    Write-Output 'Geometry Dash and Geode fixtures passed. No applications were launched.'
} finally {
    Remove-Item -LiteralPath $fixture -Recurse -Force
}
