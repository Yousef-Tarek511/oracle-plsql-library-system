# 📚 Advanced Library Management System (Oracle PL/SQL)

![Oracle Database](https://img.shields.io/badge/Oracle%20Database-21c%20XE%20(XEPDB1)-F80000?logo=oracle&logoColor=white)
![PL/SQL](https://img.shields.io/badge/Engine-PL%2FSQL%20Event--Driven-00758F?logo=databricks&logoColor=white)
![Triggers](https://img.shields.io/badge/Triggers-1%20DDL%20%2B%205%20DML-blueviolet)
![ACID](https://img.shields.io/badge/Transactions-Atomic%20Commit%2FRollback-brightgreen)
![Concurrency](https://img.shields.io/badge/Diagnostics-V%24SESSION%20Lock%20Analysis-orange)
![Compliance](https://img.shields.io/badge/Requirements-12%2F12%20Verified-success)

An event-driven, rule-enforcing **Library Management System** engineered inside **Oracle Database 21c (`XEPDB1`)** for the **Advanced Database Systems Course** at **Helwan National University — Faculty of Computers and Information Technology (Level 3)**.

Instead of relying on external application middleware to enforce business rules, this architecture encapsulates **access governance, borrowing validation, audit logging, dynamic late-fee computation, automated account suspension, cursor-driven reporting, and atomic multi-book return transactions** directly inside the database engine under a **single unified schema (`MANAGER`)**.

---

## Table of Contents
- [External System Architecture (End-to-End Flow)](#external-system-architecture-end-to-end-flow)
- [Entity-Relationship Diagram (ERD) & Schema](#entity-relationship-diagram-erd--schema)
- [Engineering Challenges & Architectural Decisions](#engineering-challenges--architectural-decisions)
- [PL/SQL Program Units & Automation Pipeline](#plsql-program-units--automation-pipeline)
- [Custom Exception Catalog (`ORA-20001` – `ORA-20022`)](#custom-exception-catalog-ora-20001--ora-20022)
- [Concurrency & Session Lock Analysis (Bonus 11 & 12)](#concurrency--session-lock-analysis-bonus-11--12)
- [Execution & Concurrency Proofs](#execution--concurrency-proofs)
- [Verification & Edge-Case Test Matrix](#verification--edge-case-test-matrix)
- [Repository Structure](#repository-structure)
- [Setup & Reproduction Guide](#setup--execution-guide)
- [Team & Contributions](#team--contributions)

---

## External System Architecture (End-to-End Flow)

The system follows a **4-Tier Database-Centric Architecture** connecting external client sessions to an event-driven PL/SQL execution core and system performance views inside Pluggable Database **`XEPDB1`**:

```text
┌──────────────────────────────────────────────────────────────────────────────────┐
│                 TIER 1: EXTERNAL CLIENT & MULTI-SESSION LAYER                    │
│   [Oracle SQL Developer / Client Sessions connected to Service: XEPDB1]          │
│                                                                                  │
│   ┌──────────────┐   ┌──────────────────┐   ┌──────────────┐   ┌──────────────┐  │
│   │  SYS_Conn    │   │   Manager_Conn   │   │  User1_Conn  │   │  User2_Conn  │  │
│   │  (SYSDBA)    │   │  (Schema Owner)  │   │ (DDL/Blocker)│   │ (DML/Waiter) │  │
│   └──────┬───────┘   └────────┬─────────┘   └──────┬───────┘   └──────┬───────┘  │
└──────────┼────────────────────┼────────────────────┼──────────────────┼──────────┘
           │                    │                    │                  │
           ▼                    ▼                    ▼                  ▼
┌──────────────────────────────────────────────────────────────────────────────────┐
│              TIER 2: PRIVILEGE GATEWAY & UNIFIED SCHEMA (MANAGER)                │
│  • Container Isolation: All objects reside in a single schema (`MANAGER`)        │
│  • DDL Delegation: `ADMIN OPTION` + `GRANT REFERENCES` allow `USER1` to build    │
│    `BookTypes` & `Books` inside `MANAGER` without schema fragmentation           │
│  • Database DDL Trigger: `trg_log_user_creation` intercepts `CREATE USER` DDL    │
└────────────────────────────────────────┬─────────────────────────────────────────┘
                                         │
                                         ▼
┌──────────────────────────────────────────────────────────────────────────────────┐
│                 TIER 3: EVENT-DRIVEN PL/SQL EXECUTION PIPELINE                   │
│                                                                                  │
│  Incoming DML ──► [BEFORE INSERT: trg_validate_borrowing] ──► Violates Rule?     │
│                         │                                       ├─► YES: RAISE   │
│                         │ (Passes 4 Business Rules)             │   ORA-20001..05│
│                         ▼                                       └─► NO: Commit   │
│                   [Core Tables: BorrowingRecords / Books / Students]             │
│                         │                                                        │
│                         ├──► [AFTER INSERT/UPDATE: trg_book_borrowed / returned] │
│                         ├──► [BEFORE UPDATE/DELETE: trg_audit_borrowing_*]       │
│                         └──► [Batch & Transactional Units]:                      │
│                               • fn_calculate_overdue_penalty()                   │
│                               • sp_send_overdue_notifications()                  │
│                               • sp_auto_suspend_students() (> $50 Unpaid)        │
│                               • Safe Return Block (Atomic COMMIT / ROLLBACK)     │
└────────────────────────────────────────┬─────────────────────────────────────────┘
                                         │
                                         ▼
┌──────────────────────────────────────────────────────────────────────────────────┐
│            TIER 4: REPORTING, AUDIT & CONCURRENCY DIAGNOSTICS LAYER              │
│  • Explicit Cursor (`c_borrowing_history`) ──► Student Loan & Penalty Statement  │
│  • Derived State Query ──► Books Availability Report (Available/Borrowed/Overdue)│
│  • System Dynamic Views (`V$SESSION`) ──► Blocker/Waiting `SID` & `SERIAL#`      │
└──────────────────────────────────────────────────────────────────────────────────┘
