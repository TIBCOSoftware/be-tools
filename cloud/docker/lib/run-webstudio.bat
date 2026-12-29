@echo off
@rem Copyright (c) 2026. Cloud Software Group, Inc.
@rem This file is subject to the license terms contained in the license file that is distributed with this file.
@rem
@rem Starts WebStudio (the Theia based browser IDE) that is shipped in the RMS container image for BE 6.5.0 and above on Windows.
@rem
@rem Run it from the RMS image instead of the default entrypoint (run-rms.bat), for example:
@rem   docker run -p 3000:3000 -e BE_RMS_SERVER_URL=http://rms:8081 -v <DATA_DIRECTORY>\data:c:\tibco\rms-data\data be-rms:6.5.0 run-webstudio.bat
@rem   (<DATA_DIRECTORY> is the host folder that is the RMS instance directory %RMS_DATA_DIR% of the RMS container)
@rem
@rem WebStudio opens the projects RMS checks out under <instance>\data\workspaces\<user>\<project>, so it must mount the
@rem data subdirectory of the RMS instance directory as the RMS container. Do not mount the whole instance directory: its
@rem config subdirectory holds rms-secrets.properties (JWT signing and token encryption keys), which a WebStudio session
@rem (it has a terminal) could read.
@rem
@rem Settings (environment variables):
@rem   BE_RMS_SERVER_URL      RMS server URL, for example http://rms:8081 (required to work with RMS projects)
@rem   BE_STUDIO_HOST         listen address, default 0.0.0.0
@rem   BE_STUDIO_PORT         listen port, default 3000
@rem   BE_STUDIO_DEPLOYMENT   default shared
@rem   WEBSTUDIO_WORKSPACE    workspace folder opened at start, default c:\workspace
setlocal enabledelayedexpansion

if "%BE_HOME%" EQU "" (
	echo [ERROR] BE_HOME is not set
	exit /b 1
)
set "BE_HOME=%BE_HOME:/=\%"
set "WEBSTUDIO_LAUNCHER=%BE_HOME%\webstudio\bin\webstudio.cmd"

if not exist "%WEBSTUDIO_LAUNCHER%" (
	echo [ERROR] WebStudio launcher [%WEBSTUDIO_LAUNCHER%] not found. The image was built without the WebStudio feature.
	exit /b 1
)

if "%BE_RMS_SERVER_URL%" EQU "" echo WARN: BE_RMS_SERVER_URL is not set. WebStudio will start without an RMS server.

if "%BE_STUDIO_HOST%" EQU "" set "BE_STUDIO_HOST=0.0.0.0"
if "%BE_STUDIO_PORT%" EQU "" set "BE_STUDIO_PORT=3000"
if "%BE_STUDIO_DEPLOYMENT%" EQU "" set "BE_STUDIO_DEPLOYMENT=shared"
if "%WEBSTUDIO_WORKSPACE%" EQU "" set "WEBSTUDIO_WORKSPACE=c:\workspace"

if not exist "%WEBSTUDIO_WORKSPACE%" mkdir "%WEBSTUDIO_WORKSPACE%"
if not exist "%WEBSTUDIO_WORKSPACE%" (
	echo [ERROR] Cannot create [%WEBSTUDIO_WORKSPACE%].
	exit /b 1
)

call "%WEBSTUDIO_LAUNCHER%" "%WEBSTUDIO_WORKSPACE%"
exit /b %ERRORLEVEL%
