-- ============================================================================
-- File        : sql/02_muhammad/04_role_tests.sql
-- Owner       : Muhammad (Step 2 - Data, Security, Backup & Index Design)
-- Task        : A7 - Proof tests for HOMEWORK_ROLE granted to HOMEWORKU
--                    (positive cases + negative least-privilege cases).
-- Run as      : homeworku (homeworku/Homework2026@//localhost:1521/FREEPDB1)
-- Prereq      : 04_role_and_grants.sql executed as SYSDBA and seed loaded.
-- Rerun       : safe - test DML rolled back and proof index dropped.
-- Outputs     : /work/outputs/02_muhammad/A7_role_positive_tests.txt
--               /work/outputs/02_muhammad/A7_role_negative_tests.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON
WHENEVER SQLERROR CONTINUE

-- ============================================================================
-- PART 1: POSITIVE TESTS
-- ============================================================================
SPOOL /work/outputs/02_muhammad/A7_role_positive_tests.txt

PROMPT ============================================================================
PROMPT A7 - Role Proof Tests (POSITIVE CASES) as HOMEWORKU
PROMPT ============================================================================

PROMPT
PROMPT [POS-1] Active roles in session (expected: HOMEWORK_ROLE)
SELECT role FROM session_roles ORDER BY role;

PROMPT
PROMPT [POS-2a] SELECT on homework_other.branch_targets (expected: 3 rows)
SELECT Branch_ID, Target_Amount, Notes
FROM   homework_other.branch_targets
ORDER  BY Branch_ID;

PROMPT
PROMPT [POS-2b] INSERT, UPDATE, DELETE on homework_other.branch_targets
INSERT INTO homework_other.branch_targets (Branch_ID, Target_Amount, Notes)
VALUES (99, 100000.00, 'Role DML test row');

UPDATE homework_other.branch_targets
SET    Target_Amount = 125000.00,
       Notes = 'Role DML test row updated'
WHERE  Branch_ID = 99;

SELECT Branch_ID, Target_Amount, Notes
FROM   homework_other.branch_targets
WHERE  Branch_ID = 99;

DELETE FROM homework_other.branch_targets
WHERE  Branch_ID = 99;

COMMIT;

PROMPT
PROMPT [POS-2c] Verify branch_targets restored to 3 rows after DELETE
SELECT COUNT(*) AS row_count FROM homework_other.branch_targets;

PROMPT
PROMPT [POS-3] CREATE INDEX on own table ACCOUNT (schema owner privilege), then DROP
CREATE INDEX ix_role_proof ON account (Account_Type);

SELECT index_name, table_name, status
FROM   user_indexes
WHERE  index_name = 'IX_ROLE_PROOF';

DROP INDEX ix_role_proof;

PROMPT
PROMPT [POS-4] Verify DBMS_LOCK is executable directly (B11 helper grant)
BEGIN
  SYS.DBMS_LOCK.SLEEP(0.1);
  DBMS_OUTPUT.PUT_LINE('PASS: SYS.DBMS_LOCK.SLEEP(0.1) succeeded.');
END;
/

PROMPT
PROMPT Positive tests complete.
SPOOL OFF

-- ============================================================================
-- PART 2: NEGATIVE TESTS (expected Oracle errors prove least privilege)
-- ============================================================================
SPOOL /work/outputs/02_muhammad/A7_role_negative_tests.txt

PROMPT ============================================================================
PROMPT A7 - Role Proof Tests (NEGATIVE CASES) as HOMEWORKU
PROMPT Each statement below is EXPECTED to fail with the noted ORA error.
PROMPT ============================================================================

PROMPT
PROMPT [NEG-4] SELECT on ungranted table homework_other.secret_table
PROMPT         Expected error: ORA-00942 table or view does not exist
SELECT * FROM homework_other.secret_table;

PROMPT
PROMPT [NEG-5] DDL ALTER TABLE on homework_other.branch_targets
PROMPT         Expected error: ORA-01031 insufficient privileges
ALTER TABLE homework_other.branch_targets ADD (x NUMBER);

PROMPT
PROMPT [NEG-6] CREATE INDEX on another schema table homework_other.branch_targets
PROMPT         Expected error: ORA-41900 (23ai) / ORA-01031 (older releases)
CREATE INDEX ix_bad ON homework_other.branch_targets (Branch_ID);

PROMPT
PROMPT [NEG-7a] Disable all roles (SET ROLE NONE) and SELECT branch_targets
PROMPT          Expected error: ORA-00942 table or view does not exist
SET ROLE NONE;
SELECT * FROM session_roles;
SELECT * FROM homework_other.branch_targets;

PROMPT
PROMPT [NEG-7b] Re-enable HOMEWORK_ROLE and verify access returns (expected: 3 rows)
SET ROLE HOMEWORK_ROLE;
SELECT * FROM session_roles;
SELECT Branch_ID, Target_Amount
FROM   homework_other.branch_targets
ORDER  BY Branch_ID;

PROMPT
PROMPT Negative tests complete.
SPOOL OFF
EXIT
