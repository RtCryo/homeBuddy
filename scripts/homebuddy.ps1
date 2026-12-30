<#
.SYNOPSIS
    Start, stop, and inspect every homeBuddy container on this machine.
.DESCRIPTION
    init     prepare the machine without starting containers
    up       run init, then start the whole stack and wait until it is healthy;
             up --build also builds every application component from the working trees
    down     stop and remove the containers; volumes, networks, and secrets stay
    status   show each container's state and health, and the UI addresses

    scripts/homebuddy.sh is the equivalent implementation for bash. Both print the
    same messages and exit with the same codes; change them in the same commit.
.EXAMPLE
    ./scripts/homebuddy.ps1 status
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Action = '',

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

$ErrorActionPreference = 'Continue'

$root = Split-Path -Parent $PSScriptRoot
$composeFile = Join-Path $root 'docker-compose.yml'
$buildFile = Join-Path $root 'docker-compose.build.yml'
$envFile = Join-Path $root '.env'
$manifest = Join-Path $root 'repos.txt'
$minComposeMajor = 2
$minComposeMinor = 20

# Pinned helper image: OpenSSL for random values, certificates, and volume copies.
# Every step that needs OpenSSL runs in it with --network none (design decision 4).
$helperImage = 'alpine/openssl:3.5.10@sha256:397a274428e17bcddd5c4b3a9d8d7ae8c37fe478ccba90456c4e2354153f86b0'

# The group of the key files that containers mount. On a Linux host a non-root container
# cannot read a file that only the host user may read, so the Compose files give exactly
# those containers this group (group_add) and `init` lets the group read the files.
$secretsGid = 52000

# UTF-8 without a byte order mark, as required for every generated file.
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# Values of the last New-Secrets call, in order.
$script:generated = @()
# Keys and values of the last Read-Example call, in order.
$script:exampleKeys = @()
$script:exampleValues = @()

function Stop-Homebuddy {
    param([string]$Message)
    [Console]::Error.WriteLine("! $Message")
    exit 1
}

function Test-DockerReachable {
    try {
        docker info *> $null
        return ($LASTEXITCODE -eq 0)
    }
    catch {
        return $false
    }
}

function Assert-Docker {
    if (-not (Test-DockerReachable)) {
        Stop-Homebuddy 'Docker is not reachable. Start the Docker engine (Rancher Desktop) and run the command again.'
    }
    $version = ''
    try {
        $version = (docker compose version --short 2>$null | Out-String).Trim()
    }
    catch {
        $version = ''
    }
    if ($version -notmatch '^v?(\d+)\.(\d+)') {
        Stop-Homebuddy "Docker Compose is not available. Install Compose $minComposeMajor.$minComposeMinor or later."
    }
    $major = [int]$Matches[1]
    $minor = [int]$Matches[2]
    if ($major -lt $minComposeMajor -or ($major -eq $minComposeMajor -and $minor -lt $minComposeMinor)) {
        Stop-Homebuddy "Docker Compose $version is too old. Install Compose $minComposeMajor.$minComposeMinor or later."
    }
}

# Get-EnvValue FILE KEY DEFAULT: the last value of KEY in FILE, or DEFAULT when the
# file, the key, or the value is missing.
function Get-EnvValue {
    param([string]$File, [string]$Key, [string]$Default)
    $value = ''
    if (Test-Path -LiteralPath $File -PathType Leaf) {
        foreach ($line in (Read-Lines $File)) {
            if ($line -cmatch "^$Key=(.*)$") {
                $value = $Matches[1]
            }
        }
    }
    if ([string]::IsNullOrEmpty($value)) {
        return $Default
    }
    return $value
}

# --- .env files -----------------------------------------------------------------

# Read-Lines PATH: the lines of a text file without line endings. Carriage returns
# are never kept, so CRLF and LF files give the same lines.
function Read-Lines {
    param([string]$Path)
    return [System.IO.File]::ReadAllLines($Path)
}

# New-Secrets COUNT: fills $script:generated with COUNT random values of 256 bits,
# written as 64 hexadecimal characters.
function New-Secrets {
    param([int]$Count)
    $script:generated = @()
    if ($Count -eq 0) {
        return
    }
    $command = 'i=0; while [ $i -lt ' + $Count + ' ]; do openssl rand -hex 32; i=$((i + 1)); done'
    $output = docker run --rm --network none --entrypoint sh $helperImage -c $command
    if ($LASTEXITCODE -ne 0) {
        Stop-Homebuddy 'Could not generate secrets with the helper image.'
    }
    $values = @($output | ForEach-Object { "$_" })
    foreach ($value in $values) {
        if ($value -cnotmatch '^[0-9a-f]{64}$') {
            Stop-Homebuddy 'The helper image returned an unexpected value while generating secrets.'
        }
    }
    if ($values.Count -ne $Count) {
        Stop-Homebuddy "The helper image returned $($values.Count) secrets, expected $Count."
    }
    $script:generated = $values
}

# Test-SecretKey KEY: keys that hold a password, key, secret, or token.
function Test-SecretKey {
    param([string]$Key)
    return ($Key -cmatch 'PASSWORD|SECRET|KEY|TOKEN')
}

# Test-WeakValue VALUE: the placeholder values that homeBuddy must not run with.
function Test-WeakValue {
    param([string]$Value)
    return (@('change-me', 'minioadmin', 'finanzbuddy', 'replace-with-a-strong-internal-api-key') -ccontains $Value)
}

# Read-Example PATH: fills $script:exampleKeys and $script:exampleValues with the
# KEY=VALUE lines of PATH, in order. Comments and blank lines are skipped.
function Read-Example {
    param([string]$Path)
    $script:exampleKeys = @()
    $script:exampleValues = @()
    foreach ($line in (Read-Lines $Path)) {
        if ($line -eq '' -or $line.StartsWith('#', [StringComparison]::Ordinal)) {
            continue
        }
        $index = $line.IndexOf([char]'=')
        if ($index -ge 0) {
            $script:exampleKeys += $line.Substring(0, $index)
            $script:exampleValues += $line.Substring($index + 1)
        }
    }
}

# Write-EnvText PATH LINES: writes the lines as UTF-8 without BOM with LF endings,
# through a temporary file that then replaces PATH.
function Write-EnvText {
    param([string]$Path, [string[]]$Lines)
    $text = ''
    if ($Lines.Count -gt 0) {
        $text = ($Lines -join "`n") + "`n"
    }
    $temporary = "$Path.tmp"
    [System.IO.File]::WriteAllText($temporary, $text, $utf8NoBom)
    Move-Item -LiteralPath $temporary -Destination $Path -Force
}

# New-EnvFile EXAMPLE TARGET LABEL: copies EXAMPLE to TARGET, replacing every line
# KEY=@generate with a generated value.
function New-EnvFile {
    param([string]$Example, [string]$Target, [string]$Label)
    $count = @($script:exampleValues | Where-Object { $_ -ceq '@generate' }).Count
    New-Secrets $count
    $out = New-Object System.Collections.Generic.List[string]
    $next = 0
    foreach ($line in (Read-Lines $Example)) {
        if ($line -cmatch '^[A-Za-z_][A-Za-z0-9_]*=@generate$') {
            $key = $line.Substring(0, $line.IndexOf([char]'='))
            $line = $key + '=' + $script:generated[$next]
            $next++
        }
        $out.Add($line)
    }
    Write-EnvText $Target ([string[]]$out.ToArray())
    Set-OwnerOnly $Target
    Write-Output "+ ${Label}: created .env ($count generated secrets)"
}

# Add-MissingKeys TARGET LABEL: appends the example keys that TARGET lacks. Existing
# lines are never rewritten.
function Add-MissingKeys {
    param([string]$Target, [string]$Label)
    $present = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    foreach ($line in (Read-Lines $Target)) {
        $index = $line.IndexOf([char]'=')
        if ($index -ge 0) {
            [void]$present.Add($line.Substring(0, $index))
        }
    }
    $missingKeys = @()
    $missingValues = @()
    for ($i = 0; $i -lt $script:exampleKeys.Count; $i++) {
        if (-not $present.Contains($script:exampleKeys[$i])) {
            $missingKeys += $script:exampleKeys[$i]
            $missingValues += $script:exampleValues[$i]
        }
    }
    if ($missingKeys.Count -eq 0) {
        Write-Output "= ${Label}: .env is up to date"
        return
    }
    $count = @($missingValues | Where-Object { $_ -ceq '@generate' }).Count
    New-Secrets $count

    $add = New-Object System.Text.StringBuilder
    $existing = [System.IO.File]::ReadAllText($Target)
    if ($existing.Length -gt 0 -and -not $existing.EndsWith("`n", [StringComparison]::Ordinal)) {
        [void]$add.Append("`n")
    }
    $next = 0
    for ($i = 0; $i -lt $missingKeys.Count; $i++) {
        $value = $missingValues[$i]
        if ($value -ceq '@generate') {
            $value = $script:generated[$next]
            $next++
        }
        [void]$add.Append($missingKeys[$i] + '=' + $value + "`n")
    }
    [System.IO.File]::AppendAllText($Target, $add.ToString(), $utf8NoBom)
    Write-Output "+ ${Label}: appended $($missingKeys.Count) missing keys to .env"
}

# Write-WeakWarnings TARGET LABEL: names every secret key of TARGET that still holds a
# known placeholder. A key is secret by its name or by its @generate marker in the
# example read last. The value is never printed and never changed.
function Write-WeakWarnings {
    param([string]$Target, [string]$Label)
    $marked = @(for ($i = 0; $i -lt $script:exampleKeys.Count; $i++) {
            if ($script:exampleValues[$i] -ceq '@generate') { $script:exampleKeys[$i] }
        })
    foreach ($line in (Read-Lines $Target)) {
        if ($line -cmatch '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') {
            $key = $Matches[1]
            $value = $Matches[2]
            if (((Test-SecretKey $key) -or ($marked -ccontains $key)) -and (Test-WeakValue $value)) {
                Write-Output "~ ${Label}: $key holds a known placeholder value; replace it (the value is not shown)"
            }
        }
    }
}

# Sync-Env DIRECTORY LABEL: creates DIRECTORY/.env from its .env.example, or completes
# an existing .env, then warns about placeholder secrets.
function Sync-Env {
    param([string]$Directory, [string]$Label)
    $example = Join-Path $Directory '.env.example'
    $target = Join-Path $Directory '.env'
    if (-not (Test-Path -LiteralPath $example -PathType Leaf)) {
        Write-Output "~ ${Label}: no .env.example, skipped"
        return
    }
    Read-Example $example
    if (Test-Path -LiteralPath $target -PathType Leaf) {
        Add-MissingKeys $target $Label
    }
    else {
        New-EnvFile $example $target $Label
    }
    Write-WeakWarnings $target $Label
}

# Read-Manifest: the first field of every repository line in repos.txt.
function Read-Manifest {
    return @(Get-Content -LiteralPath $manifest |
        Where-Object { $_ -notmatch '^\s*(#|$)' } |
        ForEach-Object { ($_.Trim() -split '\s+')[0] })
}

# Invoke-PrepareEnv: the root .env and the .env of every service repository.
function Invoke-PrepareEnv {
    Sync-Env $root 'root'
    foreach ($name in (Read-Manifest)) {
        Sync-Env (Join-Path $root $name) $name
    }
}

# --- secrets and certificates ---------------------------------------------------

# Script templates for the helper image: the same text as in homebuddy.sh. Placeholders
# (@NAME@) are replaced by the host; the script is sent on stdin, so keys never appear
# on a command line. Results are printed between "@@FILE name" and "@@END" lines.
$templateSigningKey = @'
set -eu
mkdir -p /tmp/w && cd /tmp/w
emit() { echo "@@FILE $1"; cat "$1"; echo "@@END"; }
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out auth-signing-key.pem >&2
emit auth-signing-key.pem
'@

$templateCa = @'
set -eu
mkdir -p /tmp/w && cd /tmp/w
emit() { echo "@@FILE $1"; cat "$1"; echo "@@END"; }
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out ca.key >&2
openssl req -new -x509 -key ca.key -sha256 -days 3650 -subj '/CN=homeBuddy local CA' -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' -addext 'keyUsage=critical,keyCertSign,cRLSign' -addext 'subjectKeyIdentifier=hash' -addext 'nameConstraints=critical,permitted;DNS:@DOMAIN@,permitted;DNS:localhost' -out ca.crt >&2
emit ca.key
emit ca.crt
'@

$templateServer = @'
set -eu
mkdir -p /tmp/w && cd /tmp/w
emit() { echo "@@FILE $1"; cat "$1"; echo "@@END"; }
cat > ca.key <<'HB_EOF'
@CA_KEY@
HB_EOF
cat > ca.crt <<'HB_EOF'
@CA_CRT@
HB_EOF
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out server.key >&2
openssl req -new -key server.key -subj '/CN=homeBuddy' -out server.csr >&2
cat > ext.cnf <<'HB_EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid
subjectAltName=@SAN@
HB_EOF
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 397 -sha256 -extfile ext.cnf -out server.crt >&2
openssl verify -CAfile ca.crt server.crt >&2
emit server.key
emit server.crt
'@

$templateInspectServer = @'
set -u
mkdir -p /tmp/w && cd /tmp/w
cat > server.crt <<'HB_EOF'
@CERT@
HB_EOF
if openssl x509 -in server.crt -noout -checkend 2592000 >/dev/null 2>&1; then echo fresh=1; else echo fresh=0; fi
openssl x509 -in server.crt -noout -ext subjectAltName 2>/dev/null | tr ',' '\n' | sed -n 's/^ *DNS:/san=/p'
'@

$templateInspectCa = @'
set -u
mkdir -p /tmp/w && cd /tmp/w
cat > ca.crt <<'HB_EOF'
@CERT@
HB_EOF
openssl x509 -in ca.crt -noout -ext nameConstraints 2>/dev/null | tr ',' '\n' | sed -n 's/^ *DNS:/permitted=/p'
'@

# Invoke-Helper SCRIPT: runs SCRIPT with sh in the helper image without network access.
# The script is written to the container's stdin as exact UTF-8 bytes with LF endings.
function Invoke-Helper {
    param([string]$Script)
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = 'docker'
    $startInfo.Arguments = "run --rm -i --network none --entrypoint sh $helperImage -s"
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardInput = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.CreateNoWindow = $true
    $process = [System.Diagnostics.Process]::Start($startInfo)
    # Git checks .ps1 files out with CRLF (.gitattributes), which the here-strings keep.
    $bytes = $utf8NoBom.GetBytes($Script.Replace("`r", '') + "`n")
    $process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
    $process.StandardInput.BaseStream.Flush()
    $process.StandardInput.Close()
    $errorsTask = $process.StandardError.ReadToEndAsync()
    $output = $process.StandardOutput.ReadToEnd()
    $process.WaitForExit()
    $errors = $errorsTask.Result
    if ($process.ExitCode -ne 0) {
        if ($errors) {
            [Console]::Error.Write($errors)
        }
        Stop-Homebuddy 'The helper image failed; see the messages above.'
    }
    return $output
}

# Read-Text PATH: the whole file as text, without trailing line endings.
function Read-Text {
    param([string]$Path)
    return [System.IO.File]::ReadAllText($Path).TrimEnd([char]13, [char]10)
}

# Write-Blocks OUTPUT DIRECTORY: writes every "@@FILE name" block of OUTPUT to
# DIRECTORY/name.new. The caller moves the files into place once all are written.
function Write-Blocks {
    param([string]$Output, [string]$Directory)
    $name = ''
    foreach ($line in ($Output -split "`r?`n")) {
        if ($line.StartsWith('@@FILE ', [StringComparison]::Ordinal)) {
            $name = $line.Substring(7)
            [System.IO.File]::WriteAllText((Join-Path $Directory "$name.new"), '', $utf8NoBom)
        }
        elseif ($line -ceq '@@END') {
            $name = ''
        }
        elseif ($name -ne '') {
            [System.IO.File]::AppendAllText((Join-Path $Directory "$name.new"), $line + "`n", $utf8NoBom)
        }
    }
}

# Set-OwnerOnly PATH [MODE]: on Linux and macOS, restricts PATH to the host user, as
# homebuddy.sh does. On Windows the permissions of the folder already apply.
function Set-OwnerOnly {
    param([string]$Path, [string]$Mode = '600')
    if (-not (Test-Windows)) {
        chmod $Mode $Path 2>$null
    }
}

# Save-Secret DIRECTORY NAME: makes DIRECTORY/NAME.new the secret NAME, readable by the
# host user only where the file system supports it.
function Save-Secret {
    param([string]$Directory, [string]$Name)
    $pending = Join-Path $Directory "$Name.new"
    if (-not (Test-Path -LiteralPath $pending -PathType Leaf) -or (Get-Item -LiteralPath $pending).Length -eq 0) {
        Stop-Homebuddy "The helper image did not return $Name."
    }
    Set-OwnerOnly $pending
    Move-Item -LiteralPath $pending -Destination (Join-Path $Directory $Name) -Force
}

# Test-Domain DOMAIN: a DNS name of at least two labels, lowercase letters, digits, and hyphens.
function Test-Domain {
    param([string]$Domain)
    return ($Domain -cmatch '^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$')
}

# Get-ExpectedNames DOMAIN: the ten host names that Traefik serves, sorted ordinally.
function Get-ExpectedNames {
    param([string]$Domain)
    $names = @()
    foreach ($hostName in @('finanz', 'calendar', 'voice', 'auth', 'monitoring')) {
        foreach ($suffix in @($Domain, 'localhost')) {
            $names += "$hostName.$suffix"
        }
    }
    [Array]::Sort([string[]]$names, [StringComparer]::Ordinal)
    return $names
}

# Invoke-SigningKey: authBuddy's JWT signing key, generated only when it is missing.
function Invoke-SigningKey {
    $service = Join-Path $root 'authBuddy'
    $key = Join-Path $root 'authBuddy/secrets/auth-signing-key.pem'
    if (-not (Test-Path -LiteralPath $service -PathType Container)) {
        Write-Output '~ authBuddy: not cloned, signing key skipped'
        return
    }
    if (Test-Path -LiteralPath $key -PathType Leaf) {
        Write-Output '= authBuddy: signing key present'
        return
    }
    $directory = Join-Path $service 'secrets'
    New-Item -ItemType Directory -Force -Path $directory | Out-Null
    Set-OwnerOnly $directory '700'
    Write-Blocks (Invoke-Helper $templateSigningKey) $directory
    Save-Secret $directory 'auth-signing-key.pem'
    Write-Output '+ authBuddy: created the signing key'
}

# Get-CaPermittedNames CA_PATH: the DNS names the CA's name constraints permit.
function Get-CaPermittedNames {
    param([string]$CaPath)
    $script = $templateInspectCa.Replace('@CERT@', (Read-Text $CaPath))
    $lines = @((Invoke-Helper $script) -split "`r?`n")
    return @($lines | Where-Object { $_.StartsWith('permitted=', [StringComparison]::Ordinal) } | ForEach-Object { $_.Substring(10) })
}

# Test-CaPermits DOMAIN CA_PATH: true when the CA's name constraints cover DOMAIN.
function Test-CaPermits {
    param([string]$Domain, [string]$CaPath)
    foreach ($name in (Get-CaPermittedNames $CaPath)) {
        if ($Domain -ceq $name -or $Domain.EndsWith(".$name", [StringComparison]::Ordinal)) {
            return $true
        }
    }
    return $false
}

# Test-ServerCertificate DOMAIN CERT_PATH: true when the certificate is valid for at least
# 30 more days and its DNS names are exactly the ten expected names.
function Test-ServerCertificate {
    param([string]$Domain, [string]$CertPath)
    $script = $templateInspectServer.Replace('@CERT@', (Read-Text $CertPath))
    $lines = @((Invoke-Helper $script) -split "`r?`n")
    if (-not ($lines -ccontains 'fresh=1')) {
        return $false
    }
    $actual = @($lines | Where-Object { $_.StartsWith('san=', [StringComparison]::Ordinal) } | ForEach-Object { $_.Substring(4) })
    [Array]::Sort([string[]]$actual, [StringComparer]::Ordinal)
    return (($actual -join "`n") -ceq ((Get-ExpectedNames $Domain) -join "`n"))
}

# Invoke-Tls DOMAIN: the homeBuddy CA and the server certificate under secrets/tls.
# A CA whose name constraints do not cover DOMAIN is replaced, and the server
# certificate is then always reissued, because the old one has the old CA's signature.
function Invoke-Tls {
    param([string]$Domain)
    $directory = Join-Path $root 'secrets/tls'
    $caKey = Join-Path $directory 'ca.key'
    $caCert = Join-Path $directory 'ca.crt'
    $serverKey = Join-Path $directory 'server.key'
    $serverCert = Join-Path $directory 'server.crt'
    New-Item -ItemType Directory -Force -Path $directory | Out-Null
    Set-OwnerOnly $directory '700'

    $haveCa = $false
    $caCreated = $false
    if ((Test-Path -LiteralPath $caKey -PathType Leaf) -and (Test-Path -LiteralPath $caCert -PathType Leaf)) {
        if (Test-CaPermits $Domain $caCert) {
            $haveCa = $true
        }
        else {
            Write-Output "~ TLS: $Domain is outside the name constraints of the existing CA; a new CA is created. Import secrets/tls/homebuddy-ca.crt again on every device."
        }
    }
    if (-not $haveCa) {
        Write-Blocks (Invoke-Helper ($templateCa.Replace('@DOMAIN@', $Domain))) $directory
        Save-Secret $directory 'ca.key'
        Save-Secret $directory 'ca.crt'
        $caCreated = $true
        Write-Output '+ TLS: created the homeBuddy CA'
    }

    $hadServer = Test-Path -LiteralPath $serverCert -PathType Leaf
    if (-not $caCreated -and $hadServer -and (Test-Path -LiteralPath $serverKey -PathType Leaf) -and (Test-ServerCertificate $Domain $serverCert)) {
        Write-Output '= TLS: certificates are up to date'
    }
    else {
        $sans = @()
        foreach ($hostName in @('finanz', 'calendar', 'voice', 'auth', 'monitoring')) {
            foreach ($suffix in @($Domain, 'localhost')) {
                $sans += "DNS:$hostName.$suffix"
            }
        }
        $script = $templateServer.Replace('@CA_KEY@', (Read-Text $caKey))
        $script = $script.Replace('@CA_CRT@', (Read-Text $caCert))
        $script = $script.Replace('@SAN@', ($sans -join ','))
        Write-Blocks (Invoke-Helper $script) $directory
        Save-Secret $directory 'server.key'
        Save-Secret $directory 'server.crt'
        if ($hadServer) {
            Write-Output '+ TLS: renewed the server certificate'
        }
        else {
            Write-Output '+ TLS: issued the server certificate'
        }
    }

    $homeCa = Join-Path $directory 'homebuddy-ca.crt'
    if (-not (Test-Path -LiteralPath $homeCa -PathType Leaf) -or
        ([System.IO.File]::ReadAllBytes($caCert) -join ',') -ne ([System.IO.File]::ReadAllBytes($homeCa) -join ',')) {
        Copy-Item -LiteralPath $caCert -Destination $homeCa -Force
    }

    # A label of Traefik in docker-compose.yml: `up` recreates it when the certificate changed.
    $env:HOMEBUDDY_TLS_CERTIFICATE = (Get-FileHash -LiteralPath $serverCert -Algorithm SHA256).Hash.ToLowerInvariant()
}

# Invoke-SocketGid: DOCKER_SOCKET_GID, the group of the Docker socket as the engine sees
# it, read through a one-off helper and appended to the root .env when missing.
function Invoke-SocketGid {
    $present = $false
    if (Test-Path -LiteralPath $envFile -PathType Leaf) {
        foreach ($line in (Read-Lines $envFile)) {
            if ($line -cmatch '^DOCKER_SOCKET_GID=') {
                $present = $true
            }
        }
    }
    if ($present) {
        Write-Output '= host: DOCKER_SOCKET_GID present'
        return
    }
    $output = docker run --rm --network none -v /var/run/docker.sock:/var/run/docker.sock:ro --entrypoint sh $helperImage -c 'stat -c %g /var/run/docker.sock'
    if ($LASTEXITCODE -ne 0) {
        Stop-Homebuddy 'Could not read the group of the Docker socket.'
    }
    $gid = (@($output) -join '').Trim()
    if ($gid -cnotmatch '^[0-9]+$') {
        Stop-Homebuddy 'The Docker socket group is not a number.'
    }
    $prefix = ''
    if ((Test-Path -LiteralPath $envFile -PathType Leaf) -and ([System.IO.File]::ReadAllText($envFile).Length -gt 0) -and
        -not ([System.IO.File]::ReadAllText($envFile)).EndsWith("`n", [StringComparison]::Ordinal)) {
        $prefix = "`n"
    }
    [System.IO.File]::AppendAllText($envFile, $prefix + "DOCKER_SOCKET_GID=$gid`n", $utf8NoBom)
    Write-Output "+ host: DOCKER_SOCKET_GID=$gid appended to .env"
}

# New-Network NAME [SUBNET]: an internal network with the homeBuddy label.
function New-Network {
    param([string]$Name, [string]$Subnet = '')
    $options = @('--internal', '--label', 'org.homebuddy.managed=true')
    if ($Subnet) {
        docker network create @options --subnet $Subnet $Name > $null
        if ($LASTEXITCODE -ne 0) {
            Stop-Homebuddy "Could not create the network ${Name} with the subnet ${Subnet}. If another Docker network uses that range, remove it and run the command again."
        }
    }
    else {
        docker network create @options $Name > $null
        if ($LASTEXITCODE -ne 0) {
            Stop-Homebuddy "Could not create the network ${Name}."
        }
    }
}

# Invoke-Network NAME [SUBNET]: the shared networks of design decision 2. A missing network is
# created. An internal network with the wanted subnet (any subnet when none is given) is
# accepted as it is. Another one is re-created when it has no containers attached, and
# otherwise the script stops with instructions.
function Invoke-Network {
    param([string]$Name, [string]$Subnet = '')
    docker network inspect $Name *> $null
    if ($LASTEXITCODE -ne 0) {
        New-Network $Name $Subnet
        Write-Output "+ network ${Name}: created"
        return
    }
    $internal = (@(docker network inspect -f '{{.Internal}}' $Name) -join '').Trim()
    $current = ''
    if ($Subnet) {
        $current = (@(docker network inspect -f '{{range .IPAM.Config}}{{.Subnet}}{{end}}' $Name) -join '').Trim()
    }
    if ($internal -ne 'true') {
        $problem = 'is not internal'
        $repair = 'as internal'
    }
    elseif ($current -ne $Subnet) {
        $problem = "does not have the subnet $Subnet"
        $repair = "with the subnet $Subnet"
    }
    else {
        Write-Output "= network ${Name}: present"
        return
    }
    $attached = [int]((@(docker network inspect -f '{{len .Containers}}' $Name) -join '').Trim())
    if ($attached -gt 0) {
        Stop-Homebuddy "Network ${Name} $problem and has $attached containers attached. Stop them, list them with 'docker network inspect ${Name}', and run the command again."
    }
    docker network rm $Name > $null
    if ($LASTEXITCODE -ne 0) {
        Stop-Homebuddy "Could not remove the network ${Name}."
    }
    New-Network $Name $Subnet
    Write-Output "+ network ${Name}: re-created $repair"
}

# Invoke-Networks: every shared network that Compose needs as an external network. The identity
# networks have fixed subnets: authBuddy trusts forwarded client addresses only from
# 172.16.0.0/12, and Docker may otherwise pick a 192.168.x range. Docker's default address
# pools do not include 172.16.0.0/16.
function Invoke-Networks {
    Invoke-Network 'homebuddy-edge'
    Invoke-Network 'finanzbuddy-identity' '172.16.101.0/24'
    Invoke-Network 'calendarbuddy-identity' '172.16.102.0/24'
    Invoke-Network 'authbuddy-metrics'
    Invoke-Network 'finanzbuddy-metrics'
    Invoke-Network 'calendarbuddy-metrics'
    Invoke-Network 'voicebuddy-identity' '172.16.103.0/24'
    Invoke-Network 'voicebuddy-metrics'
    Invoke-Network 'voicebuddy-embed'
    Invoke-Network 'calendarbuddy-voice'
    Invoke-Network 'authbuddy-identity' '172.16.104.0/24'
}

# Invoke-PrepareSecrets: the signing key and the certificates, after the .env files exist.
function Invoke-PrepareSecrets {
    $domain = Get-EnvValue $envFile 'HOMEBUDDY_DOMAIN' 'homebuddy.home.arpa'
    if (-not (Test-Domain $domain)) {
        Stop-Homebuddy 'HOMEBUDDY_DOMAIN in .env is not a valid DNS name.'
    }
    Invoke-SigningKey
    Invoke-Tls $domain
    Invoke-SecretAccess
}

# Invoke-SecretAccess: on a Linux host, lets the group $secretsGid read the mounted key
# files. Elsewhere the file sharing of the engine does not apply host permissions.
function Invoke-SecretAccess {
    if (-not $IsLinux) {
        return
    }
    $changed = $false
    foreach ($name in @('authBuddy/secrets/auth-signing-key.pem', 'secrets/tls/server.key', 'secrets/tls/server.crt')) {
        $file = Join-Path $root $name
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
            continue
        }
        if ((@(stat -c '%g %a' $file) -join '').Trim() -ceq "$secretsGid 640") {
            continue
        }
        docker run --rm --network none --user 0 --cap-drop ALL --cap-add CHOWN --cap-add FOWNER -v "${file}:/secret" --entrypoint sh $helperImage -c "chgrp $secretsGid /secret && chmod 640 /secret"
        if ($LASTEXITCODE -ne 0) {
            Stop-Homebuddy "Could not set the group of ${name}."
        }
        $changed = $true
    }
    if ($changed) {
        Write-Output '+ secrets: key files made readable by the containers that mount them'
    }
    else {
        Write-Output '= secrets: key file permissions are set'
    }
}

# --- final summary --------------------------------------------------------------

# $env:OS is set only on Windows, in Windows PowerShell 5.1 and in PowerShell 7.
function Test-Windows {
    return ($env:OS -eq 'Windows_NT')
}

# Get-HostAddresses: the private IPv4 addresses of the network interfaces that have a default
# gateway, which leaves out the virtual adapters of Docker, WSL, and virtual machines.
function Get-HostAddresses {
    $found = @()
    foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($nic.OperationalStatus -ne 'Up') {
            continue
        }
        $properties = $nic.GetIPProperties()
        if (-not ($properties.GatewayAddresses | Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' -and $_.Address.ToString() -ne '0.0.0.0' })) {
            continue
        }
        foreach ($unicast in $properties.UnicastAddresses) {
            $address = $unicast.Address.ToString()
            if ($unicast.Address.AddressFamily -eq 'InterNetwork' -and $address -match '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)') {
                $found += $address
            }
        }
    }
    $unique = [string[]]@($found | Select-Object -Unique)
    [Array]::Sort($unique, [StringComparer]::Ordinal)
    return $unique
}

# Write-Addresses DOMAIN: the URLs of the user interfaces.
function Write-Addresses {
    param([string]$Domain)
    Write-Output ''
    Write-Output 'Addresses:'
    Write-Output ('  {0,-14} https://{1}.{2}/' -f 'finanzBuddy', 'finanz', $Domain)
    Write-Output ('  {0,-14} https://{1}.{2}/' -f 'calendarBuddy', 'calendar', $Domain)
    Write-Output ('  {0,-14} https://{1}.{2}/' -f 'voiceBuddy', 'voice', $Domain)
    Write-Output ('  {0,-14} https://{1}.{2}/' -f 'authBuddy', 'auth', $Domain)
    Write-Output ('  {0,-14} https://{1}.{2}/' -f 'monitoring', 'monitoring', $Domain)
}

# Write-Summary: what the operator needs after `up` to open homeBuddy from other devices.
function Write-Summary {
    $domain = Get-EnvValue $envFile 'HOMEBUDDY_DOMAIN' 'homebuddy.home.arpa'
    Write-Output ''
    Write-Output 'homeBuddy is running.'
    Write-Addresses $domain
    Write-Output '  On this computer the same names under .localhost work without DNS entries.'
    Write-Output ''
    Write-Output 'CA certificate: secrets/tls/homebuddy-ca.crt'
    Write-Output '  Install it on every device that opens homeBuddy (README.md, "Trust the homeBuddy CA").'
    Write-Output ''
    Write-Output "DNS entries for other devices (in the router, or in a computer's hosts file):"
    $addresses = @(Get-HostAddresses)
    if ($addresses.Count -eq 0) {
        Write-Output '  No private IPv4 address was found; put the address of this computer in front.'
        $addresses = @('<address>')
    }
    foreach ($address in $addresses) {
        Write-Output "  $address finanz.$domain calendar.$domain voice.$domain auth.$domain monitoring.$domain"
    }
    if (Test-Windows) {
        Write-Output ''
        Write-Output 'Windows firewall: to let other devices connect, run once in PowerShell as administrator:'
        Write-Output '  New-NetFirewallRule -DisplayName "homeBuddy" -Direction Inbound -Action Allow -Protocol TCP -LocalPort 80,443 -Profile Private -RemoteAddress LocalSubnet'
        Write-Output '  The rule applies only while Windows treats your home network as Private.'
        Write-Output 'Rancher Desktop: if other devices still cannot connect, see README.md, "Open homeBuddy from other devices".'
    }
    Write-Output ''
    Write-Output 'Never forward ports 80 or 443 on your router: homeBuddy is for the home network only.'
}

# --- commands -------------------------------------------------------------------

# Invoke-Repositories: clones every missing service repository from repos.txt.
function Invoke-Repositories {
    $global:LASTEXITCODE = 0
    & (Join-Path $PSScriptRoot 'repos.ps1') clone
    if ($LASTEXITCODE -ne 0) {
        Stop-Homebuddy 'Cloning the service repositories failed; see the messages above.'
    }
}

function Invoke-Init {
    Assert-Docker
    Invoke-Repositories
    Invoke-PrepareEnv
    Invoke-PrepareSecrets
    Invoke-SocketGid
    Invoke-Networks
}

function Show-Status {
    Assert-Docker
    $listing = docker compose -f $composeFile ps --all --format '{{.Name}} {{.State}} {{if .Health}}{{.Health}}{{else}}-{{end}}'
    if ($LASTEXITCODE -ne 0) {
        Stop-Homebuddy 'Could not list the homeBuddy containers.'
    }
    if (-not $listing) {
        Write-Output 'No homeBuddy containers exist.'
    }
    else {
        foreach ($line in @($listing)) {
            $fields = $line -split ' '
            Write-Output ('{0,-34} {1,-12} {2}' -f $fields[0], $fields[1], $fields[2])
        }
    }

    Write-Addresses (Get-EnvValue $envFile 'HOMEBUDDY_DOMAIN' 'homebuddy.home.arpa')
}

# One-shot services. `up --wait` fails for a container that exits, even with code 0, so they
# are not named in it; they still run as dependencies of the services that need them.
$oneShotServices = @('homebuddy-volume-init')

# Start-Stack BUILD: init, then start every long-running service and wait until it is healthy.
# With BUILD it also builds every application component from the service working trees.
function Start-Stack {
    param([bool]$Build)
    Invoke-Init
    $files = @('-f', $composeFile)
    $mode = @('--pull', 'missing')
    if ($Build) {
        $files += @('-f', $buildFile)
        $mode = @('--build')
    }
    $listing = docker compose @files config --services
    if ($LASTEXITCODE -ne 0) {
        Stop-Homebuddy 'Could not read the Compose configuration; see the messages above.'
    }
    $services = @($listing | Where-Object { $_ -and ($oneShotServices -cnotcontains $_) })
    Write-Output '> starting homeBuddy'
    docker compose @files up -d --wait --wait-timeout 600 --remove-orphans @mode @services
    if ($LASTEXITCODE -ne 0) {
        Stop-Homebuddy 'Starting homeBuddy failed; see the messages above.'
    }
    Write-Summary
}

function Write-Usage {
    [Console]::Error.WriteLine('Usage: homebuddy {init|up [--build]|down|status}')
    exit 2
}

function Stop-Stack {
    Assert-Docker
    docker compose -f $composeFile down
    if ($LASTEXITCODE -ne 0) {
        Stop-Homebuddy 'Stopping homeBuddy failed; see the messages above.'
    }
}

switch ($Action) {
    'init' {
        Invoke-Init
    }
    'status' {
        Show-Status
    }
    'down' {
        Stop-Stack
    }
    'up' {
        $options = @($Rest | Where-Object { $_ })
        if ($options.Count -eq 0) {
            Start-Stack $false
        }
        elseif ($options.Count -eq 1 -and $options[0] -ceq '--build') {
            Start-Stack $true
        }
        else {
            Write-Usage
        }
    }
    default {
        Write-Usage
    }
}
