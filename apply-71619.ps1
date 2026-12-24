# Adds WoW Forever client build 1.60.1.71619 to a WoW Forever Bots 0.1.44+ install.
# Applies the build_info row and the live hotfix rows (pushes 115214-115258), accepts 71619
# in the server configs, and either installs the bundled game data or extracts it from your
# own 71619 client. Stops the server first, starts it again at the end.
#   .\apply-71619.ps1 -Root "C:\WoWForever"
#   .\apply-71619.ps1 -Root "C:\WoWForever" -Client "C:\Program Files (x86)\World of Warcraft"
#   .\apply-71619.ps1 -Root "C:\WoWForever" -Client "C:\...\World of Warcraft" -DataZip .\data-71619.zip
# Windows PowerShell 5.1 and PowerShell 7 (Linux/macOS) compatible.
param(
    [Parameter(Mandatory = $true)][string]$Root,
    [string]$Client,
    [string]$DataZip,
    [switch]$NoStart
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot

function Fail([string]$msg) { Write-Host ''; Write-Host "ERROR: $msg" -ForegroundColor Red; exit 1 }

if (-not (Test-Path -LiteralPath $Root)) { Fail "Root folder not found: $Root" }
$Root = (Resolve-Path -LiteralPath $Root).Path
$verFile = Join-Path $Root 'version.json'
if (-not (Test-Path -LiteralPath $verFile)) { Fail "$Root is not a WoW Forever Bots folder (version.json is missing)." }
$ver = (Get-Content -LiteralPath $verFile -Raw | ConvertFrom-Json).version
if ([version]$ver -lt [version]'0.1.44') { Fail "This pack needs WoW Forever Bots 0.1.44 or newer (found $ver). Update the repack first (Update-WoWForever), then run this again." }

$repack = Join-Path $Root 'repack'
. (Join-Path $repack 'platform.ps1')
. (Join-Path $repack 'mysql-helpers.ps1')
$mysql = Join-Path $Root ('mysql/bin/mysql' + $ExeSuffix)
$ini = Join-Path $Root 'config/my.ini'
$dataDir = Join-Path $Root 'server/data'
$stampFile = Join-Path $dataDir 'dbc/.client-build'

Write-Host ''
Write-Host "WoW Forever Bots at $Root (version $ver)"
Write-Host ''

# 1. accept the build in the repack list
$cb = Join-Path $repack 'client-builds.txt'
$lines = @(Get-Content -LiteralPath $cb)
$has = $false
foreach ($l in $lines) { if ($l.Trim() -eq '71619') { $has = $true } }
if (-not $has) {
    Set-Content -LiteralPath $cb -Value (@('71619') + $lines) -Encoding ascii
    Write-Host 'Added 71619 to repack/client-builds.txt'
}

# 2. stop the server
if ((Get-ServerProcess 'worldserver') -or (Get-ServerProcess 'bnetserver')) {
    Write-Host 'Stopping the server...'
    & (Join-Path $repack 'Stop-WoWForever.ps1') | ForEach-Object { Write-Host $_ }
}

# 3. MySQL
Start-OurMySql $Root | ForEach-Object { Write-Host $_ }
$ready = $false
for ($i = 0; $i -lt 30 -and -not $ready; $i++) {
    & (Join-Path $Root ('mysql/bin/mysqladmin' + $ExeSuffix)) "--defaults-file=$ini" -u root ping 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { $ready = $true } else { Start-Sleep 2 }
}
if (-not $ready) { Fail 'MySQL did not answer.' }

# 4. SQL
$authSql = Join-Path $here 'files/2026_12_23_95_auth_classic_71619.sql'
$hotfixSql = Join-Path $here 'files/2026_12_23_60_hotfixes_forever_live_pushes_71619.sql'
foreach ($pair in @(@('auth', $authSql), @('hotfixes', $hotfixSql))) {
    $db = $pair[0]; $file = $pair[1]
    if (-not (Test-Path -LiteralPath $file)) { Fail "Missing SQL file: $file" }
    $fwd = $file -replace '\\', '/'
    Write-Host "Applying $([IO.Path]::GetFileName($file)) to $db..."
    & $mysql "--defaults-file=$ini" -u root $db -e "SOURCE $fwd"
    if ($LASTEXITCODE -ne 0) { Fail "SQL failed: $file" }
}

# 5. configs
$confs = @((Join-Path $Root 'server/bnetserver.conf'), (Join-Path $Root 'server/worldserver.conf'))
foreach ($p in $confs) {
    $t = Get-Content -LiteralPath $p -Raw
    if ($t -match '(?m)^Realm\.AlsoAcceptBuilds\s*=\s*"([^"]*)"') {
        $cur = $Matches[1]
        if (-not ($cur -split ',' | Where-Object { $_.Trim() -eq '71619' })) {
            $t = [regex]::Replace($t, '(?m)^(Realm\.AlsoAcceptBuilds\s*=\s*")', '${1}71619,')
            Write-Host "Added 71619 to Realm.AlsoAcceptBuilds in $(Split-Path $p -Leaf)"
        }
    }
    if ($p -like '*worldserver.conf') {
        $t2 = [regex]::Replace($t, '(?m)^Network\.SkipBuildAuthKeyCheck\s*=\s*0\s*$', 'Network.SkipBuildAuthKeyCheck = 1')
        if ($t2 -ne $t) { $t = $t2; Write-Host 'Set Network.SkipBuildAuthKeyCheck = 1 in worldserver.conf' }
    }
    Set-Content -LiteralPath $p -Value $t -Encoding ascii -NoNewline
}

# 6. game data
$stamp = ''
if (Test-Path -LiteralPath $stampFile) { $stamp = (Get-Content -LiteralPath $stampFile -TotalCount 1).Trim() }
if ($stamp -ne '71619') {
    if ($DataZip) {
        if (-not (Test-Path -LiteralPath $DataZip)) { Fail "DataZip not found: $DataZip" }
        $DataZip = (Resolve-Path -LiteralPath $DataZip).Path
        if (Test-Path -LiteralPath $dataDir) {
            $old = "$dataDir-old-$stamp"
            if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
            Move-Item -LiteralPath $dataDir -Destination $old
            Write-Host "Previous game data moved to $old"
        }
        Write-Host 'Unpacking game data (about 1.2 GB, a few minutes)...'
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($DataZip, (Join-Path $Root 'server'))
        if (-not (Test-Path -LiteralPath $stampFile)) { Fail 'The data zip did not contain server/data.' }
    }
    elseif ($Client) {
        if (-not (Test-Path -LiteralPath $Client)) { Fail "Client folder not found: $Client" }
        $Client = (Resolve-Path -LiteralPath $Client).Path
        & (Join-Path $repack 'extract-data.ps1') -Client $Client
        if ($LASTEXITCODE -ne 0) { Fail 'Game data extraction failed.' }
    }
    else {
        Fail 'Game data is not build 71619 yet. Pass -DataZip <data-71619.zip> or -Client "<your 71619 client folder>".'
    }
    $stamp = (Get-Content -LiteralPath $stampFile -TotalCount 1).Trim()
}
Write-Host "Game data build: $stamp"

if ($Client) {
    $Client = (Resolve-Path -LiteralPath $Client).Path
    $bi = Join-Path $Client '.build.info'
    if (-not (Test-Path -LiteralPath $bi)) { Fail "No .build.info in $Client" }
    $last = (Get-Content -LiteralPath $bi | Select-Object -Last 1)
    if ($last -notmatch '1\.60\.1\.71619') { Fail "The client in $Client is not 1.60.1.71619: $last" }
    Set-Content -LiteralPath (Join-Path $Root 'config/client.txt') -Value $Client -Encoding ascii
    Write-Host "config/client.txt -> $Client"
}

# 7. start and verify
if (-not $NoStart) {
    & (Join-Path $repack 'Start-WoWForever.ps1')
}

$ok = $true
if ((Get-Content -LiteralPath $stampFile -TotalCount 1).Trim() -ne '71619') { Write-Host 'CHECK FAILED: data stamp is not 71619' -ForegroundColor Red; $ok = $false }
foreach ($db in 'auth', 'hotfixes') {
    if ($db -eq 'auth') { $q = 'SELECT COUNT(*) FROM build_info WHERE build=71619' } else { $q = 'SELECT COUNT(*) FROM hotfix_data WHERE ID BETWEEN 2141000 AND 2141999' }
    $n = (& $mysql "--defaults-file=$ini" -u root -N -B $db -e $q 2>$null)
    if ($db -eq 'auth' -and [int]$n -lt 1) { Write-Host 'CHECK FAILED: auth.build_info has no 71619 row' -ForegroundColor Red; $ok = $false }
    if ($db -eq 'hotfixes' -and [int]$n -lt 260) { Write-Host "CHECK FAILED: hotfix rows $n (expected 260)" -ForegroundColor Red; $ok = $false }
}
if (-not $NoStart) {
    if (Get-ServerProcess 'worldserver') { Write-Host 'worldserver: running' } else { Write-Host 'CHECK FAILED: worldserver is not running' -ForegroundColor Red; $ok = $false }
    if (Get-ServerProcess 'bnetserver') { Write-Host 'bnetserver: running' } else { Write-Host 'CHECK FAILED: bnetserver is not running' -ForegroundColor Red; $ok = $false }
}
Write-Host ''
if ($ok) { Write-Host 'Done. The server accepts WoW Forever client 1.60.1.71619.' -ForegroundColor Green } else { Write-Host 'Finished with failed checks above.' -ForegroundColor Red; exit 1 }
