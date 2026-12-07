# 📚 Advanced Library Management System (Oracle PL/SQL)

![Oracle Database](https://img.shields.io/badge/Oracle%20Database-21c%20XE%20(XEPDB1)-F80000?logo=oracle&logoColor=white)
![PL/SQL](https://img.shields.io/badge/Language-PL%2FSQL%20%26%20SQL-00758F?logo=databricks&logoColor=white)
![Triggers](https://img.shields.io/badge/Triggers-1%20DDL%20%2B%205%20DML-blueviolet)
![Transactions](https://img.shields.io/badge/Transactions-ACID%20%26%20Savepoint%2FRollback-brightgreen)
![Concurrency](https://img.shields.io/badge/Bonus-V%24SESSION%20Lock%20Diagnostics-orange)
![Status](https://img.shields.io/badge/Verification-12%2F12%20Requirements%20Passed-success)

An enterprise-grade, rule-enforcing **Library Management System** engineered in **Oracle PL/SQL** for the **Advanced Database Systems Course** at **Helwan National University — Faculty of Computers and Information Technology (Level 3)**.

Rather than relying on application-layer checks, this system embeds business logic, access governance, audit logging, dynamic penalty computation, and atomic transaction control directly inside the database engine under a **single unified schema (`MANAGER`)** with strict role-based privilege delegation across multiple database users.

---

## Table of Contents
- [System Architecture & Privilege Delegation](#system-architecture--privilege-delegation)
- [Database Schema & Relational Constraints](#database-schema--relational-constraints)
- [PL/SQL Program Units & Business Rules](#plsql-program-units--business-rules)
- [Custom Exception Catalog (`ORA-20001` – `ORA-20022`)](#custom-exception-catalog-ora-20001--ora-20022)
- [Concurrency & Session Lock Analysis (Bonus 11 & 12)](#concurrency--session-lock-analysis-bonus-11--12)
- [Verification & Edge-Case Test Matrix](#verification--edge-case-test-matrix)
- [Repository Structure](#repository-structure)
- [Setup & Execution Guide](#setup--execution-guide)
- [Team & Contributions](#team--contributions)

---

## System Architecture & Privilege Delegation

All 8 tables, 6 triggers, 2 functions, and 2 stored procedures reside inside a **single unified schema (`MANAGER`)** inside Pluggable Database **`XEPDB1`**. Administrative and operational responsibilities are isolated across four sessions using explicit `GRANT` and `WITH ADMIN OPTION` privileges:

```text
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                      1. DATABASE ADMINISTRATION LAYER (SYS / SYSDBA)                   │
│  • Target Container: XEPDB1                                                            │
│  • Provisions schema owner `MANAGER` with `ADMIN OPTION` (CREATE SESSION/TABLE/INDEX)  │
│  • Grants `ADMINISTER DATABASE TRIGGER` & inspects `V$SESSION` for lock diagnostics    │
└───────────────────────────────────────────┬────────────────────────────────────────────┘
                                            ▼
┌────────────────────────────────────────────────────────────────────────────────────────┐
│                       2. UNIFIED SCHEMA & GOVERNANCE LAYER (MANAGER)                   │
│  • Owns all 8 tables, 6 triggers, 2 functions, 2 procedures & reporting cursors        │
│  • Database-level DDL Trigger (`trg_log_user_creation`) captures `USER1` & `USER2`       │
│  • Delegates scoped object/system privileges to `USER1` and `USER2`                    │
└─────────────────────────┬───────────────────────────────────────────┬──────────────────┘
                          │                                           │
         (DDL Delegation) ▼                          (DML Delegation) ▼
┌──────────────────────────────────────────┐ ┌───────────────────────────────────────────┐
│        3. SCHEMA BUILDER (USER1)         │ │       4. DATA & LOCK TESTER (USER2)       │
│  • Granted: CREATE ANY TABLE/INDEX,      │ │  • Granted: SELECT, INSERT on BookTypes,  │
│    REFERENCES on `BookTypes`             │ │    Books, and Penalties                   │
│  • Builds `manager.BookTypes` and        │ │  • Seeds initial 5 books & 2 categories   │
│    `manager.Books` inside MANAGER schema │ │  • Demonstrates FK wait on `enq: TM` lock │
│  • Locks `BorrowingRecords` in Bonus 11  │ │    when `USER1` holds EXCLUSIVE lock      │
└──────────────────────────────────────────┘ └───────────────────────────────────────────┘
