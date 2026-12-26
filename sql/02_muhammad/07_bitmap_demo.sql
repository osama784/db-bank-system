-- ============================================================================
-- File        : sql/02_muhammad/07_bitmap_demo.sql
-- Owner       : Muhammad (Step 2 - Data, Security, Backup & Index Design)
-- Task        : B8 - Bitmap index candidate cardinalities + temporary demo
--                    EXPLAIN PLAN (index dropped cleanly at the end).
-- Run as      : homeworku (homeworku/Homework2026@//localhost:1521/FREEPDB1)
-- Prereq      : Seed data loaded (03_seed_data.sql). No extra privilege needed:
--               HOMEWORKU owns TRANSACTION, so it may index it (CREATE INDEX
--               is not an Oracle system privilege; HOMEWORK_ROLE is not used).
--               Run before 12_audit_tests.sql (B7) so cardinalities are seed state.
-- Rerun       : safe - drops BIX_TXN_TYPE_DEMO before/after demo.
-- Outputs     : /work/outputs/02_muhammad/B8_cardinalities.txt
--               /work/outputs/02_muhammad/B8_bitmap_demo_plan.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON

-- ----------------------------------------------------------------------------
-- PART 1: Actual cardinalities on the seed dataset
-- ----------------------------------------------------------------------------
SPOOL /work/outputs/02_muhammad/B8_cardinalities.txt

PROMPT ============================================================================
PROMPT B8 - Distinct Values (Cardinality) Check on Seed Data
PROMPT ============================================================================

COLUMN column_ref FORMAT A36
COLUMN category   FORMAT A20
SELECT 'TRANSACTION.TRANSACTION_TYPE' AS column_ref, 'CANDIDATE (LOW)' AS category,
       COUNT(*) AS total_rows, COUNT(DISTINCT Transaction_Type) AS distinct_values
FROM   transaction
UNION ALL
SELECT 'CARD.CARD_TYPE', 'CANDIDATE (LOW)',
       COUNT(*), COUNT(DISTINCT Card_Type)
FROM   card
UNION ALL
SELECT 'CARD.CARD_STATUS', 'CANDIDATE (LOW)',
       COUNT(*), COUNT(DISTINCT Card_Status)
FROM   card
UNION ALL
SELECT 'LOAN.APPROVAL_STATUS', 'CANDIDATE (LOW)',
       COUNT(*), COUNT(DISTINCT Approval_Status)
FROM   loan
UNION ALL
SELECT 'ACCOUNT.ACCOUNT_TYPE', 'CANDIDATE (LOW)',
       COUNT(*), COUNT(DISTINCT Account_Type)
FROM   account
UNION ALL
SELECT 'LOAN_PAYMENT.PAYMENT_STATUS', 'CANDIDATE (LOW)',
       COUNT(*), COUNT(DISTINCT Payment_Status)
FROM   loan_payment
UNION ALL
SELECT 'EMPLOYEE.POSITION', 'CANDIDATE (LOW)',
       COUNT(*), COUNT(DISTINCT Position)
FROM   employee
UNION ALL
SELECT 'ACCOUNT.ACCOUNT_NUMBER', 'NON-CANDIDATE (UNIQ)',
       COUNT(*), COUNT(DISTINCT Account_Number)
FROM   account
UNION ALL
SELECT 'CARD.CARD_NUMBER', 'NON-CANDIDATE (UNIQ)',
       COUNT(*), COUNT(DISTINCT Card_Number)
FROM   card
UNION ALL
SELECT 'CUSTOMER.EMAIL', 'NON-CANDIDATE (UNIQ)',
       COUNT(*), COUNT(DISTINCT Email)
FROM   customer
UNION ALL
SELECT 'EXTERNAL_CUSTOMER.IBAN_NUMBER', 'NON-CANDIDATE (HIGH)',
       COUNT(*), COUNT(DISTINCT IBAN_Number)
FROM   external_customer;

PROMPT
PROMPT Distinct value breakdown for key candidate columns:
SELECT 'TRANSACTION_TYPE' AS col, Transaction_Type AS val, COUNT(*) AS cnt
FROM   transaction GROUP BY Transaction_Type
UNION ALL
SELECT 'CARD_TYPE', Card_Type, COUNT(*)
FROM   card GROUP BY Card_Type
UNION ALL
SELECT 'CARD_STATUS', Card_Status, COUNT(*)
FROM   card GROUP BY Card_Status
UNION ALL
SELECT 'APPROVAL_STATUS', Approval_Status, COUNT(*)
FROM   loan GROUP BY Approval_Status
UNION ALL
SELECT 'ACCOUNT_TYPE', Account_Type, COUNT(*)
FROM   account GROUP BY Account_Type
UNION ALL
SELECT 'PAYMENT_STATUS', Payment_Status, COUNT(*)
FROM   loan_payment GROUP BY Payment_Status
UNION ALL
SELECT 'EMPLOYEE_POSITION', Position, COUNT(*)
FROM   employee GROUP BY Position
ORDER  BY 1, 2;

SPOOL OFF

-- ----------------------------------------------------------------------------
-- PART 2: Temporary bitmap index demonstration (dropped at the end!)
-- ----------------------------------------------------------------------------
SPOOL /work/outputs/02_muhammad/B8_bitmap_demo_plan.txt

PROMPT ============================================================================
PROMPT B8 - Temporary Bitmap Index Demo on TRANSACTION.TRANSACTION_TYPE
PROMPT      (Index is created for demonstration only and dropped afterwards)
PROMPT ============================================================================

DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM user_indexes WHERE index_name = 'BIX_TXN_TYPE_DEMO';
  IF v_n > 0 THEN
    EXECUTE IMMEDIATE 'DROP INDEX bix_txn_type_demo';
  END IF;
END;
/

CREATE BITMAP INDEX bix_txn_type_demo ON transaction (Transaction_Type);

EXEC DBMS_STATS.GATHER_TABLE_STATS(ownname => 'HOMEWORKU', tabname => 'TRANSACTION', cascade => TRUE);

PROMPT
PROMPT [1] Default EXPLAIN PLAN (optimizer may choose FULL TABLE SCAN on 15 rows)
DELETE FROM plan_table WHERE statement_id = 'B8_DEFAULT';
EXPLAIN PLAN SET STATEMENT_ID = 'B8_DEFAULT' FOR
  SELECT COUNT(*)
  FROM   transaction
  WHERE  Transaction_Type = 'DEPOSIT'
  AND    Amount > 100;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(statement_id => 'B8_DEFAULT'));

PROMPT
PROMPT [2] Hinted EXPLAIN PLAN forcing BIX_TXN_TYPE_DEMO (shows BITMAP access path)
DELETE FROM plan_table WHERE statement_id = 'B8_HINTED';
EXPLAIN PLAN SET STATEMENT_ID = 'B8_HINTED' FOR
  SELECT /*+ INDEX(transaction BIX_TXN_TYPE_DEMO) */ COUNT(*)
  FROM   transaction
  WHERE  Transaction_Type = 'DEPOSIT'
  AND    Amount > 100;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(statement_id => 'B8_HINTED'));

PROMPT
PROMPT [3] Verify query result
SELECT COUNT(*) AS deposit_over_100_count
FROM   transaction
WHERE  Transaction_Type = 'DEPOSIT'
AND    Amount > 100;

PROMPT
PROMPT [4] Clean up: drop temporary demo bitmap index (do NOT leave on OLTP table)
DROP INDEX bix_txn_type_demo;

SELECT COUNT(*) AS remaining_demo_indexes
FROM   user_indexes
WHERE  index_name = 'BIX_TXN_TYPE_DEMO';

DELETE FROM plan_table WHERE statement_id IN ('B8_DEFAULT', 'B8_HINTED');
COMMIT;

PROMPT
PROMPT B8 demo and cleanup complete.
SPOOL OFF
EXIT
