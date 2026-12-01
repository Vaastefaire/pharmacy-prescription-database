-- =====================================================
-- Project Milestone 9: Advanced SQL Applications
-- Window Functions
-- Database: imaginary_pharmacy_project (DuckDB)
-- Bryan Serrano, MSDS 5315
-- Both queries reuse the DispensingDetails view
-- created in Milestone 8.
-- =====================================================


-- =====================================================
-- QUERY 1: Ranking
-- Question: Within each medication type, which
-- medications are dispensed most often?
-- =====================================================

WITH MedicationFills AS (
    -- Step 1: dispensed fills per medication
    -- Completed and Partial count, Cancelled and Pending do not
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
-- Step 2: rank medications within each type
-- DENSE_RANK keeps equal fill counts tied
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


-- =====================================================
-- QUERY 2: Comparison with LAG
-- Question: How many days typically pass between
-- refills of the same medication for the same patient?
-- =====================================================

-- 2a. Step 1 on its own: each fill with the previous fill
-- of the same prescription line (prescription + medication)
SELECT
    patient_id,
    medication_name,
    dispensing_id,
    date_filled,
    refill_num,
    LAG(date_filled) OVER (
        PARTITION BY prescription_id, medication_id
        ORDER BY date_filled, dispensing_id
    ) AS previous_fill_date
FROM main.DispensingDetails
WHERE fill_status IN ('Completed', 'Partial')
ORDER BY patient_id, medication_name, date_filled, dispensing_id;

-- 2b. Full query: refill intervals summarized by medication
WITH FillHistory AS (
    -- Step 1: attach the previous fill of the same medication
    SELECT
        patient_id,
        medication_id,
        medication_name,
        dispensing_id,
        date_filled,
        LAG(date_filled) OVER (
            PARTITION BY prescription_id, medication_id
            ORDER BY date_filled, dispensing_id
        ) AS previous_fill_date
    FROM main.DispensingDetails
    WHERE fill_status IN ('Completed', 'Partial')
),
RefillIntervals AS (
    -- Step 2: days between consecutive fills
    -- the first fill has no previous date, so it is excluded
    SELECT
        patient_id,
        medication_name,
        DATE_DIFF('day', previous_fill_date, date_filled) AS days_between_fills
    FROM FillHistory
    WHERE previous_fill_date IS NOT NULL
)
-- Step 3: summarize the intervals for each medication
SELECT
    medication_name,
    COUNT(*) AS refill_intervals,
    COUNT(DISTINCT patient_id) AS patients,
    ROUND(AVG(days_between_fills), 1) AS avg_days_between_fills,
    MIN(days_between_fills) AS shortest_gap,
    MAX(days_between_fills) AS longest_gap
FROM RefillIntervals
GROUP BY medication_name
ORDER BY avg_days_between_fills DESC;
