-- ============================================================================
-- File        : sql/05_amjad/13_daily_query_tuning.sql
-- Owner       : Amjad (Step 5)
-- Task        : B9 daily per-customer loan-payments query tuning
-- Run as      : homeworku
-- Prereq      : Yassin covering index IX_LP_OVERDUE_COVER already exists
--               (leading Late_Fee does not serve Customer_ID lookups)
-- Rerun       : safe - drops IX_LOAN_PAYMENT_CUST_DATE (if present) before the
--               baseline EXPLAIN so BEFORE/AFTER stay honest
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON
WHENEVER SQLERROR CONTINUE

-- Re-run safety (self-normalising): drop the index if a previous run created
-- it, so the BEFORE plan below is always captured without
-- IX_LOAN_PAYMENT_CUST_DATE (only Yassin's covering index may exist).
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM user_indexes WHERE index_name = 'IX_LOAN_PAYMENT_CUST_DATE';
  IF v_n > 0 THEN
    EXECUTE IMMEDIATE 'DROP INDEX ix_loan_payment_cust_date';
  END IF;
END;
/

VARIABLE customer_id NUMBER
EXEC :customer_id := 1

SPOOL /work/outputs/05_amjad/B9_explain_before.txt
PROMPT ============================================================================
PROMPT B9 - EXPLAIN PLAN before IX_LOAN_PAYMENT_CUST_DATE
PROMPT Existing indexes on LOAN_PAYMENT:
PROMPT ============================================================================
SELECT index_name, column_name, column_position, descend
FROM   user_ind_columns
WHERE  table_name = 'LOAN_PAYMENT'
ORDER  BY index_name, column_position;

EXPLAIN PLAN SET STATEMENT_ID = 'B9_BEFORE' FOR
SELECT payment_id, loan_id, payment_date, payment_amount, remaining_balance, payment_status, late_fee
FROM   loan_payment
WHERE  customer_id = :customer_id
ORDER  BY payment_date DESC, payment_id DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'B9_BEFORE', 'TYPICAL'));
SPOOL OFF

SPOOL /work/outputs/05_amjad/B9_index_created.txt
PROMPT ============================================================================
PROMPT B9 - Create IX_LOAN_PAYMENT_CUST_DATE and gather statistics
PROMPT ============================================================================
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM user_indexes WHERE index_name = 'IX_LOAN_PAYMENT_CUST_DATE';
  IF v_n = 0 THEN
    EXECUTE IMMEDIATE
      'CREATE INDEX ix_loan_payment_cust_date ON loan_payment (customer_id, payment_date DESC, payment_id DESC)';
    DBMS_OUTPUT.PUT_LINE('Created index IX_LOAN_PAYMENT_CUST_DATE.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Index IX_LOAN_PAYMENT_CUST_DATE already exists.');
  END IF;
END;
/

SELECT index_name, column_name, column_position, descend
FROM   user_ind_columns
WHERE  index_name = 'IX_LOAN_PAYMENT_CUST_DATE'
ORDER  BY column_position;

EXEC DBMS_STATS.GATHER_TABLE_STATS('HOMEWORKU', 'LOAN_PAYMENT', cascade => TRUE);
PROMPT Statistics gathered for HOMEWORKU.LOAN_PAYMENT.
SPOOL OFF

SPOOL /work/outputs/05_amjad/B9_explain_after.txt
PROMPT ============================================================================
PROMPT B9 - EXPLAIN PLAN after IX_LOAN_PAYMENT_CUST_DATE
PROMPT ============================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'B9_AFTER' FOR
SELECT payment_id, loan_id, payment_date, payment_amount, remaining_balance, payment_status, late_fee
FROM   loan_payment
WHERE  customer_id = :customer_id
ORDER  BY payment_date DESC, payment_id DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'B9_AFTER', 'TYPICAL'));

PROMPT
PROMPT Hinted plan if the optimizer still prefers a full scan on this tiny table:
EXPLAIN PLAN SET STATEMENT_ID = 'B9_AFTER_HINT' FOR
SELECT /*+ INDEX(loan_payment IX_LOAN_PAYMENT_CUST_DATE) */
       payment_id, loan_id, payment_date, payment_amount, remaining_balance, payment_status, late_fee
FROM   loan_payment
WHERE  customer_id = :customer_id
ORDER  BY payment_date DESC, payment_id DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'B9_AFTER_HINT', 'TYPICAL'));
SPOOL OFF

SPOOL /work/outputs/05_amjad/B9_query_output.txt
PROMPT ============================================================================
PROMPT B9 - Daily query results for customer 1 (seed: 6 payments) and customer 2
PROMPT ============================================================================
PROMPT Customer 1:
SELECT payment_id, loan_id, payment_date, payment_amount, remaining_balance, payment_status, late_fee
FROM   loan_payment
WHERE  customer_id = 1
ORDER  BY payment_date DESC, payment_id DESC;

PROMPT
PROMPT Customer 2:
SELECT payment_id, loan_id, payment_date, payment_amount, remaining_balance, payment_status, late_fee
FROM   loan_payment
WHERE  customer_id = 2
ORDER  BY payment_date DESC, payment_id DESC;
SPOOL OFF

PROMPT 13_daily_query_tuning.sql finished.
EXIT
