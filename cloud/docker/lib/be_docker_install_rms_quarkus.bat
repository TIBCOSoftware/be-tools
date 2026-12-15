@echo off
@rem Copyright (c) 2026. Cloud Software Group, Inc.
@rem This file is subject to the license terms contained in the license file that is distributed with this file.
@rem
@rem Installs BE (with the Quarkus RMS of BE 6.5.0 and above) from the Windows installers and stages what the RMS image
@rem needs in c:\_tibco (see prepare_rms_quarkus.ps1).
setlocal enabledelayedexpansion

powershell -Command "mkdir c:\tibco -ErrorAction Ignore | out-null"
cd /d c:/working
powershell -Command "rm -Recurse -Force 'c:/working/installer' -ErrorAction Ignore | out-null"

echo Extracting BusinessEvents %BE_PRODUCT_VERSION%
powershell -Command "Get-ChildItem c:/working | Where{$_.Name -Match '^TIB_businessevents-.*_[0-9]\.[0-9]\.[0-9]_win.*'} | expand-archive -DestinationPath c:/working/installer -force"
cd /d c:/working/installer

echo Installing BusinessEvents %BE_PRODUCT_VERSION% ...
TIBCOUniversalInstaller-x86-64.exe -silent
:: Wait for installation to complete, check every 2sec.
powershell -Command "while (Get-Process TIBCOUniversalInstaller-x86-64 -ErrorAction SilentlyContinue) { Start-Sleep 2 }"

if not exist "c:\tibco\be\%BE_SHORT_VERSION%\rms" (
	echo ERROR: c:\tibco\be\%BE_SHORT_VERSION%\rms not found. The installer did not install the Rules Management Server.
	exit /b 1
)

:: Backup installer exe file, needed while installing HFs
powershell -Command "Copy-Item 'c:\working\installer\TIBCOUniversalInstaller-x86-64.exe' -Destination 'c:\working'"

:: Install BE HF
cd /d c:/working
powershell -Command "Get-ChildItem -Path 'c:\working\installer' -exclude TIBCOUniversalInstaller-x86-64.exe | Remove-Item -Recurse -force"
powershell -Command "Get-ChildItem c:/working | Where{$_.Name -Match '^TIB_businessevents-.*[0-9]\.[0-9]\.[0-9]_HF.*_win.*'} | expand-archive -DestinationPath c:/working/installer -force"
if exist c:/working/installer/TIBCOUniversalInstaller*.silent (
	echo Extracting BusinessEvents HF
	cd /d c:/working/installer
	echo Installing BusinessEvents HF ...
	TIBCOUniversalInstaller-x86-64.exe -silent
	powershell -Command "while (Get-Process TIBCOUniversalInstaller-x86-64 -ErrorAction SilentlyContinue) { Start-Sleep 2 }"
)

cd /d c:/working
powershell -NoProfile -ExecutionPolicy Bypass -File c:\working\prepare_rms_quarkus.ps1
if errorlevel 1 exit /b 1
exit /b 0
