# Advanced Library Management System (Oracle PL/SQL)

![Oracle Database](https://img.shields.io/badge/Oracle%20Database-21c%20XE%20(XEPDB1)-F80000?logo=oracle&logoColor=white)
![PL/SQL](https://img.shields.io/badge/Engine-Oracle%20PL%2FSQL-00758F)
![Schema](https://img.shields.io/badge/Schema-8%20Tables%20%7C%20Single%20Owner-2EA44F)
![Triggers](https://img.shields.io/badge/Triggers-1%20DDL%20%2B%205%20DML-blueviolet)
![Transactions](https://img.shields.io/badge/Transactions-ACID%20Atomic%20Rollback-brightgreen)
![Concurrency](https://img.shields.io/badge/Concurrency-V%24SESSION%20Lock%20Diagnostics-orange)
![Requirements](https://img.shields.io/badge/Requirements-12%2F12%20Complete-success)

A database-centric **Advanced Library Management System** implemented in **Oracle PL/SQL** on **Oracle Database 21c Express Edition (`XEPDB1`)** for the **Advanced Database Systems** course at **Helwan National University — Faculty of Computers and Information Technology (Level 3)**.

All domain business rules, data integrity enforcement, auditing, reporting, transactional safety, and concurrency demonstrations live inside a **single unified schema (`MANAGER`)** with least-privilege cross-user delegation across `SYS`, `MANAGER`, `USER1`, and `USER2`.

---

## Table of Contents

- [1. Project Overview](#1-project-overview)
- [2. Repository Structure](#2-repository-structure)
- [3. Database Schema & ERD](#3-database-schema--erd)
  - [3.1 Entity-Relationship Diagram](#31-entity-relationship-diagram)
  - [3.2 Data Dictionary (All 8 Tables)](#32-data-dictionary-all-8-tables)
- [4. Multi-User Security & Privilege Matrix](#4-multi-user-security--privilege-matrix)
- [5. Implemented Features (Requirements 1–10)](#5-implemented-features-requirements-110)
- [6. Concurrency Control & Lock Diagnostics (Bonus 11 & 12)](#6-concurrency-control--lock-diagnostics-bonus-11--12)
- [7. Custom Application Error Catalog](#7-custom-application-error-catalog)
- [8. Expected Execution Output](#8-expected-execution-output)
- [9. Automated Edge-Case Test Suite](#9-automated-edge-case-test-suite)
- [10. Setup & Execution Guide](#10-setup--execution-guide)

---

## 1. Project Overview

Rather than placing validation and integrity logic in external middleware where direct SQL operations can bypass rules, this system enforces every rule directly inside Oracle Database:

- **Modular Development, Unified Deliverable:** Developed across 6 ordered phase scripts (`01_dev_modules/`), validated with a self-cleaning test suite (`02_testing_and_proofs/`), and consolidated 1:1 into a single submission file (`03_submission/Task1_Library_Management_System.sql`).
- **Single-Schema Multi-User Governance:** All 8 tables, 6 triggers (1 DDL + 5 DML), 2 functions, and 2 procedures reside in the `MANAGER` schema, while `USER1` and `USER2` receive strictly scoped `GRANT` privileges for cross-schema DDL, data seeding, and locking demonstrations.
- **Strict DML Gatekeeping & Auditing:** Every borrowing `INSERT` is validated by a `BEFORE INSERT` trigger, availability is kept in sync automatically via `AFTER INSERT` / `AFTER UPDATE` triggers, and every `UPDATE` or `DELETE` on `BorrowingRecords` is captured in `AuditTrail`.
- **Atomic Multi-Book Returns:** Returning multiple books runs inside an all-or-nothing transaction block (`COMMIT` if every book passes validation, `ROLLBACK` on any failure) without blocking returns when a student has unpaid penalties.

---

## 2. Repository Structure

```text
.
├── 01_dev_modules/                                  # Modular phase scripts (1:1 split of the final submission)
│   ├── 01_users_and_ddl_trigger.sql                 # Feature 1: PDB setup, users, privileges, UserCreationLog & DDL trigger
│   ├── 02_tables_and_seed_data.sql                  # Remaining tables, Bonus grants, book types, books & sample data
│   ├── 03_dml_triggers.sql                          # Features 4, 5 & 10: Validation, audit trail & availability triggers
│   ├── 04_functions_and_procedures.sql              # Features 2, 3, 9 & 10: Functions and stored procedures
│   ├── 05_cursors_and_transactions.sql              # Features 6, 7 & 8: Execution calls, cursor report, availability & safe return
│   └── 06_bonus_sessions_locks.sql                  # Bonus 11 & 12: Multi-session EXCLUSIVE lock & V$SESSION diagnostics
│
├── 02_testing_and_proofs/                           # Verification & edge-case test suite
│   └── test_all_scenarios.sql                       # Non-destructive tests covering all rules with ROLLBACK cleanup
│
├── 03_submission/                                   # Final single-file Oracle SQL deliverable
│   └── Task1_Library_Management_System.sql          # Complete consolidated script (Sections 1–6)
│
├── database_connections_credentials_reference.txt   # SQL Developer connection profiles (SYS, MANAGER, USER1, USER2)
├── Task_1_Library_Management_System.pdf             # Official project requirements specification
└── README.md                                        # Project documentation
```

---

## 3. Database Schema & ERD

### 3.1 Entity-Relationship Diagram

```mermaid
erDiagram
    BookTypes ||--o{ Books : "categorizes (type_id)"
    Books ||--o{ BorrowingRecords : "borrowed in (book_id)"
    Students ||--o{ BorrowingRecords : "performs (student_id)"
    Students ||--o{ Penalties : "incurs (student_id)"
    BorrowingRecords ||--o| Penalties : "triggers (borrow_record_id UNIQUE)"
    Students ||--o{ NotificationLogs : "receives (student_id)"
    Books ||--o{ NotificationLogs : "referenced in (book_id)"

    BookTypes {
        NUMBER id PK
        VARCHAR2 type_name
        NUMBER fee_rate
    }

    Books {
        NUMBER id PK
        VARCHAR2 title
        VARCHAR2 author
        VARCHAR2 availability "Available | Borrowed"
        NUMBER type_id FK
    }

    Students {
        NUMBER id PK
        VARCHAR2 name
        VARCHAR2 membership_status "Active | Suspended"
    }

    BorrowingRecords {
        NUMBER id PK "IDENTITY"
        NUMBER book_id FK
        NUMBER student_id FK
        DATE borrow_date
        DATE return_date "NULL while unreturned"
        VARCHAR2 status "Borrowed | Returned"
    }

    Penalties {
        NUMBER id PK "IDENTITY"
        NUMBER student_id FK
        NUMBER borrow_record_id FK "UNIQUE"
        NUMBER amount
        VARCHAR2 reason
        VARCHAR2 payment_status "Unpaid | Paid"
    }

    NotificationLogs {
        NUMBER id PK "IDENTITY"
        NUMBER student_id FK
        NUMBER book_id FK
        NUMBER overdue_days
        DATE notification_date
    }

    AuditTrail {
        NUMBER id PK "IDENTITY"
        VARCHAR2 table_name
        VARCHAR2 operation "UPDATE | DELETE"
        VARCHAR2 old_data
        VARCHAR2 new_data "NULL on DELETE"
        TIMESTAMP timestamp
    }

    UserCreationLog {
        NUMBER id PK "IDENTITY"
        VARCHAR2 username
        VARCHAR2 created_by
        TIMESTAMP creation_date
    }
```

### 3.2 Data Dictionary (All 8 Tables)

| Table | Owner / Creator | Key Constraints & Rules | Purpose |
| :--- | :--- | :--- | :--- |
| `BookTypes` | `MANAGER` / created by `USER1` | `PK(id)`, `type_name NOT NULL`, `fee_rate NOT NULL` | Book categories (`Regular Book` \$5/day, `Reference Book` \$12/day). |
| `Books` | `MANAGER` / created by `USER1` | `PK(id)`, `FK(type_id -> BookTypes)`, `availability IN ('Available','Borrowed') NOT NULL` | Book catalog and live availability state. |
| `Students` | `MANAGER` | `PK(id)`, `membership_status IN ('Active','Suspended') NOT NULL` | Library members and suspension status. |
| `BorrowingRecords` | `MANAGER` | `PK(id IDENTITY)`, `FK(book_id)`, `FK(student_id)`, `status IN ('Borrowed','Returned') NOT NULL` | Borrowing and return history (`return_date` is `NULL` until returned). |
| `Penalties` | `MANAGER` | `PK(id IDENTITY)`, `FK(student_id)`, `FK(borrow_record_id) UNIQUE`, `payment_status IN ('Unpaid','Paid') NOT NULL` | One penalty record per overdue borrowing record; prevents duplicates. |
| `AuditTrail` | `MANAGER` | `PK(id IDENTITY)`, `timestamp NOT NULL` | Standalone immutable log of `UPDATE` and `DELETE` events on `BorrowingRecords`. |
| `NotificationLogs` | `MANAGER` | `PK(id IDENTITY)`, `FK(student_id)`, `FK(book_id)`, `notification_date NOT NULL` | History of overdue notifications sent to students (allows repeated logs). |
| `UserCreationLog` | `MANAGER` | `PK(id IDENTITY)`, `creation_date NOT NULL` | Standalone audit log populated by `AFTER CREATE ON DATABASE` DDL trigger. |

---

## 4. Multi-User Security & Privilege Matrix

All objects live in the `MANAGER` schema inside PDB `XEPDB1`. Only the minimum privileges required by each role are granted:

| User | Granted Privileges | Responsibilities |
| :--- | :--- | :--- |
| **`SYS`** | DBA (`SYSDBA`) | Switches to `XEPDB1`, creates `MANAGER`, grants base and `WITH ADMIN OPTION` privileges, and monitors `V$SESSION` in Bonus 12. |
| **`MANAGER`** | `CONNECT`, `RESOURCE`, `UNLIMITED TABLESPACE`, `CREATE USER`, `ADMINISTER DATABASE TRIGGER`, `CREATE SESSION / CREATE ANY TABLE / CREATE ANY INDEX WITH ADMIN OPTION` | Schema owner; creates `UserCreationLog` and `trg_log_user_creation`, creates `USER1` and `USER2`, grants object privileges, builds remaining tables, triggers, functions, procedures, reports, and transactions. |
| **`USER1`** | `CREATE SESSION`, `CREATE ANY TABLE`, `CREATE ANY INDEX`, `REFERENCES ON BookTypes`, `SELECT, UPDATE ON BorrowingRecords` | Creates `manager.BookTypes` and `manager.Books` in Phase 1; acts as the **Blocker** session in Bonus 11 (`LOCK TABLE ... IN EXCLUSIVE MODE` + uncommitted `UPDATE`). |
| **`USER2`** | `CREATE SESSION`, `SELECT, INSERT ON BookTypes`, `SELECT, INSERT ON Books`, `SELECT, INSERT ON Penalties`, `SELECT ON BorrowingRecords` | Seeds initial book types and 5 books in Phase 2; acts as the **Waiting** session in Bonus 11 (`INSERT INTO manager.Penalties`). |

> **Why `CREATE ANY INDEX` for `USER1`?** When `USER1` creates `manager.BookTypes` and `manager.Books` with inline `PRIMARY KEY` constraints inside `MANAGER`'s schema, Oracle implicitly creates unique PK indexes in the target schema, requiring `CREATE ANY INDEX`.

---

## 5. Implemented Features (Requirements 1–10)

| # | Feature | Database Object(s) | Core Logic |
| :-: | :--- | :--- | :--- |
| **1** | **User Management & DDL Trigger** | `UserCreationLog`, `trg_log_user_creation` | `AFTER CREATE ON DATABASE` trigger created by `MANAGER` logs `ORA_DICT_OBJ_NAME`, `ORA_LOGIN_USER`, and `SYSTIMESTAMP` whenever `ORA_DICT_OBJ_TYPE = 'USER'`. |
| **2** | **Overdue Notifications** | `sp_send_overdue_notifications` | Identifies unreturned books with `(TRUNC(SYSDATE) - TRUNC(borrow_date)) > 7`, calculates `overdue_days = days - 7`, and inserts into `NotificationLogs` (rerunnable). |
| **3** | **Dynamic Late Fee Calculation** | `fn_calculate_overdue_penalty(p_borrow_record_id)` | Joins `BorrowingRecords -> Books -> BookTypes` for `fee_rate`; compares `NVL(return_date, SYSDATE)` against `borrow_date`. Returns `0` if `<= 7` days; otherwise inserts an `Unpaid` penalty or updates the existing row for `borrow_record_id` without creating duplicates. |
| **4** | **Borrowing Validation Trigger** | `trg_validate_borrowing` | `BEFORE INSERT ON BorrowingRecords FOR EACH ROW` blocks insertion if: (1) student is `Suspended`, (2) book is `Borrowed`, (3) student has an unreturned overdue book `> 7` days, or (4) student already holds `3` unreturned books. Enforces default `status = 'Borrowed'`. |
| **5** | **Audit Trail for Borrowing Records** | `trg_audit_borrowing_update`, `trg_audit_borrowing_delete` | `BEFORE UPDATE` logs serialized `old_data` and `new_data`; `BEFORE DELETE` logs `old_data` with `new_data = NULL`. `INSERT` operations are intentionally excluded. |
| **6** | **Borrowing History Report** | Explicit cursor `c_borrowing_history(p_student_id)` | Parameterized cursor displaying each book's title, `borrow_date`, `return_date`, derived status (`Overdue` vs `On Time`), and penalty (`0` if none) across both returned and unreturned records. |
| **7** | **Safe Return Process (Transactions)** | Anonymous PL/SQL block (`t_id_list`) | Returns multiple borrowing records (`1, 4`) in one atomic transaction. Validates existence, ownership, and unreturned status; permits return even with unpaid penalties (leaving `Penalties` intact); issues `COMMIT` on full success or `ROLLBACK` on any error. |
| **8** | **Books Availability Report** | Anonymous PL/SQL block | Lists every book as `Available`, `Borrowed` (with borrower name), or derived `Overdue` (with borrower name and overdue days). Runs before Feature 7 so all three states appear in the output. |
| **9** | **Automated Suspension** | `sp_auto_suspend_students` | Sums `Penalties.amount` where `payment_status = 'Unpaid'` per student; sets `membership_status = 'Suspended'` if total `> $50`, or `'Active'` if `<= $50`. |
| **10** | **Data Integrity & Reporting** | `fn_total_borrowed_books`, `trg_book_borrowed`, `trg_book_returned` | Counts unreturned rows (`return_date IS NULL AND status <> 'Returned'`); triggers automatically toggle `Books.availability` to `'Borrowed'` on insert and `'Available'` when status changes to `'Returned'`. |

---

## 6. Concurrency Control & Lock Diagnostics (Bonus 11 & 12)

Bonus 11 & 12 demonstrate table-level lock contention across **3 concurrent sessions** on the same existing borrowing record (`id = 2`):

```mermaid
sequenceDiagram
    participant U1 as Session 1 (USER1 - Blocker)
    participant DB as Oracle Lock Manager (XEPDB1)
    participant U2 as Session 2 (USER2 - Waiting)
    participant SYS as Session 3 (SYS - Monitor)

    U1->>DB: LOCK TABLE manager.BorrowingRecords IN EXCLUSIVE MODE
    U1->>DB: UPDATE manager.BorrowingRecords SET status='Returned' WHERE id=2 (uncommitted)
    Note over DB: USER1 holds EXCLUSIVE (TM-6) table lock

    U2->>DB: INSERT INTO manager.Penalties (..., borrow_record_id=2, ...)
    Note over U2,DB: Blocked on enq: TM - contention (FK validation needs access to BorrowingRecords)

    SYS->>DB: SELECT ... FROM v$session w JOIN v$session b ON w.blocking_session = b.sid
    DB-->>SYS: Returns waiting SID/SERIAL# (USER2) & blocker SID/SERIAL# (USER1)

    U1->>DB: ROLLBACK (or COMMIT)
    Note over DB: Transaction ends -> EXCLUSIVE lock released immediately
    DB-->>U2: FK validated -> INSERT completes
    U2->>DB: ROLLBACK (cleanup test row)
```

- **Why User 2 Waits:** `LOCK TABLE manager.BorrowingRecords IN EXCLUSIVE MODE` acquires a mode-6 TM lock. When `USER2` inserts into `manager.Penalties` referencing `borrow_record_id = 2`, Oracle must access the parent table `BorrowingRecords` to validate the foreign key constraint and blocks until the lock is released.
- **How to Release the Waiting Session:** Executing `COMMIT` (to persist User 1's update) or `ROLLBACK` (to undo it) terminates User 1's transaction, immediately releasing the `EXCLUSIVE` lock so User 2's waiting `INSERT` proceeds automatically.

---

## 7. Custom Application Error Catalog

| Error Code | Raised By | Condition |
| :---: | :--- | :--- |
| `ORA-20001` | `trg_validate_borrowing` | Student `membership_status` is `'Suspended'`. |
| `ORA-20002` | `trg_validate_borrowing` | Requested book's `availability` is `'Borrowed'`. |
| `ORA-20003` | `trg_validate_borrowing` | Student has an unreturned book past the 7-day borrowing period. |
| `ORA-20004` | `trg_validate_borrowing` | Student already has 3 unreturned books. |
| `ORA-20005` | `trg_validate_borrowing` | Non-existent `student_id` or `book_id`. |
| `ORA-20010` | `fn_calculate_overdue_penalty` | Provided `borrow_record_id` does not exist. |
| `ORA-20020` | Safe Return Block (Feature 7) | Borrowing record ID in the return batch does not exist. |
| `ORA-20021` | Safe Return Block (Feature 7) | Borrowing record does not belong to the student performing the return. |
| `ORA-20022` | Safe Return Block (Feature 7) | Borrowing record is already marked as `'Returned'`. |

---

## 8. Expected Execution Output

Running Sections 1–5 (or Modules 1–5) sequentially produces the following `DBMS_OUTPUT`:

```text
Calculated Fees -> Rec 1: $60, Rec 2: $0, Rec 3: $24, Rec 4: $0
Total Currently Borrowed Books: 3

Notification logged -> Student: Ahmed Hassan | Book: Database System Concepts | Overdue days: 5
Total notifications sent: 1

Student ID 1 (Ahmed Hassan) -> Suspended (Unpaid: $60)
Student ID 2 (Sara Mahmoud) -> Active (Unpaid: $0)
Student ID 3 (Omar Khaled) -> Active (Unpaid: $0)
Student ID 4 (Mona Ali) -> Active (Unpaid: $24)

--- Borrowing History for Ahmed Hassan (ID: 1) ---
Title: Introduction to Algorithms | Borrowed: <SYSDATE-3> | Returned: Not Returned | Status: On Time | Penalty: $0
Title: Database System Concepts | Borrowed: <SYSDATE-12> | Returned: Not Returned | Status: Overdue | Penalty: $60

--- Books Availability Report ---
Book #1 (Clean Code) -> Status: Borrowed | Borrower: Sara Mahmoud
Book #2 (Database System Concepts) -> Status: Overdue | Borrower: Ahmed Hassan | Overdue Days: 5
Book #3 (Design Patterns) -> Status: Available
Book #4 (Introduction to Algorithms) -> Status: Borrowed | Borrower: Ahmed Hassan
Book #5 (The Pragmatic Programmer) -> Status: Available

Returned borrowing record ID: 1
Returned borrowing record ID: 4
Return transaction committed successfully.
```

---

## 9. Automated Edge-Case Test Suite

After running Sections 1–5, execute [`02_testing_and_proofs/test_all_scenarios.sql`](02_testing_and_proofs/test_all_scenarios.sql) in **`[Session: MANAGER]`**. Every temporary mutation rolls back cleanly so the database remains ready for Bonus 11 & 12:

| Test # | Feature Covered | Scenario Verified | Expected Result |
| :-: | :---: | :--- | :--- |
| **1** | Feature 10 | Call `fn_total_borrowed_books()` after returning Records 1 & 4 | Returns `1` (Book #1 held by Student #2). |
| **2** | Feature 3 | Re-run `fn_calculate_overdue_penalty(1)` | Returns `60`; updates existing row with zero duplicates. |
| **3a–3d** | Feature 4 | Trigger all 4 borrowing block rules (`Suspended`, `Borrowed`, `Overdue > 7d`, `3 Books Cap`) | Raises `ORA-20001`, `ORA-20002`, `ORA-20003`, `ORA-20004`. |
| **4** | Feature 7 | Return `(2, 1)` as Student #2 (Record 1 belongs to Student #1) | Raises `ORA-20021`; `ROLLBACK` restores Record 2 and Book #1 to `Borrowed`. |
| **5** | Feature 5 | Insert then delete a borrowing record | `AuditTrail` records `DELETE` with `new_data = NULL`. |
| **6** | Feature 9 | Mark Student #1's penalty `'Paid'` and re-run `sp_auto_suspend_students` | Student #1 transitions from `Suspended` back to `Active` (rolled back afterward). |
| **7** | Features 1, 2, 10 | Inspect `UserCreationLog`, `NotificationLogs`, and `Books.availability` | Confirms `USER1`/`USER2` logs, overdue notification, and synced book statuses. |

---

## 10. Setup & Execution Guide

### Prerequisites
- **Oracle Database 21c Express Edition (XE)** with Pluggable Database `XEPDB1` open.
- **Oracle SQL Developer** (or SQLcl / SQL*Plus) with 4 connections configured as documented in [`database_connections_credentials_reference.txt`](database_connections_credentials_reference.txt):

| Connection | Username | Password | Service Name |
| :--- | :--- | :--- | :--- |
| `SYS_Conn` | `SYS` (as SYSDBA) | *(Oracle install password)* | `XE` (run `ALTER SESSION SET CONTAINER = XEPDB1;`) |
| `Manager_Conn` | `manager` | `manager123` | `XEPDB1` |
| `User1_Conn` | `user1` | `user123` | `XEPDB1` |
| `User2_Conn` | `user2` | `user234` | `XEPDB1` |

### Execution Order

Run either the **unified file** [`03_submission/Task1_Library_Management_System.sql`](03_submission/Task1_Library_Management_System.sql) section-by-section, or the **6 modular files** in [`01_dev_modules/`](01_dev_modules/) in numerical order, switching to the connection labeled in each `-- [Session: ...]` header:

1. **Phase 1 (`01_users_and_ddl_trigger.sql`):**
   - `SYS` → Switch to `XEPDB1`, create `manager`, grant privileges.
   - `MANAGER` → Create `UserCreationLog`, `trg_log_user_creation`, create `user1` & `user2`, grant privileges.
   - `USER1` → Create `manager.BookTypes`.
   - `MANAGER` → `GRANT REFERENCES ON BookTypes TO user1;`.
   - `USER1` → Create `manager.Books`.
   - `MANAGER` → Grant `SELECT, INSERT` on `BookTypes` and `Books` to `user2`.
2. **Phase 2 (`02_tables_and_seed_data.sql`):**
   - `MANAGER` → Create remaining 5 tables and Bonus grants.
   - `USER2` → Insert 2 book types and 5 books (`COMMIT`).
   - `MANAGER` → Insert sample students and 4 borrowing records (`COMMIT`).
3. **Phase 3 (`03_dml_triggers.sql`):** `MANAGER` → Compile all 5 DML triggers.
4. **Phase 4 (`04_functions_and_procedures.sql`):** `MANAGER` → Compile 2 functions and 2 procedures.
5. **Phase 5 (`05_cursors_and_transactions.sql`):** `MANAGER` → Run penalty calculation, notifications, auto-suspension, Borrowing History Report, Books Availability Report, and Safe Multi-Book Return.
6. **Testing (`02_testing_and_proofs/test_all_scenarios.sql`):** `MANAGER` → Run all edge-case verification scenarios.
7. **Phase 6 (`06_bonus_sessions_locks.sql`):** Run interactively across **3 open worksheets** (`USER1` → `USER2` → `SYS` → `USER1` `ROLLBACK` → `USER2` `ROLLBACK`).
