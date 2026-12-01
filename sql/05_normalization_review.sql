-- =====================================================
-- Project Milestone 10: Database Design & Normalization Review
-- Database: imaginary_pharmacy_project (DuckDB)
-- Bryan Serrano, MSDS 5315
--
-- Run top to bottom with Option+X. Every step is safe to
-- re-run. The DispensingDetails view is NOT touched.
-- =====================================================


-- =====================================================
-- STEP 0: Preserve the original work
-- Copy every table into a backup schema before any change
-- =====================================================

CREATE SCHEMA IF NOT EXISTS m10_backup;

CREATE OR REPLACE TABLE m10_backup.departments        AS SELECT * FROM main.departments;
CREATE OR REPLACE TABLE m10_backup.dispensing_records AS SELECT * FROM main.dispensing_records;
CREATE OR REPLACE TABLE m10_backup.insurance_plans    AS SELECT * FROM main.insurance_plans;
CREATE OR REPLACE TABLE m10_backup.medications        AS SELECT * FROM main.medications;
CREATE OR REPLACE TABLE m10_backup.patients           AS SELECT * FROM main.patients;
CREATE OR REPLACE TABLE m10_backup.pharmacy_staff     AS SELECT * FROM main.pharmacy_staff;
CREATE OR REPLACE TABLE m10_backup.prescribers        AS SELECT * FROM main.prescribers;
CREATE OR REPLACE TABLE m10_backup.prescription_items AS SELECT * FROM main.prescription_items;
CREATE OR REPLACE TABLE m10_backup.prescriptions      AS SELECT * FROM main.prescriptions;


-- =====================================================
-- STEP 1: Extra normalization evidence
-- =====================================================

-- E1 (3NF): Does a medication name repeat across rows?
-- If a name repeats, check whether type follows the name
-- (medication_id -> name -> type would be transitive)
SELECT
    name,
    COUNT(*) AS rows_with_name,
    COUNT(DISTINCT type) AS distinct_types,
    STRING_AGG(strength || ' ' || form, ', ') AS versions
FROM main.medications
GROUP BY name
ORDER BY rows_with_name DESC, name;

-- E2 (2NF): Do dosage and refills_allowed depend on the WHOLE
-- composite key (prescription_id + medication_id)?
-- If the same medication has different dosages on different
-- prescriptions, dosage is not determined by medication_id alone
SELECT
    m.name AS medication_name,
    COUNT(*) AS prescription_lines,
    COUNT(DISTINCT pi.dosage) AS distinct_dosages,
    COUNT(DISTINCT pi.refills_allowed) AS distinct_refills_allowed
FROM main.prescription_items AS pi
INNER JOIN main.medications AS m
    ON pi.medication_id = m.medication_id
GROUP BY m.name
ORDER BY prescription_lines DESC;

-- E3 (3NF): Is expiration_date derived from start_date?
-- One fixed gap would mean a calculated column
SELECT
    DATE_DIFF('day', start_date, expiration_date) AS days_valid,
    COUNT(*) AS prescriptions
FROM main.prescriptions
GROUP BY days_valid
ORDER BY prescriptions DESC;

-- E4 (candidate keys): natural keys that should be unique
-- 0 = currently unique, so a UNIQUE rule can be added safely
SELECT 'Duplicate department_name' AS check_name, COUNT(*) AS issues_found
FROM (SELECT department_name FROM main.departments
      GROUP BY department_name HAVING COUNT(*) > 1) AS x
UNION ALL
SELECT 'Duplicate prescriber license_number', COUNT(*)
FROM (SELECT license_number FROM main.prescribers
      GROUP BY license_number HAVING COUNT(*) > 1) AS x
UNION ALL
SELECT 'Duplicate medication name + strength + form', COUNT(*)
FROM (SELECT name, strength, form FROM main.medications
      GROUP BY name, strength, form HAVING COUNT(*) > 1) AS x;


-- =====================================================
-- STEP 2: Improvement
-- The surrogate IDs make each ROW unique, but nothing
-- stops the same real-world prescriber, department, or
-- medication from being entered twice under a new ID.
-- Enforce the natural candidate keys with UNIQUE indexes.
-- (DuckDB adds UNIQUE rules to existing tables this way.)
-- =====================================================

CREATE UNIQUE INDEX IF NOT EXISTS ux_departments_name
    ON main.departments (department_name);

CREATE UNIQUE INDEX IF NOT EXISTS ux_prescribers_license
    ON main.prescribers (license_number);

CREATE UNIQUE INDEX IF NOT EXISTS ux_medications_name_strength_form
    ON main.medications (name, strength, form);

-- Confirm the new rules exist
SELECT
    table_name,
    index_name,
    is_unique,
    sql
FROM duckdb_indexes()
WHERE schema_name = 'main'
ORDER BY table_name;


-- =====================================================
-- STEP 3: Verify the database still works
-- =====================================================

-- V1. Row counts: current tables vs. the backup (should match)
SELECT 'departments' AS table_name,
       (SELECT COUNT(*) FROM main.departments) AS current_rows,
       (SELECT COUNT(*) FROM m10_backup.departments) AS backup_rows
UNION ALL SELECT 'dispensing_records',
       (SELECT COUNT(*) FROM main.dispensing_records),
       (SELECT COUNT(*) FROM m10_backup.dispensing_records)
UNION ALL SELECT 'insurance_plans',
       (SELECT COUNT(*) FROM main.insurance_plans),
       (SELECT COUNT(*) FROM m10_backup.insurance_plans)
UNION ALL SELECT 'medications',
       (SELECT COUNT(*) FROM main.medications),
       (SELECT COUNT(*) FROM m10_backup.medications)
UNION ALL SELECT 'patients',
       (SELECT COUNT(*) FROM main.patients),
       (SELECT COUNT(*) FROM m10_backup.patients)
UNION ALL SELECT 'pharmacy_staff',
       (SELECT COUNT(*) FROM main.pharmacy_staff),
       (SELECT COUNT(*) FROM m10_backup.pharmacy_staff)
UNION ALL SELECT 'prescribers',
       (SELECT COUNT(*) FROM main.prescribers),
       (SELECT COUNT(*) FROM m10_backup.prescribers)
UNION ALL SELECT 'prescription_items',
       (SELECT COUNT(*) FROM main.prescription_items),
       (SELECT COUNT(*) FROM m10_backup.prescription_items)
UNION ALL SELECT 'prescriptions',
       (SELECT COUNT(*) FROM main.prescriptions),
       (SELECT COUNT(*) FROM m10_backup.prescriptions);

-- V2. Milestone 8 query (join): prescriptions never filled
SELECT
    p.prescription_id,
    p.date_prescribed,
    p.status,
    pt.patient_id,
    pt.first_name AS patient_first_name,
    pt.last_name AS patient_last_name,
    pr.first_name AS prescriber_first_name,
    pr.last_name AS prescriber_last_name,
    pr.specialty
FROM main.prescriptions AS p
INNER JOIN main.patients AS pt
    ON p.patient_id = pt.patient_id
INNER JOIN main.prescribers AS pr
    ON p.prescriber_id = pr.prescriber_id
WHERE p.prescription_id NOT IN (
    SELECT prescription_id
    FROM main.dispensing_records
    WHERE prescription_id IS NOT NULL
)
ORDER BY p.date_prescribed;

-- V3. Milestone 8 view still returns one row per fill
-- (no missing records and no duplicate associations)
SELECT
    (SELECT COUNT(*) FROM main.DispensingDetails) AS view_rows,
    (SELECT COUNT(*) FROM main.dispensing_records) AS table_rows,
    (SELECT COUNT(DISTINCT dispensing_id) FROM main.DispensingDetails) AS distinct_fills_in_view;

-- V4. Milestone 9 query: rank medications within each type
WITH MedicationFills AS (
    SELECT
        medication_type,
        medication_name,
        COUNT(*) AS fills,
        COUNT(DISTINCT patient_id) AS patients,
        SUM(quantity) AS total_quantity
    FROM main.DispensingDetails
    WHERE fill_status IN ('Completed', 'Partial')
    GROUP BY
        medication_type,
        medication_name
)
SELECT
    medication_type,
    medication_name,
    fills,
    patients,
    total_quantity,
    DENSE_RANK() OVER (
        PARTITION BY medication_type
        ORDER BY fills DESC
    ) AS rank_within_type
FROM MedicationFills
ORDER BY medication_type, rank_within_type, medication_name;

-- V5. Relationship checks after the change (0 = no problem)
SELECT 'Fills with no matching prescription line' AS check_name, COUNT(*) AS issues_found
FROM main.dispensing_records AS d
LEFT JOIN main.prescription_items AS pi
    ON d.prescription_id = pi.prescription_id
   AND d.medication_id = pi.medication_id
WHERE pi.prescription_id IS NULL
UNION ALL
SELECT 'Prescription lines with no medication match', COUNT(*)
FROM main.prescription_items AS pi
LEFT JOIN main.medications AS m
    ON pi.medication_id = m.medication_id
WHERE m.medication_id IS NULL
UNION ALL
SELECT 'Prescribers with no department match', COUNT(*)
FROM main.prescribers AS pr
LEFT JOIN main.departments AS d
    ON pr.department_id = d.department_id
WHERE pr.department_id IS NOT NULL
  AND d.department_id IS NULL
UNION ALL
SELECT 'Fills with no staff match', COUNT(*)
FROM main.dispensing_records AS d
LEFT JOIN main.pharmacy_staff AS s
    ON d.staff_id = s.staff_id
WHERE d.staff_id IS NOT NULL
  AND s.staff_id IS NULL;

-- DispensingDetails view is kept. Do NOT drop it.
