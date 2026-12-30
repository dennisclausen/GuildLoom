[CmdletBinding()]
param(
    [string]$OutputDirectory = 'dist'
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$addonRoot = Join-Path $projectRoot 'GuildLoom'
$tocPath = Join-Path $addonRoot 'GuildLoom.toc'
if (-not (Test-Path -LiteralPath $tocPath -PathType Leaf)) {
    throw "Addon manifest missing: $tocPath"
}
$toc = Get-Content -LiteralPath $tocPath
$versionLine = $toc | Where-Object { $_ -match '^## Version:\s*(\S+)\s*$' } | Select-Object -First 1
if (-not $versionLine -or $versionLine -notmatch '^## Version:\s*([A-Za-z0-9._-]+)\s*$') {
    throw 'Manifest must contain a safe version identifier.'
}
$addonVersion = $Matches[1]
foreach ($line in $toc) {
    $entry = $line.Trim()
    if ($entry -and -not $entry.StartsWith('#')) {
        $entryPath = Join-Path $addonRoot $entry
        if (-not (Test-Path -LiteralPath $entryPath -PathType Leaf)) {
            throw "Manifest entry missing: $entry"
        }
    }
}
$outputRoot = if ([System.IO.Path]::IsPathRooted($OutputDirectory)) {
    [System.IO.Path]::GetFullPath($OutputDirectory)
} else {
    [System.IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory))
}
New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null
$archivePath = Join-Path $outputRoot "GuildLoom-$addonVersion.zip"
Compress-Archive -LiteralPath $addonRoot -DestinationPath $archivePath -Force
Write-Output $archivePath
