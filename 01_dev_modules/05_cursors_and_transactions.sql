-- ============================================================================
-- MODULE 5: CURSORS, REPORTS & TRANSACTIONAL RETURN PROCESS
-- File: 05_cursors_and_transactions.sql
-- ============================================================================

SET SERVEROUTPUT ON;

-- [Session: MANAGER]
-- Execute functions and procedures to populate penalties, notifications, and statuses
DECLARE
    v_fee1 NUMBER;
    v_fee2 NUMBER;
    v_fee3 NUMBER;
    v_fee4 NUMBER;
BEGIN
    v_fee1 := fn_calculate_overdue_penalty(1); -- 5 overdue days * $12 = $60 (> $50)
    v_fee2 := fn_calculate_overdue_penalty(2); -- On time = $0
    v_fee3 := fn_calculate_overdue_penalty(3); -- 2 overdue days * $12 = $24 (<= $50)
    v_fee4 := fn_calculate_overdue_penalty(4); -- On time = $0
    DBMS_OUTPUT.PUT_LINE(
        'Calculated Fees -> Rec 1: $' || v_fee1 ||
        ', Rec 2: $' || v_fee2 ||
        ', Rec 3: $' || v_fee3 ||
        ', Rec 4: $' || v_fee4
    );
    DBMS_OUTPUT.PUT_LINE('Total Currently Borrowed Books: ' || fn_total_borrowed_books());
    COMMIT;
END;
/

EXEC sp_send_overdue_notifications;
EXEC sp_auto_suspend_students;
COMMIT;

-- Feature 6: Borrowing History Report using Explicit Cursor
DECLARE
    v_student_id   Students.id%TYPE := 1;
    v_student_name Students.name%TYPE;
    v_record_stat  VARCHAR2(20);
    v_found        BOOLEAN := FALSE;

    CURSOR c_borrowing_history (p_student_id Students.id%TYPE) IS
        SELECT b.title,
               br.borrow_date,
               br.return_date,
               NVL(p.amount, 0) AS penalty_amount
        FROM BorrowingRecords br
        JOIN Books b ON br.book_id = b.id
        LEFT JOIN Penalties p ON br.id = p.borrow_record_id
        WHERE br.student_id = p_student_id
        ORDER BY br.borrow_date DESC;

    v_row c_borrowing_history%ROWTYPE;
BEGIN
    SELECT name INTO v_student_name
    FROM Students
    WHERE id = v_student_id;

    DBMS_OUTPUT.PUT_LINE('--- Borrowing History for ' || v_student_name || ' (ID: ' || v_student_id || ') ---');

    OPEN c_borrowing_history(v_student_id);
    LOOP
        FETCH c_borrowing_history INTO v_row;
        EXIT WHEN c_borrowing_history%NOTFOUND;

        v_found := TRUE;

        IF (TRUNC(NVL(v_row.return_date, SYSDATE)) - TRUNC(v_row.borrow_date)) > 7 THEN
            v_record_stat := 'Overdue';
        ELSE
            v_record_stat := 'On Time';
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Title: ' || v_row.title ||
            ' | Borrowed: ' || TO_CHAR(v_row.borrow_date, 'YYYY-MM-DD') ||
            ' | Returned: ' || NVL(TO_CHAR(v_row.return_date, 'YYYY-MM-DD'), 'Not Returned') ||
            ' | Status: ' || v_record_stat ||
            ' | Penalty: $' || v_row.penalty_amount
        );
    END LOOP;
    CLOSE c_borrowing_history;

    IF NOT v_found THEN
        DBMS_OUTPUT.PUT_LINE('No borrowing history found for this student.');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student ID ' || v_student_id || ' not found.');
END;
/

-- Feature 8: Books Availability Report
-- Run before Feature 7 so Available, Borrowed, and Overdue statuses are all displayed
DECLARE
    v_days_held    NUMBER;
    v_overdue_days NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Books Availability Report ---');

    FOR rec IN (
        SELECT b.id AS book_id,
               b.title,
               b.availability,
               br.borrow_date,
               s.name AS student_name
        FROM Books b
        LEFT JOIN BorrowingRecords br
               ON b.id = br.book_id
              AND br.status = 'Borrowed'
              AND br.return_date IS NULL
        LEFT JOIN Students s
               ON br.student_id = s.id
        ORDER BY b.id
    ) LOOP
        IF rec.availability = 'Available' OR rec.borrow_date IS NULL THEN
            DBMS_OUTPUT.PUT_LINE(
                'Book #' || rec.book_id || ' (' || rec.title || ') -> Status: Available'
            );
        ELSE
            v_days_held := TRUNC(SYSDATE) - TRUNC(rec.borrow_date);

            IF v_days_held > 7 THEN
                v_overdue_days := v_days_held - 7;
                DBMS_OUTPUT.PUT_LINE(
                    'Book #' || rec.book_id || ' (' || rec.title || ') -> Status: Overdue' ||
                    ' | Borrower: ' || rec.student_name ||
                    ' | Overdue Days: ' || v_overdue_days
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'Book #' || rec.book_id || ' (' || rec.title || ') -> Status: Borrowed' ||
                    ' | Borrower: ' || rec.student_name
                );
            END IF;
        END IF;
    END LOOP;
END;
/

-- Feature 7: Safe Return Process with Transactions
-- Returns multiple books (records 1 and 4) for Student 1 in one atomic transaction
-- Succeeds even though Student 1 has unpaid penalties; penalties remain recorded
DECLARE
    TYPE t_id_list IS TABLE OF BorrowingRecords.id%TYPE;
    v_record_ids  t_id_list := t_id_list(1, 4);
    v_student_id  Students.id%TYPE := 1;

    v_owner_id    BorrowingRecords.student_id%TYPE;
    v_status      BorrowingRecords.status%TYPE;
    v_ret_date    BorrowingRecords.return_date%TYPE;
BEGIN
    FOR i IN 1 .. v_record_ids.COUNT LOOP
        BEGIN
            SELECT student_id, status, return_date
            INTO v_owner_id, v_status, v_ret_date
            FROM BorrowingRecords
            WHERE id = v_record_ids(i);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20020, 'Borrowing record ' || v_record_ids(i) || ' does not exist.');
        END;

        -- Ensure the book belongs to the student performing the return
        IF v_owner_id <> v_student_id THEN
            RAISE_APPLICATION_ERROR(-20021, 'Record ' || v_record_ids(i) || ' does not belong to student ' || v_student_id);
        END IF;

        -- Ensure the book is not already returned
        IF v_status = 'Returned' OR v_ret_date IS NOT NULL THEN
            RAISE_APPLICATION_ERROR(-20022, 'Record ' || v_record_ids(i) || ' is already Returned.');
        END IF;

        -- Mark as Returned (unpaid penalties remain recorded in Penalties)
        UPDATE BorrowingRecords
        SET status = 'Returned',
            return_date = SYSDATE
        WHERE id = v_record_ids(i);

        DBMS_OUTPUT.PUT_LINE('Returned borrowing record ID: ' || v_record_ids(i));
    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Return transaction committed successfully.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Return transaction failed and rolled back: ' || SQLERRM);
END;
/
