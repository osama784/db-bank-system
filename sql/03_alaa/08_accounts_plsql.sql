-- ============================================================================
-- File        : sql/03_alaa/08_accounts_plsql.sql
-- Owner       : Alaa (Step 3 - Accounts, Transfers, Cards & Concurrency)
-- Tasks       : B1  F_CUSTOMER_NET_BALANCE
--               B2  P_TRANSFER_FUNDS   (deadlock-safe lock order)
--               B3  P_CARD_PAYMENT
--               optional safety-net trigger TRG_TXN_CARD_CHECK
-- Run as      : homeworku (homeworku/Homework2026@//localhost:1521/FREEPDB1)
-- Prereq      : Phase 1-3 done (schema + seed). CREATE PROCEDURE / CREATE
--               TRIGGER must be granted to HOMEWORKU (see handoff note).
--               No COMMIT / ROLLBACK inside any unit - the caller decides.
-- Rerun       : safe - CREATE OR REPLACE
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON

SPOOL /work/outputs/03_alaa/B0_compile.txt
PROMPT ============================================================================
PROMPT Step 3 - Installing Alaa PL/SQL objects (B1, B2, B3)
PROMPT ============================================================================

-- ############################################################################
-- B1 - F_CUSTOMER_NET_BALANCE
--      Net balance = SUM(account balance * ownership share)
--                    - SUM(outstanding of APPROVED loans)
--      Outstanding of a loan = Remaining_Balance of the latest LOAN_PAYMENT
--      (Payment_Date DESC, Payment_ID DESC), or Loan_Amount if the loan has
--      no payments. PENDING / REJECTED loans are ignored.
-- ############################################################################
CREATE OR REPLACE FUNCTION F_CUSTOMER_NET_BALANCE (
  p_customer_id IN NUMBER
) RETURN NUMBER
IS
  v_exists NUMBER;
  v_assets NUMBER;
  v_debt   NUMBER;
BEGIN
  SELECT COUNT(*)
    INTO v_exists
    FROM customer
   WHERE customer_id = p_customer_id;

  IF v_exists = 0 THEN
    RAISE_APPLICATION_ERROR(-20001, 'Customer not found: ' || p_customer_id);
  END IF;

  SELECT NVL(SUM(a.balance * ca.ownership_share), 0)
    INTO v_assets
    FROM customer_account ca
    JOIN account a ON a.account_id = ca.account_id
   WHERE ca.customer_id = p_customer_id;

  SELECT NVL(SUM(
           NVL((
             SELECT remaining_balance
               FROM (
                 SELECT lp.remaining_balance
                   FROM loan_payment lp
                  WHERE lp.loan_id = l.loan_id
                  ORDER BY lp.payment_date DESC, lp.payment_id DESC
               )
              WHERE ROWNUM = 1
           ), l.loan_amount)
         ), 0)
    INTO v_debt
    FROM loan l
   WHERE l.customer_id = p_customer_id
     AND l.approval_status = 'APPROVED';

  RETURN ROUND(v_assets - v_debt, 2);
END F_CUSTOMER_NET_BALANCE;
/

SHOW ERRORS FUNCTION F_CUSTOMER_NET_BALANCE

-- ############################################################################
-- B2 - P_TRANSFER_FUNDS
--      Locks both account rows in ascending Account_ID order (LEAST first,
--      then GREATEST) so opposite transfers cannot form a deadlock cycle.
--      This is also the B11 fix.
-- ############################################################################
CREATE OR REPLACE PROCEDURE P_TRANSFER_FUNDS (
  p_from_account_id IN NUMBER,
  p_to_account_id   IN NUMBER,
  p_amount          IN NUMBER,
  p_description     IN VARCHAR2 DEFAULT NULL
)
IS
  v_lo_id     NUMBER;
  v_hi_id     NUMBER;
  v_lo_bal    NUMBER;
  v_hi_bal    NUMBER;
  v_from_bal  NUMBER;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE_APPLICATION_ERROR(-20010,
      'Invalid transfer amount: ' || NVL(TO_CHAR(p_amount), 'NULL'));
  END IF;

  -- Explicit NULL checks: LEAST/GREATEST and '=' ignore NULLs, so without
  -- these a NULL sender would be reported as a missing receiver.
  IF p_from_account_id IS NULL THEN
    RAISE_APPLICATION_ERROR(-20012, 'Sender account not found: NULL');
  END IF;

  IF p_to_account_id IS NULL THEN
    RAISE_APPLICATION_ERROR(-20014, 'Receiver account not found: NULL');
  END IF;

  IF p_from_account_id = p_to_account_id THEN
    RAISE_APPLICATION_ERROR(-20011,
      'Sender and receiver accounts must be different: ' || p_from_account_id);
  END IF;

  v_lo_id := LEAST(p_from_account_id, p_to_account_id);
  v_hi_id := GREATEST(p_from_account_id, p_to_account_id);

  BEGIN
    SELECT account_id, balance
      INTO v_lo_id, v_lo_bal
      FROM account
     WHERE account_id = v_lo_id
       FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      IF v_lo_id = p_from_account_id THEN
        RAISE_APPLICATION_ERROR(-20012,
          'Sender account not found: ' || p_from_account_id);
      ELSE
        RAISE_APPLICATION_ERROR(-20014,
          'Receiver account not found: ' || p_to_account_id);
      END IF;
  END;

  BEGIN
    SELECT account_id, balance
      INTO v_hi_id, v_hi_bal
      FROM account
     WHERE account_id = v_hi_id
       FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      IF v_hi_id = p_from_account_id THEN
        RAISE_APPLICATION_ERROR(-20012,
          'Sender account not found: ' || p_from_account_id);
      ELSE
        RAISE_APPLICATION_ERROR(-20014,
          'Receiver account not found: ' || p_to_account_id);
      END IF;
  END;

  IF p_from_account_id = v_lo_id THEN
    v_from_bal := v_lo_bal;
  ELSE
    v_from_bal := v_hi_bal;
  END IF;

  IF v_from_bal < p_amount THEN
    RAISE_APPLICATION_ERROR(-20013,
      'Insufficient balance on account ' || p_from_account_id
      || ' (balance=' || TO_CHAR(v_from_bal) || ', amount=' || TO_CHAR(p_amount) || ')');
  END IF;

  UPDATE account
     SET balance = balance - p_amount
   WHERE account_id = p_from_account_id;

  UPDATE account
     SET balance = balance + p_amount
   WHERE account_id = p_to_account_id;

  INSERT INTO transaction (
    transaction_type, amount, description,
    sender_account_id, receiver_account_id
  ) VALUES (
    'TRANSFER', p_amount, NVL(p_description, 'Internal transfer'),
    p_from_account_id, p_to_account_id
  );
END P_TRANSFER_FUNDS;
/

SHOW ERRORS PROCEDURE P_TRANSFER_FUNDS

-- ############################################################################
-- B3 - P_CARD_PAYMENT
--      Validates amount, card existence, CVV, expiry, status, and that the
--      card belongs to the given account (and the holder owns that account),
--      then withdraws the amount and records a WITHDRAWAL row.
-- ############################################################################
CREATE OR REPLACE PROCEDURE P_CARD_PAYMENT (
  p_card_number IN VARCHAR2,
  p_cvv         IN VARCHAR2,
  p_account_id  IN NUMBER,
  p_amount      IN NUMBER,
  p_description IN VARCHAR2 DEFAULT NULL
)
IS
  v_card_id       NUMBER;
  v_cvv           VARCHAR2(3);
  v_expiration    DATE;
  v_status        VARCHAR2(10);
  v_card_account  NUMBER;
  v_card_customer NUMBER;
  v_owner_count   NUMBER;
  v_balance       NUMBER;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE_APPLICATION_ERROR(-20010,
      'Invalid payment amount: ' || NVL(TO_CHAR(p_amount), 'NULL'));
  END IF;

  BEGIN
    SELECT card_id, cvv_code, expiration_date, card_status, account_id, customer_id
      INTO v_card_id, v_cvv, v_expiration, v_status, v_card_account, v_card_customer
      FROM card
     WHERE card_number = p_card_number;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20015,
        'Card not found: ' || NVL(p_card_number, 'NULL'));
  END;

  IF p_cvv IS NULL OR v_cvv <> p_cvv THEN
    RAISE_APPLICATION_ERROR(-20016, 'Invalid CVV for card ' || p_card_number);
  END IF;

  IF v_expiration < TRUNC(SYSDATE) THEN
    RAISE_APPLICATION_ERROR(-20017, 'Card expired: ' || p_card_number);
  END IF;

  IF v_status <> 'ACTIVE' THEN
    RAISE_APPLICATION_ERROR(-20018,
      'Card is not active (status=' || v_status || ')');
  END IF;

  IF v_card_account <> p_account_id THEN
    RAISE_APPLICATION_ERROR(-20019,
      'Card ' || p_card_number || ' does not belong to account ' || p_account_id);
  END IF;

  SELECT COUNT(*)
    INTO v_owner_count
    FROM customer_account
   WHERE customer_id = v_card_customer
     AND account_id  = p_account_id;

  IF v_owner_count = 0 THEN
    RAISE_APPLICATION_ERROR(-20019,
      'Card holder is not an owner of account ' || p_account_id);
  END IF;

  BEGIN
    SELECT balance
      INTO v_balance
      FROM account
     WHERE account_id = p_account_id
       FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20014,
        'Account not found: ' || p_account_id);
  END;

  IF v_balance < p_amount THEN
    RAISE_APPLICATION_ERROR(-20013,
      'Insufficient balance on account ' || p_account_id
      || ' (balance=' || TO_CHAR(v_balance) || ', amount=' || TO_CHAR(p_amount) || ')');
  END IF;

  UPDATE account
     SET balance = balance - p_amount
   WHERE account_id = p_account_id;

  INSERT INTO transaction (
    transaction_type, amount, description,
    sender_account_id, card_id
  ) VALUES (
    'WITHDRAWAL', p_amount, NVL(p_description, 'Card payment'),
    p_account_id, v_card_id
  );
END P_CARD_PAYMENT;
/

SHOW ERRORS PROCEDURE P_CARD_PAYMENT

-- ############################################################################
-- Optional safety net: BEFORE INSERT on TRANSACTION.
-- When Card_ID is present, the card must be ACTIVE, unexpired, and linked to
-- Sender_Account_ID. CVV cannot be checked here because TRANSACTION has no
-- CVV column. TRANSFER rows with Card_ID NULL are ignored.
-- ############################################################################
CREATE OR REPLACE TRIGGER TRG_TXN_CARD_CHECK
BEFORE INSERT ON transaction
FOR EACH ROW
WHEN (NEW.card_id IS NOT NULL)
DECLARE
  v_status     VARCHAR2(10);
  v_expiration DATE;
  v_account_id NUMBER;
BEGIN
  SELECT card_status, expiration_date, account_id
    INTO v_status, v_expiration, v_account_id
    FROM card
   WHERE card_id = :NEW.card_id;

  IF v_expiration < TRUNC(SYSDATE) THEN
    RAISE_APPLICATION_ERROR(-20017, 'Card expired: card_id=' || :NEW.card_id);
  END IF;

  IF v_status <> 'ACTIVE' THEN
    RAISE_APPLICATION_ERROR(-20018,
      'Card is not active (status=' || v_status || ')');
  END IF;

  IF :NEW.sender_account_id IS NULL OR v_account_id <> :NEW.sender_account_id THEN
    RAISE_APPLICATION_ERROR(-20019,
      'Card does not belong to sender account');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20015, 'Card not found: card_id=' || :NEW.card_id);
END;
/

SHOW ERRORS TRIGGER TRG_TXN_CARD_CHECK

PROMPT
PROMPT Installed objects:
COLUMN object_name FORMAT A32
COLUMN object_type FORMAT A16
COLUMN status      FORMAT A10
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN (
         'F_CUSTOMER_NET_BALANCE',
         'P_TRANSFER_FUNDS',
         'P_CARD_PAYMENT',
         'TRG_TXN_CARD_CHECK'
       )
ORDER  BY object_type, object_name;

PROMPT
PROMPT USER_ERRORS for Alaa objects (expected: no rows):
COLUMN name FORMAT A32
COLUMN text FORMAT A80
SELECT name, type, line, position, text
FROM   user_errors
WHERE  name IN (
         'F_CUSTOMER_NET_BALANCE',
         'P_TRANSFER_FUNDS',
         'P_CARD_PAYMENT',
         'TRG_TXN_CARD_CHECK'
       )
ORDER  BY name, sequence;

PROMPT
PROMPT 08_accounts_plsql.sql finished.
SPOOL OFF
EXIT
