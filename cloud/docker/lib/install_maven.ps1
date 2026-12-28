# Copyright (c) 2026. Cloud Software Group, Inc.
# This file is subject to the license terms contained in the license file that is distributed with this file.
#
# Installs Apache Maven ($env:MAVEN_VERSION) into c:\maven after verifying its sha512 checksum.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$v = $env:MAVEN_VERSION
if (-not $v) { throw 'MAVEN_VERSION is not set' }
$base = "https://archive.apache.org/dist/maven/maven-3/$v/binaries/apache-maven-$v-bin.zip"
$zip = 'c:\maven.zip'

Invoke-WebRequest -UseBasicParsing -Uri $base -OutFile $zip
$expected = ((Invoke-WebRequest -UseBasicParsing -Uri "$base.sha512").Content -split '\s+')[0].Trim().ToLower()
$actual = (Get-FileHash -Algorithm SHA512 -Path $zip).Hash.ToLower()
if ($expected -ne $actual) { throw "Maven checksum mismatch: expected $expected but got $actual" }

Expand-Archive -Path $zip -DestinationPath c:\ -Force
Rename-Item -Path "c:\apache-maven-$v" -NewName maven
Remove-Item $zip -Force
# mvn needs a JDK to report its version; RMS_JAVA_HOME is set in the image environment
$env:JAVA_HOME = ($env:RMS_JAVA_HOME -replace '/', '\')
& c:\maven\bin\mvn.cmd -v
if ($LASTEXITCODE -ne 0) { throw "mvn -v failed with exit code $LASTEXITCODE" }
