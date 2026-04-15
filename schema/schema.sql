USE foovante_cdms;
-- =====================================================
-- COMPLETE RESET + SCHEMA + SEED DATA
-- =====================================================

USE foovante_cdms;
SET FOREIGN_KEY_CHECKS = 0;

-- Drop all tables
DROP TABLE IF EXISTS farmer_payouts;
DROP TABLE IF EXISTS financial_records;
DROP TABLE IF EXISTS credit_transactions;
DROP TABLE IF EXISTS carbon_credits;
DROP TABLE IF EXISTS project_farmers;
DROP TABLE IF EXISTS projects;
DROP TABLE IF EXISTS farmer_assignments;
DROP TABLE IF EXISTS farmers;
DROP TABLE IF EXISTS users;
DROP TABLE IF EXISTS partners;
DROP TABLE IF EXISTS currencies;

SET FOREIGN_KEY_CHECKS = 1;

-- -----------------------------------------------------------------
-- CREATE TABLES (Schema)
-- -----------------------------------------------------------------
CREATE TABLE currencies (
    currency_id INT AUTO_INCREMENT PRIMARY KEY,
    currency_code VARCHAR(3) UNIQUE NOT NULL,
    currency_name VARCHAR(50) NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO currencies (currency_code, currency_name) VALUES
('USD', 'US Dollar'),
('GHS', 'Ghanaian Cedi'),
('NGN', 'Nigerian Naira'),
('EUR', 'Euro');

CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role ENUM('admin', 'farmer_agent', 'finance', 'ops', 'partner_manager') NOT NULL,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    phone VARCHAR(50),
    is_active BOOLEAN DEFAULT TRUE,
    default_currency_id INT DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (default_currency_id) REFERENCES currencies(currency_id),
    INDEX idx_user_role (role),
    INDEX idx_user_email (email)
);

CREATE TABLE partners (
    partner_id INT AUTO_INCREMENT PRIMARY KEY,
    partner_code VARCHAR(50) UNIQUE NOT NULL,
    partner_name VARCHAR(255) NOT NULL,
    partner_type ENUM('buyer', 'farmer_aggregator', 'verification_body', 'institution') NOT NULL,
    contact_person VARCHAR(255),
    contact_email VARCHAR(255),
    contact_phone VARCHAR(50),
    country VARCHAR(100),
    status ENUM('active', 'inactive', 'suspended') DEFAULT 'active',
    default_currency_id INT DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (default_currency_id) REFERENCES currencies(currency_id),
    INDEX idx_partner_type (partner_type),
    INDEX idx_partner_status (status)
);

CREATE TABLE farmers (
    farmer_id INT AUTO_INCREMENT PRIMARY KEY,
    farmer_code VARCHAR(50) UNIQUE NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    phone VARCHAR(50),
    email VARCHAR(255),
    region VARCHAR(100),
    village VARCHAR(100),
    latitude DECIMAL(10,8),
    longitude DECIMAL(11,8),
    land_size_hectares DECIMAL(10,2),
    verification_status ENUM('pending', 'agent_verified', 'fully_verified') DEFAULT 'pending',
    onboarded_by ENUM('direct', 'partner') DEFAULT 'direct',
    onboarded_by_partner_id INT NULL,
    bank_name VARCHAR(100),
    account_number VARCHAR(50),
    mobile_money_number VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (onboarded_by_partner_id) REFERENCES partners(partner_id) ON DELETE SET NULL,
    INDEX idx_farmer_region (region),
    INDEX idx_farmer_verification (verification_status),
    INDEX idx_farmer_code (farmer_code)
);

CREATE TABLE farmer_assignments (
    assignment_id INT AUTO_INCREMENT PRIMARY KEY,
    farmer_id INT NOT NULL,
    agent_id INT NOT NULL,
    assigned_date DATE DEFAULT (CURRENT_DATE),
    assignment_type ENUM('primary_management', 'quality_audit', 'payout_verification') DEFAULT 'primary_management',
    assignment_status ENUM('active', 'inactive') DEFAULT 'active',
    is_b2c_assignment BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id) ON DELETE CASCADE,
    FOREIGN KEY (agent_id) REFERENCES users(user_id) ON DELETE CASCADE,
    INDEX idx_assignments_farmer (farmer_id),
    INDEX idx_assignments_agent (agent_id)
);

CREATE TABLE projects (
    project_id INT AUTO_INCREMENT PRIMARY KEY,
    project_code VARCHAR(50) UNIQUE NOT NULL,
    project_name VARCHAR(255) NOT NULL,
    project_type ENUM('regenerative_agriculture', 'agroforestry', 'biochar', 'renewable_energy') NOT NULL,
    project_stage ENUM('planning', 'pre_verification', 'verification', 'credit_issuance', 'completed') DEFAULT 'planning',
    status ENUM('active', 'on_hold', 'completed', 'cancelled') DEFAULT 'active',
    region VARCHAR(100),
    start_date DATE,
    end_date DATE,
    estimated_total_credits DECIMAL(12,2),
    estimated_credit_price DECIMAL(10,2),
    currency_id INT DEFAULT 1,
    created_by INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (currency_id) REFERENCES currencies(currency_id),
    FOREIGN KEY (created_by) REFERENCES users(user_id) ON DELETE CASCADE,
    INDEX idx_project_type (project_type),
    INDEX idx_project_stage (project_stage),
    INDEX idx_project_status (status)
);

CREATE TABLE project_farmers (
    project_id INT NOT NULL,
    farmer_id INT NOT NULL,
    joined_date DATE DEFAULT (CURRENT_DATE),
    participation_status ENUM('active', 'inactive', 'exited') DEFAULT 'active',
    project_land_size_hectares DECIMAL(10,2),
    PRIMARY KEY (project_id, farmer_id),
    FOREIGN KEY (project_id) REFERENCES projects(project_id) ON DELETE CASCADE,
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id) ON DELETE CASCADE,
    INDEX idx_project_farmers_farmer (farmer_id)
);

CREATE TABLE carbon_credits (
    credit_id INT AUTO_INCREMENT PRIMARY KEY,
    project_id INT NOT NULL,
    credit_serial_number VARCHAR(100) UNIQUE NOT NULL,
    credit_amount DECIMAL(12,2) NOT NULL,
    credit_vintage YEAR NOT NULL,
    credit_status ENUM('generated', 'verified', 'issued', 'sold', 'retired') NOT NULL,
    generation_date DATE,
    verification_date DATE,
    issuance_date DATE,
    current_owner_id INT NULL,
    registry VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (project_id) REFERENCES projects(project_id) ON DELETE CASCADE,
    FOREIGN KEY (current_owner_id) REFERENCES partners(partner_id) ON DELETE SET NULL,
    INDEX idx_credits_project (project_id),
    INDEX idx_credits_status (credit_status),
    INDEX idx_credits_vintage (credit_vintage)
);

CREATE TABLE credit_transactions (
    transaction_id INT AUTO_INCREMENT PRIMARY KEY,
    transaction_ref VARCHAR(100) UNIQUE NOT NULL,
    credit_id INT NOT NULL,
    buyer_id INT NOT NULL,
    seller_id INT NOT NULL,
    quantity DECIMAL(12,2) NOT NULL,
    price_per_credit DECIMAL(10,2),
    total_amount DECIMAL(15,2) NOT NULL,
    currency_id INT DEFAULT 1,
    transaction_date DATE NOT NULL,
    status ENUM('pending', 'completed', 'cancelled') DEFAULT 'pending',
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (credit_id) REFERENCES carbon_credits(credit_id) ON DELETE CASCADE,
    FOREIGN KEY (buyer_id) REFERENCES partners(partner_id) ON DELETE CASCADE,
    FOREIGN KEY (seller_id) REFERENCES partners(partner_id) ON DELETE CASCADE,
    FOREIGN KEY (currency_id) REFERENCES currencies(currency_id),
    INDEX idx_transactions_credit (credit_id),
    INDEX idx_transactions_date (transaction_date),
    INDEX idx_transactions_status (status)
);

CREATE TABLE farmer_payouts (
    payout_id INT AUTO_INCREMENT PRIMARY KEY,
    payout_ref VARCHAR(100) UNIQUE NOT NULL,
    farmer_id INT NOT NULL,
    project_id INT NOT NULL,
    transaction_id INT NULL,
    payout_amount DECIMAL(12,2) NOT NULL,
    currency_id INT DEFAULT 1,
    payout_date DATE NOT NULL,
    payout_method ENUM('cash', 'mobile_money', 'bank_transfer') DEFAULT 'mobile_money',
    status ENUM('pending', 'completed', 'failed') DEFAULT 'pending',
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id) ON DELETE CASCADE,
    FOREIGN KEY (project_id) REFERENCES projects(project_id) ON DELETE CASCADE,
    FOREIGN KEY (transaction_id) REFERENCES credit_transactions(transaction_id) ON DELETE SET NULL,
    FOREIGN KEY (currency_id) REFERENCES currencies(currency_id),
    INDEX idx_payouts_farmer (farmer_id),
    INDEX idx_payouts_status (status),
    INDEX idx_payouts_date (payout_date)
);

CREATE TABLE financial_records (
    record_id INT AUTO_INCREMENT PRIMARY KEY,
    project_id INT NOT NULL,
    record_type ENUM('revenue', 'expense', 'farmer_payout') NOT NULL,
    amount DECIMAL(15,2) NOT NULL,
    currency_id INT DEFAULT 1,
    transaction_date DATE NOT NULL,
    description TEXT,
    related_payout_id INT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (project_id) REFERENCES projects(project_id) ON DELETE CASCADE,
    FOREIGN KEY (currency_id) REFERENCES currencies(currency_id),
    FOREIGN KEY (related_payout_id) REFERENCES farmer_payouts(payout_id) ON DELETE SET NULL,
    INDEX idx_finance_project (project_id),
    INDEX idx_finance_type (record_type)
);
-- add a roles table instead of using ENUM so permissions can scale.
CREATE TABLE roles (
    role_id INT AUTO_INCREMENT PRIMARY KEY,
    role_name VARCHAR(50)
);
-- add a farm plots table for multiple farms per farmer.
CREATE TABLE farm_plots (
    plot_id INT AUTO_INCREMENT PRIMARY KEY,
    farmer_id INT,
    area_hectares DECIMAL(10,2),
    latitude DECIMAL(10,8),
    longitude DECIMAL(11,8),
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id)
);
-- add project activities.
CREATE TABLE project_activities (
    activity_id INT AUTO_INCREMENT PRIMARY KEY,
    project_id INT,
    activity_name VARCHAR(255),
    activity_date DATE,
    status VARCHAR(50),
    FOREIGN KEY (project_id) REFERENCES projects(project_id)
);
-- Audit & Compliance
CREATE TABLE audit_logs (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    action VARCHAR(255),
    table_name VARCHAR(100),
    record_id INT,
    action_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
-- Notifications & Communication
CREATE TABLE notifications (
    notification_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    message TEXT,
    status ENUM('unread','read'),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
-- data governance defines ownership, access, and responsibility for data.
-- Database-Level Validation
ALTER TABLE farmers
ADD CONSTRAINT chk_land_size
CHECK (land_size_hectares > 0);
-- ensure payouts are positive.
ALTER TABLE farmer_payouts
ADD CONSTRAINT chk_payout_amount
CHECK (payout_amount > 0);
-- Data Quality Monitoring
-- track data completeness and accuracy.
SELECT 
COUNT(*) AS total_farmers,
SUM(CASE WHEN latitude IS NOT NULL THEN 1 ELSE 0 END) AS gps_recorded
FROM farmers;
-- Audit & Compliance Layer
-- track who changed what and when.
CREATE TABLE audit_logs (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    action VARCHAR(255),
    table_name VARCHAR(100),
    record_id INT,
    old_value TEXT,
    new_value TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
-- MRV(Monitoring, Reporting, and Verification.)
-- Monitoring Layer (Field Data)
CREATE TABLE field_measurements (
    measurement_id INT AUTO_INCREMENT PRIMARY KEY,
    farmer_id INT,
    project_id INT,
    measurement_type ENUM('soil_carbon','tree_count','crop_yield','fertilizer_use'),
    measurement_value DECIMAL(12,2),
    measurement_unit VARCHAR(50),
    measurement_date DATE,
    collected_by INT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id),
    FOREIGN KEY (project_id) REFERENCES projects(project_id),
    FOREIGN KEY (collected_by) REFERENCES users(user_id)
);
-- Farm Activity Tracking
-- Carbon programs /projects and also track farming practices.
CREATE TABLE farm_activities (
    activity_id INT AUTO_INCREMENT PRIMARY KEY,
    farmer_id INT,
    project_id INT,
    activity_type ENUM('tree_planting','biochar_application','cover_crop','reduced_tillage'),
    activity_date DATE,
    description TEXT,
    recorded_by INT,
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id),
    FOREIGN KEY (project_id) REFERENCES projects(project_id),
    FOREIGN KEY (recorded_by) REFERENCES users(user_id)
);
-- Carbon Calculation Layer
-- the system converts monitoring data into estimated carbon credits.
CREATE TABLE carbon_calculations (
    calculation_id INT AUTO_INCREMENT PRIMARY KEY,
    project_id INT,
    farmer_id INT,
    carbon_estimated DECIMAL(12,2),
    methodology VARCHAR(100),
    calculation_date DATE,
    FOREIGN KEY (project_id) REFERENCES projects(project_id),
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id)
);
-- Reporting Layer
-- carbon monitoring reports.
CREATE TABLE project_reports (
    report_id INT AUTO_INCREMENT PRIMARY KEY,
    project_id INT,
    report_type ENUM('baseline','monitoring','verification'),
    report_date DATE,
    prepared_by INT,
    status ENUM('draft','submitted','approved'),
    FOREIGN KEY (project_id) REFERENCES projects(project_id),
    FOREIGN KEY (prepared_by) REFERENCES users(user_id)
);
-- Verification Layer
-- verify data before credits are issued.
CREATE TABLE verifications (
    verification_id INT AUTO_INCREMENT PRIMARY KEY,
    project_id INT,
    verifier_partner_id INT,
    verification_date DATE,
    verification_status ENUM('pending','approved','rejected'),
    notes TEXT,
    FOREIGN KEY (project_id) REFERENCES projects(project_id),
    FOREIGN KEY (verifier_partner_id) REFERENCES partners(partner_id)
);
-- -----------------------------------------------------------------
-- SEED DATA 
-- -----------------------------------------------------------------
START TRANSACTION;

-- Users
INSERT INTO users (email, password_hash, role, first_name, last_name, phone) VALUES
('admin@carbon.com', '$2b$10$dummyhash', 'admin', 'System', 'Admin', '+233200000001'),
('kofi.agent@carbon.com', '$2b$10$dummyhash', 'farmer_agent', 'Kofi', 'Adjei', '+233200000002'),
('ama.finance@carbon.com', '$2b$10$dummyhash', 'finance', 'Ama', 'Mensah', '+233200000003'),
('yaw.ops@carbon.com', '$2b$10$dummyhash', 'ops', 'Yaw', 'Boateng', '+233200000004'),
('nana.partner@carbon.com', '$2b$10$dummyhash', 'partner_manager', 'Nana', 'Yeboah', '+233200000005');
SET @admin_id = 1;
SET @agent_id = 2;
SET @finance_id = 3;
SET @ops_id = 4;
SET @partner_mgr_id = 5;

-- Partners
INSERT INTO partners (partner_code, partner_name, partner_type, contact_person, contact_email, country) VALUES
('AGG-001', 'AgriCoop Ghana', 'farmer_aggregator', 'Dr. Yaw Boateng', 'yaw@agricoop.com', 'Ghana'),
('BUY-001', 'EcoCarbon International', 'buyer', 'Sarah Johnson', 'sarah@ecocarbon.com', 'USA'),
('VER-001', 'SGS Ghana', 'verification_body', 'Emma Wilson', 'emma@sgs.com', 'Ghana');
SET @agg_id = 1;
SET @buyer_id = 2;
SET @verifier_id = 3;

-- Projects
INSERT INTO projects (project_code, project_name, project_type, project_stage, status, region, start_date, estimated_total_credits, estimated_credit_price, created_by) VALUES
('PROJ-RA-001', 'Ashanti Regenerative Agriculture', 'regenerative_agriculture', 'verification', 'active', 'Ashanti', '2025-01-15', 15000, 18.50, @admin_id),
('PROJ-AF-002', 'Eastern Agroforestry', 'agroforestry', 'pre_verification', 'active', 'Eastern', '2025-02-01', 25000, 15.75, @admin_id),
('PROJ-BC-003', 'Central Biochar', 'biochar', 'credit_issuance', 'active', 'Central', '2024-11-10', 8000, 22.00, @admin_id);
SET @proj1 = 1;
SET @proj2 = 2;
SET @proj3 = 3;

-- Farmers
INSERT INTO farmers (farmer_code, first_name, last_name, phone, region, village, land_size_hectares, verification_status, onboarded_by, onboarded_by_partner_id) VALUES
('FARM-001', 'Kwame', 'Asante', '+233241234567', 'Ashanti', 'Ejisu', 5.2, 'fully_verified', 'partner', @agg_id),
('FARM-002', 'Ama', 'Mensah', '+233241234568', 'Eastern', 'Koforidua', 3.5, 'agent_verified', 'direct', NULL),
('FARM-003', 'Yaw', 'Boateng', '+233241234569', 'Central', 'Cape Coast', 7.8, 'fully_verified', 'direct', NULL),
('FARM-004', 'Akua', 'Amoah', '+233241234570', 'Ashanti', 'Mampong', 4.2, 'pending', 'partner', @agg_id);
SET @farmer1 = 1;
SET @farmer2 = 2;
SET @farmer3 = 3;
SET @farmer4 = 4;

-- Farmer Assignments
INSERT INTO farmer_assignments (farmer_id, agent_id, assignment_type, assignment_status) VALUES
(1, 2, 'primary_management', 'active'),
(2, 2, 'primary_management', 'active'),
(3, 2, 'quality_audit', 'active'),
(4, 2, 'quality_audit', 'pending');

-- Project Farmers
INSERT INTO project_farmers (project_id, farmer_id, project_land_size_hectares) VALUES
(1, 1, 5.2),
(1, 2, 3.5),
(1, 4, 4.2),
(2, 3, 7.8),
(3, 4, 3.0);

-- Carbon Credits
INSERT INTO carbon_credits 
(project_id, credit_serial_number, credit_amount, credit_vintage, credit_status,
generation_date, verification_date, issuance_date, current_owner_id)
VALUES
(1,'CC-2025-001',1250.50,2025,'issued','2025-10-15','2025-11-20','2025-12-01',@agg_id),
(1,'CC-2025-002',980.75,2025,'issued','2025-10-15','2025-11-20','2025-12-01',@agg_id),
(3,'CC-2025-003',450.25,2025,'issued','2025-09-30','2025-10-25','2025-11-10',@agg_id),
(1,'CC-2026-001',1500.00,2026,'generated','2026-01-31',NULL,NULL,@agg_id),
(2,'CC-2026-002',2200.50,2026,'generated','2026-02-15',NULL,NULL,@agg_id),
(3,'CC-2025-004',750.00,2025,'sold','2025-09-30','2025-10-25','2025-11-10',@buyer_id),
(3,'CC-2025-005',1200.00,2025,'sold','2025-08-31','2025-10-15','2025-11-05',@buyer_id);
SET @credit1 = 1;
SET @credit2 = 2;
SET @credit3 = 3;
SET @credit4 = 4;
SET @credit5 = 5;
SET @credit6 = 6;
SET @credit7 = 7;

-- Credit Transactions
INSERT INTO credit_transactions
(transaction_ref, credit_id, buyer_id, seller_id, quantity,
price_per_credit, total_amount, transaction_date, status)
VALUES
('TXN-2025-001',6,@buyer_id,@agg_id,750.00,22.50,16875.00,'2025-11-25','completed'),
('TXN-2025-002',7,@buyer_id,@agg_id,1200.00,13.00,15600.00,'2025-11-10','completed'),
('TXN-2025-003',3,@buyer_id,@agg_id,450.25,0.00,0.00,'2026-02-20','pending');
SET @txn1 = 1;
SET @txn2 = 2;
SET @txn3 = 3;

-- Farmer Payouts
INSERT INTO farmer_payouts
(payout_ref, farmer_id, project_id, transaction_id, payout_amount, payout_date, status)
VALUES
('PAY-2025-001',1,1,1,450.75,'2025-12-20','completed'),
('PAY-2025-002',2,1,1,315.50,'2025-12-20','completed'),
('PAY-2025-003',4,1,1,378.25,'2025-12-20','completed'),
('PAY-2026-001',3,2,NULL,648.00,'2026-01-15','pending');
-- Financial Records (optional)
INSERT INTO financial_records (project_id, record_type, amount, transaction_date, description) VALUES
(1, 'revenue', 16875.00, '2025-11-25', 'Credit sale to EcoCarbon'),
(1, 'expense', 5000.00, '2025-11-10', 'Verification fees - SGS'),
(1, 'farmer_payout', 450.75, '2025-12-20', 'Payout to Kwame Asante');

COMMIT;
SET @admin_id = 1;
SELECT user_id INTO @admin_id
FROM users
WHERE email = 'admin@carbon.com';
SELECT partner_id INTO @agg_id
FROM partners
WHERE partner_code = 'AGG-001';

SELECT partner_id INTO @buyer_id
FROM partners
WHERE partner_code = 'BUY-001';

-- Optional: verify data
SELECT 'Users' as table_name, COUNT(*) as count FROM users
UNION ALL SELECT 'Partners', COUNT(*) FROM partners
UNION ALL SELECT 'Projects', COUNT(*) FROM projects
UNION ALL SELECT 'Farmers', COUNT(*) FROM farmers
UNION ALL SELECT 'Carbon Credits', COUNT(*) FROM carbon_credits
UNION ALL SELECT 'Credit Transactions', COUNT(*) FROM credit_transactions
UNION ALL SELECT 'Farmer Payouts', COUNT(*) FROM farmer_payouts;
USE foovante_cdms;
SHOW TABLES;
SELECT * FROM users;
SELECT * FROM partners;
SELECT * FROM farmers;
SELECT * FROM projects;
SELECT * FROM carbon_credits;
SELECT * FROM credit_transactions;
SELECT * FROM farmer_payouts;
DESCRIBE farmers;
-- see farmers in projects
SELECT 
f.first_name,
f.last_name,
p.project_name
FROM farmers f
JOIN project_farmers pf ON f.farmer_id = pf.farmer_id
JOIN projects p ON pf.project_id = p.project_id;
-- see carbon credit transactions
SELECT 
ct.transaction_ref,
cc.credit_serial_number,
p.partner_name AS buyer,
ct.total_amount
FROM credit_transactions ct
JOIN carbon_credits cc ON ct.credit_id = cc.credit_id
JOIN partners p ON ct.buyer_id = p.partner_id;
-- View Farmers and Their Payouts
SELECT 
f.first_name,
f.last_name,
fp.payout_amount,
fp.status
FROM farmer_payouts fp
JOIN farmers f ON fp.farmer_id = f.farmer_id;
-- Total Carbon Credits Generated Per Project
-- This shows how many carbon credits each project has produced.
SELECT 
p.project_name,
SUM(cc.credit_amount) AS total_credits
FROM carbon_credits cc
JOIN projects p ON cc.project_id = p.project_id
GROUP BY p.project_name;
-- Revenue Generated From Carbon Credit Sales
-- This calculates total revenue from completed transactions.
SELECT 
SUM(total_amount) AS total_revenue
FROM credit_transactions
WHERE status = 'completed';
-- Revenue Per Project 
-- Shows which projects generate the most revenue.

SELECT 
p.project_name,
SUM(ct.total_amount) AS revenue
FROM credit_transactions ct
JOIN carbon_credits cc ON ct.credit_id = cc.credit_id
JOIN projects p ON cc.project_id = p.project_id
WHERE ct.status = 'completed'
GROUP BY p.project_name;
-- Total Farmer Earnings
-- Shows how much each farmer has earned.
SELECT 
f.first_name,
f.last_name,
SUM(fp.payout_amount) AS total_earned
FROM farmer_payouts fp
JOIN farmers f ON fp.farmer_id = f.farmer_id
GROUP BY f.farmer_id;
-- Carbon Credit Inventory (Unsold Credits)
-- Shows how many credits are still available.
SELECT 
credit_status,
SUM(credit_amount) AS total_credits
FROM carbon_credits
GROUP BY credit_status;
-- Farmers Per Project
-- Shows farmer participation per project.
SELECT 

p.project_name,
COUNT(pf.farmer_id) AS total_farmers
FROM project_farmers pf
JOIN projects p ON pf.project_id = p.project_id
GROUP BY p.project_name;
-- Full Project Performance Dashboard Query
SELECT 
p.project_name,
COUNT(DISTINCT pf.farmer_id) AS farmers,
SUM(cc.credit_amount) AS credits_generated,
SUM(ct.total_amount) AS revenue
FROM projects p
LEFT JOIN project_farmers pf ON p.project_id = pf.project_id
LEFT JOIN carbon_credits cc ON p.project_id = cc.project_id
LEFT JOIN credit_transactions ct ON cc.credit_id = ct.credit_id
GROUP BY p.project_name;
-- ===============================
-- foovante_cdms —Fixes
-- ================================

USE foovante_cdms;
DROP TABLE IF EXISTS audit_logs;
CREATE TABLE audit_logs (
    log_id       INT AUTO_INCREMENT PRIMARY KEY,
    user_id      INT,
    action       VARCHAR(255),           -- e.g. INSERT, UPDATE, DELETE
    table_name   VARCHAR(100),
    record_id    INT,
    old_value    TEXT,
    new_value    TEXT,
    ip_address   VARCHAR(45),            -- useful for compliance
    created_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE SET NULL,
    INDEX idx_audit_table  (table_name),
    INDEX idx_audit_user   (user_id),
    INDEX idx_audit_time   (created_at)
);
ALTER TABLE farmer_assignments
    MODIFY assignment_status
        ENUM('active', 'inactive', 'pending') DEFAULT 'active';
-- Verify seed row 4 now stores correctly (no-op if it
-- was silently truncated to '' by strict mode):

UPDATE farmer_assignments
SET    assignment_status = 'pending'
WHERE  assignment_id = 4;
-- Step 3a: Populate roles to match current ENUM values
INSERT INTO roles (role_name) VALUES
    ('admin'),
    ('farmer_agent'),
    ('finance'),
    ('ops'),
    ('partner_manager')
ON DUPLICATE KEY UPDATE role_name = role_name;
 
-- Step 3b: Add a role_id column alongside the old ENUM
ALTER TABLE users ADD COLUMN role_id INT NULL AFTER role;
 
-- Step 3c: Back-fill role_id from the ENUM string
UPDATE users u
JOIN   roles r ON r.role_name = u.role
SET    u.role_id = r.role_id;
 
-- Step 3d: Make role_id NOT NULL and add FK
ALTER TABLE users
    MODIFY role_id INT NOT NULL,
    ADD CONSTRAINT fk_users_role
        FOREIGN KEY (role_id) REFERENCES roles(role_id);
 
-- Step 3e: Drop the old ENUM column
--          (keep it commented out until you've updated
--           application code that reads users.role)
-- ALTER TABLE users DROP COLUMN role;
 
-- Step 3f: Add a permissions scaffold for future use
CREATE TABLE IF NOT EXISTS role_permissions (
    permission_id   INT AUTO_INCREMENT PRIMARY KEY,
    role_id         INT NOT NULL,
    resource        VARCHAR(100) NOT NULL,   -- e.g. 'farmers', 'carbon_credits'
    can_read        BOOLEAN DEFAULT FALSE,
    can_write       BOOLEAN DEFAULT FALSE,
    can_delete      BOOLEAN DEFAULT FALSE,
    FOREIGN KEY (role_id) REFERENCES roles(role_id) ON DELETE CASCADE,
    UNIQUE KEY uq_role_resource (role_id, resource)
);
-- Seed sensible defaults
INSERT INTO role_permissions (role_id, resource, can_read, can_write, can_delete)
SELECT r.role_id, res.resource, res.can_read, res.can_write, res.can_delete
FROM roles r
CROSS JOIN (
    SELECT 'farmers'            AS resource, TRUE  AS can_read, FALSE AS can_write, FALSE AS can_delete UNION ALL
    SELECT 'carbon_credits',                 TRUE,              FALSE,              FALSE               UNION ALL
    SELECT 'credit_transactions',            TRUE,              FALSE,              FALSE               UNION ALL
    SELECT 'farmer_payouts',                 TRUE,              FALSE,              FALSE               UNION ALL
    SELECT 'financial_records',              TRUE,              FALSE,              FALSE
) res
WHERE r.role_name = 'farmer_agent'
 
UNION ALL
 
SELECT r.role_id, res.resource, res.can_read, res.can_write, res.can_delete
FROM roles r
CROSS JOIN (
    SELECT 'farmers'            AS resource, TRUE AS can_read, TRUE AS can_write, FALSE AS can_delete UNION ALL
    SELECT 'carbon_credits',                 TRUE,             TRUE,              FALSE               UNION ALL
    SELECT 'credit_transactions',            TRUE,             TRUE,              FALSE               UNION ALL
    SELECT 'farmer_payouts',                 TRUE,             TRUE,              FALSE               UNION ALL
    SELECT 'financial_records',              TRUE,             TRUE,              FALSE
) res
WHERE r.role_name IN ('finance', 'ops')
 
UNION ALL
 
SELECT r.role_id, res.resource, res.can_read, res.can_write, res.can_delete
FROM roles r
CROSS JOIN (
    SELECT 'farmers'            AS resource, TRUE AS can_read, TRUE AS can_write, TRUE AS can_delete UNION ALL
    SELECT 'carbon_credits',                 TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'credit_transactions',            TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'farmer_payouts',                 TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'financial_records',              TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'partners',                       TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'projects',                       TRUE,             TRUE,              TRUE
) res
WHERE r.role_name = 'admin';
-- Seed sensible defaults
INSERT INTO role_permissions (role_id, resource, can_read, can_write, can_delete)
SELECT r.role_id, res.resource, res.can_read, res.can_write, res.can_delete
FROM roles r
CROSS JOIN (
    SELECT 'farmers'            AS resource, TRUE  AS can_read, FALSE AS can_write, FALSE AS can_delete UNION ALL
    SELECT 'carbon_credits',                 TRUE,              FALSE,              FALSE               UNION ALL
    SELECT 'credit_transactions',            TRUE,              FALSE,              FALSE               UNION ALL
    SELECT 'farmer_payouts',                 TRUE,              FALSE,              FALSE               UNION ALL
    SELECT 'financial_records',              TRUE,              FALSE,              FALSE
) res
WHERE r.role_name = 'farmer_agent'
 
UNION ALL
 
SELECT r.role_id, res.resource, res.can_read, res.can_write, res.can_delete
FROM roles r
CROSS JOIN (
    SELECT 'farmers'            AS resource, TRUE AS can_read, TRUE AS can_write, FALSE AS can_delete UNION ALL
    SELECT 'carbon_credits',                 TRUE,             TRUE,              FALSE               UNION ALL
    SELECT 'credit_transactions',            TRUE,             TRUE,              FALSE               UNION ALL
    SELECT 'farmer_payouts',                 TRUE,             TRUE,              FALSE               UNION ALL
    SELECT 'financial_records',              TRUE,             TRUE,              FALSE
) res
WHERE r.role_name IN ('finance', 'ops')
 
UNION ALL
 
SELECT r.role_id, res.resource, res.can_read, res.can_write, res.can_delete
FROM roles r
CROSS JOIN (
    SELECT 'farmers'            AS resource, TRUE AS can_read, TRUE AS can_write, TRUE AS can_delete UNION ALL
    SELECT 'carbon_credits',                 TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'credit_transactions',            TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'farmer_payouts',                 TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'financial_records',              TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'partners',                       TRUE,             TRUE,              TRUE               UNION ALL
    SELECT 'projects',                       TRUE,             TRUE,              TRUE
) res
WHERE r.role_name = 'admin';
 -- =====================================================
-- FIX 4a: MRV — link farm_plots into measurements
-- Add plot_id FK to field_measurements and farm_activities
-- so data is precise to the plot, not just the farmer.
-- =====================================================
 
ALTER TABLE field_measurements
    ADD COLUMN plot_id INT NULL AFTER farmer_id,
    ADD CONSTRAINT fk_fm_plot
        FOREIGN KEY (plot_id) REFERENCES farm_plots(plot_id)
        ON DELETE SET NULL;
 
ALTER TABLE farm_activities
    ADD COLUMN plot_id INT NULL AFTER farmer_id,
    ADD CONSTRAINT fk_fa_plot
        FOREIGN KEY (plot_id) REFERENCES farm_plots(plot_id)
        ON DELETE SET NULL;
 
ALTER TABLE carbon_calculations
    ADD COLUMN plot_id INT NULL AFTER farmer_id,
    ADD CONSTRAINT fk_cc_plot
        FOREIGN KEY (plot_id) REFERENCES farm_plots(plot_id)
        ON DELETE SET NULL;
 
 
-- =====================================================
-- FIX 4b: seller identity in credit_transactions
-- Foovante itself can't be a seller because sellers must
-- be partners. Add a nullable internal_seller flag so a
-- transaction can be marked as Foovante-originated
-- without forcing the company into the partners table.
-- Alternatively (and more cleanly), add Foovante as a
-- partner of type 'institution' — that keeps the FK
-- intact and lets reports work uniformly.
-- =====================================================
 
-- Option A (recommended): register Foovante as a partner
INSERT INTO partners
    (partner_code, partner_name, partner_type, contact_email, country, status)
VALUES
    ('INT-001', 'Foovante Carbon', 'institution', 'ops@foovante.com', 'Ghana', 'active')
ON DUPLICATE KEY UPDATE partner_name = partner_name;
 
-- Option B (simpler but looser): allow NULL seller_id
-- and add a flag for internal sales. Only use this if
-- you truly don't want Foovante in the partners table.
ALTER TABLE credit_transactions
    ADD COLUMN is_internal_sale BOOLEAN DEFAULT FALSE AFTER seller_id;
 
-- If you go with Option A, drop is_internal_sale later:
-- ALTER TABLE credit_transactions DROP COLUMN is_internal_sale;
 
 
-- =====================================================
-- VERIFY
-- =====================================================
 
SELECT 'audit_logs'AS fixed, COUNT(*) AS 'rows' FROM audit_logs
UNION ALL
SELECT 'roles', COUNT(*)FROM roles
UNION ALL
SELECT 'role_permissions',COUNT(*) FROM role_permissions
UNION ALL
SELECT 'farm_plots cols',
    COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'foovante_cdms'
    AND   TABLE_NAME   = 'field_measurements'
    AND   COLUMN_NAME  = 'plot_id'
UNION ALL
SELECT 'foovante partner',
    COUNT(*) FROM partners WHERE partner_code = 'INT-001';
 

