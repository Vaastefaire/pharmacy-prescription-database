# Pharmacy Prescription Database

MSDS 5315, Databases and Data Management · University of St. Thomas · Fall 2026
Author: Bryan Serrano

## Project Overview

A retail pharmacy needs to know, for any patient, what was prescribed, by whom, and what was actually dispensed. In practice this information is spread across prescriptions, refill records, and insurance details, which makes it hard to answer questions like:

- Which prescriptions were written but never filled (prescription abandonment)?
- How many of the refills a prescriber authorized were actually used?
- How many days typically pass between refills of the same medication?
- Is any patient receiving more refills than were authorized?

This project models a single-location pharmacy as a relational database in DuckDB. It tracks patients and their insurance, prescribers and their departments, prescriptions and the medications on them, and every fill or refill dispensed by pharmacy staff. All data is synthetic. No real patient information is used.

## Database Description

The database has **9 tables**, **1 view**, and **8 relationships**. The full diagram is `documentation/final_erd.pdf` and every column is described in `documentation/data_dictionary.xlsx`.

| Table | Rows | What it represents |
|---|---|---|
| patients | 100 | People receiving prescriptions |
| insurance_plans | 8 | Insurance plans that can cover a patient |
| prescribers | 15 | Licensed clinicians who write prescriptions |
| departments | 6 | Clinical departments prescribers belong to |
| prescriptions | 240 | One prescription order (patient, prescriber, dates, status) |
| medications | 30 | Drug catalog (name, class, strength, form) |
| prescription_items | 394 | Junction table: which medications are on each prescription |
| pharmacy_staff | 8 | Employees who dispense fills |
| dispensing_records | 799 | Each fill or refill event |

**Key relationships:**

- A patient has many prescriptions. A prescriber writes many prescriptions.
- A prescription lists one or more medications through `prescription_items` (composite primary key `prescription_id` + `medication_id`).
- Each fill in `dispensing_records` points to one prescription line through a **composite foreign key** (`prescription_id`, `medication_id`), so a fill can only reference a medication that is actually on that prescription.
- The view `DispensingDetails` joins seven tables into one row per fill and is used by the analysis queries.

## Software Requirements

- **DuckDB** 1.x (the database engine): https://duckdb.org
- **DBeaver** Community Edition, or any SQL client that supports DuckDB, to open the database and run scripts
- Optional: the DuckDB command-line tool, to rebuild the database from a terminal

## Project Organization

```
Pharmacy_Database_Final/
├── README.md                                  This file
├── database/
│   └── imaginary_pharmacy_project.duckdb      Working database (tables, view, indexes)
├── data/                                      Synthetic source data, one CSV per table (9 files)
├── sql/                                       SQL scripts, numbered in execution order
│   ├── 01_create_tables.sql
│   ├── 02_load_data.sql
│   ├── 03_queries_subqueries_ctes_view.sql
│   ├── 04_queries_window_functions.sql
│   ├── 05_normalization_review.sql
│   └── 06_data_quality_validation.sql
├── documentation/
│   ├── project_overview.pdf                   Problem, users, purpose, core questions, scope
│   ├── final_erd.pdf                          Entity-relationship diagram (v33)
│   ├── data_dictionary.xlsx                   Tables, columns, types, keys, allowed values
│   ├── normalization_review.pdf               1NF/2NF/3NF review (Milestone 10)
│   └── data_quality_validation_report.pdf     Validation checks and results (Milestone 11)
└── presentation/
    └── final_presentation.pdf                 Final presentation slides
```

## Setup Instructions

**Option A: Open the existing database.** In DBeaver, choose *Database > New Database Connection > DuckDB* and select `database/imaginary_pharmacy_project.duckdb`. It already contains all 9 populated tables, the `DispensingDetails` view, and the UNIQUE indexes.

**Option B: Recreate the database from scratch.**

1. In DBeaver, create a new DuckDB connection pointing to a new, empty file (for example `pharmacy.duckdb`).
2. Open `sql/01_create_tables.sql` and run it (Option+X on Mac, Alt+X on Windows). It creates all 9 tables, keys, and UNIQUE rules.
3. Open `sql/02_load_data.sql`. Change the path on the `SET file_search_path` line to the full path of this `Pharmacy_Database_Final` folder, then run it. The final query should show the row counts listed in the table above.
4. Run scripts `03` through `06` in order.

From a terminal, the same build is:

```
cd Pharmacy_Database_Final
duckdb pharmacy.duckdb < sql/01_create_tables.sql
duckdb pharmacy.duckdb < sql/02_load_data.sql
```

(Set the path in `02_load_data.sql` first.)

## SQL Scripts

Run in numerical order. Scripts 01 and 02 build the database. Scripts 03 to 06 are read-only, except that 03 creates the `DispensingDetails` view (which 04 needs) and 05 creates a backup schema and the UNIQUE indexes (safe to re-run).

| Script | Purpose | Course concepts |
|---|---|---|
| `01_create_tables.sql` | Create tables, primary keys, foreign keys, UNIQUE rules | DDL, keys, constraints |
| `02_load_data.sql` | Load the 9 CSV files and check row counts | Data loading |
| `03_queries_subqueries_ctes_view.sql` | Prescriptions never filled, refill utilization by medication, the `DispensingDetails` view | Joins, subqueries, CTEs, views, aggregation |
| `04_queries_window_functions.sql` | Rank medications within each class, days between refills | DENSE_RANK, LAG, PARTITION BY |
| `05_normalization_review.sql` | 1NF/2NF/3NF evidence, UNIQUE rules, verification | Normalization, integrity |
| `06_data_quality_validation.sql` | Completeness, duplicates, foreign key checks, business rules R001 to R006 | Data quality and validation |


**Required SQL techniques and where they are demonstrated:**

| Technique | Script and query |
|---|---|
| Basic retrieval (WHERE + ORDER BY) | `03`, Part 3c: partial fills, most recent first |
| Aggregation (GROUP BY) | `03`, Part 3d: dispensing activity by insurance plan type |
| Join of three or more tables | `03`, Part 1b: never-filled prescriptions (prescriptions, patients, prescribers), and the `DispensingDetails` view (7 tables) |
| Subquery | `03`, Part 1b: `NOT IN` subquery on dispensing_records |
| CTE | `03`, Part 2: `RefillsAllowed` and `RefillsDispensed` |
| View | `03`, Part 3a: `CREATE VIEW DispensingDetails`, used in 3c, 3d, and script 04 |
| Window function | `04`: `DENSE_RANK() OVER` and `LAG() OVER` |

## Data Sources, Assumptions, and Limitations

**Data source.** All data is synthetic and was created for this project. It was generated with Claude (an AI assistant by Anthropic) as one CSV file per table, following the ERD so that every foreign key points to a valid parent row, and then loaded into DuckDB through DBeaver in Milestone 7. Names, phone numbers (`713-555-####`), license numbers, and email addresses (`example-health.org`) are fictional. Two insurance plans are labeled "(Synthetic)" to make clear they are not real plans.

**Transformations.** Data was loaded as-is from CSV. In Milestone 10, UNIQUE rules were added for department names, prescriber license numbers, and medication name + strength + form. No rows were changed.

**Assumptions.**

- The pharmacy has one location, so there is no location table.
- `refill_num` 0 is the original fill. Refills are numbered 1 and up.
- A prescription can list several medications, each with its own dosage and refills allowed.
- A patient can have no insurance plan (NULL `insurance_id`), for example self-pay patients.
- Prescriptions are valid for 90, 180, or 365 days from `start_date`.
- `specialty` describes the prescriber's credential, not the department.

**Known limitations.**

- No CHECK constraints are enforced. Rules such as `quantity > 0` and valid status values are checked by queries (script 06), not blocked at entry.
- A NULL `insurance_id` cannot distinguish an uninsured patient from missing data.
- Pending and Cancelled fills still carry a `date_filled`, so that column's meaning is ambiguous for fills that were not dispensed.
- The data covers January to October 2026 only and is far cleaner than real pharmacy data, so validation checks found no violations.
- Prescriber specialty currently matches department one to one in the sample data. This is a coincidence of the data, not a rule.

**Data quality rules** (script `06_data_quality_validation.sql`). All returned 0 findings on the final data.

| Rule | Check |
|---|---|
| R001 | A fill cannot be dated before the prescription was written |
| R002 | A Completed or Partial fill must fall between start_date and expiration_date |
| R003 | refill_num cannot exceed refills_allowed |
| R004 | A Cancelled prescription cannot have a Completed or Partial fill |
| R005 | A dispensed quantity must be greater than 0 |
| R006 | A prescription cannot be written before the patient's birth date |

The script also checks completeness (13 patients have no insurance plan), duplicate patients and fills (none), and every foreign key relationship (no invalid references).

## Verification

The database was rebuilt from an empty file using scripts 01 and 02, and scripts 03 to 06 were then run in order. All scripts ran without errors, and the results matched the original database: 799 fills, 6 never-filled prescriptions, 72 partial fills, average refill gaps of 29.0 to 30.4 days, and 0 findings for all six validation rules.

## Supporting Documentation

- `documentation/project_overview.pdf`: healthcare problem, intended users, purpose, core questions, scope, and assumptions
- `documentation/final_erd.pdf`: final entity-relationship diagram, with keys, UNIQUE rules, and cardinality
- `documentation/data_dictionary.xlsx`: every table and column, with types, keys, constraints, allowed values, relationships, and validation rules
- `documentation/normalization_review.pdf`: 1NF, 2NF, and 3NF review and the UNIQUE rules added
- `documentation/data_quality_validation_report.pdf`: validation checks, results, and remaining limitations
- `presentation/final_presentation.pdf`: final presentation slides
