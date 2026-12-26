-- ============================================================================
-- File        : sql/04_yassin/10_loans_tests.sql
-- Owner       : Yassin (Step 4)
-- Tasks       : B4 direct LOAN_PAYMENT inserts, B5 view inserts
-- Run as      : homeworku
-- Prereq      : 10_loans_plsql.sql; clean seed
--               Loan outstanding: L1 8000, L2 3000, L3 16000, L4 7000
--               Account 101 = 25000, account 102 = 8000
-- Rerun       : safe - all DML rolled back at the end
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON
WHENEVER SQLERROR CONTINUE

SPOOL /work/outputs/04_yassin/B4_loan_payment_tests.txt
PROMPT ============================================================================
PROMPT B4 - TRG_LOAN_PAYMENT_BI tests (rolled back at the end)
PROMPT ============================================================================

PROMPT Seed snapshot:
SELECT loan_id, remaining_balance
FROM (
  SELECT loan_id, remaining_balance,
         ROW_NUMBER() OVER (PARTITION BY loan_id ORDER BY payment_date DESC, payment_id DESC) rn
  FROM loan_payment
)
WHERE rn = 1
ORDER BY loan_id;
SELECT account_id, balance FROM account WHERE account_id IN (101, 102) ORDER BY account_id;
SELECT COUNT(*) AS lp_count_seed FROM loan_payment;

PROMPT
PROMPT B4 positive: on-time partial payment 500 on loan 1
INSERT INTO loan_payment (
  loan_id, customer_id, account_id, payment_date, payment_amount,
  remaining_balance, payment_status, late_fee, account_cut_off_date
) VALUES (
  1, 1, 101, DATE '2026-12-01', 500,
  0, 'PARTIAL', NULL, DATE '2026-12-05'
);
SELECT payment_id, loan_id, payment_amount, remaining_balance, payment_status, late_fee
FROM   loan_payment
WHERE  loan_id = 1
ORDER  BY payment_id DESC
FETCH FIRST 1 ROW ONLY;
SELECT account_id, balance FROM account WHERE account_id = 101;

PROMPT
PROMPT B4 positive: late payment 300 on loan 1 with Late_Fee 15
INSERT INTO loan_payment (
  loan_id, customer_id, account_id, payment_date, payment_amount,
  remaining_balance, payment_status, late_fee, account_cut_off_date
) VALUES (
  1, 1, 101, DATE '2026-12-10', 300,
  0, 'PARTIAL', 15, DATE '2026-12-10'
);
SELECT payment_id, loan_id, payment_amount, remaining_balance, payment_status, late_fee
FROM   loan_payment
WHERE  loan_id = 1
ORDER  BY payment_id DESC
FETCH FIRST 1 ROW ONLY;
SELECT account_id, balance FROM account WHERE account_id = 101;

PROMPT
PROMPT B4 negatives that need loan 1 still outstanding (remaining 7200):
DECLARE
  v_before_cnt NUMBER;
  v_after_cnt  NUMBER;
  v_bal_101    NUMBER;
  v_bal_102    NUMBER;
  PROCEDURE snap IS
  BEGIN
    SELECT COUNT(*) INTO v_after_cnt FROM loan_payment;
    SELECT balance INTO v_bal_101 FROM account WHERE account_id = 101;
    SELECT balance INTO v_bal_102 FROM account WHERE account_id = 102;
  END;
  PROCEDURE expect_fail(
    p_label VARCHAR2,
    p_loan NUMBER, p_cust NUMBER, p_acc NUMBER,
    p_date DATE, p_amt NUMBER, p_fee NUMBER
  ) IS
  BEGIN
    SELECT COUNT(*) INTO v_before_cnt FROM loan_payment;
    INSERT INTO loan_payment (
      loan_id, customer_id, account_id, payment_date, payment_amount,
      remaining_balance, payment_status, late_fee, account_cut_off_date
    ) VALUES (
      p_loan, p_cust, p_acc, p_date, p_amt,
      0, 'PARTIAL', p_fee, p_date
    );
    DBMS_OUTPUT.PUT_LINE(p_label || ' -> UNEXPECTED SUCCESS');
  EXCEPTION
    WHEN OTHERS THEN
      snap;
      DBMS_OUTPUT.PUT_LINE(p_label || ' -> ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE('  lp_count ' || v_before_cnt || ' -> ' || v_after_cnt
        || ' ; bal101=' || v_bal_101 || ' bal102=' || v_bal_102);
  END;
BEGIN
  expect_fail('customer mismatch',  1, 2, 101, DATE '2026-12-11', 100, NULL);
  expect_fail('account not owned',  1, 1, 102, DATE '2026-12-11', 100, NULL);
END;
/

PROMPT
PROMPT B4 positive: final payment 7200 on loan 1
INSERT INTO loan_payment (
  loan_id, customer_id, account_id, payment_date, payment_amount,
  remaining_balance, payment_status, late_fee, account_cut_off_date
) VALUES (
  1, 1, 101, DATE '2026-12-20', 7200,
  0, 'PARTIAL', NULL, DATE '2026-12-20'
);
SELECT payment_id, loan_id, payment_amount, remaining_balance, payment_status, late_fee
FROM   loan_payment
WHERE  loan_id = 1
ORDER  BY payment_id DESC
FETCH FIRST 1 ROW ONLY;
SELECT account_id, balance FROM account WHERE account_id = 101;

PROMPT
PROMPT B4 remaining negative cases
DECLARE
  v_before_cnt NUMBER;
  v_after_cnt  NUMBER;
  v_bal_101    NUMBER;
  v_bal_102    NUMBER;
  PROCEDURE snap IS
  BEGIN
    SELECT COUNT(*) INTO v_after_cnt FROM loan_payment;
    SELECT balance INTO v_bal_101 FROM account WHERE account_id = 101;
    SELECT balance INTO v_bal_102 FROM account WHERE account_id = 102;
  END;
  PROCEDURE expect_fail(
    p_label VARCHAR2,
    p_loan NUMBER, p_cust NUMBER, p_acc NUMBER,
    p_date DATE, p_amt NUMBER, p_fee NUMBER
  ) IS
  BEGIN
    SELECT COUNT(*) INTO v_before_cnt FROM loan_payment;
    INSERT INTO loan_payment (
      loan_id, customer_id, account_id, payment_date, payment_amount,
      remaining_balance, payment_status, late_fee, account_cut_off_date
    ) VALUES (
      p_loan, p_cust, p_acc, p_date, p_amt,
      0, 'PARTIAL', p_fee, p_date
    );
    DBMS_OUTPUT.PUT_LINE(p_label || ' -> UNEXPECTED SUCCESS');
  EXCEPTION
    WHEN OTHERS THEN
      snap;
      DBMS_OUTPUT.PUT_LINE(p_label || ' -> ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE('  lp_count ' || v_before_cnt || ' -> ' || v_after_cnt
        || ' ; bal101=' || v_bal_101 || ' bal102=' || v_bal_102);
  END;
BEGIN
  expect_fail('pending loan 5',     5, 5, 107, DATE '2026-12-21', 100, NULL);
  expect_fail('missing loan 999', 999, 1, 101, DATE '2026-12-21', 100, NULL);
  expect_fail('insufficient funds', 3, 2, 102, DATE '2026-12-21', 9000, NULL);
  expect_fail('overpayment',        3, 2, 102, DATE '2026-12-21', 20000, NULL);
  expect_fail('old payment date',   3, 2, 102, DATE '2024-01-01', 100, NULL);
  expect_fail('amount 0',           3, 2, 102, DATE '2026-12-21', 0, NULL);
END;
/
SPOOL OFF

SPOOL /work/outputs/04_yassin/B5_view_tests.txt
PROMPT ============================================================================
PROMPT B5 - V_CUSTOMER_LOAN_PAYMENTS + TRG_V_CLP_INS tests
PROMPT Part A left loan 3 outstanding 16000 and account 102 = 8000.
PROMPT ============================================================================

PROMPT View definition:
SET LONG 10000
SELECT text FROM user_views WHERE view_name = 'V_CUSTOMER_LOAN_PAYMENTS';

PROMPT Trigger status:
SELECT trigger_name, table_name, status, triggering_event
FROM   user_triggers
WHERE  trigger_name IN ('TRG_LOAN_PAYMENT_BI', 'TRG_V_CLP_INS')
ORDER  BY trigger_name;

PROMPT
PROMPT Loan 5 has no payments, so the inner-join view shows no rows for it:
SELECT COUNT(*) AS loan5_view_rows
FROM   v_customer_loan_payments
WHERE  loan_id = 5;

PROMPT
PROMPT B5 positive: insert 1000 through the view on loan 3 / customer 2 / account 102
PROMPT Account 102 BEFORE (expected 8000.00):
SELECT account_id, balance FROM account WHERE account_id = 102;
INSERT INTO v_customer_loan_payments (
  loan_id, customer_id, account_id, payment_amount, payment_date, late_fee, account_cut_off_date
) VALUES (
  3, 2, 102, 1000, DATE '2026-12-02', NULL, DATE '2026-12-05'
);
PROMPT Account 102 AFTER first view insert (expected 7000.00, deducted once):
SELECT account_id, balance FROM account WHERE account_id = 102;
SELECT payment_id, loan_id, customer_id, account_id, payment_amount, remaining_balance, payment_status
FROM   loan_payment
WHERE  loan_id = 3
ORDER  BY payment_id DESC
FETCH FIRST 1 ROW ONLY;
SELECT customer_id, loan_id, payment_id, payment_amount, remaining_balance, payment_status
FROM   v_customer_loan_payments
WHERE  loan_id = 3
ORDER  BY payment_id DESC
FETCH FIRST 1 ROW ONLY;

PROMPT
PROMPT B5 positive: second view insert 1000 on loan 3
INSERT INTO v_customer_loan_payments (
  loan_id, customer_id, account_id, payment_amount, payment_date, late_fee, account_cut_off_date
) VALUES (
  3, 2, 102, 1000, DATE '2026-12-03', NULL, DATE '2026-12-06'
);
PROMPT Account 102 AFTER second view insert (expected 6000.00):
SELECT account_id, balance FROM account WHERE account_id = 102;
SELECT payment_id, payment_amount, remaining_balance, payment_status
FROM   loan_payment
WHERE  loan_id = 3
ORDER  BY payment_id DESC
FETCH FIRST 1 ROW ONLY;

PROMPT
PROMPT B5 negative cases
DECLARE
  v_before_cnt NUMBER;
  v_after_cnt  NUMBER;
  v_bal_102    NUMBER;
  PROCEDURE expect_fail(
    p_label VARCHAR2,
    p_loan NUMBER, p_cust NUMBER, p_acc NUMBER, p_amt NUMBER, p_date DATE
  ) IS
  BEGIN
    SELECT COUNT(*) INTO v_before_cnt FROM loan_payment;
    INSERT INTO v_customer_loan_payments (
      loan_id, customer_id, account_id, payment_amount, payment_date, late_fee, account_cut_off_date
    ) VALUES (
      p_loan, p_cust, p_acc, p_amt, p_date, NULL, p_date
    );
    DBMS_OUTPUT.PUT_LINE(p_label || ' -> UNEXPECTED SUCCESS');
  EXCEPTION
    WHEN OTHERS THEN
      SELECT COUNT(*) INTO v_after_cnt FROM loan_payment;
      SELECT balance INTO v_bal_102 FROM account WHERE account_id = 102;
      DBMS_OUTPUT.PUT_LINE(p_label || ' -> ' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE('  lp_count ' || v_before_cnt || ' -> ' || v_after_cnt
        || ' ; bal102=' || v_bal_102);
  END;
BEGIN
  expect_fail('view customer mismatch', 3, 1, 102, 100, DATE '2026-12-04');
  expect_fail('view account not owned', 3, 2, 101, 100, DATE '2026-12-04');
  expect_fail('view overpayment',       3, 2, 102, 50000, DATE '2026-12-04');
END;
/
SPOOL OFF

ROLLBACK;
PROMPT All Yassin test DML rolled back; seed state restored.
EXIT
