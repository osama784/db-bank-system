-- ============================================================================
-- File        : sql/05_amjad/14_controlfile_check.sql
-- Owner       : Amjad (Step 5)
-- Task        : A2 inspect control files at MOUNT
-- Run as      : SYSDBA on CDB$ROOT via OS auth (control files belong to the CDB):
--               docker exec -i oracle-bank sqlplus -S / as sysdba "@/work/sql/05_amjad/14_controlfile_check.sql"
-- WARNING     : bounces the instance. Nobody else should be connected.
-- After       : database is OPEN; PDB FREEPDB1 is opened READ WRITE
-- Rerun       : not idempotent by nature (bounces the instance); safe when no
--               other session is connected
-- Output      : /work/outputs/05_amjad/A2_controlfile_mount.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON
WHENEVER SQLERROR CONTINUE

SPOOL /work/outputs/05_amjad/A2_controlfile_mount.txt
PROMPT ============================================================================
PROMPT A2 - Inspect control files at MOUNT (CDB$ROOT, SYSDBA)
PROMPT ============================================================================

PROMPT Current open mode before shutdown:
SELECT name, open_mode, database_role FROM v$database;
SELECT name, open_mode FROM v$pdbs;

SHUTDOWN IMMEDIATE
STARTUP MOUNT

PROMPT
PROMPT Instance is mounted. Control files are open; the database is not.
SELECT status FROM v$instance;
SELECT name, open_mode FROM v$database;

PROMPT
PROMPT CONTROL_FILES parameter:
SHOW PARAMETER control_files

PROMPT
PROMPT V$CONTROLFILE:
COLUMN name FORMAT A80
COLUMN status FORMAT A10
SELECT name, status, is_recovery_dest_file, block_size, file_size_blks
FROM   v$controlfile;

PROMPT
PROMPT V$DATABASE control-file metadata while mounted:
SELECT controlfile_type, controlfile_sequence#, controlfile_created, checkpoint_change#
FROM   v$database;

PROMPT
PROMPT V$CONTROLFILE_RECORD_SECTION:
COLUMN type FORMAT A28
SELECT type, record_size, records_total, records_used
FROM   v$controlfile_record_section
ORDER  BY type;

PROMPT
PROMPT Normal-user connect while the database is not open (expected failure):
CONNECT homeworku/Homework2026@//localhost:1521/FREEPDB1

PROMPT
PROMPT Reconnect as SYSDBA and open the database to all users:
CONNECT / AS SYSDBA
ALTER DATABASE OPEN;
ALTER PLUGGABLE DATABASE ALL OPEN;
ALTER SESSION SET CONTAINER = FREEPDB1;

PROMPT
PROMPT Health check after OPEN:
SELECT name, open_mode FROM v$database;
SELECT name, open_mode FROM v$pdbs;

PROMPT
PROMPT A2 finished. Database must be OPEN, not MOUNT.
SPOOL OFF
EXIT
