-- ============================================================================
-- MODULE 4: FUNCTIONS & PROCEDURES
-- File: 04_functions_and_procedures.sql
-- ============================================================================

-- [Session: MANAGER]
-- Feature 3: Dynamic Late Fee Calculation Function
-- Calculates late fee starting from day 8; inserts or updates Unpaid penalty
CREATE OR REPLACE FUNCTION fn_calculate_overdue_penalty (
    p_borrow_record_id IN BorrowingRecords.id%TYPE
) RETURN NUMBER
IS
    v_student_id     BorrowingRecords.student_id%TYPE;
    v_borrow_date    BorrowingRecords.borrow_date%TYPE;
    v_return_date    BorrowingRecords.return_date%TYPE;
    v_fee_rate       BookTypes.fee_rate%TYPE;
    v_end_date       DATE;
    v_total_days     NUMBER;
    v_overdue_days   NUMBER;
    v_late_fee       NUMBER(8, 2) := 0;
    v_penalty_exists NUMBER;
BEGIN
    SELECT br.student_id, br.borrow_date, br.return_date, bt.fee_rate
    INTO v_student_id, v_borrow_date, v_return_date, v_fee_rate
    FROM BorrowingRecords br
    JOIN Books b ON br.book_id = b.id
    JOIN BookTypes bt ON b.type_id = bt.id
    WHERE br.id = p_borrow_record_id;

    -- Use return_date if returned, otherwise compare against current date
    v_end_date   := NVL(v_return_date, SYSDATE);
    v_total_days := TRUNC(v_end_date) - TRUNC(v_borrow_date);

    -- Returned or held within the 7-day borrowing window incurs zero fee
    IF v_total_days <= 7 THEN
        RETURN 0;
    END IF;

    v_overdue_days := v_total_days - 7;
    v_late_fee     := v_overdue_days * v_fee_rate;

    -- Check if a penalty already exists for this borrowing record
    SELECT COUNT(*) INTO v_penalty_exists
    FROM Penalties
    WHERE borrow_record_id = p_borrow_record_id;

    IF v_penalty_exists = 0 THEN
        INSERT INTO Penalties (student_id, borrow_record_id, amount, reason, payment_status)
        VALUES (
            v_student_id,
            p_borrow_record_id,
            v_late_fee,
            'Overdue by ' || v_overdue_days || ' day(s)',
            'Unpaid'
        );
    ELSE
        -- Update existing penalty amount instead of inserting a duplicate row
        UPDATE Penalties
        SET amount = v_late_fee,
            reason = 'Overdue by ' || v_overdue_days || ' day(s)'
        WHERE borrow_record_id = p_borrow_record_id;
    END IF;

    RETURN v_late_fee;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20010, 'Borrowing record ID ' || p_borrow_record_id || ' does not exist.');
END;
/

-- Feature 2: Overdue Book Notification Procedure
-- Logs a notification in NotificationLogs for every unreturned book past 7 days
CREATE OR REPLACE PROCEDURE sp_send_overdue_notifications
IS
    v_overdue_days NUMBER;
    v_count        NUMBER := 0;
BEGIN
    FOR rec IN (
        SELECT br.student_id,
               s.name AS student_name,
               br.book_id,
               b.title AS book_title,
               br.borrow_date
        FROM BorrowingRecords br
        JOIN Students s ON br.student_id = s.id
        JOIN Books b ON br.book_id = b.id
        WHERE br.status = 'Borrowed'
          AND br.return_date IS NULL
          AND (TRUNC(SYSDATE) - TRUNC(br.borrow_date)) > 7
    ) LOOP
        v_overdue_days := (TRUNC(SYSDATE) - TRUNC(rec.borrow_date)) - 7;

        INSERT INTO NotificationLogs (student_id, book_id, overdue_days, notification_date)
        VALUES (rec.student_id, rec.book_id, v_overdue_days, SYSDATE);

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Notification logged -> Student: ' || rec.student_name ||
            ' | Book: ' || rec.book_title ||
            ' | Overdue days: ' || v_overdue_days
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Total notifications sent: ' || v_count);
END;
/

-- Feature 9: Automated Student Suspension Procedure
-- Suspends students with total Unpaid penalties > $50; activates if <= $50
CREATE OR REPLACE PROCEDURE sp_auto_suspend_students
IS
    v_unpaid_total NUMBER(10, 2);
BEGIN
    FOR st IN (SELECT id, name, membership_status FROM Students) LOOP
        SELECT NVL(SUM(amount), 0) INTO v_unpaid_total
        FROM Penalties
        WHERE student_id = st.id
          AND payment_status = 'Unpaid';

        IF v_unpaid_total > 50 THEN
            UPDATE Students
            SET membership_status = 'Suspended'
            WHERE id = st.id;

            DBMS_OUTPUT.PUT_LINE(
                'Student ID ' || st.id || ' (' || st.name || ') -> Suspended (Unpaid: $' || v_unpaid_total || ')'
            );
        ELSE
            UPDATE Students
            SET membership_status = 'Active'
            WHERE id = st.id;

            DBMS_OUTPUT.PUT_LINE(
                'Student ID ' || st.id || ' (' || st.name || ') -> Active (Unpaid: $' || v_unpaid_total || ')'
            );
        END IF;
    END LOOP;
END;
/

-- Feature 10 (Part A): Function returning total currently borrowed books across all students
CREATE OR REPLACE FUNCTION fn_total_borrowed_books
RETURN NUMBER
IS
    v_total_borrowed NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_total_borrowed
    FROM BorrowingRecords
    WHERE return_date IS NULL
      AND status <> 'Returned';

    RETURN v_total_borrowed;
END;
/
