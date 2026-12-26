@echo off
REM ===========================================================================
REM File        : sql\02_muhammad\06_datapump_export.cmd
REM Owner       : Muhammad (Step 2 - Data, Security, Backup & Index Design)
REM Task        : A9 (Part 1) - Logical backup of the entire HOMEWORKU schema
REM               with operation log via Oracle Data Pump (expdp).
REM Run from    : Repo root on Windows host (Docker container oracle-bank up)
REM Prereq      : 06_backup_precheck.sql executed as SYSDBA (creates
REM               DIRECTORY HOMEWORK_BACKUP_DIR -> /opt/oracle/backup/homeworku)
REM Output      : outputs\02_muhammad\A9_datapump_export.log
REM Note        : Runs as SYSTEM (not HOMEWORKU) because HOMEWORKU's profile
REM               HOMEWORKPF enforces SESSIONS_PER_USER = 2 (task A5), while
REM               Data Pump opens 3 concurrent sessions (client + DM00 + DW00)
REM               and fails with ORA-02391 if invoked as HOMEWORKU directly.
REM               Backup .dmp files stay inside /opt/oracle/backup/homeworku
REM               (outside git). REUSE_DUMPFILES=YES makes re-runs safe.
REM               Set SYS_PASSWORD env var before running, e.g.:
REM                 set SYS_PASSWORD=<password>
REM ===========================================================================

setlocal
set "CONTAINER=oracle-bank"
set "BACKUP_DIR=/opt/oracle/backup/homeworku"
set "LOG_FILE=A9_datapump_export.log"

if "%SYS_PASSWORD%"=="" (
    echo [ERROR] Please set SYS_PASSWORD environment variable first.
    exit /b 1
)

echo [A9] Ensuring backup folder exists inside container %CONTAINER%...
docker exec -u oracle %CONTAINER% mkdir -p %BACKUP_DIR%
if errorlevel 1 (
    echo [ERROR] Failed to create %BACKUP_DIR% inside %CONTAINER%.
    exit /b 1
)

echo [A9] Running Data Pump schema export for HOMEWORKU (as SYSTEM)...
docker exec -u oracle %CONTAINER% expdp system/%SYS_PASSWORD%@//localhost:1521/FREEPDB1 ^
    SCHEMAS=HOMEWORKU ^
    DIRECTORY=HOMEWORK_BACKUP_DIR ^
    DUMPFILE=homeworku_%%U.dmp ^
    LOGFILE=%LOG_FILE% ^
    REUSE_DUMPFILES=YES
if errorlevel 1 (
    echo [ERROR] Data Pump export failed. Check %BACKUP_DIR%/%LOG_FILE% inside %CONTAINER%.
    exit /b 1
)

echo [A9] Copying export log to outputs\02_muhammad\%LOG_FILE%...
if not exist "outputs\02_muhammad" mkdir "outputs\02_muhammad"
docker cp %CONTAINER%:%BACKUP_DIR%/%LOG_FILE% "outputs\02_muhammad\%LOG_FILE%"
if errorlevel 1 (
    echo [ERROR] Failed to copy Data Pump log from container.
    exit /b 1
)

echo [A9] Export completed. Dump files remain in %CONTAINER%:%BACKUP_DIR%
echo [A9] Log saved to outputs\02_muhammad\%LOG_FILE%
endlocal
