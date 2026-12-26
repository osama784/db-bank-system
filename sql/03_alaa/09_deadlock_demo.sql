-- ============================================================================
-- File        : sql/03_alaa/09_deadlock_demo.sql
-- Owner       : Alaa (Step 3)
-- Task        : B11 - naive deadlock demo procedure + two-session runbook
-- Run as      : homeworku
-- Prereq      : 08_accounts_plsql.sql installed; EXECUTE ON DBMS_LOCK granted
--               to HOMEWORKU (Muhammad, A7). A real deadlock needs TWO sessions.
-- WARNING     : P_TRANSFER_NAIVE_DEMO is DEMO ONLY. Never use it as the real
--               transfer. The production procedure is P_TRANSFER_FUNDS.
-- ============================================================================
--
-- TWO-SESSION RUNBOOK (SQL Developer worksheets or SQL*Plus windows)
-- Both sessions connect as:
--   homeworku/Homework2026@//localhost:1521/FREEPDB1     (inside container)
--   homeworku/Homework2026@//localhost:1522/FREEPDB1     (from Windows)
--
-- 0) Once, in either session:
--      @/work/sql/03_alaa/09_deadlock_demo.sql
--    This installs P_TRANSFER_NAIVE_DEMO and prints seed balances 101/102.
--
-- 1) NAIVE deadlock (sender locked first):
--      Session A:  SET SERVEROUTPUT ON
--                  EXEC P_TRANSFER_NAIVE_DEMO(101, 102, 500, 10);
--      Session B:  start 2-3 seconds later
--                  SET SERVEROUTPUT ON
--                  EXEC P_TRANSFER_NAIVE_DEMO(102, 101, 300, 10);
--    Within a few seconds one session raises:
--      ORA-00060: deadlock detected while waiting for resource
--    The other session completes. Then COMMIT or ROLLBACK in both sessions.
--    Capture the ORA-00060 text and the deadlock graph from the session
--    trace file (SYSDBA: SELECT value FROM v$diag_info
--                       WHERE name = 'Default Trace File';
--                       then search the trace directory for DEADLOCK).
--
-- 2) FIXED path (ascending Account_ID lock order inside P_TRANSFER_FUNDS):
--      Restore seed balances first (ROLLBACK both sessions, or re-run seed).
--      Session A:  EXEC P_TRANSFER_FUNDS(101, 102, 500);
--      Session B:  start 2-3 seconds later
--                  EXEC P_TRANSFER_FUNDS(102, 101, 300);
--      COMMIT in Session A, then COMMIT in Session B.
--    No ORA-00060. Session B waits on the first lock, then both succeed.
--    Final balances on seed: 101 = 24800.00 , 102 = 8200.00
--    Restore seed afterwards (ROLLBACK if uncommitted, otherwise re-seed).
--
-- Optional live lock view while both naive sessions are sleeping (SYSDBA):
--   SELECT sid, serial#, blocking_session, event, seconds_in_wait, sql_id
--   FROM   v$session
--   WHERE  username = 'HOMEWORKU';
--
--   SELECT sid, type, lmode, request, block, id1, id2
--   FROM   v$lock
--   WHERE  type = 'TX';
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SET FEEDBACK ON

PROMPT ============================================================================
PROMPT B11 - Installing DEMO-ONLY procedure P_TRANSFER_NAIVE_DEMO
PROMPT ============================================================================

CREATE OR REPLACE PROCEDURE P_TRANSFER_NAIVE_DEMO (
  p_from_account_id IN NUMBER,
  p_to_account_id   IN NUMBER,
  p_amount          IN NUMBER,
  p_pause_seconds   IN NUMBER DEFAULT 10
)
IS
  v_from_bal NUMBER;
  v_to_bal   NUMBER;
BEGIN
  -- Naive order: lock the SENDER first, then the receiver.
  -- Two opposite transfers therefore lock in opposite order and can deadlock.
  SELECT balance
    INTO v_from_bal
    FROM account
   WHERE account_id = p_from_account_id
     FOR UPDATE;

  DBMS_OUTPUT.PUT_LINE('Naive demo locked sender ' || p_from_account_id
    || '; sleeping ' || p_pause_seconds || ' second(s) to widen the race window.');
  DBMS_LOCK.SLEEP(p_pause_seconds);

  SELECT balance
    INTO v_to_bal
    FROM account
   WHERE account_id = p_to_account_id
     FOR UPDATE;

  IF v_from_bal < p_amount THEN
    RAISE_APPLICATION_ERROR(-20013,
      'Insufficient balance on account ' || p_from_account_id);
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
    'TRANSFER', p_amount, 'Naive deadlock demo transfer',
    p_from_account_id, p_to_account_id
  );

  DBMS_OUTPUT.PUT_LINE('Naive demo transfer completed: '
    || p_from_account_id || ' -> ' || p_to_account_id
    || ' amount ' || p_amount);
END P_TRANSFER_NAIVE_DEMO;
/

SHOW ERRORS PROCEDURE P_TRANSFER_NAIVE_DEMO

PROMPT
PROMPT Seed balances used by the B11 demo (expected 101=25000.00, 102=8000.00):
SELECT account_id, balance
FROM   account
WHERE  account_id IN (101, 102)
ORDER  BY account_id;

PROMPT
PROMPT DBMS_LOCK privilege check:
BEGIN
  DBMS_LOCK.SLEEP(0.1);
  DBMS_OUTPUT.PUT_LINE('DBMS_LOCK.SLEEP is available to ' || USER);
END;
/

PROMPT
PROMPT 09_deadlock_demo.sql finished. Follow the two-session runbook in the header.
PROMPT Do NOT call P_TRANSFER_NAIVE_DEMO from a single script and expect a deadlock.
