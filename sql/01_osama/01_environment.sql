-- ============================================================================
-- File        : sql/01_osama/01_environment.sql
-- Owner       : Osama  (Step 1 - Foundation)
-- Tasks       : A1  permanent tablespace HOMEWORKTS (3 datafiles = 1000 MB,
--                   AUTOEXTEND ON NEXT 10M MAXSIZE 2000M each)
--               A4  temporary tablespace HOMEWORKTEMP (200 MB) and make it
--                   the database default temporary tablespace
--               A5  profile HOMEWORKPF (password change every 30 days, lock
--                   for 1 day after 3 failed logins, disconnect after 15
--                   minutes idle, max 2 sessions) + RESOURCE_LIMIT = TRUE
--               A6  user HOMEWORKU (default tablespace HOMEWORKTS, quota 100M,
--                   profile HOMEWORKPF; only CREATE SESSION + CREATE TABLE
--                   + CREATE SEQUENCE - the last one is required by Oracle
--                   to create IDENTITY columns, see the note in A6 below)
-- Run as      : SYSDBA, connected to the pluggable database FREEPDB1
-- Prereq      : Docker container oracle-bank is up (sql/00_INSTALL_RUNBOOK.md)
-- Rerun       : safe - every step checks the data dictionary first
-- Output      : /work/outputs/01_osama/A1_*.txt, A4_*.txt, A5_*.txt, A6_*.txt
--               (/work is the repository root bind-mounted into the container)
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON
SET VERIFY OFF

-- ----------------------------------------------------------------------------
-- Datafile directory: the SINGLE place to change.
-- It must be a directory that exists inside the container and is writable by
-- the Oracle owner (it lies inside the persistent Docker volume).
-- '^' is used as SQL*Plus substitution prefix (instead of '&') so that '&'
-- stays an ordinary character everywhere in this script. It is turned OFF at
-- the end of the file.
-- ----------------------------------------------------------------------------
SET DEFINE ^
DEFINE data_dir = /opt/oracle/oradata/FREE/FREEPDB1

-- ############################################################################
-- A1 - Permanent tablespace HOMEWORKTS
--      3 datafiles: 400M + 300M + 300M = 1000 MB initial size,
--      each AUTOEXTEND ON NEXT 10M MAXSIZE 2000M
-- ############################################################################
SPOOL /work/outputs/01_osama/A1_tablespace_created.txt
PROMPT ============================================================================
PROMPT A1 - Tablespace HOMEWORKTS (1000 MB, 3 datafiles, autoextend 10M / max 2000M)
PROMPT Run as SYSDBA on pluggable database FREEPDB1
PROMPT ============================================================================

DECLARE
  c_data_dir CONSTANT VARCHAR2(128) := '^data_dir';
  v_n        NUMBER;
  v_sql      VARCHAR2(1000);
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_tablespaces WHERE tablespace_name = 'HOMEWORKTS';
  IF v_n > 0 THEN
    DBMS_OUTPUT.PUT_LINE('[A1] HOMEWORKTS already exists - CREATE TABLESPACE skipped (re-run safe).');
  ELSE
    -- On Oracle Database Free 23ai, CREATE TABLESPACE defaults to a BIGFILE
    -- tablespace (verified on 23.9), which accepts only one datafile
    -- (ORA-32774). SMALLFILE is stated explicitly to allow three datafiles.
    v_sql := 'CREATE SMALLFILE TABLESPACE homeworkts DATAFILE '
          || '''' || c_data_dir || '/homeworkts01.dbf'' SIZE 400M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M, '
          || '''' || c_data_dir || '/homeworkts02.dbf'' SIZE 300M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M, '
          || '''' || c_data_dir || '/homeworkts03.dbf'' SIZE 300M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M';
    EXECUTE IMMEDIATE v_sql;
    DBMS_OUTPUT.PUT_LINE('[A1] Executed: CREATE SMALLFILE TABLESPACE homeworkts DATAFILE');
    DBMS_OUTPUT.PUT_LINE('       ' || c_data_dir || '/homeworkts01.dbf  SIZE 400M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M');
    DBMS_OUTPUT.PUT_LINE('       ' || c_data_dir || '/homeworkts02.dbf  SIZE 300M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M');
    DBMS_OUTPUT.PUT_LINE('       ' || c_data_dir || '/homeworkts03.dbf  SIZE 300M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M');
    DBMS_OUTPUT.PUT_LINE('[A1] Tablespace HOMEWORKTS created (400M + 300M + 300M = 1000 MB).');
  END IF;
END;
/

PROMPT
PROMPT A1 proof 1: DBA_DATA_FILES for HOMEWORKTS (size, autoextend, next, max)
CLEAR COLUMNS
COLUMN file_name      FORMAT A56
COLUMN size_mb        FORMAT 99990.00
COLUMN next_mb        FORMAT 99990.00
COLUMN max_mb         FORMAT 99990.00
SELECT f.file_name,
       ROUND(f.bytes / 1048576, 2)                              AS size_mb,
       f.autoextensible,
       ROUND(f.increment_by * t.block_size / 1048576, 2)        AS next_mb,
       ROUND(f.maxbytes / 1048576, 2)                           AS max_mb
FROM   dba_data_files f
JOIN   dba_tablespaces t ON t.tablespace_name = f.tablespace_name
WHERE  f.tablespace_name = 'HOMEWORKTS'
ORDER  BY f.file_id;

PROMPT
PROMPT A1 proof 2: total initial size = 1000 MB, 3 datafiles, all autoextend
SELECT COUNT(*)                                                   AS datafile_count,
       ROUND(SUM(f.bytes) / 1048576, 2)                           AS total_size_mb,
       MIN(f.autoextensible)                                      AS all_autoextend,
       ROUND(MIN(f.increment_by * t.block_size) / 1048576, 2)     AS next_mb_each,
       ROUND(MAX(f.maxbytes) / 1048576, 2)                        AS max_mb_each
FROM   dba_data_files f
JOIN   dba_tablespaces t ON t.tablespace_name = f.tablespace_name
WHERE  f.tablespace_name = 'HOMEWORKTS';

PROMPT
PROMPT A1 proof 3: DBA_TABLESPACES for HOMEWORKTS
SELECT tablespace_name, contents, status, block_size, logging,
       extent_management, allocation_type, segment_space_management
FROM   dba_tablespaces
WHERE  tablespace_name = 'HOMEWORKTS';
SPOOL OFF

-- ############################################################################
-- A4 - Temporary tablespace HOMEWORKTEMP (200 MB) + database default
-- ############################################################################
SPOOL /work/outputs/01_osama/A4_temp_default.txt
PROMPT ============================================================================
PROMPT A4 - Temporary tablespace HOMEWORKTEMP (200 MB) as database default
PROMPT Run as SYSDBA on pluggable database FREEPDB1
PROMPT ============================================================================

DECLARE
  c_data_dir CONSTANT VARCHAR2(128) := '^data_dir';
  v_n        NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_tablespaces WHERE tablespace_name = 'HOMEWORKTEMP';
  IF v_n > 0 THEN
    DBMS_OUTPUT.PUT_LINE('[A4] HOMEWORKTEMP already exists - CREATE TEMPORARY TABLESPACE skipped (re-run safe).');
  ELSE
    EXECUTE IMMEDIATE 'CREATE TEMPORARY TABLESPACE homeworktemp TEMPFILE '''
                   || c_data_dir || '/homeworktemp01.dbf'' SIZE 200M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M';
    DBMS_OUTPUT.PUT_LINE('[A4] Executed: CREATE TEMPORARY TABLESPACE homeworktemp TEMPFILE ' || c_data_dir || '/homeworktemp01.dbf');
    DBMS_OUTPUT.PUT_LINE('       SIZE 200M AUTOEXTEND ON NEXT 10M MAXSIZE 2000M');
    DBMS_OUTPUT.PUT_LINE('[A4] Temporary tablespace HOMEWORKTEMP created.');
  END IF;
  SELECT COUNT(*) INTO v_n
  FROM   database_properties
  WHERE  property_name = 'DEFAULT_TEMP_TABLESPACE'
  AND    property_value = 'HOMEWORKTEMP';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER DATABASE DEFAULT TEMPORARY TABLESPACE homeworktemp';
    DBMS_OUTPUT.PUT_LINE('[A4] Executed: ALTER DATABASE DEFAULT TEMPORARY TABLESPACE homeworktemp;');
  ELSE
    DBMS_OUTPUT.PUT_LINE('[A4] HOMEWORKTEMP is already the database default temporary tablespace - ALTER skipped (re-run safe).');
  END IF;
END;
/

PROMPT
PROMPT A4 proof 1: DBA_TEMP_FILES for HOMEWORKTEMP
CLEAR COLUMNS
COLUMN file_name FORMAT A56
COLUMN size_mb   FORMAT 99990.00
COLUMN next_mb   FORMAT 99990.00
COLUMN max_mb    FORMAT 99990.00
SELECT f.file_name,
       ROUND(f.bytes / 1048576, 2)                        AS size_mb,
       f.autoextensible,
       ROUND(f.increment_by * t.block_size / 1048576, 2)  AS next_mb,
       ROUND(f.maxbytes / 1048576, 2)                     AS max_mb
FROM   dba_temp_files f
JOIN   dba_tablespaces t ON t.tablespace_name = f.tablespace_name
WHERE  f.tablespace_name = 'HOMEWORKTEMP';

PROMPT
PROMPT A4 proof 2: DBA_TABLESPACES for HOMEWORKTEMP
SELECT tablespace_name, contents, status, block_size, extent_management, allocation_type
FROM   dba_tablespaces
WHERE  tablespace_name = 'HOMEWORKTEMP';

PROMPT
PROMPT A4 proof 3: database default temporary tablespace
CLEAR COLUMNS
COLUMN property_name  FORMAT A28
COLUMN property_value FORMAT A20
SELECT property_name, property_value
FROM   database_properties
WHERE  property_name = 'DEFAULT_TEMP_TABLESPACE';
SPOOL OFF

-- ############################################################################
-- A5 - Profile HOMEWORKPF + RESOURCE_LIMIT = TRUE
--      PASSWORD_GRACE_TIME 0 -> the password expires exactly at day 30
--      (no grace period), matching "change the password every 30 days".
-- ############################################################################
SPOOL /work/outputs/01_osama/A5_profile_limits.txt
PROMPT ============================================================================
PROMPT A5 - Profile HOMEWORKPF and resource limits enforcement
PROMPT Run as SYSDBA on pluggable database FREEPDB1
PROMPT ============================================================================

DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_profiles WHERE profile = 'HOMEWORKPF';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE 'CREATE PROFILE homeworkpf LIMIT '
                   || 'PASSWORD_LIFE_TIME 30 PASSWORD_GRACE_TIME 0 '
                   || 'FAILED_LOGIN_ATTEMPTS 3 PASSWORD_LOCK_TIME 1 '
                   || 'IDLE_TIME 15 SESSIONS_PER_USER 2';
    DBMS_OUTPUT.PUT_LINE('[A5] Executed: CREATE PROFILE homeworkpf LIMIT PASSWORD_LIFE_TIME 30 PASSWORD_GRACE_TIME 0');
    DBMS_OUTPUT.PUT_LINE('       FAILED_LOGIN_ATTEMPTS 3 PASSWORD_LOCK_TIME 1 IDLE_TIME 15 SESSIONS_PER_USER 2');
    DBMS_OUTPUT.PUT_LINE('[A5] Profile HOMEWORKPF created.');
  ELSE
    EXECUTE IMMEDIATE 'ALTER PROFILE homeworkpf LIMIT '
                   || 'PASSWORD_LIFE_TIME 30 PASSWORD_GRACE_TIME 0 '
                   || 'FAILED_LOGIN_ATTEMPTS 3 PASSWORD_LOCK_TIME 1 '
                   || 'IDLE_TIME 15 SESSIONS_PER_USER 2';
    DBMS_OUTPUT.PUT_LINE('[A5] Profile HOMEWORKPF already existed - limits re-applied with ALTER PROFILE.');
  END IF;
  EXECUTE IMMEDIATE 'ALTER SYSTEM SET RESOURCE_LIMIT = TRUE SCOPE = BOTH';
  DBMS_OUTPUT.PUT_LINE('[A5] Executed: ALTER SYSTEM SET RESOURCE_LIMIT = TRUE SCOPE = BOTH;');
END;
/

PROMPT
PROMPT A5 proof 1: all limits of HOMEWORKPF
CLEAR COLUMNS
COLUMN resource_name FORMAT A26
COLUMN limit         FORMAT A16
SELECT resource_name, limit
FROM   dba_profiles
WHERE  profile = 'HOMEWORKPF'
ORDER  BY resource_name;

PROMPT
PROMPT A5 proof 2: RESOURCE_LIMIT parameter (TRUE = profile limits enforced)
COLUMN name  FORMAT A20
COLUMN value FORMAT A10
SELECT name, value
FROM   v$parameter
WHERE  name = 'resource_limit';
SPOOL OFF

-- ############################################################################
-- A6 - User HOMEWORKU: default tablespace HOMEWORKTS, quota 100M, profile
--      HOMEWORKPF, and only the minimal system privileges needed:
--      CREATE SESSION, CREATE TABLE, and CREATE SEQUENCE.
--      NOTE: CREATE SEQUENCE is required by Oracle to create the IDENTITY
--      columns of the schema (every IDENTITY column creates an internal
--      sequence); without it the canonical DDL fails with ORA-01031.
-- ############################################################################
SPOOL /work/outputs/01_osama/A6_user_properties.txt
PROMPT ============================================================================
PROMPT A6 - User HOMEWORKU (created / reset and verified)
PROMPT Run as SYSDBA on pluggable database FREEPDB1
PROMPT ============================================================================

DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_users WHERE username = 'HOMEWORKU';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE 'CREATE USER homeworku IDENTIFIED BY Homework2026 '
                   || 'DEFAULT TABLESPACE homeworkts TEMPORARY TABLESPACE homeworktemp '
                   || 'QUOTA 100M ON homeworkts PROFILE homeworkpf ACCOUNT UNLOCK';
    DBMS_OUTPUT.PUT_LINE('[A6] Executed: CREATE USER homeworku IDENTIFIED BY Homework2026');
    DBMS_OUTPUT.PUT_LINE('       DEFAULT TABLESPACE homeworkts TEMPORARY TABLESPACE homeworktemp');
    DBMS_OUTPUT.PUT_LINE('       QUOTA 100M ON homeworkts PROFILE homeworkpf ACCOUNT UNLOCK;');
    DBMS_OUTPUT.PUT_LINE('[A6] User HOMEWORKU created.');
  ELSE
    EXECUTE IMMEDIATE 'ALTER USER homeworku IDENTIFIED BY Homework2026 '
                   || 'DEFAULT TABLESPACE homeworkts TEMPORARY TABLESPACE homeworktemp '
                   || 'QUOTA 100M ON homeworkts PROFILE homeworkpf ACCOUNT UNLOCK';
    DBMS_OUTPUT.PUT_LINE('[A6] User HOMEWORKU already existed - properties reset with ALTER USER.');
  END IF;
  EXECUTE IMMEDIATE 'GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE TO homeworku';
  DBMS_OUTPUT.PUT_LINE('[A6] Executed: GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE TO homeworku;');
  DBMS_OUTPUT.PUT_LINE('[A6] Note: CREATE SEQUENCE is required by Oracle to create IDENTITY columns (internal sequence).');
  DBMS_OUTPUT.PUT_LINE('[A6] Done - these are the only system privileges granted directly to HOMEWORKU.');
END;
/

PROMPT
PROMPT A6 proof 1: DBA_USERS (default ts, temp ts, profile, status)
CLEAR COLUMNS
COLUMN username           FORMAT A12
COLUMN default_tablespace FORMAT A18
COLUMN temporary_tablespace FORMAT A20
COLUMN profile            FORMAT A14
COLUMN account_status     FORMAT A16
SELECT username, default_tablespace, temporary_tablespace, profile, account_status
FROM   dba_users
WHERE  username = 'HOMEWORKU';
SPOOL OFF

SPOOL /work/outputs/01_osama/A6_user_quota.txt
PROMPT ============================================================================
PROMPT A6 - Storage quota of HOMEWORKU (100 MB on HOMEWORKTS)
PROMPT ============================================================================
CLEAR COLUMNS
COLUMN tablespace_name FORMAT A18
COLUMN quota_mb        FORMAT 999,990.00
COLUMN used_mb         FORMAT 990.00
SELECT tablespace_name,
       bytes,
       ROUND(bytes / 1048576, 2)      AS used_mb,
       max_bytes,
       ROUND(max_bytes / 1048576, 2)  AS quota_mb,
       blocks,
       max_blocks
FROM   dba_ts_quotas
WHERE  username = 'HOMEWORKU'
ORDER  BY tablespace_name;
SPOOL OFF

SPOOL /work/outputs/01_osama/A6_user_privs.txt
PROMPT ============================================================================
PROMPT A6 - System privileges of HOMEWORKU (only CREATE SESSION, CREATE TABLE, CREATE SEQUENCE)
PROMPT ============================================================================
CLEAR COLUMNS
COLUMN privilege    FORMAT A22
COLUMN admin_option FORMAT A8
COLUMN granted_role FORMAT A22
COLUMN owner        FORMAT A12
COLUMN table_name   FORMAT A22
PROMPT System privileges granted directly to HOMEWORKU
SELECT privilege, admin_option
FROM   dba_sys_privs
WHERE  grantee = 'HOMEWORKU'
ORDER  BY privilege;

PROMPT
PROMPT Roles granted to HOMEWORKU (expected: none at this step)
SELECT granted_role, admin_option
FROM   dba_role_privs
WHERE  grantee = 'HOMEWORKU'
ORDER  BY granted_role;

PROMPT
PROMPT Direct object privileges of HOMEWORKU (expected: none at this step)
SELECT owner, table_name, privilege
FROM   dba_tab_privs
WHERE  grantee = 'HOMEWORKU'
ORDER  BY owner, table_name, privilege;
SPOOL OFF

SET DEFINE OFF
SET ECHO OFF
PROMPT
PROMPT ============================================================================
PROMPT 01_environment.sql finished: A1, A4, A5, A6 applied. Outputs in /work/outputs/01_osama/.
PROMPT ============================================================================
