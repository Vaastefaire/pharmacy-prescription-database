-- =====================================================
-- 02_load_data.sql
-- Pharmacy Prescription Database
--
-- Purpose: load the synthetic data from the data/ folder
-- into the tables created by 01_create_tables.sql.
--
-- BEFORE RUNNING: change the path on the SET line below to
-- the full path of the pharmacy_project folder on your
-- computer. All CSV paths below are relative to that folder.
-- Tables are loaded parent-first so foreign keys are satisfied.
-- =====================================================

SET file_search_path = '/Users/YOUR_NAME/Desktop/pharmacy_project';

COPY insurance_plans    FROM 'data/insurance_plans.csv'    (FORMAT CSV, HEADER true);
COPY departments        FROM 'data/departments.csv'        (FORMAT CSV, HEADER true);
COPY medications        FROM 'data/medications.csv'        (FORMAT CSV, HEADER true);
COPY pharmacy_staff     FROM 'data/pharmacy_staff.csv'     (FORMAT CSV, HEADER true);
COPY patients           FROM 'data/patients.csv'           (FORMAT CSV, HEADER true);
COPY prescribers        FROM 'data/prescribers.csv'        (FORMAT CSV, HEADER true);
COPY prescriptions      FROM 'data/prescriptions.csv'      (FORMAT CSV, HEADER true);
COPY prescription_items FROM 'data/prescription_items.csv' (FORMAT CSV, HEADER true);
COPY dispensing_records FROM 'data/dispensing_records.csv' (FORMAT CSV, HEADER true);


-- Check: row counts should match the README
-- insurance_plans 8, departments 6, medications 30,
-- pharmacy_staff 8, patients 100, prescribers 15,
-- prescriptions 240, prescription_items 394,
-- dispensing_records 799
SELECT 'insurance_plans' AS table_name, COUNT(*) AS row_count FROM insurance_plans
UNION ALL SELECT 'departments', COUNT(*) FROM departments
UNION ALL SELECT 'medications', COUNT(*) FROM medications
UNION ALL SELECT 'pharmacy_staff', COUNT(*) FROM pharmacy_staff
UNION ALL SELECT 'patients', COUNT(*) FROM patients
UNION ALL SELECT 'prescribers', COUNT(*) FROM prescribers
UNION ALL SELECT 'prescriptions', COUNT(*) FROM prescriptions
UNION ALL SELECT 'prescription_items', COUNT(*) FROM prescription_items
UNION ALL SELECT 'dispensing_records', COUNT(*) FROM dispensing_records;
