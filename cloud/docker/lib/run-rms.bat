@echo off
@rem Copyright (c) 2026. Cloud Software Group, Inc.
@rem This file is subject to the license terms contained in the license file that is distributed with this file.
@rem
@rem Entrypoint of the RMS container image for BE 6.5.0 and above (Quarkus based RMS) on Windows.
@rem
@rem The instance directory (%RMS_DATA_DIR%) is expected to be a volume. On first start it is seeded from the configuration
@rem shipped in the image and a fresh JWT key pair and token encryption key are generated (be-rms-server.bat init), so no
@rem two containers started from the same image share secrets. Existing files in the instance directory are never
@rem overwritten.
@rem
@rem Everything else is plain RMS configuration: set RMS_DB_HOST, RMS_DB_PORT, RMS_DB_NAME, RMS_DB_USER, RMS_DB_SCHEMA or any
@rem Quarkus property as an environment variable (QUARKUS_DATASOURCE_PASSWORD, RMS_BOOTSTRAP_ADMIN_PASSWORD,
@rem TIB_ACTIVATION, ...). Environment variables outrank the properties files.
setlocal enabledelayedexpansion

if "%RMS_DATA_DIR%" EQU "" (
	echo [ERROR] RMS_DATA_DIR is not set
	exit /b 1
)
if "%RMS_SEED_DIR%" EQU "" set "RMS_SEED_DIR=c:\tibco\rms-seed"

:: normalize the forward slashes of the image environment for the cmd commands below
set "RMS_DATA_DIR=%RMS_DATA_DIR:/=\%"
set "RMS_SEED_DIR=%RMS_SEED_DIR:/=\%"
set "RMS_CONF_DIR=%RMS_DATA_DIR%\config"
set "RMS_SECRETS_FILE=%RMS_CONF_DIR%\rms-secrets.properties"

for %%d in (config logs data\repos data\workspaces data\ear data\builds) do (
	if not exist "%RMS_DATA_DIR%\%%d" mkdir "%RMS_DATA_DIR%\%%d"
	if not exist "%RMS_DATA_DIR%\%%d" (
		echo [ERROR] Cannot create [%RMS_DATA_DIR%\%%d]. Check the permissions of the volume mounted at [%RMS_DATA_DIR%].
		exit /b 1
	)
)

:: seed the configuration without overwriting what the operator already provided
if exist "%RMS_SEED_DIR%\config" (
	for %%f in ("%RMS_SEED_DIR%\config\*") do (
		if not exist "%RMS_CONF_DIR%\%%~nxf" copy "%%f" "%RMS_CONF_DIR%\" > NUL
	)
)

if not exist "%RMS_SECRETS_FILE%" (
	echo [ERROR] Secrets file [%RMS_SECRETS_FILE%] not found. Mount a complete config directory or remove the partial one.
	exit /b 1
)

:: generate the secrets while any of the three template key tokens is still in the secrets file (findstr /C matches any)
findstr /C:"@@RMS_JWT_SIGN_KEY_BASE64_DER@@" /C:"@@RMS_JWT_PUBLIC_KEY_BASE64_DER@@" /C:"@@RMS_TOKEN_ENCRYPTION_KEY_BASE64@@" "%RMS_SECRETS_FILE%" > NUL
if not errorlevel 1 (
	echo INFO: Generating RMS JWT key pair and token encryption key.
	call "%BE_HOME%\rms\bin\be-rms-server.bat" init
	if errorlevel 1 (
		echo [ERROR] be-rms-server.bat init failed.
		exit /b 1
	)
)

:: The installer pins rms.license.sources to https://localhost:7070/ in application-prod.properties, which stops the jar
:: from reading TIB_ACTIVATION. Environment variables outrank the properties files, so hand the value over explicitly.
if defined TIB_ACTIVATION if not defined RMS_LICENSE_SOURCES set "RMS_LICENSE_SOURCES=%TIB_ACTIVATION%"

:: RMS forks Maven for EAR builds and deploy
set "PATH=c:\maven\bin;%PATH%"

call "%BE_HOME%\rms\bin\be-rms-server.bat" run
exit /b %ERRORLEVEL%
