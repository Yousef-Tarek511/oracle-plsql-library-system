# 📚 Advanced Library Management System (Oracle PL/SQL)

![Oracle Database](https://img.shields.io/badge/Oracle%20Database-21c%20XE%20(XEPDB1)-F80000?logo=oracle&logoColor=white)
![PL/SQL](https://img.shields.io/badge/Core%20Engine-PL%2FSQL%20Event--Driven-00758F?logo=databricks&logoColor=white)
![Architecture](https://img.shields.io/badge/Architecture-Modular%20%2B%20Unified%20Deliverable-2EA44F)
![Triggers](https://img.shields.io/badge/Triggers-1%20DDL%20%2B%205%20DML-blueviolet)
![Transactions](https://img.shields.io/badge/Transactions-ACID%20Atomic%20Rollback-brightgreen)
![Concurrency](https://img.shields.io/badge/Concurrency-V%24SESSION%20Lock%20Diagnostics-orange)
![Verification](https://img.shields.io/badge/Requirements-12%2F12%20Passed-success)

An enterprise-grade, database-centric **Library Management System** engineered in **Oracle PL/SQL** on **Oracle Database 21c Express Edition (`XEPDB1`)** for the **Advanced Database Systems Course** at **Helwan National University — Faculty of Computers and Information Technology (Level 3)**.

Rather than relying on external application middleware where business rules can be bypassed by direct SQL statements or race conditions, this project embeds **the entire domain rule engine inside the Oracle Database kernel** under a **single unified schema (`MANAGER`)** governed by strict role-based privilege delegation across multiple database users (`SYS`, `MANAGER`, `USER1`, and `USER2`).

---

## Table of Contents
- [1. Project Overview & Engineering Philosophy](#1-project-overview--engineering-philosophy)
- [2. Project Directory & Module Architecture](#2-project-directory--module-architecture)
  - [2.1 Repository Folder Tree](#21-repository-folder-tree)
  - [2.2 Architectural Breakdown of Folders & Files](#22-architectural-breakdown-of-folders--files)
  - [2.3 Build & Consolidation Workflow](#23-build--consolidation-workflow)
- [3. Database Schema, ERD & Complete Data Dictionary](#3-database-schema-erd--complete-data-dictionary)
  - [3.1 Entity-Relationship Diagram (ERD)](#31-entity-relationship-diagram-erd)
  - [3.2 Detailed Table & Column Specifications (All 8 Tables)](#32-detailed-table--column-specifications-all-8-tables)
- [4. Multi-User Security & Privilege Delegation Architecture](#4-multi-user-security--privilege-delegation-architecture)
- [5. Deep-Dive into Core Functional Modules (Requirements 1–10)](#5-deep-dive-into-core-functional-modules-requirements-110)
  - [5.1 User Management & Database-Level DDL Trigger (Req 1)](#51-user-management--database-level-ddl-trigger-req-1)
  - [5.2 Overdue Notification Engine (Req 2)](#52-overdue-notification-engine-req-2)
  - [5.3 Dynamic Late Fee Calculation & Upsert Logic (Req 3)](#53-dynamic-late-fee-calculation--upsert-logic-req-3)
  - [5.4 Multi-Rule Borrowing Validation Trigger (Req 4)](#54-multi-rule-borrowing-validation-trigger-req-4)
  - [5.5 Dual-Trigger Mutation Audit Trail (Req 5)](#55-dual-trigger-mutation-audit-trail-req-5)
  - [5.6 Explicit Cursor Borrowing History Report (Req 6)](#56-explicit-cursor-borrowing-history-report-req-6)
  - [5.7 Atomic Multi-Book Safe Return Transaction (Req 7)](#57-atomic-multi-book-safe-return-transaction-req-7)
  - [5.8 Derived-State Books Availability Report (Req 8)](#58-derived-state-books-availability-report-req-8)
  - [5.9 Automated Student Suspension & Reactivation (Req 9)](#59-automated-student-suspension--reactivation-req-9)
  - [5.10 Data Integrity & Active Loans Reporting (Req 10)](#510-data-integrity--active-loans-reporting-req-10)
- [6. Concurrency Control & Lock Contention Diagnostics (Bonus 11 & 12)](#6-concurrency-control--lock-contention-diagnostics-bonus-11--12)
- [7. Custom Exception Catalog & Troubleshooting Guide](#7-custom-exception-catalog--troubleshooting-guide)
- [8. Sample Execution Outputs (`DBMS_OUTPUT` & Diagnostic Logs)](#8-sample-execution-outputs-dbms_output--diagnostic-logs)
- [9. End-to-End Verification & Edge-Case Test Matrix](#9-end-to-end-verification--edge-case-test-matrix)
- [10. Setup & Step-by-Step Execution Guide](#10-setup--step-by-step-execution-guide)
- [11. Team & Contributions](#11-team--contributions)

---

## 1. Project Overview & Engineering Philosophy

Modern library and inventory systems require strict transactional guarantees when multiple operators, automated batch jobs, and reporting queries operate simultaneously on shared tables. Thin-database designs that place validation logic solely in client applications suffer from partial batch failures, unlogged deletions, stale availability flags, and privilege leakage.

This system solves those challenges directly at the database layer through five core engineering principles:
1. **Modular Development, Unified Delivery:** Engineered cleanly across **6 phase-isolated development modules** (`01_dev_modules/`), validated against a dedicated **edge-case test suite** (`02_testing_and_proofs/`), and consolidated into a **single self-contained production SQL script** (`03_submission/Task1_Library_Management_System.sql`) for deployment and grading.
2. **Single-Schema Governance with Cross-User Delegation:** All 8 tables, 6 triggers, 2 stored functions, and 2 stored procedures live inside a single unified schema (`MANAGER`) inside Pluggable Database `XEPDB1`, while external users (`USER1` and `USER2`) receive tightly scoped `GRANT` privileges to execute DDL and DML operations across schemas.
3. **Zero-Bypass DML Gatekeeping:** Every `INSERT` into `BorrowingRecords` is intercepted by a `BEFORE INSERT` trigger (`trg_validate_borrowing`) that enforces account status, book availability, overdue history, and the 3-book active borrowing cap before any row is written.
4. **Immutable Before/After Auditing:** Dedicated `BEFORE UPDATE` and `BEFORE DELETE` triggers on `BorrowingRecords` serialize row states into `AuditTrail`, explicitly recording `new_data = NULL` upon deletions.
5. **All-or-Nothing Transactional Integrity (ACID):** Multi-book returns execute inside an atomic PL/SQL block using collections (`Nested Tables`), guaranteeing that any ownership or status error rolls back both the primary `UPDATE` and all cascading trigger side-effects across `Books` and `AuditTrail`.

---

## 2. Project Directory & Module Architecture

The repository is structured into **three purpose-built architectural directories** that separate modular engineering, automated edge-case testing, and final single-file submission:

### 2.1 Repository Folder Tree

```text
oracle-plsql-library-system/
│
├── 01_dev_modules/                                  # [LAYER 1] Modular Development Architecture (6 Phase Scripts)
│   ├── 01_users_and_ddl_trigger.sql                 # Phase 1: Container setup, Users, ADMIN OPTION grants & DDL Trigger
│   ├── 02_tables_and_seed_data.sql                  # Phase 2: Cross-schema tables, constraints, Bonus grants & seed data
│   ├── 03_dml_triggers.sql                          # Phase 3: Borrowing validation, availability sync & AuditTrail triggers
│   ├── 04_functions_and_procedures.sql              # Phase 4: Late-fee function, active-loan counter, alerts & suspension
│   ├── 05_cursors_and_transactions.sql              # Phase 5: Explicit cursor history report, atomic return & availability
│   └── 06_bonus_sessions_locks.sql                  # Phase 6: Multi-session EXCLUSIVE lock & V$SESSION lock diagnostics
│
├── 02_testing_and_proofs/                           # [LAYER 2] Verification & Edge-Case Testing Suite (1 Test File)
│   └── test_all_scenarios.sql                       # Non-destructive edge-case tests with self-cleaning ROLLBACKs
│
├── 03_submission/                                   # [LAYER 3] Final Unified Production Deliverable (1 Master File)
│   └── Task1_Library_Management_System.sql          # Complete self-contained script consolidating Phases 1–6
│
└── README.md                                        # Comprehensive architectural & technical documentation
