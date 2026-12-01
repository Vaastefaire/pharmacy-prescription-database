-- =====================================================
-- Project Milestone 11: Data Quality, Integrity & Validation
-- Database: imaginary_pharmacy_project (DuckDB)
-- Bryan Serrano, MSDS 5315
--
-- Every query is read-only. Nothing in the database is
-- changed. Run top to bottom with Option+X.
-- =====================================================


-- =====================================================
-- STEP 0: Profile the status values used by the rules
-- =====================================================

-- P0. Status values and how often they occur
SELECT 'dispensing_records.fill_status' AS field, fill_status AS value, COUNT(*) AS row_count
FROM main.dispensing_records
GROUP BY fill_status
UNION ALL
SELECT 'prescriptions.status', status, COUNT(*)
FROM main.prescriptions
GROUP BY status
ORDER BY field, row_count DESC;


-- =====================================================
-- PART 1: Data Quality Assessment
-- =====================================================

-- Q2. Completeness of important fields
-- NULLIF protects against division by zero on an empty table.
SELECT 'dispensing_records' AS table_name, 'date_filled' AS field,
       COUNT(*) AS total_records,
       COUNT(*) FILTER (WHERE date_filled IS NULL) AS missing_values,
       ROUND(100.0 * COUNT(*) FILTER (WHERE date_filled IS NULL) / NULLIF(COUNT(*), 0), 2) AS pct_missing
FROM main.dispensing_records
UNION ALL
SELECT 'dispensing_records', 'quantity',
       COUNT(*), COUNT(*) FILTER (WHERE quantity IS NULL),
       ROUND(100.0 * COUNT(*) FILTER (WHERE quantity IS NULL) / NULLIF(COUNT(*), 0), 2)
FROM main.dispensing_records
UNION ALL
SELECT 'dispensing_records', 'staff_id',
       COUNT(*), COUNT(*) FILTER (WHERE staff_id IS NULL),
       ROUND(100.0 * COUNT(*) FILTER (WHERE staff_id IS NULL) / NULLIF(COUNT(*), 0), 2)
FROM main.dispensing_records
UNION ALL
SELECT 'prescriptions', 'date_prescribed',
       COUNT(*), COUNT(*) FILTER (WHERE date_prescribed IS NULL),
       ROUND(100.0 * COUNT(*) FILTER (WHERE date_prescribed IS NULL) / NULLIF(COUNT(*), 0), 2)
FROM main.prescriptions
UNION ALL
SELECT 'prescriptions', 'expiration_date',
       COUNT(*), COUNT(*) FILTER (WHERE expiration_date IS NULL),
       ROUND(100.0 * COUNT(*) FILTER (WHERE expiration_date IS NULL) / NULLIF(COUNT(*), 0), 2)
FROM main.prescriptions
UNION ALL
SELECT 'patients', 'birth_date',
       COUNT(*), COUNT(*) FILTER (WHERE birth_date IS NULL),
       ROUND(100.0 * COUNT(*) FILTER (WHERE birth_date IS NULL) / NULLIF(COUNT(*), 0), 2)
FROM main.patients
UNION ALL
SELECT 'patients', 'insurance_id',
       COUNT(*), COUNT(*) FILTER (WHERE insurance_id IS NULL),
       ROUND(100.0 * COUNT(*) FILTER (WHERE insurance_id IS NULL) / NULLIF(COUNT(*), 0), 2)
FROM main.patients;

-- Q2b. Missing date_filled broken down by fill_status
-- (a Pending or Cancelled fill may have no date on purpose)
SELECT
    fill_status,
    COUNT(*) AS fills,
    COUNT(*) FILTER (WHERE date_filled IS NULL) AS missing_date_filled
FROM main.dispensing_records
GROUP BY fill_status
ORDER BY fill_status;


-- Q3a. Possible duplicate patients
-- Same first name, last name, and birth date under different IDs
SELECT
    first_name,
    last_name,
    birth_date,
    COUNT(*) AS patient_records,
    STRING_AGG(CAST(patient_id AS VARCHAR), ', ') AS patient_ids
FROM main.patients
GROUP BY first_name, last_name, birth_date
HAVING COUNT(*) > 1
ORDER BY last_name, first_name;

-- Q3b. Possible duplicate fills
-- Same prescription line, same date, same refill number
SELECT
    prescription_id,
    medication_id,
    date_filled,
    refill_num,
    COUNT(*) AS fill_records,
    STRING_AGG(CAST(dispensing_id AS VARCHAR), ', ') AS dispensing_ids,
    STRING_AGG(fill_status, ', ') AS statuses
FROM main.dispensing_records
GROUP BY prescription_id, medication_id, date_filled, refill_num
HAVING COUNT(*) > 1
ORDER BY prescription_id, medication_id;


-- =====================================================
-- PART 2: Data Integrity
-- =====================================================

-- Q4. Relationship status for four foreign keys
-- Missing = no ID recorded, Invalid = ID with no parent row
WITH RelationshipChecks AS (
    -- prescriptions.patient_id -> patients
    SELECT 'prescriptions -> patients' AS relationship,
           CASE WHEN p.patient_id IS NULL THEN 'Missing'
                WHEN pt.patient_id IS NULL THEN 'Invalid'
                ELSE 'Valid' END AS status
    FROM main.prescriptions AS p
    LEFT JOIN main.patients AS pt ON p.patient_id = pt.patient_id
    UNION ALL
    -- prescriptions.prescriber_id -> prescribers
    SELECT 'prescriptions -> prescribers',
           CASE WHEN p.prescriber_id IS NULL THEN 'Missing'
                WHEN pr.prescriber_id IS NULL THEN 'Invalid'
                ELSE 'Valid' END
    FROM main.prescriptions AS p
    LEFT JOIN main.prescribers AS pr ON p.prescriber_id = pr.prescriber_id
    UNION ALL
    -- dispensing_records (prescription_id, medication_id) -> prescription_items
    SELECT 'dispensing_records -> prescription_items',
           CASE WHEN d.prescription_id IS NULL OR d.medication_id IS NULL THEN 'Missing'
                WHEN pi.prescription_id IS NULL THEN 'Invalid'
                ELSE 'Valid' END
    FROM main.dispensing_records AS d
    LEFT JOIN main.prescription_items AS pi
        ON d.prescription_id = pi.prescription_id
       AND d.medication_id = pi.medication_id
    UNION ALL
    -- dispensing_records.staff_id -> pharmacy_staff
    SELECT 'dispensing_records -> pharmacy_staff',
           CASE WHEN d.staff_id IS NULL THEN 'Missing'
                WHEN s.staff_id IS NULL THEN 'Invalid'
                ELSE 'Valid' END
    FROM main.dispensing_records AS d
    LEFT JOIN main.pharmacy_staff AS s ON d.staff_id = s.staff_id
    UNION ALL
    -- patients.insurance_id -> insurance_plans
    SELECT 'patients -> insurance_plans',
           CASE WHEN pt.insurance_id IS NULL THEN 'Missing'
                WHEN ip.insurance_id IS NULL THEN 'Invalid'
                ELSE 'Valid' END
    FROM main.patients AS pt
    LEFT JOIN main.insurance_plans AS ip ON pt.insurance_id = ip.insurance_id
)
SELECT
    relationship,
    COUNT(*) AS total_records,
    COUNT(*) FILTER (WHERE status = 'Valid') AS valid,
    COUNT(*) FILTER (WHERE status = 'Missing') AS missing,
    COUNT(*) FILTER (WHERE status = 'Invalid') AS invalid
FROM RelationshipChecks
GROUP BY relationship
ORDER BY relationship;


-- Q5a. Constraints implemented in the database
SELECT
    table_name,
    constraint_type,
    constraint_column_names
FROM duckdb_constraints()
WHERE schema_name = 'main'
ORDER BY table_name, constraint_type;

-- Q5b. Unique indexes added in Milestone 10
SELECT table_name, index_name, is_unique
FROM duckdb_indexes()
WHERE schema_name = 'main'
ORDER BY table_name;

-- Q5c. Columns that currently allow NULL
SELECT
    table_name,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'main'
  AND table_name IN ('patients', 'prescriptions', 'prescription_items',
                     'dispensing_records', 'medications', 'prescribers',
                     'pharmacy_staff', 'insurance_plans', 'departments')
ORDER BY table_name, ordinal_position;


-- =====================================================
-- PART 3: Business Rules
-- =====================================================

-- Q7. One query per rule: record ID, rule ID, values, issue

-- R001 (temporal): a fill cannot happen before the prescription was written
SELECT
    d.dispensing_id AS record_id,
    'R001' AS rule_id,
    p.date_prescribed,
    d.date_filled,
    'Fill dated before the prescription was written' AS issue
FROM main.dispensing_records AS d
INNER JOIN main.prescriptions AS p
    ON d.prescription_id = p.prescription_id
WHERE d.date_filled < p.date_prescribed
ORDER BY d.dispensing_id;

-- R002 (temporal): a completed or partial fill should happen
-- between the prescription start date and expiration date
SELECT
    d.dispensing_id AS record_id,
    'R002' AS rule_id,
    p.start_date,
    p.expiration_date,
    d.date_filled,
    d.fill_status,
    'Fill outside the prescription valid period' AS issue
FROM main.dispensing_records AS d
INNER JOIN main.prescriptions AS p
    ON d.prescription_id = p.prescription_id
WHERE d.fill_status IN ('Completed', 'Partial')
  AND (d.date_filled < p.start_date OR d.date_filled > p.expiration_date)
ORDER BY d.dispensing_id;

-- R003 (logical): a refill number cannot exceed the refills allowed
-- refill_num 0 = original fill, so refill_num 3 needs refills_allowed >= 3
SELECT
    d.dispensing_id AS record_id,
    'R003' AS rule_id,
    d.refill_num,
    pi.refills_allowed,
    d.fill_status,
    'Refill number exceeds refills allowed' AS issue
FROM main.dispensing_records AS d
INNER JOIN main.prescription_items AS pi
    ON d.prescription_id = pi.prescription_id
   AND d.medication_id = pi.medication_id
WHERE d.fill_status IN ('Completed', 'Partial')
  AND d.refill_num > pi.refills_allowed
ORDER BY d.dispensing_id;

-- R004 (logical): a cancelled prescription should not have a completed fill
SELECT
    d.dispensing_id AS record_id,
    'R004' AS rule_id,
    p.prescription_id,
    p.status AS prescription_status,
    d.fill_status,
    d.date_filled,
    'Completed or partial fill on a cancelled prescription' AS issue
FROM main.dispensing_records AS d
INNER JOIN main.prescriptions AS p
    ON d.prescription_id = p.prescription_id
WHERE p.status = 'Cancelled'
  AND d.fill_status IN ('Completed', 'Partial')
ORDER BY d.dispensing_id;

-- R005 (range): quantity dispensed must be greater than zero
SELECT
    d.dispensing_id AS record_id,
    'R005' AS rule_id,
    d.quantity,
    d.fill_status,
    'Quantity missing or not greater than zero' AS issue
FROM main.dispensing_records AS d
WHERE d.fill_status IN ('Completed', 'Partial')
  AND (d.quantity IS NULL OR d.quantity <= 0)
ORDER BY d.dispensing_id;

-- R006 (temporal): a prescription cannot be written before the patient was born
SELECT
    p.prescription_id AS record_id,
    'R006' AS rule_id,
    pt.birth_date,
    p.date_prescribed,
    'Prescription dated before patient birth date' AS issue
FROM main.prescriptions AS p
INNER JOIN main.patients AS pt
    ON p.patient_id = pt.patient_id
WHERE p.date_prescribed < pt.birth_date
ORDER BY p.prescription_id;


-- =====================================================
-- PART 4: Validation Results
-- =====================================================

-- Q8. Summary of every rule, including rules with zero findings
WITH Rules AS (
    SELECT * FROM (VALUES
        ('R001', 'Fill before prescription written'),
        ('R002', 'Fill outside prescription valid period'),
        ('R003', 'Refill number exceeds refills allowed'),
        ('R004', 'Completed fill on cancelled prescription'),
        ('R005', 'Quantity missing or not greater than zero'),
        ('R006', 'Prescription before patient birth')
    ) AS r(rule_id, rule_description)
),
Findings AS (
    SELECT d.dispensing_id AS record_id, 'R001' AS rule_id
    FROM main.dispensing_records AS d
    JOIN main.prescriptions AS p ON d.prescription_id = p.prescription_id
    WHERE d.date_filled < p.date_prescribed
    UNION ALL
    SELECT d.dispensing_id, 'R002'
    FROM main.dispensing_records AS d
    JOIN main.prescriptions AS p ON d.prescription_id = p.prescription_id
    WHERE d.fill_status IN ('Completed', 'Partial')
      AND (d.date_filled < p.start_date OR d.date_filled > p.expiration_date)
    UNION ALL
    SELECT d.dispensing_id, 'R003'
    FROM main.dispensing_records AS d
    JOIN main.prescription_items AS pi
        ON d.prescription_id = pi.prescription_id
       AND d.medication_id = pi.medication_id
    WHERE d.fill_status IN ('Completed', 'Partial')
      AND d.refill_num > pi.refills_allowed
    UNION ALL
    SELECT d.dispensing_id, 'R004'
    FROM main.dispensing_records AS d
    JOIN main.prescriptions AS p ON d.prescription_id = p.prescription_id
    WHERE p.status = 'Cancelled'
      AND d.fill_status IN ('Completed', 'Partial')
    UNION ALL
    SELECT d.dispensing_id, 'R005'
    FROM main.dispensing_records AS d
    WHERE d.fill_status IN ('Completed', 'Partial')
      AND (d.quantity IS NULL OR d.quantity <= 0)
    UNION ALL
    SELECT p.prescription_id, 'R006'
    FROM main.prescriptions AS p
    JOIN main.patients AS pt ON p.patient_id = pt.patient_id
    WHERE p.date_prescribed < pt.birth_date
)
SELECT
    r.rule_id,
    r.rule_description,
    COUNT(f.record_id) AS finding_count,
    COUNT(DISTINCT f.record_id) AS affected_records,
    CASE WHEN COUNT(f.record_id) > 0 THEN 'Yes' ELSE 'No' END AS needs_investigation
FROM Rules AS r
LEFT JOIN Findings AS f
    ON r.rule_id = f.rule_id
GROUP BY r.rule_id, r.rule_description
ORDER BY r.rule_id;
