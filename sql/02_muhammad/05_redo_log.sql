-- ============================================================================
-- File        : sql/02_muhammad/05_redo_log.sql
-- Owner       : Muhammad (Step 2 - Data, Security, Backup & Index Design)
-- Task        : A8 - Force Oracle to switch from the current Redo Log group to
--                    the next one, and display Redo Log status before & after.
-- Run as      : SYSDBA on CDB ROOT (docker exec -i oracle-bank sqlplus -S / as sysdba)
--               NOTE: In multitenant Oracle 23ai, ALTER SYSTEM SWITCH LOGFILE
--               raises ORA-65040 inside a PDB; it MUST run in the CDB root.
-- Prereq      : Database open; coordinate so no other session is mid-demo.
-- Rerun       : safe (advances the log sequence by 1)
-- Output      : /work/outputs/02_muhammad/A8_redo_before_after.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON

SPOOL /work/outputs/02_muhammad/A8_redo_before_after.txt

PROMPT ============================================================================
PROMPT A8 - Redo Log Status and Forced Log Switch
PROMPT ============================================================================

PROMPT
PROMPT [1] Database log mode
SELECT name, log_mode, open_mode FROM v$database;

PROMPT
PROMPT [2] Physical Redo Log members (V$LOGFILE)
COLUMN member FORMAT A60
SELECT group#, status, type, member
FROM   v$logfile
ORDER  BY group#, member;

PROMPT
PROMPT [3] Redo Log groups BEFORE switch (V$LOG)
SELECT group#,
       thread#,
       sequence#,
       ROUND(bytes / 1024 / 1024, 2) AS size_mb,
       members,
       archived,
       status
FROM   v$log
ORDER  BY group#;

PROMPT
PROMPT [4] Forcing checkpoint and log switch
ALTER SYSTEM CHECKPOINT;
ALTER SYSTEM SWITCH LOGFILE;

PROMPT
PROMPT [5] Redo Log groups AFTER switch (V$LOG)
PROMPT     Verify: CURRENT moved to the next group and SEQUENCE# increased by 1.
SELECT group#,
       thread#,
       sequence#,
       ROUND(bytes / 1024 / 1024, 2) AS size_mb,
       members,
       archived,
       status
FROM   v$log
ORDER  BY group#;

PROMPT
PROMPT [6] Archived Log proof (V$ARCHIVED_LOG - last 5 entries)
PROMPT     Note: On Oracle 12c+/23ai, V$LOG.ARCHIVED may show NO in some views;
PROMPT     V$ARCHIVED_LOG and V$LOG_HISTORY prove archival in ARCHIVELOG mode.
COLUMN name FORMAT A72
SELECT sequence#,
       TO_CHAR(first_time, 'YYYY-MM-DD HH24:MI:SS') AS first_time,
       TO_CHAR(next_time,  'YYYY-MM-DD HH24:MI:SS') AS next_time,
       name
FROM   (
         SELECT sequence#, first_time, next_time, name
         FROM   v$archived_log
         WHERE  name IS NOT NULL
         ORDER  BY sequence# DESC
       )
WHERE  ROWNUM <= 5
ORDER  BY sequence#;

PROMPT
PROMPT [7] Recent log history (V$LOG_HISTORY - last 5 entries)
SELECT sequence#,
       first_change#,
       next_change#,
       TO_CHAR(first_time, 'YYYY-MM-DD HH24:MI:SS') AS first_time
FROM   (
         SELECT sequence#, first_change#, next_change#, first_time
         FROM   v$log_history
         ORDER  BY sequence# DESC
       )
WHERE  ROWNUM <= 5
ORDER  BY sequence#;

PROMPT
PROMPT A8 redo log switch complete.
SPOOL OFF
EXIT
