-- ============================================================================
-- File        : sql/02_muhammad/04_role_and_grants.sql
-- Owner       : Muhammad (Step 2 - Data, Security, Backup & Index Design)
-- Task        : A7 - Role HOMEWORK_ROLE, helper schema HOMEWORK_OTHER (in USERS),
--                    object DML grants, role assignment to HOMEWORKU, and
--                    direct EXECUTE ON DBMS_LOCK grant for B11 deadlock demo.
-- Run as      : SYSDBA, connected to pluggable database FREEPDB1
-- Prereq      : Phase 1 (01_environment.sql) done (HOMEWORKU exists).
-- Rerun       : safe - checks existence before creating users/roles and
--               recreates helper tables cleanly.
-- Output      : /work/outputs/02_muhammad/A7_role_grants_setup.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON

SPOOL /work/outputs/02_muhammad/A7_role_grants_setup.txt

PROMPT ============================================================================
PROMPT A7 - Helper Schema HOMEWORK_OTHER, Role HOMEWORK_ROLE and Grants
PROMPT Run as SYSDBA on pluggable database FREEPDB1
PROMPT ============================================================================

-- 1. Helper user HOMEWORK_OTHER in USERS (NOT homeworkts) so HOMEWORKTS holds
--    only HOMEWORKU segments (required for clean A9 tablespace RMAN backup).
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_users WHERE username = 'HOMEWORK_OTHER';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE
      'CREATE USER homework_other IDENTIFIED BY "Homework2026" '
      || 'DEFAULT TABLESPACE users '
      || 'TEMPORARY TABLESPACE homeworktemp '
      || 'QUOTA 10M ON users';
    DBMS_OUTPUT.PUT_LINE('[A7] Created user HOMEWORK_OTHER in tablespace USERS (quota 10M).');
  ELSE
    EXECUTE IMMEDIATE
      'ALTER USER homework_other DEFAULT TABLESPACE users QUOTA 10M ON users';
    DBMS_OUTPUT.PUT_LINE('[A7] HOMEWORK_OTHER already exists - ensured default tablespace USERS (quota 10M).');
  END IF;

  EXECUTE IMMEDIATE 'GRANT CREATE SESSION, CREATE TABLE TO homework_other';
  DBMS_OUTPUT.PUT_LINE('[A7] Granted CREATE SESSION, CREATE TABLE to HOMEWORK_OTHER.');
END;
/

-- 2. Recreate the two helper tables inside HOMEWORK_OTHER
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_tables
  WHERE owner = 'HOMEWORK_OTHER' AND table_name = 'BRANCH_TARGETS';
  IF v_n > 0 THEN
    EXECUTE IMMEDIATE 'DROP TABLE homework_other.branch_targets CASCADE CONSTRAINTS PURGE';
  END IF;

  SELECT COUNT(*) INTO v_n FROM dba_tables
  WHERE owner = 'HOMEWORK_OTHER' AND table_name = 'SECRET_TABLE';
  IF v_n > 0 THEN
    EXECUTE IMMEDIATE 'DROP TABLE homework_other.secret_table CASCADE CONSTRAINTS PURGE';
  END IF;
END;
/

CREATE TABLE homework_other.branch_targets (
  Branch_ID     NUMBER        CONSTRAINT PK_BT PRIMARY KEY,
  Target_Amount NUMBER(15,2)  NOT NULL,
  Notes         VARCHAR2(100)
);

CREATE TABLE homework_other.secret_table (
  ID          NUMBER        CONSTRAINT PK_ST PRIMARY KEY,
  Secret_Note VARCHAR2(100)
);

INSERT INTO homework_other.branch_targets (Branch_ID, Target_Amount, Notes)
VALUES (1, 500000.00, 'Branch 1 annual deposit target');
INSERT INTO homework_other.branch_targets (Branch_ID, Target_Amount, Notes)
VALUES (2, 350000.00, 'Branch 2 annual deposit target');
INSERT INTO homework_other.branch_targets (Branch_ID, Target_Amount, Notes)
VALUES (3, 420000.00, 'Branch 3 annual deposit target');

INSERT INTO homework_other.secret_table (ID, Secret_Note)
VALUES (1, 'Executive audit memorandum - restricted');
INSERT INTO homework_other.secret_table (ID, Secret_Note)
VALUES (2, 'Internal compliance threshold - confidential');

COMMIT;

PROMPT
PROMPT [A7] Seeded homework_other.branch_targets (3 rows) and secret_table (2 rows).

-- 3. Create role HOMEWORK_ROLE and grant least-privilege permissions
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_roles WHERE role = 'HOMEWORK_ROLE';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE 'CREATE ROLE homework_role';
    DBMS_OUTPUT.PUT_LINE('[A7] Created role HOMEWORK_ROLE.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('[A7] Role HOMEWORK_ROLE already exists - reapplying grants.');
  END IF;
END;
/

-- NOTE (verified on Oracle 23ai): CREATE INDEX is NOT a valid Oracle system
-- privilege (attempting GRANT CREATE INDEX raises ORA-00990: missing or invalid
-- privilege). A schema owner automatically holds the right to create indexes
-- on its own tables; only CREATE ANY INDEX exists (for other schemas), which
-- we intentionally do NOT grant to preserve least privilege.
GRANT CREATE SESSION TO homework_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON homework_other.branch_targets TO homework_role;
GRANT homework_role TO homeworku;

-- 4. Direct helper grant for Alaa (B11 two-session deadlock sleep demo).
--    DBMS_LOCK must be granted directly so it works inside definer-rights PL/SQL.
GRANT EXECUTE ON SYS.DBMS_LOCK TO homeworku;

PROMPT
PROMPT ============================================================================
PROMPT Dictionary Verification (SYSDBA view)
PROMPT ============================================================================

PROMPT
PROMPT 1) HOMEWORK_OTHER user storage check (must be USERS, NOT HOMEWORKTS)
COLUMN username FORMAT A18
COLUMN default_tablespace FORMAT A20
COLUMN temporary_tablespace FORMAT A20
SELECT username, default_tablespace, temporary_tablespace, account_status
FROM   dba_users
WHERE  username IN ('HOMEWORKU', 'HOMEWORK_OTHER')
ORDER  BY username;

PROMPT
PROMPT 2) Direct system privileges (DBA_SYS_PRIVS)
PROMPT    Note: HOMEWORKU has 3 direct privileges (CREATE SESSION, CREATE TABLE,
PROMPT    CREATE SEQUENCE - required by Oracle for IDENTITY columns, see G1).
COLUMN grantee FORMAT A20
COLUMN privilege FORMAT A25
SELECT grantee, privilege, admin_option
FROM   dba_sys_privs
WHERE  grantee IN ('HOMEWORKU', 'HOMEWORK_ROLE')
ORDER  BY grantee, privilege;

PROMPT
PROMPT 3) Role assignments (DBA_ROLE_PRIVS)
COLUMN granted_role FORMAT A20
SELECT grantee, granted_role, admin_option, default_role
FROM   dba_role_privs
WHERE  grantee = 'HOMEWORKU'
ORDER  BY granted_role;

PROMPT
PROMPT 4) Object privileges (DBA_TAB_PRIVS)
COLUMN owner FORMAT A18
COLUMN table_name FORMAT A20
SELECT grantee, owner, table_name, privilege, grantable
FROM   dba_tab_privs
WHERE  grantee IN ('HOMEWORKU', 'HOMEWORK_ROLE')
ORDER  BY grantee, owner, table_name, privilege;

PROMPT
PROMPT A7 setup complete.
SPOOL OFF
EXIT
