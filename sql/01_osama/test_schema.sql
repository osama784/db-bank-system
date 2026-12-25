-- ============================================================================
-- File        : sql/01_osama/test_schema.sql
-- Owner       : Osama  (Step 1 - Foundation)
-- Task        : A10 verification - objects, constraints, identity columns and
--               constraint behavior checks (positive + negative cases)
-- Run as      : homeworku  (connect: homeworku/Homework2026@//localhost:1521/FREEPDB1)
-- Prereq      : 02_schema.sql has been executed
-- Rerun       : safe - all behavior checks are rolled back; no data is kept
-- Output      : /work/outputs/01_osama/A10_tables_list.txt,
--               A10_constraints_summary.txt, A10_identity_columns.txt,
--               A10_constraint_tests.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON

-- ############################################################################
-- 1) Tables: the 10 tables of the schema with their column counts
-- ############################################################################
SPOOL /work/outputs/01_osama/A10_tables_list.txt
PROMPT ============================================================================
PROMPT A10 - Tables of schema HOMEWORKU (run as HOMEWORKU)
PROMPT ============================================================================
CLEAR COLUMNS
COLUMN table_name       FORMAT A20
COLUMN status           FORMAT A10
COLUMN columns_found    FORMAT 9990
COLUMN columns_expected FORMAT 9990
WITH expected (table_name, expected_columns) AS (
  SELECT 'BRANCH', 4 FROM dual UNION ALL
  SELECT 'EMPLOYEE', 5 FROM dual UNION ALL
  SELECT 'CUSTOMER', 7 FROM dual UNION ALL
  SELECT 'EXTERNAL_CUSTOMER', 6 FROM dual UNION ALL
  SELECT 'ACCOUNT', 6 FROM dual UNION ALL
  SELECT 'CUSTOMER_ACCOUNT', 3 FROM dual UNION ALL
  SELECT 'CARD', 9 FROM dual UNION ALL
  SELECT 'LOAN', 7 FROM dual UNION ALL
  SELECT 'LOAN_PAYMENT', 10 FROM dual UNION ALL
  SELECT 'TRANSACTION', 10 FROM dual
)
SELECT e.table_name,
       CASE WHEN t.table_name IS NULL THEN 'MISSING' ELSE 'OK' END AS status,
       NVL((SELECT COUNT(*) FROM user_tab_columns c WHERE c.table_name = e.table_name), 0) AS columns_found,
       e.expected_columns
FROM   expected e
LEFT   JOIN user_tables t ON t.table_name = e.table_name
ORDER  BY e.table_name;

PROMPT
PROMPT summary
SELECT COUNT(*) AS expected_tables,
       COUNT(t.table_name) AS tables_found
FROM   (SELECT 'BRANCH' AS table_name FROM dual UNION ALL
        SELECT 'EMPLOYEE' FROM dual UNION ALL
        SELECT 'CUSTOMER' FROM dual UNION ALL
        SELECT 'EXTERNAL_CUSTOMER' FROM dual UNION ALL
        SELECT 'ACCOUNT' FROM dual UNION ALL
        SELECT 'CUSTOMER_ACCOUNT' FROM dual UNION ALL
        SELECT 'CARD' FROM dual UNION ALL
        SELECT 'LOAN' FROM dual UNION ALL
        SELECT 'LOAN_PAYMENT' FROM dual UNION ALL
        SELECT 'TRANSACTION' FROM dual) e
LEFT   JOIN user_tables t ON t.table_name = e.table_name;

PROMPT
PROMPT data dictionary comments (10 table comments + 67 column comments expected)
SELECT COUNT(*) AS table_comments
FROM   user_tab_comments
WHERE  comments IS NOT NULL
  AND  table_name IN ('BRANCH','EMPLOYEE','CUSTOMER','EXTERNAL_CUSTOMER','ACCOUNT',
                      'CUSTOMER_ACCOUNT','CARD','LOAN','LOAN_PAYMENT','TRANSACTION');

SELECT COUNT(*) AS column_comments
FROM   user_col_comments
WHERE  comments IS NOT NULL
  AND  table_name IN ('BRANCH','EMPLOYEE','CUSTOMER','EXTERNAL_CUSTOMER','ACCOUNT',
                      'CUSTOMER_ACCOUNT','CARD','LOAN','LOAN_PAYMENT','TRANSACTION');
SPOOL OFF

-- ############################################################################
-- 2) Constraints: count by type + list of the named constraints
-- ############################################################################
SPOOL /work/outputs/01_osama/A10_constraints_summary.txt
PROMPT ============================================================================
PROMPT A10 - Constraints of schema HOMEWORKU
PROMPT ============================================================================
CLEAR COLUMNS
COLUMN constraint_type FORMAT A34
COLUMN total           FORMAT 9990
PROMPT constraints by type
SELECT DECODE(constraint_type,
              'P', 'P - primary key',
              'U', 'U - unique',
              'R', 'R - foreign key',
              'C', 'C - check / not null') AS constraint_type,
       COUNT(*) AS total
FROM   user_constraints
GROUP  BY constraint_type
ORDER  BY constraint_type;

PROMPT
PROMPT named constraints (PK_, UQ_, FK_, CK_)
CLEAR COLUMNS
COLUMN table_name      FORMAT A18
COLUMN constraint_type FORMAT A4
COLUMN constraint_name FORMAT A30
SELECT table_name, constraint_type, constraint_name
FROM   user_constraints
WHERE  constraint_name NOT LIKE 'SYS_%'
ORDER  BY table_name, constraint_type, constraint_name;

PROMPT
PROMPT summary of named constraints
SELECT constraint_type, COUNT(*) AS named_constraints
FROM   user_constraints
WHERE  constraint_name NOT LIKE 'SYS_%'
GROUP  BY constraint_type
ORDER  BY constraint_type;
SPOOL OFF

-- ############################################################################
-- 3) Identity columns (all start at 1000)
-- ############################################################################
SPOOL /work/outputs/01_osama/A10_identity_columns.txt
PROMPT ============================================================================
PROMPT A10 - Identity columns (GENERATED BY DEFAULT ON NULL AS IDENTITY, START WITH 1000)
PROMPT 9 identity columns: one per table with a surrogate primary key. CUSTOMER_ACCOUNT
PROMPT has no identity column because its primary key is the composite (Customer_ID, Account_ID).
PROMPT ============================================================================
CLEAR COLUMNS
COLUMN table_name       FORMAT A18
COLUMN column_name      FORMAT A16
COLUMN generation_type  FORMAT A14
COLUMN sequence_name    FORMAT A18
COLUMN start_with       FORMAT A20
COLUMN increment_by     FORMAT A17
SELECT table_name,
       column_name,
       generation_type,
       sequence_name,
       REGEXP_SUBSTR(identity_options, 'START WITH: [0-9]+')   AS start_with,
       REGEXP_SUBSTR(identity_options, 'INCREMENT BY: [0-9]+') AS increment_by
FROM   user_tab_identity_cols
ORDER  BY table_name;

PROMPT
PROMPT Check: every identity column starts at 1000
SELECT COUNT(*) AS identity_columns,
       SUM(CASE WHEN identity_options LIKE 'START WITH: 1000,%' THEN 1 ELSE 0 END) AS start_at_1000
FROM   user_tab_identity_cols;
SPOOL OFF

-- ############################################################################
-- 4) Constraint behavior checks
--    Each test runs in a SAVEPOINT and is rolled back; the fixture rows are
--    rolled back at the end, so the schema stays empty.
-- ############################################################################
SPOOL /work/outputs/01_osama/A10_constraint_tests.txt
PROMPT ============================================================================
PROMPT A10 - Constraint behavior checks (fixture rows are inserted then rolled back)
PROMPT ============================================================================
DECLARE
  v_fail NUMBER := 0;

  PROCEDURE run_fail(p_name VARCHAR2, p_sql VARCHAR2, p_expect VARCHAR2) IS
    v_err VARCHAR2(400);
  BEGIN
    SAVEPOINT sp_case;
    BEGIN
      EXECUTE IMMEDIATE p_sql;
    EXCEPTION
      WHEN OTHERS THEN
        v_err := SQLERRM;
    END;
    ROLLBACK TO sp_case;
    IF v_err IS NULL THEN
      DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 50) || ' -> FAIL (no error raised, row accepted)');
      v_fail := v_fail + 1;
    ELSIF INSTR(v_err, p_expect) > 0 THEN
      DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 50) || ' -> PASS: rejected - ' || v_err);
    ELSE
      DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 50) || ' -> FAIL: ' || v_err || ' (expected ' || p_expect || ')');
      v_fail := v_fail + 1;
    END IF;
  END run_fail;

  PROCEDURE run_ok(p_name VARCHAR2, p_sql VARCHAR2) IS
    v_err VARCHAR2(400);
  BEGIN
    SAVEPOINT sp_ok;
    BEGIN
      EXECUTE IMMEDIATE p_sql;
    EXCEPTION
      WHEN OTHERS THEN
        v_err := SQLERRM;
    END;
    ROLLBACK TO sp_ok;
    IF v_err IS NULL THEN
      DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 50) || ' -> PASS: accepted (rolled back)');
    ELSE
      DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 50) || ' -> FAIL: ' || v_err);
      v_fail := v_fail + 1;
    END IF;
  END run_ok;
BEGIN
  -- Fixture rows used by the tests. Nothing is committed: the block ends with
  -- a ROLLBACK, so the schema stays exactly as it was before the tests.
  INSERT INTO BRANCH (Branch_ID, Branch_Code, Address, Phone)
  VALUES (1, 'TST-001', 'Test branch', '000');
  INSERT INTO CUSTOMER (Customer_ID, First_Name, Last_Name, Date_of_Birth, Email)
  VALUES (1, 'Test', 'Customer', DATE '1990-01-01', 'test.customer@example.com');
  INSERT INTO ACCOUNT (Account_ID, Account_Number, Account_Type, Balance, Branch_ID)
  VALUES (101, '101', 'CHECKING', 1000, 1);
  INSERT INTO ACCOUNT (Account_ID, Account_Number, Account_Type, Balance, Branch_ID)
  VALUES (102, '102', 'SAVINGS', 500, 1);

  DBMS_OUTPUT.PUT_LINE('--- negative tests (invalid rows must be rejected) ---');
  DBMS_OUTPUT.PUT_LINE('    (test 1: a BOGUS Transaction_Type violates CK_TXN_TYPE and also the dependent');
  DBMS_OUTPUT.PUT_LINE('     CK_TXN_ACCOUNTS shape check, so Oracle reports whichever CHECK it evaluates first)');
  DBMS_OUTPUT.PUT_LINE('');

  run_fail('1. bad Transaction_Type (BOGUS)',
           'INSERT INTO TRANSACTION (Transaction_Type, Amount, Receiver_Account_ID) VALUES (''BOGUS'', 100, 102)',
           'CK_TXN_');

  run_fail('2. negative Account.Balance (-5)',
           'INSERT INTO ACCOUNT (Account_ID, Account_Number, Account_Type, Balance, Branch_ID) VALUES (103, ''103'', ''CHECKING'', -5, 1)',
           'CK_ACCOUNT_BALANCE');

  run_fail('3. bad Account_Type (CRYPTO)',
           'INSERT INTO ACCOUNT (Account_ID, Account_Number, Account_Type, Balance, Branch_ID) VALUES (103, ''103'', ''CRYPTO'', 100, 1)',
           'CK_ACCOUNT_TYPE');

  run_fail('4. duplicate Account_Number (101 again)',
           'INSERT INTO ACCOUNT (Account_ID, Account_Number, Account_Type, Balance, Branch_ID) VALUES (104, ''101'', ''SAVINGS'', 100, 1)',
           'UQ_ACCOUNT_NUMBER');

  run_fail('5. TRANSFER sender = receiver',
           'INSERT INTO TRANSACTION (Transaction_Type, Amount, Sender_Account_ID, Receiver_Account_ID) VALUES (''TRANSFER'', 100, 101, 101)',
           'CK_TXN_ACCOUNTS');

  run_fail('6. DEPOSIT with a sender account',
           'INSERT INTO TRANSACTION (Transaction_Type, Amount, Sender_Account_ID, Receiver_Account_ID) VALUES (''DEPOSIT'', 100, 101, 102)',
           'CK_TXN_ACCOUNTS');

  run_fail('7. WITHDRAWAL without sender account',
           'INSERT INTO TRANSACTION (Transaction_Type, Amount) VALUES (''WITHDRAWAL'', 100)',
           'CK_TXN_ACCOUNTS');

  run_fail('8. TRANSACTION.Amount = 0',
           'INSERT INTO TRANSACTION (Transaction_Type, Amount, Receiver_Account_ID) VALUES (''DEPOSIT'', 0, 102)',
           'CK_TXN_AMOUNT');

  run_fail('9. FK delete: branch referenced by account',
           'DELETE FROM BRANCH WHERE Branch_ID = 1',
           'FK_ACCOUNT_BRANCH');

  run_fail('10. CARD number not 16 digits (REGEXP)',
           'INSERT INTO CARD (Card_Number, Card_Type, Expiration_Date, CVV_Code, Account_ID, Customer_ID) VALUES (''1234'', ''DEBIT'', DATE ''2029-01-31'', ''123'', 101, 1)',
           'CK_CARD_NUMBER');

  run_fail('11. CARD CVV not 3 digits (REGEXP)',
           'INSERT INTO CARD (Card_Number, Card_Type, Expiration_Date, CVV_Code, Account_ID, Customer_ID) VALUES (''4111111111111111'', ''DEBIT'', DATE ''2029-01-31'', ''12A'', 101, 1)',
           'CK_CARD_CVV');

  run_fail('12. Ownership_Share = 0 (must be > 0)',
           'INSERT INTO CUSTOMER_ACCOUNT (Customer_ID, Account_ID, Ownership_Share) VALUES (1, 101, 0)',
           'CK_CA_SHARE');

  run_fail('13. bad Loan Approval_Status (MAYBE)',
           'INSERT INTO LOAN (Loan_Amount, Interest_Rate, Term, Application_Date, Approval_Status, Customer_ID) VALUES (1000, 5, 12, DATE ''2026-01-01'', ''MAYBE'', 1)',
           'CK_LOAN_STATUS');

  DBMS_OUTPUT.PUT_LINE('--- positive tests (valid rows must be accepted) ---');

  run_ok('14. valid DEPOSIT row',
         'INSERT INTO TRANSACTION (Transaction_Type, Amount, Receiver_Account_ID) VALUES (''DEPOSIT'', 100, 102)');

  run_ok('15. valid TRANSFER row (101 -> 102)',
         'INSERT INTO TRANSACTION (Transaction_Type, Amount, Sender_Account_ID, Receiver_Account_ID) VALUES (''TRANSFER'', 100, 101, 102)');

  run_ok('16. valid CARD row (16-digit number)',
         'INSERT INTO CARD (Card_Number, Card_Type, Expiration_Date, CVV_Code, Account_ID, Customer_ID) VALUES (''4111111111111111'', ''DEBIT'', DATE ''2029-01-31'', ''123'', 101, 1)');

  -- remove the fixture rows of this test session
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('---');
  IF v_fail = 0 THEN
    DBMS_OUTPUT.PUT_LINE('RESULT: ALL TESTS PASSED (fixture rolled back, schema unchanged)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('RESULT: ' || v_fail || ' TEST(S) FAILED');
  END IF;
END;
/
SPOOL OFF

PROMPT
PROMPT ============================================================================
PROMPT test_schema.sql finished. Outputs in /work/outputs/01_osama/A10_*.txt
PROMPT ============================================================================
