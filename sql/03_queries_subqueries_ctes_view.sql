-- =====================================================
-- Project Milestone 8: Advanced SQL Query Development
-- Database: imaginary_pharmacy_project (DuckDB)
-- Bryan Serrano, MSDS 5315
-- =====================================================


-- =====================================================
-- PART 1: Subquery
-- Question: Which prescriptions were written but never
-- filled? (prescription abandonment)
-- =====================================================

-- 1a. Inner query on its own: prescriptions with a fill
SELECT DISTINCT prescription_id
FROM main.dispensing_records
WHERE prescription_id IS NOT NULL
ORDER BY prescription_id;

-- 1b. Full query: prescriptions not in the filled list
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
    -- Every prescription with at least one dispensing record
    SELECT prescription_id
    FROM main.dispensing_records
    WHERE prescription_id IS NOT NULL
)
ORDER BY p.date_prescribed;


-- =====================================================
-- PART 2: Multi-step query with CTEs
-- Question: For each medication, what share of the
-- refills prescribers allowed were actually dispensed?
-- =====================================================

WITH RefillsAllowed AS (
    -- Step 1: total refills authorized per medication
    SELECT
        medication_id,
        COUNT(*) AS prescription_lines,
        SUM(refills_allowed) AS refills_allowed
    FROM main.prescription_items
    GROUP BY medication_id
),
RefillsDispensed AS (
    -- Step 2: refills actually dispensed per medication
    -- refill_num 0 = original fill, so refills are 1 and up
    -- Completed and Partial count, Cancelled and Pending do not
    SELECT
        medication_id,
        COUNT(*) AS refills_dispensed
    FROM main.dispensing_records
    WHERE refill_num > 0
      AND fill_status IN ('Completed', 'Partial')
    GROUP BY medication_id
)
-- Step 3: combine the two steps and calculate the rate
SELECT
    m.medication_id,
    m.name AS medication_name,
    m.type AS medication_type,
    ra.prescription_lines,
    ra.refills_allowed,
    COALESCE(rd.refills_dispensed, 0) AS refills_dispensed,
    ROUND(
        100.0 * COALESCE(rd.refills_dispensed, 0) / ra.refills_allowed,
        1
    ) AS refill_utilization_pct
FROM RefillsAllowed AS ra
INNER JOIN main.medications AS m
    ON ra.medication_id = m.medication_id
LEFT JOIN RefillsDispensed AS rd
    ON ra.medication_id = rd.medication_id
WHERE ra.refills_allowed > 0
ORDER BY refill_utilization_pct DESC;


-- =====================================================
-- PART 3: Reusable view
-- Purpose: one row per dispensing event with its patient,
-- insurance, medication, prescriber, and staff details
-- =====================================================

-- 3a. Create the view
CREATE OR REPLACE VIEW main.DispensingDetails AS
SELECT
    d.dispensing_id,
    d.date_filled,
    d.fill_status,
    d.refill_num,
    d.quantity,
    p.prescription_id,
    p.date_prescribed,
    p.status AS prescription_status,
    pt.patient_id,
    pt.first_name AS patient_first_name,
    pt.last_name AS patient_last_name,
    ip.insurance_id,
    ip.provider_name AS insurance_provider,
    ip.plan_type,
    m.medication_id,
    m.name AS medication_name,
    m.type AS medication_type,
    m.strength,
    m.form,
    pr.prescriber_id,
    pr.first_name AS prescriber_first_name,
    pr.last_name AS prescriber_last_name,
    pr.specialty AS prescriber_specialty,
    s.staff_id,
    s.first_name AS staff_first_name,
    s.last_name AS staff_last_name,
    s.role AS staff_role
FROM main.dispensing_records AS d
INNER JOIN main.prescriptions AS p
    ON d.prescription_id = p.prescription_id
INNER JOIN main.patients AS pt
    ON p.patient_id = pt.patient_id
LEFT JOIN main.insurance_plans AS ip
    ON pt.insurance_id = ip.insurance_id
INNER JOIN main.medications AS m
    ON d.medication_id = m.medication_id
INNER JOIN main.prescribers AS pr
    ON p.prescriber_id = pr.prescriber_id
LEFT JOIN main.pharmacy_staff AS s
    ON d.staff_id = s.staff_id;

-- 3b. Check: view row count should equal dispensing_records
SELECT
    (SELECT COUNT(*) FROM main.DispensingDetails) AS view_rows,
    (SELECT COUNT(*) FROM main.dispensing_records) AS table_rows;

-- 3c. Filtered query: partial fills, most recent first
SELECT
    date_filled,
    patient_first_name,
    patient_last_name,
    medication_name,
    quantity,
    plan_type,
    staff_first_name,
    staff_last_name
FROM main.DispensingDetails
WHERE fill_status = 'Partial'
ORDER BY date_filled DESC;

-- 3d. Aggregation: dispensing activity by insurance plan type
SELECT
    COALESCE(plan_type, 'No plan on file') AS plan_type,
    COUNT(*) AS fills,
    COUNT(DISTINCT patient_id) AS patients,
    SUM(quantity) AS total_quantity,
    ROUND(AVG(quantity), 1) AS avg_quantity
FROM main.DispensingDetails
WHERE fill_status IN ('Completed', 'Partial')
GROUP BY COALESCE(plan_type, 'No plan on file')
ORDER BY fills DESC;

-- 3e. Confirm the view is saved in the database
SELECT
    table_schema,
    table_name,
    table_type
FROM information_schema.tables
WHERE table_name = 'DispensingDetails';

-- Do NOT drop this view. It stays for future project work.
