-- =====================================================
-- 01_create_tables.sql
-- Pharmacy Prescription Database (MSDS 5315 semester project)
-- Bryan Serrano
--
-- Purpose: create all nine tables, their primary keys,
-- foreign keys, and UNIQUE rules in an empty DuckDB database.
-- Run this first. Tables are created parent-first so every
-- foreign key points to a table that already exists.
-- =====================================================


-- ---------- Parent (lookup) tables ----------

-- Insurance plans that can cover a patient
CREATE TABLE insurance_plans (
    insurance_id   INTEGER PRIMARY KEY,
    provider_name  VARCHAR,
    plan_type      VARCHAR
);

-- Clinical departments that prescribers belong to
CREATE TABLE departments (
    department_id    INTEGER PRIMARY KEY,
    department_name  VARCHAR,
    service_line     VARCHAR
);

-- Medication catalog (one row per drug, strength, and form)
CREATE TABLE medications (
    medication_id  INTEGER PRIMARY KEY,
    "name"         VARCHAR,
    "type"         VARCHAR,
    strength       VARCHAR,
    form           VARCHAR
);

-- Pharmacy employees who dispense fills
CREATE TABLE pharmacy_staff (
    staff_id    INTEGER PRIMARY KEY,
    first_name  VARCHAR,
    last_name   VARCHAR,
    "role"      VARCHAR
);


-- ---------- People ----------

-- Patients receiving prescriptions (insurance is optional)
CREATE TABLE patients (
    patient_id    INTEGER PRIMARY KEY,
    first_name    VARCHAR,
    last_name     VARCHAR,
    birth_date    DATE,
    phone_number  VARCHAR,
    gender        VARCHAR,
    insurance_id  INTEGER,
    FOREIGN KEY (insurance_id) REFERENCES insurance_plans (insurance_id)
);

-- Licensed clinicians who write prescriptions
CREATE TABLE prescribers (
    prescriber_id   INTEGER PRIMARY KEY,
    first_name      VARCHAR,
    last_name       VARCHAR,
    specialty       VARCHAR,
    license_number  VARCHAR,
    contact_info    VARCHAR,
    department_id   INTEGER,
    FOREIGN KEY (department_id) REFERENCES departments (department_id)
);


-- ---------- Prescriptions and fills ----------

-- One prescription order: patient, prescriber, dates, status
CREATE TABLE prescriptions (
    prescription_id  INTEGER PRIMARY KEY,
    date_prescribed  DATE,
    status           VARCHAR,
    start_date       DATE,
    expiration_date  DATE,
    patient_id       INTEGER,
    prescriber_id    INTEGER,
    FOREIGN KEY (patient_id)    REFERENCES patients (patient_id),
    FOREIGN KEY (prescriber_id) REFERENCES prescribers (prescriber_id)
);

-- Junction table: which medications are on each prescription
-- Composite primary key = one line per medication per prescription
CREATE TABLE prescription_items (
    prescription_id  INTEGER,
    medication_id    INTEGER,
    dosage           VARCHAR,
    refills_allowed  INTEGER,
    PRIMARY KEY (prescription_id, medication_id),
    FOREIGN KEY (prescription_id) REFERENCES prescriptions (prescription_id),
    FOREIGN KEY (medication_id)   REFERENCES medications (medication_id)
);

-- Each fill or refill event
-- The composite foreign key ensures a fill can only reference
-- a medication that is actually on that prescription
CREATE TABLE dispensing_records (
    dispensing_id    INTEGER PRIMARY KEY,
    date_filled      DATE,
    quantity         INTEGER,
    fill_status      VARCHAR NOT NULL,
    refill_num       INTEGER,
    prescription_id  INTEGER,
    medication_id    INTEGER,
    staff_id         INTEGER,
    FOREIGN KEY (prescription_id, medication_id)
        REFERENCES prescription_items (prescription_id, medication_id),
    FOREIGN KEY (staff_id) REFERENCES pharmacy_staff (staff_id)
);


-- ---------- Natural-key UNIQUE rules (added in Milestone 10) ----------

CREATE UNIQUE INDEX ux_departments_name
    ON departments (department_name);

CREATE UNIQUE INDEX ux_prescribers_license
    ON prescribers (license_number);

CREATE UNIQUE INDEX ux_medications_name_strength_form
    ON medications ("name", strength, form);


-- Check: nine tables should exist
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'main'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;
