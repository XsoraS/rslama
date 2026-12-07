# Installs a matching stable rslama and llama.rs release for Windows x64.
[CmdletBinding()]
param(
    [string]$PackageDirectory,
    [switch]$SkipPathUpdate
)
$ErrorActionPreference = 'Stop'
$arch = $env:PROCESSOR_ARCHITEW6432
if (!$arch) { $arch = $env:PROCESSOR_ARCHITECTURE }
if ($arch -ne 'AMD64') { throw "No Windows release for architecture $arch." }
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem
$api = 'https://api.github.com/repos/XsoraS'
$headers = @{ Accept = 'application/vnd.github+json'; 'User-Agent' = 'rslama-installer' }
$token = $env:GH_TOKEN
if (!$token) { $token = $env:GITHUB_TOKEN }
if ($token) { $headers.Authorization = "Bearer $token" }
$versionPattern = '(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)'

function Get-Packages($repo, $product) {
    $packages = @{}
    $requestHeaders = $headers.Clone()
    if ($PackageDirectory) {
        foreach ($file in (Get-ChildItem -LiteralPath $PackageDirectory -File)) {
            if ($file.Name -cmatch "^$product-v(?<version>$versionPattern)-win64\.zip$") {
                $packages[$Matches.version] = @{ Path = $file.FullName }
            }
        }
        return $packages
    }
    for ($page = 1; ; $page++) {
        $url = "$api/$repo/releases?per_page=100&page=$page"
        try { $items = Invoke-RestMethod -Uri $url -Headers $requestHeaders -TimeoutSec 30 }
        catch {
            $status = $_.Exception.Response.StatusCode
            if ($requestHeaders.Authorization -or ([int]$status -notin 401,404) -or !(Get-Command git -ErrorAction SilentlyContinue)) { throw }
            $entry = "url=https://github.com/XsoraS/$repo.git`n`n" | git -c credential.interactive=false credential fill 2>$null
            $line = $entry | Where-Object { $_ -like 'password=*' } | Select-Object -First 1
            if (!$line) { throw "Sign in to Git for XsoraS/$repo or set GH_TOKEN with read access." }
            $requestHeaders.Authorization = 'Bearer ' + $line.Substring(9)
            $items = Invoke-RestMethod -Uri $url -Headers $requestHeaders -TimeoutSec 30
        }
        foreach ($release in $items) {
            if ($release.draft -or $release.prerelease -or $release.tag_name -cnotmatch "^v?(?<version>$versionPattern)$") { continue }
            $version = $Matches.version
            foreach ($name in "$product-v$version-win64.zip","$product-win64.zip") {
                $asset = $release.assets | Where-Object { $_.name -ceq $name -and $_.state -eq 'uploaded' -and $_.size -gt 0 } | Select-Object -First 1
                if ($asset) {
                    $packages[$version] = @{ Url = "$api/$repo/releases/assets/$([long]$asset.id)"; Digest = $asset.digest; Size = [long]$asset.size; Headers = $requestHeaders }
                    break
                }
            }
        }
        if ($items.Count -lt 100) { return $packages }
    }
}

function Get-Sha256($path) {
    $stream = [IO.File]::OpenRead($path)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '') }
    finally { $stream.Dispose(); $sha.Dispose() }
}

function Get-Archive($package, $destination) {
    if ($package.Path) { return $package.Path }
    $downloadHeaders = $package.Headers.Clone()
    $downloadHeaders.Accept = 'application/octet-stream'
    Invoke-WebRequest -UseBasicParsing -Uri $package.Url -Headers $downloadHeaders -OutFile $destination -TimeoutSec 180
    if ((Get-Item -LiteralPath $destination).Length -ne $package.Size) { throw "Incomplete download: $destination" }
    if ($package.Digest -and "sha256:$(Get-Sha256 $destination)" -ne $package.Digest) {
        throw "Release checksum mismatch: $destination"
    }
    return $destination
}

function Copy-Member($zip, $name, [switch]$Optional) {
    $members = @($zip.Entries | Where-Object { $_.FullName -ceq $name -or $_.FullName -ceq "./$name" })
    if ($Optional -and !$members.Count) { return }
    if ($members.Count -ne 1 -or $members[0].Length -le 0) { throw "Missing, empty or duplicate archive member: $name" }
    [IO.Compression.ZipFileExtensions]::ExtractToFile($members[0], (Join-Path $stage $name))
}

function New-PngIcon($pngPath, $dest) {
    $bytes = [IO.File]::ReadAllBytes($pngPath)
    $writer = New-Object IO.BinaryWriter ([IO.File]::Create($dest))
    try {
        foreach ($word in 0,1,1) { $writer.Write([uint16]$word) }
        $writer.Write([uint32]0)
        $writer.Write([uint16]1)
        $writer.Write([uint16]32)
        $writer.Write([uint32]$bytes.Length)
        $writer.Write([uint32]22)
        $writer.Write($bytes)
    } finally { $writer.Dispose() }
}

$root = Join-Path $env:LOCALAPPDATA 'rslama'
$bin = Join-Path $root 'bin'
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
$stage = Join-Path $tempRoot ("rslama-install-" + [Guid]::NewGuid().ToString('N'))
$null = [IO.Directory]::CreateDirectory($stage)
$lock = $null
$committed = New-Object 'System.Collections.Generic.List[object]'
try {
    $client = Get-Packages 'rslama' 'rslama'
    $engine = Get-Packages 'llama.rs' 'llama-rs'
    $version = $client.Keys | Where-Object { $engine.ContainsKey($_) } | Sort-Object { [version]$_ } -Descending | Select-Object -First 1
    if (!$version) { throw 'No shared stable version has both Windows x64 packages. Check the published assets in XsoraS/rslama and XsoraS/llama.rs, or supply a matching local pair with -PackageDirectory.' }
    $source = 'GitHub Releases'
    if ($PackageDirectory) { $source = (Resolve-Path -LiteralPath $PackageDirectory).Path }
    Write-Host "Installing rslama and llama-rs v$version from $source"
    $clientZip = Get-Archive $client[$version] (Join-Path $stage 'client.zip')
    $engineZip = Get-Archive $engine[$version] (Join-Path $stage 'engine.zip')
    $zip = [IO.Compression.ZipFile]::OpenRead($clientZip)
    try {
        Copy-Member $zip 'rslama.exe'
        Copy-Member $zip 'rslama-app.exe'
        Copy-Member $zip 'rslama_v3.ico' -Optional
        Copy-Member $zip 'rslama-logo.png' -Optional
    } finally { $zip.Dispose() }
    $zip = [IO.Compression.ZipFile]::OpenRead($engineZip)
    try { Copy-Member $zip 'llama-rs.exe' } finally { $zip.Dispose() }

    $null = [IO.Directory]::CreateDirectory($bin)
    $lock = [IO.File]::Open((Join-Path $root '.install.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    $files = [ordered]@{}
    foreach ($name in 'llama-rs.exe','rslama.exe','rslama-app.exe') { $files[$name] = Join-Path $bin $name }
    $icon = 'rslama_v3.ico'
    if (!(Test-Path -LiteralPath (Join-Path $stage $icon)) -and (Test-Path -LiteralPath (Join-Path $stage 'rslama-logo.png'))) {
        $icon = 'rslama.ico'
        New-PngIcon (Join-Path $stage 'rslama-logo.png') (Join-Path $stage $icon)
    }
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut((Join-Path $stage 'rslama.lnk'))
    $shortcut.TargetPath = $files['rslama-app.exe']
    $shortcut.WorkingDirectory = $env:USERPROFILE
    $shortcut.Description = 'rslama - Native Rust Local AI App'
    if (Test-Path -LiteralPath (Join-Path $stage $icon)) {
        $files[$icon] = Join-Path $root $icon
        $shortcut.IconLocation = "$($files[$icon]),0"
    }
    $shortcut.Save()
    $programs = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
    $null = [IO.Directory]::CreateDirectory($programs)
    $files['rslama.lnk'] = Join-Path $programs 'rslama.lnk'

    foreach ($name in $files.Keys) {
        $dest = $files[$name]
        $src = Join-Path $stage $name
        $exists = [IO.File]::Exists($dest)
        if ($exists -and (Get-Sha256 $src) -eq (Get-Sha256 $dest)) { continue }
        $sibling = "$dest.$([Guid]::NewGuid().ToString('N'))"
        $backup = $null
        try {
            [IO.File]::Copy($src, $sibling)
            if ($exists) {
                $backup = "$sibling.bak"
                [IO.File]::Replace($sibling, $dest, $backup)
            } else { [IO.File]::Move($sibling, $dest) }
            $committed.Add(@{ Dest = $dest; Backup = $backup })
        } finally { if ([IO.File]::Exists($sibling)) { [IO.File]::Delete($sibling) } }
    }
    if (!$SkipPathUpdate) {
        $oldPath = [Environment]::GetEnvironmentVariable('Path','User')
        $rest = @($oldPath -split ';' | Where-Object { $_ -and $_.Trim().TrimEnd('\') -ine $bin })
        $newPath = (@($bin) + $rest) -join ';'
        if ($oldPath -cne $newPath) { [Environment]::SetEnvironmentVariable('Path', $newPath, 'User') }
    }
} catch {
    for ($i = $committed.Count - 1; $i -ge 0; $i--) {
        $entry = $committed[$i]
        if ($entry.Backup) { [IO.File]::Copy($entry.Backup, $entry.Dest, $true); [IO.File]::Delete($entry.Backup) }
        else { [IO.File]::Delete($entry.Dest) }
    }
    throw
} finally {
    if ($lock) { $lock.Dispose() }
    if ([IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($stage)) -eq $tempRoot) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
foreach ($entry in $committed) { if ($entry.Backup) { [IO.File]::Delete($entry.Backup) } }
Write-Host "Installed v$version in $bin. Open rslama from the Start menu."
