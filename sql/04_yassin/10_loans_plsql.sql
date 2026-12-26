-- ============================================================================
-- File        : sql/04_yassin/10_loans_plsql.sql
-- Owner       : Yassin (Step 4 - Loans, Payments & Risk Reporting)
-- Tasks       : B4  TRG_LOAN_PAYMENT_BI
--               B5  V_CUSTOMER_LOAN_PAYMENTS + TRG_V_CLP_INS
-- Run as      : homeworku
-- Prereq      : schema + seed; CREATE PROCEDURE / CREATE TRIGGER / CREATE VIEW
-- Rules       : no COMMIT/ROLLBACK in triggers; B4 is the only calculation
--               engine (D5); LOAN_PAYMENT inserts are single-row VALUES (D13)
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON

SPOOL /work/outputs/04_yassin/B4_B5_compile.txt
PROMPT ============================================================================
PROMPT Step 4 - Installing Yassin loan objects (B4, B5)
PROMPT ============================================================================

CREATE OR REPLACE TRIGGER TRG_LOAN_PAYMENT_BI
BEFORE INSERT ON loan_payment
FOR EACH ROW
DECLARE
  v_loan_amount     NUMBER;
  v_loan_customer   NUMBER;
  v_approval        VARCHAR2(10);
  v_latest_date     DATE;
  v_prev_remaining  NUMBER;
  v_balance         NUMBER;
  v_owner_count     NUMBER;
BEGIN
  IF :NEW.payment_date IS NULL THEN
    :NEW.payment_date := SYSDATE;
  END IF;
  IF :NEW.account_cut_off_date IS NULL THEN
    :NEW.account_cut_off_date := :NEW.payment_date;
  END IF;

  IF :NEW.payment_amount IS NULL OR :NEW.payment_amount <= 0 THEN
    RAISE_APPLICATION_ERROR(-20026,
      'Invalid loan payment amount: ' || NVL(TO_CHAR(:NEW.payment_amount), 'NULL'));
  END IF;

  BEGIN
    SELECT loan_amount, customer_id, approval_status
      INTO v_loan_amount, v_loan_customer, v_approval
      FROM loan
     WHERE loan_id = :NEW.loan_id
       FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20020, 'Loan not found: ' || :NEW.loan_id);
  END;

  IF v_approval <> 'APPROVED' THEN
    RAISE_APPLICATION_ERROR(-20020,
      'Loan is not approved: ' || :NEW.loan_id || ' (status=' || v_approval || ')');
  END IF;

  IF :NEW.customer_id IS NULL THEN
    :NEW.customer_id := v_loan_customer;
  ELSIF :NEW.customer_id <> v_loan_customer THEN
    RAISE_APPLICATION_ERROR(-20021,
      'Customer ' || :NEW.customer_id || ' does not own loan ' || :NEW.loan_id);
  END IF;

  SELECT MAX(payment_date)
    INTO v_latest_date
    FROM loan_payment
   WHERE loan_id = :NEW.loan_id;

  IF v_latest_date IS NOT NULL AND :NEW.payment_date < v_latest_date THEN
    RAISE_APPLICATION_ERROR(-20025,
      'Payment date ' || TO_CHAR(:NEW.payment_date, 'YYYY-MM-DD')
      || ' is earlier than the latest payment date '
      || TO_CHAR(v_latest_date, 'YYYY-MM-DD')
      || ' for loan ' || :NEW.loan_id);
  END IF;

  BEGIN
    SELECT remaining_balance
      INTO v_prev_remaining
      FROM (
        SELECT remaining_balance
          FROM loan_payment
         WHERE loan_id = :NEW.loan_id
         ORDER BY payment_date DESC, payment_id DESC
      )
     WHERE ROWNUM = 1;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      v_prev_remaining := v_loan_amount;
  END;

  IF :NEW.payment_amount > v_prev_remaining THEN
    RAISE_APPLICATION_ERROR(-20024,
      'Payment amount ' || TO_CHAR(:NEW.payment_amount)
      || ' exceeds outstanding ' || TO_CHAR(v_prev_remaining)
      || ' for loan ' || :NEW.loan_id);
  END IF;

  :NEW.remaining_balance := v_prev_remaining - :NEW.payment_amount;
  :NEW.payment_status := CASE
                           WHEN :NEW.remaining_balance = 0 THEN 'PAID'
                           WHEN NVL(:NEW.late_fee, 0) > 0 THEN 'OVERDUE'
                           ELSE 'PARTIAL'
                         END;

  BEGIN
    SELECT balance
      INTO v_balance
      FROM account
     WHERE account_id = :NEW.account_id
       FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20022,
        'Account not found: ' || :NEW.account_id);
  END;

  SELECT COUNT(*)
    INTO v_owner_count
    FROM customer_account
   WHERE customer_id = :NEW.customer_id
     AND account_id  = :NEW.account_id;

  IF v_owner_count = 0 THEN
    RAISE_APPLICATION_ERROR(-20022,
      'Customer ' || :NEW.customer_id
      || ' does not own account ' || :NEW.account_id);
  END IF;

  IF v_balance < :NEW.payment_amount THEN
    RAISE_APPLICATION_ERROR(-20023,
      'Insufficient balance on account ' || :NEW.account_id
      || ' (balance=' || TO_CHAR(v_balance)
      || ', amount=' || TO_CHAR(:NEW.payment_amount) || ')');
  END IF;

  UPDATE account
     SET balance = balance - :NEW.payment_amount
   WHERE account_id = :NEW.account_id;
END;
/

SHOW ERRORS TRIGGER TRG_LOAN_PAYMENT_BI

CREATE OR REPLACE VIEW v_customer_loan_payments AS
SELECT c.customer_id,
       c.first_name              AS customer_first_name,
       c.last_name               AS customer_last_name,
       l.loan_id,
       l.loan_amount,
       l.approval_status,
       p.payment_id,
       p.account_id,
       p.payment_date,
       p.payment_amount,
       p.remaining_balance,
       p.payment_status,
       p.late_fee,
       p.account_cut_off_date
FROM   customer c
JOIN   loan l          ON l.customer_id = c.customer_id
JOIN   loan_payment p  ON p.loan_id     = l.loan_id;
/

CREATE OR REPLACE TRIGGER TRG_V_CLP_INS
INSTEAD OF INSERT ON v_customer_loan_payments
FOR EACH ROW
BEGIN
  -- Route only. Remaining balance, status, defaults and the account
  -- deduction are computed by TRG_LOAN_PAYMENT_BI (D5: no double deduction).
  INSERT INTO loan_payment (
    loan_id, customer_id, account_id, payment_date, payment_amount,
    remaining_balance, payment_status, late_fee, account_cut_off_date
  ) VALUES (
    :NEW.loan_id, :NEW.customer_id, :NEW.account_id, :NEW.payment_date, :NEW.payment_amount,
    0, 'PARTIAL', :NEW.late_fee, :NEW.account_cut_off_date
  );
END;
/

SHOW ERRORS TRIGGER TRG_V_CLP_INS

PROMPT
PROMPT Installed objects:
COLUMN object_name FORMAT A32
COLUMN object_type FORMAT A16
COLUMN status      FORMAT A10
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN (
         'TRG_LOAN_PAYMENT_BI',
         'V_CUSTOMER_LOAN_PAYMENTS',
         'TRG_V_CLP_INS'
       )
ORDER  BY object_type, object_name;

PROMPT
PROMPT USER_ERRORS (expected: no rows):
SELECT name, type, line, position, text
FROM   user_errors
WHERE  name IN ('TRG_LOAN_PAYMENT_BI', 'TRG_V_CLP_INS', 'V_CUSTOMER_LOAN_PAYMENTS')
ORDER  BY name, sequence;

PROMPT
PROMPT View definition:
SET LONG 10000
SELECT text FROM user_views WHERE view_name = 'V_CUSTOMER_LOAN_PAYMENTS';

PROMPT
PROMPT Trigger status:
SELECT trigger_name, table_name, status, triggering_event
FROM   user_triggers
WHERE  trigger_name IN ('TRG_LOAN_PAYMENT_BI', 'TRG_V_CLP_INS')
ORDER  BY trigger_name;

PROMPT
PROMPT 10_loans_plsql.sql finished.
SPOOL OFF
EXIT
