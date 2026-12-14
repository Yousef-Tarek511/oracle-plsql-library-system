-- ============================================================================
-- TESTING & VERIFICATION SCENARIOS (Run in [Session: MANAGER])
-- Run after executing Modules 1 to 5 (or Sections 1 to 5 of the submission file)
-- All temporary test mutations end with ROLLBACK so Bonus 11 & 12 stay clean
-- ============================================================================

SET SERVEROUTPUT ON;


-- 1. اختبار دالة إجمالي الكتب المستعارة حالياً (Feature 10)
-- المفروض ترجع 1 (كتاب رقم 1 اللي مع الطالب 2 بس بعد إرجاع سجل 1 و 4 في Feature 7)
SELECT fn_total_borrowed_books() AS total_currently_borrowed FROM DUAL;


-- 2. اختبار تكرار حساب الغرامة لنفس السجل (Feature 3)
-- المفروض ترجع 60 وتحدث الصف الموجود من غير ما تضيف صف مكرر في Penalties
DECLARE
    v_fee NUMBER;
BEGIN
    v_fee := fn_calculate_overdue_penalty(1);
    DBMS_OUTPUT.PUT_LINE('Re-calculated Penalty for Record 1: $' || v_fee);
END;
/
SELECT id, student_id, borrow_record_id, amount, reason, payment_status
FROM Penalties
ORDER BY id;


-- 3. اختبار رفض الاستعارة بجميع شروطه الأربعة (Feature 4)
-- (أ) طالب حالته Suspended (الطالب 1 عليه غرامة $60 فحالته بقت Suspended) -> ORA-20001
INSERT INTO BorrowingRecords (book_id, student_id) VALUES (4, 1);

-- (ب) كتاب مستعار حالياً (الكتاب 1 مع الطالب 2) -> ORA-20002
INSERT INTO BorrowingRecords (book_id, student_id) VALUES (1, 3);

-- (ج) طالب معاه كتاب متأخر (نضيف سجل قديم للطالب 3 ونحاول نستعير له تاني) -> ORA-20003
INSERT INTO BorrowingRecords (book_id, student_id, borrow_date) VALUES (4, 3, SYSDATE - 10);
INSERT INTO BorrowingRecords (book_id, student_id) VALUES (5, 3);
ROLLBACK;

-- (د) طالب معاه 3 كتب مستعارة (الطالب 2 معاه كتاب 1، نديله 4 و 5 ونحاول الرابع 2) -> ORA-20004
INSERT INTO BorrowingRecords (book_id, student_id) VALUES (4, 2);
INSERT INTO BorrowingRecords (book_id, student_id) VALUES (5, 2);
INSERT INTO BorrowingRecords (book_id, student_id) VALUES (2, 2);
ROLLBACK;


-- 4. اختبار الإرجاع الآمن والـ ROLLBACK عند وجود سجل غلط (Feature 7)
-- السجل 2 بتاع الطالب 2، بس السجل 1 بتاع الطالب 1؛ المفروض يرفض ويلغي إرجاع السجل 2 بالكامل
DECLARE
    TYPE t_id_list IS TABLE OF BorrowingRecords.id%TYPE;
    v_record_ids  t_id_list := t_id_list(2, 1);
    v_student_id  Students.id%TYPE := 2;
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

        IF v_owner_id <> v_student_id THEN
            RAISE_APPLICATION_ERROR(-20021, 'Record ' || v_record_ids(i) || ' does not belong to student ' || v_student_id);
        END IF;

        IF v_status = 'Returned' OR v_ret_date IS NOT NULL THEN
            RAISE_APPLICATION_ERROR(-20022, 'Record ' || v_record_ids(i) || ' is already Returned.');
        END IF;

        UPDATE BorrowingRecords
        SET status = 'Returned',
            return_date = SYSDATE
        WHERE id = v_record_ids(i);
    END LOOP;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('Rolled back as expected: ' || SQLERRM);
END;
/
-- التأكد إن السجل 2 لسه Borrowed والكتاب 1 لسه Borrowed ماتأثروش
SELECT br.id AS record_id, br.book_id, br.student_id, br.status, b.availability
FROM BorrowingRecords br
JOIN Books b ON br.book_id = b.id
WHERE br.id = 2;


-- 5. اختبار تريجر الحذف في AuditTrail مع new_data = NULL (Feature 5)
INSERT INTO BorrowingRecords (book_id, student_id) VALUES (5, 4);
DELETE FROM BorrowingRecords WHERE book_id = 5 AND student_id = 4;
SELECT id, table_name, operation, old_data, new_data, timestamp
FROM AuditTrail
ORDER BY id DESC;
ROLLBACK;


-- 6. اختبار إعادة تفعيل الطالب بعد سداد الغرامة (Feature 9)
-- لو سددنا غرامة الطالب 1، المفروض sp_auto_suspend_students ترجعه Active
UPDATE Penalties SET payment_status = 'Paid' WHERE student_id = 1;
EXEC sp_auto_suspend_students;
SELECT id, name, membership_status FROM Students ORDER BY id;
ROLLBACK;


-- 7. التحقق من سجلات إنشاء المستخدمين، الإشعارات، وتناسق حالة الكتب (Features 1, 2, 10)
SELECT id, username, created_by, creation_date FROM UserCreationLog ORDER BY id;
SELECT id, student_id, book_id, overdue_days, notification_date FROM NotificationLogs ORDER BY id;
SELECT id, title, availability FROM Books ORDER BY id;
