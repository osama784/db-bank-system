-- ============================================================================
-- File        : sql/04_yassin/11_risk_report.sql
-- Owner       : Yassin (Step 4)
-- Task        : B10 overdue-loan risk report + covering index
-- Run as      : homeworku
-- Prereq      : clean seed; run BEFORE loan tests and BEFORE Amjad B9 index
-- Rerun       : safe - drops IX_LP_OVERDUE_COVER first (if present) so the
--               baseline plan is captured without it
-- Output      : /work/outputs/04_yassin/B10_*.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON
WHENEVER SQLERROR CONTINUE

-- Re-run safety: drop the covering index if a previous run created it,
-- so the BEFORE plan is captured with no extra LOAN_PAYMENT index.
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM user_indexes WHERE index_name = 'IX_LP_OVERDUE_COVER';
  IF v_n > 0 THEN
    EXECUTE IMMEDIATE 'DROP INDEX ix_lp_overdue_cover';
  END IF;
END;
/

SPOOL /work/outputs/04_yassin/B10_query_output.txt
PROMPT ============================================================================
PROMPT B10 - Overdue loan risk report on clean seed
PROMPT Expected 3 rows: Loan 3 / 165.00, Loan 4 / 50.00, Loan 1 / 25.00
PROMPT ============================================================================
COLUMN customer_id FORMAT 9990
COLUMN full_name FORMAT A16
COLUMN loan_id FORMAT 9990
COLUMN loan_total FORMAT 999,990.00
COLUMN overdue_payments_count FORMAT 9990
COLUMN total_late_fees FORMAT 999,990.00
COLUMN last_overdue_payment_date FORMAT A24

SELECT c.customer_id,
       c.first_name || ' ' || c.last_name AS full_name,
       l.loan_id,
       l.loan_amount                      AS loan_total,
       COUNT(*)                           AS overdue_payments_count,
       SUM(lp.late_fee)                   AS total_late_fees,
       MAX(lp.payment_date)               AS last_overdue_payment_date
FROM   loan_payment lp
JOIN   loan     l ON l.loan_id     = lp.loan_id
JOIN   customer c ON c.customer_id = l.customer_id
WHERE  lp.late_fee > 0
GROUP  BY c.customer_id, c.first_name, c.last_name, l.loan_id, l.loan_amount
ORDER  BY total_late_fees DESC, c.customer_id, l.loan_id;
SPOOL OFF

SPOOL /work/outputs/04_yassin/B10_explain_before.txt
PROMPT ============================================================================
PROMPT B10 - EXPLAIN PLAN before any extra LOAN_PAYMENT index
PROMPT ============================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'B10_BEFORE' FOR
SELECT c.customer_id,
       c.first_name || ' ' || c.last_name AS full_name,
       l.loan_id,
       l.loan_amount                      AS loan_total,
       COUNT(*)                           AS overdue_payments_count,
       SUM(lp.late_fee)                   AS total_late_fees,
       MAX(lp.payment_date)               AS last_overdue_payment_date
FROM   loan_payment lp
JOIN   loan     l ON l.loan_id     = lp.loan_id
JOIN   customer c ON c.customer_id = l.customer_id
WHERE  lp.late_fee > 0
GROUP  BY c.customer_id, c.first_name, c.last_name, l.loan_id, l.loan_amount
ORDER  BY total_late_fees DESC, c.customer_id, l.loan_id;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'B10_BEFORE', 'TYPICAL'));

PROMPT
PROMPT Runtime statistics before the covering index:
ALTER SESSION SET STATISTICS_LEVEL = ALL;
SELECT /*+ GATHER_PLAN_STATISTICS */ c.customer_id,
       c.first_name || ' ' || c.last_name AS full_name,
       l.loan_id,
       l.loan_amount                      AS loan_total,
       COUNT(*)                           AS overdue_payments_count,
       SUM(lp.late_fee)                   AS total_late_fees,
       MAX(lp.payment_date)               AS last_overdue_payment_date
FROM   loan_payment lp
JOIN   loan     l ON l.loan_id     = lp.loan_id
JOIN   customer c ON c.customer_id = l.customer_id
WHERE  lp.late_fee > 0
GROUP  BY c.customer_id, c.first_name, c.last_name, l.loan_id, l.loan_amount
ORDER  BY total_late_fees DESC, c.customer_id, l.loan_id;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));
SPOOL OFF

SPOOL /work/outputs/04_yassin/B10_index_created.txt
PROMPT ============================================================================
PROMPT B10 - Create covering index IX_LP_OVERDUE_COVER and gather statistics
PROMPT ============================================================================
CREATE INDEX ix_lp_overdue_cover
  ON loan_payment (late_fee, loan_id, customer_id, payment_date);

SELECT index_name, column_name, column_position, descend
FROM   user_ind_columns
WHERE  index_name = 'IX_LP_OVERDUE_COVER'
ORDER  BY column_position;

EXEC DBMS_STATS.GATHER_TABLE_STATS('HOMEWORKU', 'LOAN_PAYMENT', cascade => TRUE);
PROMPT Statistics gathered for HOMEWORKU.LOAN_PAYMENT.
SPOOL OFF

SPOOL /work/outputs/04_yassin/B10_explain_after.txt
PROMPT ============================================================================
PROMPT B10 - EXPLAIN PLAN after IX_LP_OVERDUE_COVER
PROMPT ============================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'B10_AFTER' FOR
SELECT c.customer_id,
       c.first_name || ' ' || c.last_name AS full_name,
       l.loan_id,
       l.loan_amount                      AS loan_total,
       COUNT(*)                           AS overdue_payments_count,
       SUM(lp.late_fee)                   AS total_late_fees,
       MAX(lp.payment_date)               AS last_overdue_payment_date
FROM   loan_payment lp
JOIN   loan     l ON l.loan_id     = lp.loan_id
JOIN   customer c ON c.customer_id = l.customer_id
WHERE  lp.late_fee > 0
GROUP  BY c.customer_id, c.first_name, c.last_name, l.loan_id, l.loan_amount
ORDER  BY total_late_fees DESC, c.customer_id, l.loan_id;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'B10_AFTER', 'TYPICAL'));

PROMPT
PROMPT Hinted plan to demonstrate the covering access path if the optimizer
PROMPT still prefers a full scan on this 12-row table:
EXPLAIN PLAN SET STATEMENT_ID = 'B10_AFTER_HINT' FOR
SELECT /*+ INDEX(lp IX_LP_OVERDUE_COVER) */
       c.customer_id,
       c.first_name || ' ' || c.last_name AS full_name,
       l.loan_id,
       l.loan_amount                      AS loan_total,
       COUNT(*)                           AS overdue_payments_count,
       SUM(lp.late_fee)                   AS total_late_fees,
       MAX(lp.payment_date)               AS last_overdue_payment_date
FROM   loan_payment lp
JOIN   loan     l ON l.loan_id     = lp.loan_id
JOIN   customer c ON c.customer_id = l.customer_id
WHERE  lp.late_fee > 0
GROUP  BY c.customer_id, c.first_name, c.last_name, l.loan_id, l.loan_amount
ORDER  BY total_late_fees DESC, c.customer_id, l.loan_id;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'B10_AFTER_HINT', 'TYPICAL'));

PROMPT
PROMPT Runtime statistics after the covering index:
ALTER SESSION SET STATISTICS_LEVEL = ALL;
SELECT /*+ GATHER_PLAN_STATISTICS */ c.customer_id,
       c.first_name || ' ' || c.last_name AS full_name,
       l.loan_id,
       l.loan_amount                      AS loan_total,
       COUNT(*)                           AS overdue_payments_count,
       SUM(lp.late_fee)                   AS total_late_fees,
       MAX(lp.payment_date)               AS last_overdue_payment_date
FROM   loan_payment lp
JOIN   loan     l ON l.loan_id     = lp.loan_id
JOIN   customer c ON c.customer_id = l.customer_id
WHERE  lp.late_fee > 0
GROUP  BY c.customer_id, c.first_name, c.last_name, l.loan_id, l.loan_amount
ORDER  BY total_late_fees DESC, c.customer_id, l.loan_id;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));
SPOOL OFF

PROMPT 11_risk_report.sql finished.
EXIT
