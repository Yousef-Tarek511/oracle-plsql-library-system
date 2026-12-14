-- ============================================================================
-- MODULE 3: TRIGGERS (VALIDATION, AVAILABILITY AUTOMATION & AUDIT TRAIL)
-- File: 03_dml_triggers.sql
-- ============================================================================

-- [Session: MANAGER]
-- Feature 4: Prevent borrowing if student is suspended, has overdue books,
-- already holds 3 unreturned books, or if the requested book is unavailable
CREATE OR REPLACE TRIGGER trg_validate_borrowing
BEFORE INSERT ON BorrowingRecords
FOR EACH ROW
DECLARE
    v_membership_status Students.membership_status%TYPE;
    v_book_avail        Books.availability%TYPE;
    v_overdue_count     NUMBER;
    v_active_count      NUMBER;
BEGIN
    -- Check student membership status
    SELECT membership_status INTO v_membership_status
    FROM Students
    WHERE id = :NEW.student_id;

    IF v_membership_status = 'Suspended' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Borrowing blocked: Student membership is Suspended.');
    END IF;

    -- Check if the requested book is available
    SELECT availability INTO v_book_avail
    FROM Books
    WHERE id = :NEW.book_id;

    IF v_book_avail = 'Borrowed' THEN
        RAISE_APPLICATION_ERROR(-20002, 'Borrowing blocked: Book is currently Borrowed.');
    END IF;

    -- Check if the student has any unreturned book past the 7-day period
    SELECT COUNT(*) INTO v_overdue_count
    FROM BorrowingRecords
    WHERE student_id = :NEW.student_id
      AND status = 'Borrowed'
      AND return_date IS NULL
      AND (TRUNC(SYSDATE) - TRUNC(borrow_date)) > 7;

    IF v_overdue_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20003, 'Borrowing blocked: Student has an unreturned overdue book.');
    END IF;

    -- Check if the student has already borrowed 3 unreturned books
    SELECT COUNT(*) INTO v_active_count
    FROM BorrowingRecords
    WHERE student_id = :NEW.student_id
      AND return_date IS NULL
      AND status <> 'Returned';

    IF v_active_count >= 3 THEN
        RAISE_APPLICATION_ERROR(-20004, 'Borrowing blocked: Student already has 3 unreturned books.');
    END IF;

    -- Ensure new borrowing records start with default status Borrowed
    :NEW.borrow_date := NVL(:NEW.borrow_date, SYSDATE);
    :NEW.status      := 'Borrowed';

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20005, 'Borrowing blocked: Invalid student_id or book_id.');
END;
/

-- Feature 10 (Part B): Mark book as Borrowed when a new borrowing record is inserted
CREATE OR REPLACE TRIGGER trg_book_borrowed
AFTER INSERT ON BorrowingRecords
FOR EACH ROW
BEGIN
    UPDATE Books
    SET availability = 'Borrowed'
    WHERE id = :NEW.book_id;
END;
/

-- Feature 10 (Part C): Mark book as Available when borrowing status changes to Returned
CREATE OR REPLACE TRIGGER trg_book_returned
AFTER UPDATE OF status ON BorrowingRecords
FOR EACH ROW
WHEN (NEW.status = 'Returned' AND OLD.status <> 'Returned')
BEGIN
    UPDATE Books
    SET availability = 'Available'
    WHERE id = :NEW.book_id;
END;
/

-- Feature 5 (Part A): BEFORE UPDATE trigger to log updates on BorrowingRecords
CREATE OR REPLACE TRIGGER trg_audit_borrowing_update
BEFORE UPDATE ON BorrowingRecords
FOR EACH ROW
DECLARE
    v_old_data VARCHAR2(1000);
    v_new_data VARCHAR2(1000);
BEGIN
    v_old_data := 'id=' || :OLD.id ||
                  ', book_id=' || :OLD.book_id ||
                  ', student_id=' || :OLD.student_id ||
                  ', borrow_date=' || TO_CHAR(:OLD.borrow_date, 'YYYY-MM-DD') ||
                  ', return_date=' || NVL(TO_CHAR(:OLD.return_date, 'YYYY-MM-DD'), 'NULL') ||
                  ', status=' || :OLD.status;

    v_new_data := 'id=' || :NEW.id ||
                  ', book_id=' || :NEW.book_id ||
                  ', student_id=' || :NEW.student_id ||
                  ', borrow_date=' || TO_CHAR(:NEW.borrow_date, 'YYYY-MM-DD') ||
                  ', return_date=' || NVL(TO_CHAR(:NEW.return_date, 'YYYY-MM-DD'), 'NULL') ||
                  ', status=' || :NEW.status;

    INSERT INTO AuditTrail (table_name, operation, old_data, new_data, timestamp)
    VALUES ('BorrowingRecords', 'UPDATE', v_old_data, v_new_data, SYSTIMESTAMP);
END;
/

-- Feature 5 (Part B): BEFORE DELETE trigger to log deletions with new_data = NULL
CREATE OR REPLACE TRIGGER trg_audit_borrowing_delete
BEFORE DELETE ON BorrowingRecords
FOR EACH ROW
DECLARE
    v_old_data VARCHAR2(1000);
BEGIN
    v_old_data := 'id=' || :OLD.id ||
                  ', book_id=' || :OLD.book_id ||
                  ', student_id=' || :OLD.student_id ||
                  ', borrow_date=' || TO_CHAR(:OLD.borrow_date, 'YYYY-MM-DD') ||
                  ', return_date=' || NVL(TO_CHAR(:OLD.return_date, 'YYYY-MM-DD'), 'NULL') ||
                  ', status=' || :OLD.status;

    INSERT INTO AuditTrail (table_name, operation, old_data, new_data, timestamp)
    VALUES ('BorrowingRecords', 'DELETE', v_old_data, NULL, SYSTIMESTAMP);
END;
/
