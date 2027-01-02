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
$cue = Join-Path $addonRoot 'Media/Achtung.ogg'
if (-not (Test-Path -LiteralPath $cue -PathType Leaf)) {
    throw 'The officer login cue is missing.'
}
$bytes = [System.IO.File]::ReadAllBytes($cue)
if ($bytes.Length -lt 64 -or [Text.Encoding]::ASCII.GetString($bytes, 0, 4) -cne 'OggS' -or
    [Text.Encoding]::ASCII.GetString($bytes, 29, 6) -cne 'vorbis') {
    throw 'Expected an Ogg Vorbis officer login cue.'
}
if (-not (Test-Path -LiteralPath (Join-Path $addonRoot 'Media/Emoji.tga') -PathType Leaf)) {
    throw 'The GuildLoom chat emoji texture is missing.'
}
if ($toc -cnotcontains '## IconTexture: Interface\AddOns\GuildLoom\Media\GuildLoom.tga' -or
    -not (Test-Path -LiteralPath (Join-Path $addonRoot 'Media/GuildLoom.tga') -PathType Leaf)) {
    throw 'The GuildLoom icon or its manifest entry is missing.'
}
if (-not (Test-Path -LiteralPath (Join-Path $addonRoot 'Bindings.xml') -PathType Leaf)) {
    throw 'The dedicated WoW keybinding file is missing.'
}
$versionLine = $toc | Where-Object { $_ -match '^## Version:\s*(\S+)\s*$' } | Select-Object -First 1
if (-not $versionLine -or $versionLine -notmatch '^## Version:\s*([A-Za-z0-9._-]+)\s*$') {
    throw 'Manifest must contain a safe version identifier.'
}
$addonVersion = $Matches[1]
$files = @('GuildLoom.toc', 'Bindings.xml', 'KeyGenerator.html', 'LICENSE', 'Media/Achtung.ogg', 'Media/Emoji.tga', 'Media/GuildLoom.tga')
$files += @('Media/Chess.tga', 'Media/Icons.tga', 'Media/Horizon.tga', 'Media/LICENSE-Lucide.txt',
            'Media/Outfit.ttf', 'Media/Outfit-SemiBold.ttf', 'Media/OFL-Outfit.txt')
foreach ($line in $toc) {
    $entry = $line.Trim()
    if ($entry -and -not $entry.StartsWith('#')) {
        if ($entry -cnotmatch '^[a-zA-Z0-9_]+\.lua$' -or $entry -in $files) {
            throw "Unexpected or duplicate manifest entry: $entry"
        }
        $files += $entry
        $entryPath = Join-Path $addonRoot $entry
        if (-not (Test-Path -LiteralPath $entryPath -PathType Leaf)) {
            throw "Manifest entry missing: $entry"
        }
    }
}
# Each bundled plugin has its own load boundary in the native AddOns list.
# Only files explicitly declared in the corresponding TOC enter the ZIP.
$files = @($files | ForEach-Object { "GuildLoom/$_" })
$children = @('BiS','Crafting','Games','Loot','Management','Polls','PvP','Reports','Rolls')
foreach ($child in $children) {
    $folder = "GuildLoom_$child"
    $manifest = "$folder/$folder.toc"
    $lines = Get-Content -LiteralPath (Join-Path $projectRoot $manifest)
    foreach ($metadata in @("## Version: $addonVersion",'## Dependencies: GuildLoom','## Group: GuildLoom','## Interface: 16001','## Category: Guild')) {
        if ($lines -cnotcontains $metadata) { throw "Missing $metadata in $manifest" }
    }
    if ($child -eq 'Reports' -and $lines -cnotcontains '## SavedVariables: GuildLoomReports') {
        throw "Missing account-wide report storage in $manifest"
    }
    $files += $manifest
    $scripts = @($lines | Where-Object { $_ -and -not $_.StartsWith('#') })
    if ($scripts.Count -eq 0) { throw "Empty plugin manifest $manifest" }
    foreach ($scriptName in $scripts) {
        $path = "$folder/$scriptName"
        if ($scriptName -cnotmatch '^[a-zA-Z0-9_]+\.lua$' -or $path -in $files) { throw "Unexpected module path $path" }
        $files += $path
    }
}
$outputRoot = if ([System.IO.Path]::IsPathRooted($OutputDirectory)) {
    [System.IO.Path]::GetFullPath($OutputDirectory)
} else {
    [System.IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory))
}
New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null
# WowUp's GitHub provider selects Forever by suffix and uses the asset
# filename as its version. Keep one distinct filename per stable release.
$archivePath = Join-Path $outputRoot "GuildLoom-$addonVersion-forever.zip"
# Include only the runtime manifest and explicitly shipped assets. Stage and
# verify the complete archive before replacing any existing build.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$temporary = Join-Path $outputRoot ([System.IO.Path]::GetRandomFileName())
try {
    $zip = [System.IO.Compression.ZipFile]::Open($temporary, 'Create')
    try {
        foreach ($file in $files) {
            $path = Join-Path $projectRoot $file
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $path, $file) | Out-Null
        }
    } finally { $zip.Dispose() }
    $zip = [System.IO.Compression.ZipFile]::OpenRead($temporary)
    try {
        if ($zip.Entries.Count -ne $files.Count) { throw 'Unexpected ZIP contents.' }
        foreach ($file in $files) {
            $stream = $zip.GetEntry($file).Open()
            try { $actual = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash }
            finally { $stream.Dispose() }
            if ($actual -ne (Get-FileHash -LiteralPath (Join-Path $projectRoot $file) -Algorithm SHA256).Hash) {
                throw "ZIP mismatch: $file"
            }
        }
    } finally { $zip.Dispose() }
    Move-Item -LiteralPath $temporary -Destination $archivePath -Force
    Write-Verbose "Verified $($files.Count) files in GuildLoom and $($children.Count) grouped plugins."
} finally {
    if (Test-Path -LiteralPath $temporary -PathType Leaf) { Remove-Item -LiteralPath $temporary }
}
Write-Output $archivePath
