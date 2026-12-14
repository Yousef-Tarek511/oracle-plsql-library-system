-- ============================================================================
-- MODULE 6: BONUS 11 & 12 - BLOCKER-WAITING SITUATION & SESSION IDENTIFICATION
-- File: 06_bonus_sessions_locks.sql
-- ============================================================================
-- Run interactively across 3 concurrent sessions (User1, User2, and SYS):


-- Step 1 [Session: USER1] Lock BorrowingRecords in EXCLUSIVE mode and update record 2
LOCK TABLE manager.BorrowingRecords IN EXCLUSIVE MODE;

UPDATE manager.BorrowingRecords
SET status = 'Returned',
    return_date = SYSDATE
WHERE id = 2;
-- Leave uncommitted so User 1 holds the table lock

-- Step 2 [Session: USER2] Attempt to insert a penalty referencing record 2 (waits)
INSERT INTO manager.Penalties (student_id, borrow_record_id, amount, reason, payment_status)
VALUES (2, 2, 15.00, 'Late return penalty', 'Unpaid');

-- Step 3 [Session: SYS] Identify blocker and waiting sessions (SID and SERIAL#)
ALTER SESSION SET CONTAINER = XEPDB1;

SELECT
    w.sid            AS waiting_sid,
    w.serial#        AS waiting_serial,
    w.username       AS waiting_user,
    w.status         AS waiting_status,
    w.event          AS wait_event,
    w.seconds_in_wait,
    b.sid            AS blocker_sid,
    b.serial#        AS blocker_serial,
    b.username       AS blocker_user,
    b.status         AS blocker_status
FROM v$session w
JOIN v$session b
  ON w.blocking_session = b.sid
WHERE w.username = 'USER2';

-- Step 4 [Session: USER1] Release the waiting session by ending the blocking transaction
-- Explanation: Executing COMMIT (to save the UPDATE) or ROLLBACK (to undo it) ends
-- User 1's transaction and immediately releases the EXCLUSIVE (TM) table lock on
-- manager.BorrowingRecords. Once the lock is released, Oracle can validate the
-- foreign key reference on borrow_record_id = 2 and User 2's waiting INSERT proceeds.
ROLLBACK; -- (or COMMIT)

-- Step 5 [Session: USER2] Clean up test penalty after the waiting INSERT completes
ROLLBACK;
