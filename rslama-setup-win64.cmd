@echo off
setlocal
title rslama and llama.rs setup
if not exist "%~dp0install.ps1" goto standalone
if /i "%~1"=="/online" goto online
if exist "%~dp0rslama-v*-win64.zip" if exist "%~dp0llama-rs-v*-win64.zip" goto bundle
:online
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"
goto result
:bundle
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -PackageDirectory "%~dp0."
goto result
:standalone
set "RSLAMA_SETUP_FILE=%~f0"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:RSLAMA_SETUP_FILE); & ([ScriptBlock]::Create(($s -split '(?m)^:powershell_bootstrap\r?$',2)[1]))"
:result
set "status=%errorlevel%"
if not "%status%"=="0" echo Installation failed. See the message above.
pause
exit /b %status%
:powershell_bootstrap
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$url = 'https://api.github.com/repos/XsoraS/rslama/contents/install.ps1'
$headers = @{ 'User-Agent'='rslama-installer'; Accept='application/vnd.github.raw+json' }
$token = $env:GH_TOKEN
if (!$token) { $token = $env:GITHUB_TOKEN }
if ($token) { $headers.Authorization = "Bearer $token" }
try { $source = (Invoke-WebRequest -UseBasicParsing -Uri $url -Headers $headers).Content }
catch {
    if ($token -or ([int]$_.Exception.Response.StatusCode -notin 401,404) -or !(Get-Command git -ErrorAction SilentlyContinue)) { throw }
    $entry = "url=https://github.com/XsoraS/rslama.git`n`n" | git -c credential.interactive=false credential fill 2>$null
    $line = $entry | Where-Object { $_ -like 'password=*' } | Select-Object -First 1
    if (!$line) { throw 'Sign in to Git for rslama or set GH_TOKEN with read access.' }
    $headers.Authorization = 'Bearer ' + $line.Substring(9)
    $source = (Invoke-WebRequest -UseBasicParsing -Uri $url -Headers $headers).Content
}
if ($source -is [byte[]]) { $source = [Text.Encoding]::UTF8.GetString($source) }
$installer = [ScriptBlock]::Create($source)
if ('PackageDirectory' -notin $installer.Ast.ParamBlock.Parameters.Name.VariablePath.UserPath) { throw 'The combined installer is unavailable on GitHub.' }
& $installer
