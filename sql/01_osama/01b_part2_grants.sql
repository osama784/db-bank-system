-- ============================================================================
-- File        : sql/01_osama/01b_part2_grants.sql
-- Owner       : Osama (G6 integration - Part 2 prerequisite)
-- Task        : System privileges needed to install the Part 2 PL/SQL objects
--               of schema HOMEWORKU: CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW.
-- Run as      : SYSDBA, connected to the pluggable database FREEPDB1
-- Prereq      : 01_environment.sql executed (user HOMEWORKU exists).
--               Run BEFORE 08_accounts_plsql.sql, 10_loans_plsql.sql and
--               12_audit_log.sql (see sql/00_INSTALL_RUNBOOK.md).
-- Why here    : A6 granted only CREATE SESSION, CREATE TABLE and CREATE
--               SEQUENCE (the minimum for the A10 tables at Step 1). Part 2
--               creates functions, procedures, triggers and a view in the
--               HOMEWORKU schema, which Oracle allows only with these three
--               privileges. No other system privilege, role or object grant
--               is added to HOMEWORKU by this script.
-- Rerun       : safe - GRANT is idempotent
-- Output      : /work/outputs/01_osama/A6_part2_grants.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON
SET VERIFY OFF

SPOOL /work/outputs/01_osama/A6_part2_grants.txt
PROMPT ============================================================================
PROMPT A6 (Part 2 prerequisite) - PL/SQL object creation grants for HOMEWORKU
PROMPT Run as SYSDBA on pluggable database FREEPDB1
PROMPT ============================================================================
PROMPT
PROMPT 1) Direct system privileges of HOMEWORKU BEFORE this step (Step 1 state):
COLUMN grantee   FORMAT A14
COLUMN privilege FORMAT A24
COLUMN admin_op  FORMAT A10
SELECT grantee, privilege, admin_option AS admin_op
FROM   dba_sys_privs
WHERE  grantee = 'HOMEWORKU'
ORDER  BY privilege;

PROMPT
PROMPT 2) Executing: GRANT CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW TO homeworku;
GRANT CREATE PROCEDURE, CREATE TRIGGER, CREATE VIEW TO homeworku;

PROMPT
PROMPT 3) Direct system privileges of HOMEWORKU AFTER this step (6 rows):
SELECT grantee, privilege, admin_option AS admin_op
FROM   dba_sys_privs
WHERE  grantee = 'HOMEWORKU'
ORDER  BY privilege;
PROMPT
PROMPT A6 Part 2 grants applied. The Part 2 modules can now be installed as HOMEWORKU.
SPOOL OFF
EXIT
