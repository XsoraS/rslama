# rslama Windows Installer Wizard (https://github.com/XsoraS/rslama)
# Installs rslama + rslama-app, adds to User PATH, and registers Windows Start Menu app shortcut.
$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host "  ==========================================" -ForegroundColor DarkYellow
Write-Host "    rslama Installer (Windows x64)" -ForegroundColor Yellow
Write-Host "    https://github.com/XsoraS/rslama" -ForegroundColor DarkGray
Write-Host "  ==========================================" -ForegroundColor DarkYellow
Write-Host ""

$installDir = Join-Path $env:LOCALAPPDATA "rslama\bin"
New-Item -ItemType Directory -Force -Path $installDir | Out-Null

$zipUrl = "https://github.com/XsoraS/rslama/releases/latest/download/rslama-win64.zip"
$tmpZip = Join-Path $env:TEMP "rslama-win64.zip"
$tmpDir = Join-Path $env:TEMP "rslama-extract"

Write-Host "[1/4] Downloading latest rslama release..." -ForegroundColor Cyan
Invoke-WebRequest -Uri $zipUrl -OutFile $tmpZip -UseBasicParsing

Write-Host "[2/4] Extracting binaries to $installDir ..." -ForegroundColor Cyan
if (Test-Path $tmpDir) { Remove-Item -Recurse -Force $tmpDir }
Expand-Archive -Force -Path $tmpZip -DestinationPath $tmpDir
Get-ChildItem -Path $tmpDir -Filter "*.exe" | ForEach-Object {
    Copy-Item -Force $_.FullName (Join-Path $installDir $_.Name)
}

# Generate Windows .ico from bundled rslama-logo.png
$pngPath = Join-Path $tmpDir "rslama-logo.png"
$icoPath = Join-Path $env:LOCALAPPDATA "rslama\rslama.ico"
if (Test-Path $pngPath) {
    $pngBytes = [System.IO.File]::ReadAllBytes($pngPath)
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([UInt16]0); $bw.Write([UInt16]1); $bw.Write([UInt16]1)
    $bw.Write([Byte]0); $bw.Write([Byte]0); $bw.Write([Byte]0); $bw.Write([Byte]0)
    $bw.Write([UInt16]1); $bw.Write([UInt16]32)
    $bw.Write([UInt32]$pngBytes.Length); $bw.Write([UInt32]22)
    $bw.Write($pngBytes); $bw.Flush()
    [System.IO.File]::WriteAllBytes($icoPath, $ms.ToArray())
    $bw.Dispose(); $ms.Dispose()
}

Write-Host "[3/4] Adding $installDir to User PATH..." -ForegroundColor Cyan
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath -notlike "*$installDir*") {
    [Environment]::SetEnvironmentVariable("Path", "$userPath;$installDir", "User")
}

Write-Host "[4/4] Registering Windows Start Menu App shortcut..." -ForegroundColor Cyan
$ws = New-Object -ComObject WScript.Shell
$lnkPath = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\rslama.lnk"
$sc = $ws.CreateShortcut($lnkPath)
$sc.TargetPath = Join-Path $installDir "rslama-app.exe"
$sc.WorkingDirectory = $env:USERPROFILE
$sc.WindowStyle = 1
if (Test-Path $icoPath) { $sc.IconLocation = "$icoPath,0" }
$sc.Description = "rslama — Native Rust Local AI App (https://github.com/XsoraS/rslama)"
$sc.Save()

Remove-Item -Force $tmpZip -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force $tmpDir -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "  rslama installed successfully!" -ForegroundColor Green
Write-Host "  - Press Windows key and search 'rslama' to launch the Desktop App." -ForegroundColor White
Write-Host "  - Or open a new terminal and run: rslama --help" -ForegroundColor White
Write-Host ""
