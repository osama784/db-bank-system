-- ============================================================================
-- File        : sql/02_muhammad/03_seed_data.sql
-- Owner       : Muhammad (Step 2 - Data, Security, Backup & Index Design)
-- Task        : Seed data (exact contract in 00-PROJECT-OVERVIEW.md section 6.6)
--               including instructor rule D15 (every customer owns >= 1 account)
-- Run as      : homeworku (homeworku/Homework2026@//localhost:1521/FREEPDB1)
-- Prereq      : Phase 1 (01_environment.sql) and Phase 2 (02_schema.sql) done.
--               Audit triggers must NOT be installed yet (design decision D11).
-- Rerun       : load-only - run ONLY on a schema without the Part 2 triggers,
--               i.e. after 02_schema.sql and BEFORE 10_loans_plsql.sql /
--               12_audit_log.sql. Once TRG_LOAN_PAYMENT_BI exists the 12 seed
--               LOAN_PAYMENT inserts would be deducted from ACCOUNT, and the
--               audit triggers would write AUDIT_LOG rows for seed data. To
--               reseed later, re-run the rebuild phases from 02_schema.sql
--               (see sql/00_INSTALL_RUNBOOK.md). The FK-safe DELETE block
--               (children -> parents) still runs before the INSERTs.
-- Output      : /work/outputs/02_muhammad/seed_verification.txt
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET TAB OFF
SET TRIMSPOOL ON
SET FEEDBACK ON
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

SPOOL /work/outputs/02_muhammad/seed_verification.txt

PROMPT ============================================================================
PROMPT Seed Data Load - System Management Bank (Contract section 6.6 + Rule D15)
PROMPT Run as HOMEWORKU on pluggable database FREEPDB1
PROMPT ============================================================================

-- ----------------------------------------------------------------------------
-- Guarded cleanup (children -> parents) so the script is safely re-runnable.
-- If AUDIT_LOG exists (post-Step 5), clear it only when reloading cleanly
-- (note: full rebuild should follow runbook order: schema -> seed -> modules).
-- ----------------------------------------------------------------------------
DECLARE
  v_n NUMBER;
BEGIN
  DELETE FROM transaction;
  DELETE FROM loan_payment;
  DELETE FROM card;
  DELETE FROM customer_account;
  DELETE FROM loan;
  DELETE FROM account;
  DELETE FROM external_customer;
  DELETE FROM employee;
  DELETE FROM customer;
  DELETE FROM branch;

  SELECT COUNT(*) INTO v_n FROM user_tables WHERE table_name = 'AUDIT_LOG';
  IF v_n > 0 THEN
    EXECUTE IMMEDIATE 'DELETE FROM AUDIT_LOG';
    DBMS_OUTPUT.PUT_LINE('Note: AUDIT_LOG cleared during seed reload.');
  END IF;

  DBMS_OUTPUT.PUT_LINE('Cleanup complete: all 10 bank tables emptied.');
END;
/

-- ----------------------------------------------------------------------------
-- 1. BRANCH (3 rows, IDs 1..3)
-- ----------------------------------------------------------------------------
INSERT INTO branch (Branch_ID, Branch_Code, Address, Phone)
VALUES (1, 'BR-001', '15 Al-Thawra Street, Damascus', '+963-11-2211001');
INSERT INTO branch (Branch_ID, Branch_Code, Address, Phone)
VALUES (2, 'BR-002', '42 Al-Mazzeh Highway, Damascus', '+963-11-6122002');
INSERT INTO branch (Branch_ID, Branch_Code, Address, Phone)
VALUES (3, 'BR-003', '8 Abu Rummaneh Square, Damascus', '+963-11-3344003');

-- ----------------------------------------------------------------------------
-- 2. EMPLOYEE (5 rows, IDs 1..5; branch 1 has 3, branches 2 and 3 have 1 each)
-- ----------------------------------------------------------------------------
INSERT INTO employee (Employee_ID, First_Name, Last_Name, Position, Branch_ID)
VALUES (1, 'Tariq',  'Saleh',   'MANAGER',      1);
INSERT INTO employee (Employee_ID, First_Name, Last_Name, Position, Branch_ID)
VALUES (2, 'Nour',   'Khoury',  'TELLER',       1);
INSERT INTO employee (Employee_ID, First_Name, Last_Name, Position, Branch_ID)
VALUES (3, 'Fadi',   'Hamdan',  'LOAN_OFFICER', 1);
INSERT INTO employee (Employee_ID, First_Name, Last_Name, Position, Branch_ID)
VALUES (4, 'Maya',   'Dabbagh', 'TELLER',       2);
INSERT INTO employee (Employee_ID, First_Name, Last_Name, Position, Branch_ID)
VALUES (5, 'Sami',   'Barakat', 'MANAGER',      3);

-- ----------------------------------------------------------------------------
-- 3. CUSTOMER (6 rows, IDs 1..6)
-- ----------------------------------------------------------------------------
INSERT INTO customer (Customer_ID, First_Name, Last_Name, Date_of_Birth, Address, Phone, Email)
VALUES (1, 'Ahmed',  'Khalil',  DATE '1988-04-12', '12 Malki St, Damascus',       '+963-944-100001', 'ahmed.khalil@bankmail.example');
INSERT INTO customer (Customer_ID, First_Name, Last_Name, Date_of_Birth, Address, Phone, Email)
VALUES (2, 'Sara',   'Haddad',  DATE '1992-07-23', '55 Shaalan St, Damascus',     '+963-944-100002', 'sara.haddad@bankmail.example');
INSERT INTO customer (Customer_ID, First_Name, Last_Name, Date_of_Birth, Address, Phone, Email)
VALUES (3, 'Omar',   'Nasser',  DATE '1985-11-03', '9 Kafr Souseh Ave, Damascus', '+963-944-100003', 'omar.nasser@bankmail.example');
INSERT INTO customer (Customer_ID, First_Name, Last_Name, Date_of_Birth, Address, Phone, Email)
VALUES (4, 'Lina',   'Mansour', DATE '1995-02-19', '27 Mazzeh West, Damascus',    '+963-944-100004', 'lina.mansour@bankmail.example');
INSERT INTO customer (Customer_ID, First_Name, Last_Name, Date_of_Birth, Address, Phone, Email)
VALUES (5, 'Khalid', 'Amin',    DATE '1990-09-30', '33 Rukn Al-Din, Damascus',    '+963-944-100005', 'khalid.amin@bankmail.example');
INSERT INTO customer (Customer_ID, First_Name, Last_Name, Date_of_Birth, Address, Phone, Email)
VALUES (6, 'Rana',   'Youssef', DATE '1997-06-14', '18 Baramkeh Rd, Damascus',    '+963-944-100006', 'rana.youssef@bankmail.example');

-- ----------------------------------------------------------------------------
-- 4. EXTERNAL_CUSTOMER (3 rows, IDs 1..3; IBAN length 15..34)
-- ----------------------------------------------------------------------------
INSERT INTO external_customer (ECustomer_ID, First_Name, Last_Name, Bank_Name, IBAN_Number, Account_Number)
VALUES (1, 'Rami',  'Al-Masri', 'National Commercial Bank', 'SY12NCB00010000200003001', 'EXT-1002001');
INSERT INTO external_customer (ECustomer_ID, First_Name, Last_Name, Bank_Name, IBAN_Number, Account_Number)
VALUES (2, 'Dina',  'Farah',    'Levant Trust Bank',        'LB44LTB00090000800007002', 'EXT-2003002');
INSERT INTO external_customer (ECustomer_ID, First_Name, Last_Name, Bank_Name, IBAN_Number, Account_Number)
VALUES (3, 'Yousef','Qasem',    'Gulf Horizon Bank',        'AE37GHB00050000400003003', 'EXT-3004003');

-- ----------------------------------------------------------------------------
-- 5. ACCOUNT (11 rows, IDs 101..111; Account_Number = '101'..'111')
--    Total balances across all accounts = 108,200.00
--    101 (25,000.00) and 102 (8,000.00) are exact contract values for B7 & B11
--    111 (5,000.00) satisfies D15 for customer 6
-- ----------------------------------------------------------------------------
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (101, '101', 'CHECKING', 25000.00, DATE '2022-01-10', 1);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (102, '102', 'CHECKING',  8000.00, DATE '2022-02-14', 1);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (103, '103', 'SAVINGS',  12000.00, DATE '2022-03-20', 1);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (104, '104', 'CHECKING',  6500.00, DATE '2022-05-05', 2);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (105, '105', 'SAVINGS',  15400.00, DATE '2022-07-11', 2);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (106, '106', 'CHECKING',  2300.00, DATE '2022-08-22', 2);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (107, '107', 'CHECKING',  4000.00, DATE '2023-01-18', 3);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (108, '108', 'SAVINGS',   9000.00, DATE '2023-03-09', 3);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (109, '109', 'BUSINESS', 18000.00, DATE '2023-06-01', 3);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (110, '110', 'SAVINGS',   3000.00, DATE '2024-02-12', 1);
INSERT INTO account (Account_ID, Account_Number, Account_Type, Balance, Opening_Date, Branch_ID)
VALUES (111, '111', 'SAVINGS',   5000.00, DATE '2024-09-01', 2);

-- ----------------------------------------------------------------------------
-- 6. CUSTOMER_ACCOUNT (13 rows; shares per account sum to 1.00; rule D15)
-- ----------------------------------------------------------------------------
-- Account 101: C1 (1.00)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (1, 101, 1.00);
-- Account 102: C2 (1.00)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (2, 102, 1.00);
-- Account 103 (shared): C1 (0.50), C3 (0.50)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (1, 103, 0.50);
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (3, 103, 0.50);
-- Account 104: C3 (1.00)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (3, 104, 1.00);
-- Account 105: C4 (1.00)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (4, 105, 1.00);
-- Account 106: C4 (1.00)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (4, 106, 1.00);
-- Account 107: C5 (1.00)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (5, 107, 1.00);
-- Account 108 (shared): C2 (0.60), C5 (0.40)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (2, 108, 0.60);
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (5, 108, 0.40);
-- Account 109: C3 (1.00)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (3, 109, 1.00);
-- Account 110: C1 (1.00)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (1, 110, 1.00);
-- Account 111 (D15): C6 (1.00)
INSERT INTO customer_account (Customer_ID, Account_ID, Ownership_Share) VALUES (6, 111, 1.00);

-- ----------------------------------------------------------------------------
-- 7. CARD (6 rows, IDs 1..6; ACTIVE cards expire 2029+)
-- ----------------------------------------------------------------------------
INSERT INTO card (Card_ID, Card_Number, Card_Type, Expiration_Date, CVV_Code, Issue_Date, Card_Status, Account_ID, Customer_ID)
VALUES (1, '4111222233334441', 'DEBIT',   DATE '2029-01-31', '123', DATE '2025-01-31', 'ACTIVE',  101, 1);
INSERT INTO card (Card_ID, Card_Number, Card_Type, Expiration_Date, CVV_Code, Issue_Date, Card_Status, Account_ID, Customer_ID)
VALUES (2, '4111222233334442', 'CREDIT',  DATE '2029-03-31', '234', DATE '2025-03-31', 'ACTIVE',  102, 2);
INSERT INTO card (Card_ID, Card_Number, Card_Type, Expiration_Date, CVV_Code, Issue_Date, Card_Status, Account_ID, Customer_ID)
VALUES (3, '4111222233334443', 'DEBIT',   DATE '2029-12-31', '345', DATE '2025-12-31', 'ACTIVE',  104, 3);
INSERT INTO card (Card_ID, Card_Number, Card_Type, Expiration_Date, CVV_Code, Issue_Date, Card_Status, Account_ID, Customer_ID)
VALUES (4, '4111222233334444', 'DEBIT',   DATE '2028-06-30', '456', DATE '2024-06-30', 'BLOCKED', 106, 4);
INSERT INTO card (Card_ID, Card_Number, Card_Type, Expiration_Date, CVV_Code, Issue_Date, Card_Status, Account_ID, Customer_ID)
VALUES (5, '4111222233334445', 'CREDIT',  DATE '2023-12-31', '567', DATE '2019-12-31', 'EXPIRED', 106, 4);
INSERT INTO card (Card_ID, Card_Number, Card_Type, Expiration_Date, CVV_Code, Issue_Date, Card_Status, Account_ID, Customer_ID)
VALUES (6, '4111222233334446', 'PREPAID', DATE '2030-02-28', '678', DATE '2026-02-28', 'ACTIVE',  107, 5);

-- ----------------------------------------------------------------------------
-- 8. LOAN (5 rows, IDs 1..5; Loan 5 is PENDING and has no payments)
-- ----------------------------------------------------------------------------
INSERT INTO loan (Loan_ID, Loan_Amount, Interest_Rate, Term, Application_Date, Approval_Status, Customer_ID)
VALUES (1, 12000.00, 5.50, 24, DATE '2025-01-15', 'APPROVED', 1);
INSERT INTO loan (Loan_ID, Loan_Amount, Interest_Rate, Term, Application_Date, Approval_Status, Customer_ID)
VALUES (2,  6000.00, 4.00, 12, DATE '2025-06-01', 'APPROVED', 1);
INSERT INTO loan (Loan_ID, Loan_Amount, Interest_Rate, Term, Application_Date, Approval_Status, Customer_ID)
VALUES (3, 20000.00, 6.50, 36, DATE '2025-03-10', 'APPROVED', 2);
INSERT INTO loan (Loan_ID, Loan_Amount, Interest_Rate, Term, Application_Date, Approval_Status, Customer_ID)
VALUES (4,  9000.00, 5.00, 18, DATE '2025-09-20', 'APPROVED', 3);
INSERT INTO loan (Loan_ID, Loan_Amount, Interest_Rate, Term, Application_Date, Approval_Status, Customer_ID)
VALUES (5, 15000.00, 7.00, 48, DATE '2026-11-15', 'PENDING',  5);

-- ----------------------------------------------------------------------------
-- 9. LOAN_PAYMENT (12 rows, IDs 1..12)
--    Remaining balance chain (D2) and status rule (D4) match contract exactly:
--      Loan 1 -> 8,000.00  (1 overdue, total late fees  25.00, last 2025-05-15)
--      Loan 2 -> 3,000.00  (0 overdue)
--      Loan 3 -> 16,000.00 (3 overdue, total late fees 165.00, last 2025-07-10)
--      Loan 4 -> 7,000.00  (2 overdue, total late fees  50.00, last 2025-11-20)
--    Total approved remaining debt = 34,000.00
-- ----------------------------------------------------------------------------
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES ( 1, 1, 1, 101, DATE '2025-02-15', 1000.00, 11000.00, 'PARTIAL', NULL,  DATE '2025-02-15');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES ( 2, 1, 1, 101, DATE '2025-03-15', 1000.00, 10000.00, 'PARTIAL', NULL,  DATE '2025-03-15');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES ( 3, 1, 1, 101, DATE '2025-04-15', 1000.00,  9000.00, 'PARTIAL', NULL,  DATE '2025-04-15');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES ( 4, 1, 1, 101, DATE '2025-05-15', 1000.00,  8000.00, 'OVERDUE', 25.00, DATE '2025-05-10');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES ( 5, 2, 1, 101, DATE '2025-07-01', 1500.00,  4500.00, 'PARTIAL', NULL,  DATE '2025-07-01');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES ( 6, 2, 1, 101, DATE '2025-08-01', 1500.00,  3000.00, 'PARTIAL', NULL,  DATE '2025-08-01');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES ( 7, 3, 2, 102, DATE '2025-04-10', 1000.00, 19000.00, 'OVERDUE', 50.00, DATE '2025-04-05');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES ( 8, 3, 2, 102, DATE '2025-05-10', 1000.00, 18000.00, 'PARTIAL', NULL,  DATE '2025-05-10');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES ( 9, 3, 2, 102, DATE '2025-06-10', 1400.00, 16600.00, 'OVERDUE', 75.00, DATE '2025-06-05');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES (10, 3, 2, 102, DATE '2025-07-10',  600.00, 16000.00, 'OVERDUE', 40.00, DATE '2025-07-05');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES (11, 4, 3, 104, DATE '2025-10-20', 1000.00,  8000.00, 'OVERDUE', 30.00, DATE '2025-10-15');
INSERT INTO loan_payment (Payment_ID, Loan_ID, Customer_ID, Account_ID, Payment_Date, Payment_Amount, Remaining_Balance, Payment_Status, Late_Fee, Account_Cut_Off_Date)
VALUES (12, 4, 3, 104, DATE '2025-11-20', 1000.00,  7000.00, 'OVERDUE', 20.00, DATE '2025-11-15');

-- ----------------------------------------------------------------------------
-- 10. TRANSACTION (15 rows, IDs 1..15; dates 2026-09-01..2026-10-18)
--     All rows satisfy CK_TXN_ACCOUNTS:
--       DEPOSIT    : Sender NULL, Receiver NOT NULL
--       WITHDRAWAL : Sender NOT NULL, Receiver NULL
--       TRANSFER   : Both NOT NULL and Sender <> Receiver
--     Card payments match the card's own account:
--       Card 1 -> 101, Card 2 -> 102, Card 3 -> 104, Card 6 -> 107
--     Includes outgoing external transfer (ECustomer 1), incoming external
--     deposit (ECustomer 3), employee-assisted and ATM (NULL employee) rows,
--     and a 15,000.00 DEPOSIT into account 105 (illustrative, unaudited).
-- ----------------------------------------------------------------------------
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES ( 1, TIMESTAMP '2026-09-02 09:15:00', 'DEPOSIT',     3500.00, 'Salary deposit into account 101',              NULL, 101, NULL, NULL, 2);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES ( 2, TIMESTAMP '2026-09-04 14:20:00', 'WITHDRAWAL',   250.00, 'Card 1 supermarket purchase',                   101, NULL, NULL,    1, NULL);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES ( 3, TIMESTAMP '2026-09-06 11:05:00', 'TRANSFER',    1200.00, 'Internal transfer from 101 to 103',             101,  103, NULL, NULL, 2);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES ( 4, TIMESTAMP '2026-09-09 16:40:00', 'WITHDRAWAL',   600.00, 'Outgoing external payment to Rami Al-Masri',    102, NULL,    1, NULL, 2);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES ( 5, TIMESTAMP '2026-09-12 10:30:00', 'WITHDRAWAL',   180.00, 'Card 2 pharmacy purchase',                      102, NULL, NULL,    2, NULL);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES ( 6, TIMESTAMP '2026-09-15 12:00:00', 'DEPOSIT',    15000.00, 'Large cash deposit into account 105',          NULL,  105, NULL, NULL, 4);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES ( 7, TIMESTAMP '2026-09-18 08:45:00', 'WITHDRAWAL',   320.00, 'Card 3 fuel and utilities payment',             104, NULL, NULL,    3, NULL);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES ( 8, TIMESTAMP '2026-09-21 15:10:00', 'TRANSFER',    2000.00, 'Business transfer from 109 to 104',             109,  104, NULL, NULL, 5);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES ( 9, TIMESTAMP '2026-09-25 13:25:00', 'DEPOSIT',     4800.00, 'Incoming wire from Yousef Qasem',              NULL,  109,    3, NULL, 5);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES (10, TIMESTAMP '2026-09-28 19:50:00', 'WITHDRAWAL',   150.00, 'Card 6 prepaid online purchase',                107, NULL, NULL,    6, NULL);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES (11, TIMESTAMP '2026-10-02 10:15:00', 'DEPOSIT',     1500.00, 'Counter deposit into account 111',             NULL,  111, NULL, NULL, 4);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES (12, TIMESTAMP '2026-10-05 17:30:00', 'TRANSFER',     900.00, 'Internal transfer from 105 to 106',             105,  106, NULL, NULL, NULL);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES (13, TIMESTAMP '2026-10-09 11:45:00', 'WITHDRAWAL',   400.00, 'ATM cash withdrawal from account 108',          108, NULL, NULL, NULL, NULL);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES (14, TIMESTAMP '2026-10-13 09:00:00', 'TRANSFER',     750.00, 'Internal transfer from 101 to 110',             101,  110, NULL, NULL, 1);
INSERT INTO transaction (Transaction_ID, Transaction_Date, Transaction_Type, Amount, Description, Sender_Account_ID, Receiver_Account_ID, ECustomer_ID, Card_ID, Employee_ID)
VALUES (15, TIMESTAMP '2026-10-17 14:55:00', 'WITHDRAWAL',   500.00, 'External remittance to Dina Farah',             109, NULL,    2, NULL, 5);

COMMIT;

-- Gather fresh optimizer statistics after loading seed data
EXEC DBMS_STATS.GATHER_SCHEMA_STATS(ownname => 'HOMEWORKU');

PROMPT
PROMPT ============================================================================
PROMPT VERIFICATION BLOCK (Contract section 6.6 + Instructor Rule D15)
PROMPT ============================================================================

PROMPT
PROMPT 1) Row counts per table (expected: BRANCH 3, EMPLOYEE 5, CUSTOMER 6,
PROMPT    EXTERNAL_CUSTOMER 3, ACCOUNT 11, CUSTOMER_ACCOUNT 13, CARD 6,
PROMPT    LOAN 5, LOAN_PAYMENT 12, TRANSACTION 15)
SELECT 'BRANCH'            AS table_name, COUNT(*) AS row_count FROM branch
UNION ALL SELECT 'EMPLOYEE',          COUNT(*) FROM employee
UNION ALL SELECT 'CUSTOMER',          COUNT(*) FROM customer
UNION ALL SELECT 'EXTERNAL_CUSTOMER', COUNT(*) FROM external_customer
UNION ALL SELECT 'ACCOUNT',           COUNT(*) FROM account
UNION ALL SELECT 'CUSTOMER_ACCOUNT',  COUNT(*) FROM customer_account
UNION ALL SELECT 'CARD',              COUNT(*) FROM card
UNION ALL SELECT 'LOAN',              COUNT(*) FROM loan
UNION ALL SELECT 'LOAN_PAYMENT',      COUNT(*) FROM loan_payment
UNION ALL SELECT 'TRANSACTION',       COUNT(*) FROM transaction;

PROMPT
PROMPT 2) Ownership share sum per account (every account must equal 1.00)
SELECT Account_ID,
       COUNT(*)               AS owner_count,
       SUM(Ownership_Share)   AS total_share
FROM   customer_account
GROUP  BY Account_ID
ORDER  BY Account_ID;

PROMPT
PROMPT 3) D15 check: customers without an account (expected: 0 rows)
SELECT c.Customer_ID, c.First_Name, c.Last_Name
FROM   customer c
WHERE  NOT EXISTS (
         SELECT 1
         FROM   customer_account ca
         WHERE  ca.Customer_ID = c.Customer_ID
       )
ORDER  BY c.Customer_ID;

PROMPT
PROMPT 4) Key account balances (expected: 101 = 25000.00, 102 = 8000.00, total = 108200.00)
SELECT Account_ID, Account_Number, Account_Type, Balance
FROM   account
WHERE  Account_ID IN (101, 102, 111)
ORDER  BY Account_ID;

SELECT SUM(Balance) AS total_account_balances FROM account;

PROMPT
PROMPT 5) Reference net balances check (B1 expected: C1=23000, C2=-2600, C3=23500,
PROMPT    C4=17700, C5=7600, C6=5000; sum = 74200.00)
WITH assets AS (
  SELECT ca.Customer_ID,
         NVL(SUM(a.Balance * ca.Ownership_Share), 0) AS total_assets
  FROM   customer_account ca
  JOIN   account a ON a.Account_ID = ca.Account_ID
  GROUP  BY ca.Customer_ID
),
latest_payment AS (
  SELECT Loan_ID,
         Remaining_Balance,
         ROW_NUMBER() OVER (PARTITION BY Loan_ID ORDER BY Payment_Date DESC, Payment_ID DESC) AS rn
  FROM   loan_payment
),
debt AS (
  SELECT l.Customer_ID,
         NVL(SUM(NVL(lp.Remaining_Balance, l.Loan_Amount)), 0) AS total_debt
  FROM   loan l
  LEFT JOIN latest_payment lp ON lp.Loan_ID = l.Loan_ID AND lp.rn = 1
  WHERE  l.Approval_Status = 'APPROVED'
  GROUP  BY l.Customer_ID
)
SELECT c.Customer_ID,
       c.First_Name || ' ' || c.Last_Name AS full_name,
       NVL(a.total_assets, 0)             AS weighted_assets,
       NVL(d.total_debt, 0)               AS approved_debt,
       NVL(a.total_assets, 0) - NVL(d.total_debt, 0) AS net_balance
FROM   customer c
LEFT JOIN assets a ON a.Customer_ID = c.Customer_ID
LEFT JOIN debt   d ON d.Customer_ID = c.Customer_ID
ORDER  BY c.Customer_ID;

PROMPT
PROMPT 6) Overdue summary per loan (B10 expected: Loan 3 = 3/165.00/2025-07-10,
PROMPT    Loan 4 = 2/50.00/2025-11-20, Loan 1 = 1/25.00/2025-05-15)
SELECT c.Customer_ID,
       c.First_Name || ' ' || c.Last_Name AS full_name,
       l.Loan_ID,
       l.Loan_Amount                      AS loan_total,
       COUNT(*)                           AS overdue_count,
       SUM(lp.Late_Fee)                   AS total_late_fees,
       TO_CHAR(MAX(lp.Payment_Date), 'YYYY-MM-DD') AS last_overdue_date
FROM   loan_payment lp
JOIN   loan l     ON l.Loan_ID = lp.Loan_ID
JOIN   customer c ON c.Customer_ID = l.Customer_ID
WHERE  lp.Late_Fee > 0
GROUP  BY c.Customer_ID, c.First_Name, c.Last_Name, l.Loan_ID, l.Loan_Amount
ORDER  BY total_late_fees DESC, c.Customer_ID, l.Loan_ID;

PROMPT
PROMPT 7) Identity check: all seeded IDs must be < 1000
SELECT 'BRANCH'            AS tbl, MAX(Branch_ID)      AS max_id FROM branch
UNION ALL SELECT 'EMPLOYEE',          MAX(Employee_ID)    FROM employee
UNION ALL SELECT 'CUSTOMER',          MAX(Customer_ID)    FROM customer
UNION ALL SELECT 'EXTERNAL_CUSTOMER', MAX(ECustomer_ID)   FROM external_customer
UNION ALL SELECT 'ACCOUNT',           MAX(Account_ID)     FROM account
UNION ALL SELECT 'CARD',              MAX(Card_ID)        FROM card
UNION ALL SELECT 'LOAN',              MAX(Loan_ID)        FROM loan
UNION ALL SELECT 'LOAN_PAYMENT',      MAX(Payment_ID)     FROM loan_payment
UNION ALL SELECT 'TRANSACTION',       MAX(Transaction_ID) FROM transaction;

PROMPT
PROMPT Seed data load and verification complete.
SPOOL OFF
EXIT
