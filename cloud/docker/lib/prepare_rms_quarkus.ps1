# Copyright (c) 2026. Cloud Software Group, Inc.
# This file is subject to the license terms contained in the license file that is distributed with this file.
#
# Stages c:\_tibco for the Quarkus RMS image (BE 6.5.0 and above): only the BE runtime jars, the Studio decision table
# plugins, the RMS product, WebStudio (the Theia based browser IDE) and the BE maven plugin repository, the bundled JRE, and the installer-written instance
# configuration as the seed of the instance directory.
$ErrorActionPreference = 'Stop'

$short = $env:BE_SHORT_VERSION
$beSrc = "c:\tibco\be\$short"
$dst   = 'c:\_tibco'
$beDst = "$dst\be\$short"

New-Item -ItemType Directory -Force -Path $beDst, "$dst\rms-seed" | Out-Null

foreach ($d in 'bin', 'lib', 'rms', 'webstudio', 'studio', 'maven', 'hotfix', 'eclipse-platform') {
    if (Test-Path "$beSrc\$d") { Copy-Item -Path "$beSrc\$d" -Destination $beDst -Recurse }
}

# JVM: the bundled tibcojre64, or the OpenJDK archive placed next to the installers (-o/--openjdk), in which case it is
# staged as c:\tibco\openjdk\<jre version> like the other images do.
$jdkFile = $env:OPEN_JDK_FILENAME
$useOpenJdk = $jdkFile -and ($jdkFile -ne 'na')
if ($useOpenJdk) {
    $jdkArchive = "c:\working\$jdkFile"
    if (-not (Test-Path $jdkArchive)) { throw "OpenJDK archive not found at $jdkArchive" }
    $jdkTmp = 'c:\working\openjdk-extract'
    Expand-Archive -Path $jdkArchive -DestinationPath $jdkTmp -Force
    $jdkRoot = Get-ChildItem -Path $jdkTmp -Directory | Select-Object -First 1
    if (-not $jdkRoot) { throw "No JDK directory found in $jdkFile" }
    $jdkDst = "$dst\openjdk\$($env:JRE_VERSION)"
    New-Item -ItemType Directory -Force -Path $jdkDst | Out-Null
    Move-Item -Path "$($jdkRoot.FullName)\*" -Destination $jdkDst
    if (-not (Test-Path "$jdkDst\bin\java.exe")) { throw "OpenJDK java.exe not found at $jdkDst" }
    Remove-Item -Recurse -Force $jdkTmp, $jdkArchive
} else {
    $jre = "c:\tibco\tibcojre64\$($env:JRE_VERSION)"
    if (-not (Test-Path "$jre\bin\java.exe")) { throw "Bundled JRE not found at $jre" }
    Copy-Item -Path 'c:\tibco\tibcojre64' -Destination $dst -Recurse
}

# The installer writes the instance directory (config, logs, ...) at the instance location it was given.
$inst = @($env:RMS_DATA_DIR, "c:\tibco\rms-data\be\$short", 'c:\tibco\rms-data') |
    Where-Object { $_ -and (Test-Path (Join-Path $_ 'config\rms-secrets.properties')) } | Select-Object -First 1
if (-not $inst) {
    $f = Get-ChildItem -Path 'c:\tibco' -Recurse -Filter 'rms-secrets.properties' -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notlike "$beSrc\*" } | Select-Object -First 1
    if ($f) { $inst = Split-Path (Split-Path $f.FullName -Parent) -Parent }
}

$seedCfg = "$dst\rms-seed\config"
if ($inst) {
    Write-Host "INFO: RMS instance directory written by the installer: $inst"
    Copy-Item -Path "$inst\config" -Destination $seedCfg -Recurse
} else {
    Write-Host "WARN: no installer-written RMS instance directory found, seeding from the RMS product templates."
    if (-not (Test-Path "$beSrc\rms\config")) { throw "No RMS configuration found under $beSrc\rms\config" }
    Copy-Item -Path "$beSrc\rms\config" -Destination $seedCfg -Recurse
}

if ($useOpenJdk) {
    # Installer-written scripts and properties reference tibcojre64; point them at the OpenJDK directory.
    Get-ChildItem -Path $beDst, $seedCfg -Recurse -File -Include *.bat, *.cmd, *.tra, *.properties, *.ps1, *.env |
        Where-Object { Select-String -Path $_.FullName -SimpleMatch 'tibcojre64' -Quiet } |
        ForEach-Object {
            $c = [System.IO.File]::ReadAllText($_.FullName)
            [System.IO.File]::WriteAllText($_.FullName, $c.Replace('tibcojre64', 'openjdk'))
        }
}

# Keys generated while installing must not be baked into the image: put the template tokens back, every container
# generates its own on first start (run-rms.bat runs 'be-rms-server.bat init', which only acts on the tokens).
$secrets = "$seedCfg\rms-secrets.properties"
if (-not (Test-Path $secrets)) { throw "Secrets file $secrets not found" }
$tokens = [ordered]@{
    '%prod.smallrye.jwt.sign.key'     = '@@RMS_JWT_SIGN_KEY_BASE64_DER@@'
    '%prod.mp.jwt.verify.publickey'   = '@@RMS_JWT_PUBLIC_KEY_BASE64_DER@@'
    '%prod.rms.token.encryption.key'  = '@@RMS_TOKEN_ENCRYPTION_KEY_BASE64@@'
}
$out = foreach ($l in (Get-Content -LiteralPath $secrets)) {
    $hit = $false
    foreach ($k in $tokens.Keys) { if ($l.StartsWith("$k=")) { "$k=$($tokens[$k])"; $hit = $true; break } }
    if (-not $hit) { $l }
}
Set-Content -LiteralPath $secrets -Value $out -Encoding ASCII
$found = @($out | Where-Object { $_ -match '=@@RMS_(JWT_SIGN_KEY_BASE64_DER|JWT_PUBLIC_KEY_BASE64_DER|TOKEN_ENCRYPTION_KEY_BASE64)@@$' }).Count
if ($found -ne 3) { throw "Expected 3 template key tokens in $secrets but found $found" }

# nothing else of the install is needed at run time
Write-Host 'INFO: RMS image content staged in c:\_tibco'
