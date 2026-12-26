-- ============================================================================
-- File        : sql/02_muhammad/06_backup_precheck.sql
-- Owner       : Muhammad (Step 2 - Data, Security, Backup & Index Design)
-- Task        : A9 - Precheck before Data Pump & RMAN backups:
--                    1) confirm ARCHIVELOG mode
--                    2) confirm all HOMEWORKU segments live in HOMEWORKTS
--                    3) create directory object HOMEWORK_BACKUP_DIR + grants
-- Run as      : SYSDBA, connected to pluggable database FREEPDB1
-- Prereq      : Container folder /opt/oracle/backup/homeworku must exist and
--               be writable by the oracle OS user before running expdp:
--                 docker exec -u oracle oracle-bank mkdir -p /opt/oracle/backup/homeworku
-- Rerun       : safe (CREATE OR REPLACE DIRECTORY, idempotent GRANT)
-- Outputs     : /work/outputs/02_muhammad/A9_log_mode.txt
--               /work/outputs/02_muhammad/A9_segments_by_tablespace.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON

-- Backup directory inside the container (single place to change if needed).
-- Kept outside the git repo so .dmp files are never committed.
SET DEFINE ^
DEFINE backup_dir = /opt/oracle/backup/homeworku

-- ----------------------------------------------------------------------------
-- 1) Log mode check
-- ----------------------------------------------------------------------------
SPOOL /work/outputs/02_muhammad/A9_log_mode.txt
PROMPT ============================================================================
PROMPT A9 Precheck 1 - Database Log Mode and PDB Status
PROMPT ============================================================================

SELECT name, log_mode, open_mode FROM v$database;
SELECT name, open_mode FROM v$pdbs;

SPOOL OFF

-- ----------------------------------------------------------------------------
-- 2) Segments per tablespace for HOMEWORKU + directory object setup
-- ----------------------------------------------------------------------------
SPOOL /work/outputs/02_muhammad/A9_segments_by_tablespace.txt
PROMPT ============================================================================
PROMPT A9 Precheck 2 - HOMEWORKU Segments by Tablespace and Directory Object
PROMPT ============================================================================

PROMPT
PROMPT [1] All HOMEWORKU segments (expected: all rows in HOMEWORKTS only)
SELECT segment_type,
       tablespace_name,
       COUNT(*)                        AS segment_count,
       ROUND(SUM(bytes) / 1048576, 2)  AS size_mb
FROM   dba_segments
WHERE  owner = 'HOMEWORKU'
GROUP  BY segment_type, tablespace_name
ORDER  BY tablespace_name, segment_type;

PROMPT
PROMPT [2] Count of HOMEWORKU segments outside HOMEWORKTS (expected: 0)
SELECT COUNT(*) AS segments_outside_homeworkts
FROM   dba_segments
WHERE  owner = 'HOMEWORKU'
AND    tablespace_name <> 'HOMEWORKTS';

PROMPT
PROMPT [3] Verify HOMEWORK_OTHER lives in USERS (NOT HOMEWORKTS)
SELECT owner,
       tablespace_name,
       COUNT(*) AS segment_count
FROM   dba_segments
WHERE  owner = 'HOMEWORK_OTHER'
GROUP  BY owner, tablespace_name
ORDER  BY owner, tablespace_name;

PROMPT
PROMPT [4] Create/replace directory object HOMEWORK_BACKUP_DIR and grant to HOMEWORKU
CREATE OR REPLACE DIRECTORY homework_backup_dir AS '^backup_dir';
GRANT READ, WRITE ON DIRECTORY homework_backup_dir TO homeworku;

COLUMN directory_name FORMAT A24
COLUMN directory_path FORMAT A45
SELECT owner, directory_name, directory_path
FROM   dba_directories
WHERE  directory_name = 'HOMEWORK_BACKUP_DIR';

PROMPT
PROMPT [5] Confirm directory privileges granted to HOMEWORKU
SELECT grantee, table_name AS directory_name, privilege
FROM   dba_tab_privs
WHERE  grantee = 'HOMEWORKU'
AND    table_name = 'HOMEWORK_BACKUP_DIR'
ORDER  BY privilege;

PROMPT
PROMPT A9 precheck complete.
SPOOL OFF

SET DEFINE OFF
EXIT
