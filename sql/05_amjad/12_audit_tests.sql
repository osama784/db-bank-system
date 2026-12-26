-- ============================================================================
-- File        : sql/05_amjad/12_audit_tests.sql
-- Owner       : Amjad (Step 5)
-- Tasks       : B6 ACCOUNT demo + business-flow coverage; B7 > 10000 query
-- Run as      : homeworku
-- Prereq      : 12_audit_log.sql; clean seed balances 101=25000, 102=8000
-- Note        : B7 demo COMMITs the 15000 transfer 101 -> 102
-- Rerun       : NOT idempotent - after a run 101=10000 and 102=23000, so a
--               second B7 call fails with -20013. Reseed first by re-running
--               the rebuild phases from 02_schema.sql (see runbook).
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET LONG 20000
SET FEEDBACK ON
WHENEVER SQLERROR CONTINUE

SPOOL /work/outputs/05_amjad/B6_account_demo.txt
PROMPT ============================================================================
PROMPT B6 - ACCOUNT demo: INSERT / UPDATE / DELETE with pretty JSON
PROMPT ============================================================================

PROMPT Audit triggers:
SELECT trigger_name, table_name, status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG_AUDIT%'
ORDER  BY table_name;

DECLARE
  v_id NUMBER;
BEGIN
  INSERT INTO account (account_number, account_type, balance, branch_id)
  VALUES ('901', 'SAVINGS', 1000, 1)
  RETURNING account_id INTO v_id;
  DBMS_OUTPUT.PUT_LINE('Inserted demo account_id=' || v_id);

  UPDATE account SET balance = balance + 250 WHERE account_id = v_id;
  DBMS_OUTPUT.PUT_LINE('Updated demo account_id=' || v_id || ' balance +250');

  DELETE FROM account WHERE account_id = v_id;
  DBMS_OUTPUT.PUT_LINE('Deleted demo account_id=' || v_id);
END;
/

PROMPT
PROMPT Pretty-printed ACCOUNT audit rows:
SELECT audit_id, table_name, operation_type,
       TO_CHAR(operation_date, 'YYYY-MM-DD HH24:MI:SS.FF3') AS op_time,
       db_user, record_id,
       JSON_QUERY(old_values, '$' PRETTY) AS old_json,
       JSON_QUERY(new_values, '$' PRETTY) AS new_json
FROM   audit_log
WHERE  table_name = 'ACCOUNT'
ORDER  BY audit_id;

COMMIT;
PROMPT ACCOUNT demo committed (demo account deleted; audit rows kept).
SPOOL OFF

SPOOL /work/outputs/05_amjad/B6_business_flow.txt
PROMPT ============================================================================
PROMPT B6 - Business-flow coverage: transfer 100 then loan payment via view
PROMPT ============================================================================

PROMPT Balances before transfer:
SELECT account_id, balance FROM account WHERE account_id IN (101, 102) ORDER BY account_id;

DECLARE
  v_max_audit NUMBER;
BEGIN
  SELECT NVL(MAX(audit_id), 0) INTO v_max_audit FROM audit_log;
  P_TRANSFER_FUNDS(101, 102, 100, 'audit demo');
  DBMS_OUTPUT.PUT_LINE('Transfer 100 completed. Audit rows after id ' || v_max_audit || ':');
END;
/

PROMPT Balances after transfer 100 (not yet committed):
SELECT account_id, balance FROM account WHERE account_id IN (101, 102) ORDER BY account_id;

PROMPT ACCOUNT + TRANSACTION audit rows from the transfer:
SELECT audit_id, table_name, operation_type, record_id,
       JSON_VALUE(old_values, '$.BALANCE' RETURNING NUMBER) AS old_balance,
       JSON_VALUE(new_values, '$.BALANCE' RETURNING NUMBER) AS new_balance
FROM   audit_log
WHERE  table_name IN ('ACCOUNT', 'TRANSACTION')
AND    audit_id > (SELECT NVL(MAX(audit_id), 0) FROM audit_log WHERE operation_type = 'DELETE' AND table_name = 'ACCOUNT')
ORDER  BY audit_id;

PROMPT
PROMPT Loan payment 500 through the view on loan 3 / customer 2 / account 102:
INSERT INTO v_customer_loan_payments (
  loan_id, customer_id, account_id, payment_amount, payment_date, late_fee, account_cut_off_date
) VALUES (
  3, 2, 102, 500, DATE '2026-12-15', NULL, DATE '2026-12-15'
);

PROMPT Latest LOAN_PAYMENT + ACCOUNT audit rows after the view insert:
SELECT audit_id, table_name, operation_type, record_id,
       JSON_VALUE(new_values, '$.REMAINING_BALANCE' RETURNING NUMBER) AS remaining_balance,
       JSON_VALUE(new_values, '$.PAYMENT_STATUS') AS payment_status,
       JSON_VALUE(old_values, '$.BALANCE' RETURNING NUMBER) AS old_balance,
       JSON_VALUE(new_values, '$.BALANCE' RETURNING NUMBER) AS new_balance
FROM   audit_log
WHERE  table_name IN ('LOAN_PAYMENT', 'ACCOUNT')
ORDER  BY audit_id DESC
FETCH FIRST 8 ROWS ONLY;

ROLLBACK;
PROMPT Business-flow DML rolled back so B7 starts from seed balances.
PROMPT Rolled-back attempts leave no audit rows (transactional audit).

PROMPT
PROMPT Audit coverage so far (committed ACCOUNT demo only):
SELECT table_name, operation_type, COUNT(*) AS row_count
FROM   audit_log
GROUP  BY table_name, operation_type
ORDER  BY table_name, operation_type;
SPOOL OFF

SPOOL /work/outputs/05_amjad/B7_query.txt
PROMPT ============================================================================
PROMPT B7 - Demo transfer 15000 from 101 to 102, then the > 10000 query
PROMPT ============================================================================

PROMPT Balances before B7 demo (expected 101=25000, 102=8000):
SELECT account_id, balance FROM account WHERE account_id IN (101, 102) ORDER BY account_id;

BEGIN
  P_TRANSFER_FUNDS(101, 102, 15000, 'B7 demo - large transfer');
  COMMIT;
END;
/

PROMPT Balances after B7 demo (expected 101=10000, 102=23000):
SELECT account_id, balance FROM account WHERE account_id IN (101, 102) ORDER BY account_id;

PROMPT
PROMPT B7 query:
SELECT a.audit_id,
       TO_CHAR(a.operation_date, 'YYYY-MM-DD HH24:MI:SS') AS operation_time,
       a.db_user,
       a.operation_type,
       a.record_id AS account_id,
       JSON_VALUE(a.old_values, '$.BALANCE' RETURNING NUMBER) AS old_balance,
       JSON_VALUE(a.new_values, '$.BALANCE' RETURNING NUMBER) AS new_balance,
       JSON_VALUE(a.new_values, '$.BALANCE' RETURNING NUMBER)
         - JSON_VALUE(a.old_values, '$.BALANCE' RETURNING NUMBER) AS increase_amount
FROM   audit_log a
WHERE  a.table_name     = 'ACCOUNT'
AND    a.operation_type = 'UPDATE'
AND    JSON_VALUE(a.new_values, '$.BALANCE' RETURNING NUMBER)
     - JSON_VALUE(a.old_values, '$.BALANCE' RETURNING NUMBER) > 10000
ORDER  BY a.audit_id;

PROMPT
PROMPT All ACCOUNT UPDATE audit rows (101 decrease is excluded by the query):
SELECT audit_id, record_id,
       JSON_VALUE(old_values, '$.BALANCE' RETURNING NUMBER) AS old_balance,
       JSON_VALUE(new_values, '$.BALANCE' RETURNING NUMBER) AS new_balance,
       JSON_VALUE(new_values, '$.BALANCE' RETURNING NUMBER)
         - JSON_VALUE(old_values, '$.BALANCE' RETURNING NUMBER) AS delta
FROM   audit_log
WHERE  table_name = 'ACCOUNT'
AND    operation_type = 'UPDATE'
ORDER  BY audit_id;
SPOOL OFF
EXIT
