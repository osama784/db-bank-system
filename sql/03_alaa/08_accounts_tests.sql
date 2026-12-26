-- ============================================================================
-- File        : sql/03_alaa/08_accounts_tests.sql
-- Owner       : Alaa (Step 3)
-- Tasks       : B1 query capture (clean seed), B2 positive/negative tests,
--               B3 positive/negative tests, CHECK-constraint backstop
-- Run as      : homeworku
-- Prereq      : 08_accounts_plsql.sql compiled; seed state loaded
-- Rerun       : safe - every mutating test is rolled back; seed is preserved
-- Output      : /work/outputs/03_alaa/B1_*.txt, B2_*.txt, B3_*.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON
WHENEVER SQLERROR CONTINUE

-- ############################################################################
-- B1 - capture BEFORE any test changes balances or loan payments
-- ############################################################################
SPOOL /work/outputs/03_alaa/B1_net_balance.txt
PROMPT ============================================================================
PROMPT B1 - F_CUSTOMER_NET_BALANCE on clean seed
PROMPT Expected: 1=23000.00  2=-2600.00  3=23500.00  4=17700.00  5=7600.00  6=5000.00
PROMPT ============================================================================

COLUMN customer_id FORMAT 9990
COLUMN full_name   FORMAT A20
COLUMN net_balance FORMAT 999,990.00

PROMPT
PROMPT All customers:
SELECT c.customer_id,
       c.first_name || ' ' || c.last_name AS full_name,
       F_CUSTOMER_NET_BALANCE(c.customer_id) AS net_balance
FROM   customer c
ORDER  BY c.customer_id;

PROMPT
PROMPT Single-customer call (Customer_ID = 1):
SELECT c.customer_id,
       c.first_name || ' ' || c.last_name AS full_name,
       F_CUSTOMER_NET_BALANCE(c.customer_id) AS net_balance
FROM   customer c
WHERE  c.customer_id = 1;

PROMPT
PROMPT Missing customer (expected -20001):
DECLARE
  v_dummy NUMBER;
BEGIN
  v_dummy := F_CUSTOMER_NET_BALANCE(9999);
  DBMS_OUTPUT.PUT_LINE('UNEXPECTED SUCCESS: ' || v_dummy);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Caught: ' || SQLERRM);
END;
/
SPOOL OFF

-- ############################################################################
-- B2 - internal transfer tests
-- ############################################################################
SPOOL /work/outputs/03_alaa/B2_transfer_tests.txt
PROMPT ============================================================================
PROMPT B2 - P_TRANSFER_FUNDS tests (all mutating cases rolled back)
PROMPT ============================================================================

PROMPT
PROMPT B2 positive: transfer 500 from 101 to 102
PROMPT Balances BEFORE:
SELECT account_id, balance FROM account WHERE account_id IN (101, 102) ORDER BY account_id;

SAVEPOINT b2_positive;
BEGIN
  P_TRANSFER_FUNDS(101, 102, 500, 'B2 positive test 101 to 102');
  DBMS_OUTPUT.PUT_LINE('P_TRANSFER_FUNDS(101, 102, 500) succeeded (not committed).');
END;
/

PROMPT Balances AFTER (expected 101=24500.00, 102=8500.00):
SELECT account_id, balance FROM account WHERE account_id IN (101, 102) ORDER BY account_id;

PROMPT New TRANSACTION row:
COLUMN transaction_id FORMAT 9990
COLUMN transaction_type FORMAT A12
COLUMN description FORMAT A36
COLUMN sender_account_id FORMAT 9990
COLUMN receiver_account_id FORMAT 9990
SELECT transaction_id, transaction_date, transaction_type, amount, description,
       sender_account_id, receiver_account_id, card_id
FROM   transaction
WHERE  transaction_type = 'TRANSFER'
AND    sender_account_id = 101
AND    receiver_account_id = 102
AND    amount = 500
ORDER  BY transaction_id DESC
FETCH FIRST 1 ROW ONLY;

ROLLBACK TO SAVEPOINT b2_positive;
PROMPT Rolled back B2 positive test. Seed balances restored.

PROMPT
PROMPT B2 negative cases (each must leave balances and TRANSACTION unchanged)
PROMPT Snapshot BEFORE negative cases:
SELECT account_id, balance FROM account WHERE account_id IN (101, 102) ORDER BY account_id;
SELECT COUNT(*) AS txn_count_before FROM transaction;
SELECT NVL(MAX(transaction_id), 0) AS max_txn_id_before FROM transaction;

DECLARE
  PROCEDURE expect_fail(p_label VARCHAR2, p_from NUMBER, p_to NUMBER, p_amount NUMBER) IS
  BEGIN
    P_TRANSFER_FUNDS(p_from, p_to, p_amount, p_label);
    DBMS_OUTPUT.PUT_LINE(p_label || ' -> UNEXPECTED SUCCESS');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE(p_label || ' -> ' || SQLERRM);
  END;
BEGIN
  expect_fail('amount 0',        101, 102, 0);
  expect_fail('amount -50',      101, 102, -50);
  expect_fail('amount NULL',     101, 102, NULL);
  expect_fail('same account',    101, 101, 100);
  expect_fail('sender missing',  9999, 102, 100);
  expect_fail('receiver missing',101, 9999, 100);
  expect_fail('insufficient',    101, 102, 1000000);
END;
/

PROMPT Balances AFTER negative cases (must match seed 101=25000.00, 102=8000.00):
SELECT account_id, balance FROM account WHERE account_id IN (101, 102) ORDER BY account_id;
SELECT COUNT(*) AS txn_count_after FROM transaction;
SELECT NVL(MAX(transaction_id), 0) AS max_txn_id_after FROM transaction;

PROMPT
PROMPT CHECK constraint backstop: Balance cannot go negative
UPDATE account SET balance = -1 WHERE account_id = 101;
ROLLBACK;
SELECT account_id, balance FROM account WHERE account_id = 101;
SPOOL OFF

-- ############################################################################
-- B3 - card payment tests
-- Seed cards (Muhammad):
--   Card 1  4111222233334441  CVV 123  acc 101  ACTIVE   exp 2029-01-31
--   Card 4  4111222233334444  CVV 456  acc 106  BLOCKED  exp 2028-06-30
--   Card 5  4111222233334445  CVV 567  acc 106  EXPIRED  exp 2023-12-31
-- ############################################################################
SPOOL /work/outputs/03_alaa/B3_card_tests.txt
PROMPT ============================================================================
PROMPT B3 - P_CARD_PAYMENT tests (all mutating cases rolled back)
PROMPT ============================================================================

PROMPT
PROMPT Seed cards used by the tests:
COLUMN card_number FORMAT A18
COLUMN card_status FORMAT A10
SELECT card_id, card_number, cvv_code, card_status, expiration_date, account_id, customer_id
FROM   card
ORDER  BY card_id;

PROMPT
PROMPT B3 positive: Card 1 payment 120.00 from account 101
PROMPT Balance 101 BEFORE:
SELECT account_id, balance FROM account WHERE account_id = 101;

SAVEPOINT b3_positive;
BEGIN
  P_CARD_PAYMENT('4111222233334441', '123', 101, 120, 'B3 positive card payment');
  DBMS_OUTPUT.PUT_LINE('P_CARD_PAYMENT card 1 / 120.00 succeeded (not committed).');
END;
/

PROMPT Balance 101 AFTER (expected 24880.00):
SELECT account_id, balance FROM account WHERE account_id = 101;

PROMPT New TRANSACTION row (WITHDRAWAL, sender 101, card 1):
SELECT transaction_id, transaction_date, transaction_type, amount, description,
       sender_account_id, receiver_account_id, card_id
FROM   transaction
WHERE  transaction_type = 'WITHDRAWAL'
AND    sender_account_id = 101
AND    card_id = 1
AND    amount = 120
ORDER  BY transaction_id DESC
FETCH FIRST 1 ROW ONLY;

ROLLBACK TO SAVEPOINT b3_positive;
PROMPT Rolled back B3 positive test. Seed balance restored.

PROMPT
PROMPT B3 negative cases
PROMPT Snapshot BEFORE:
SELECT account_id, balance FROM account WHERE account_id IN (101, 102, 106) ORDER BY account_id;
SELECT COUNT(*) AS txn_count_before FROM transaction;

DECLARE
  PROCEDURE expect_fail(
    p_label   VARCHAR2,
    p_card    VARCHAR2,
    p_cvv     VARCHAR2,
    p_account NUMBER,
    p_amount  NUMBER
  ) IS
  BEGIN
    P_CARD_PAYMENT(p_card, p_cvv, p_account, p_amount, p_label);
    DBMS_OUTPUT.PUT_LINE(p_label || ' -> UNEXPECTED SUCCESS');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE(p_label || ' -> ' || SQLERRM);
  END;
BEGIN
  expect_fail('unknown card',     '0000000000000000', '123', 101, 50);
  expect_fail('wrong CVV',        '4111222233334441', '999', 101, 50);
  expect_fail('expired card 5',   '4111222233334445', '567', 106, 50);
  expect_fail('blocked card 4',   '4111222233334444', '456', 106, 50);
  expect_fail('card/account mismatch', '4111222233334441', '123', 102, 50);
  expect_fail('insufficient funds', '4111222233334441', '123', 101, 1000000);
  expect_fail('amount 0',         '4111222233334441', '123', 101, 0);
END;
/

PROMPT Balances AFTER negative cases (must match seed):
SELECT account_id, balance FROM account WHERE account_id IN (101, 102, 106) ORDER BY account_id;
SELECT COUNT(*) AS txn_count_after FROM transaction;
SPOOL OFF

ROLLBACK;
PROMPT
PROMPT 08_accounts_tests.sql finished. All test DML rolled back; seed state preserved.
EXIT
