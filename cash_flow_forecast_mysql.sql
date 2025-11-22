-- =====================================================
-- OUTIL DE PRÉVISION DE TRÉSORERIE
-- Base de données MySQL
-- Version: 1.0
-- =====================================================

-- Suppression des tables existantes (dans l'ordre des dépendances)
DROP TABLE IF EXISTS forecast_adjustments;
DROP TABLE IF EXISTS payment_behavior_patterns;
DROP TABLE IF EXISTS forecasts;
DROP TABLE IF EXISTS alerts;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS invoices;
DROP TABLE IF EXISTS third_parties;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS bank_accounts;
DROP TABLE IF EXISTS companies;
DROP TABLE IF EXISTS users;

-- =====================================================
-- TABLE: users
-- Description: Utilisateurs du système
-- =====================================================
CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    role ENUM('admin', 'manager', 'analyst', 'viewer') NOT NULL DEFAULT 'viewer',
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    last_login TIMESTAMP NULL,
    INDEX idx_email (email),
    INDEX idx_role (role),
    INDEX idx_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: companies
-- Description: Entreprises/entités gérées
-- =====================================================
CREATE TABLE companies (
    company_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    legal_name VARCHAR(255),
    registration_number VARCHAR(50),
    tax_id VARCHAR(50),
    currency VARCHAR(3) NOT NULL DEFAULT 'EUR',
    fiscal_year_start DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    is_active BOOLEAN DEFAULT TRUE,
    INDEX idx_name (name),
    INDEX idx_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: bank_accounts
-- Description: Comptes bancaires de l'entreprise
-- =====================================================
CREATE TABLE bank_accounts (
    account_id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    account_name VARCHAR(255) NOT NULL,
    account_number VARCHAR(50) NOT NULL,
    bank_name VARCHAR(255),
    iban VARCHAR(34),
    swift_bic VARCHAR(11),
    currency VARCHAR(3) NOT NULL DEFAULT 'EUR',
    current_balance DECIMAL(15, 2) DEFAULT 0.00,
    minimum_balance_threshold DECIMAL(15, 2),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (company_id) REFERENCES companies(company_id) ON DELETE CASCADE,
    INDEX idx_company (company_id),
    INDEX idx_active (is_active),
    INDEX idx_account_number (account_number)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: categories
-- Description: Catégories de transactions
-- =====================================================
CREATE TABLE categories (
    category_id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    name VARCHAR(100) NOT NULL,
    type ENUM('income', 'expense') NOT NULL,
    parent_category_id INT NULL,
    description TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (company_id) REFERENCES companies(company_id) ON DELETE CASCADE,
    FOREIGN KEY (parent_category_id) REFERENCES categories(category_id) ON DELETE SET NULL,
    INDEX idx_company (company_id),
    INDEX idx_type (type),
    INDEX idx_parent (parent_category_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: third_parties
-- Description: Clients et fournisseurs
-- =====================================================
CREATE TABLE third_parties (
    third_party_id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    name VARCHAR(255) NOT NULL,
    type ENUM('customer', 'supplier', 'both') NOT NULL,
    registration_number VARCHAR(50),
    tax_id VARCHAR(50),
    email VARCHAR(255),
    phone VARCHAR(50),
    address TEXT,
    payment_terms_days INT DEFAULT 30,
    credit_limit DECIMAL(15, 2),
    reliability_score DECIMAL(3, 2) DEFAULT NULL COMMENT 'Score 0-1 basé sur historique',
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (company_id) REFERENCES companies(company_id) ON DELETE CASCADE,
    INDEX idx_company (company_id),
    INDEX idx_type (type),
    INDEX idx_name (name),
    INDEX idx_active (is_active),
    INDEX idx_reliability (reliability_score)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: invoices
-- Description: Factures clients et fournisseurs
-- =====================================================
CREATE TABLE invoices (
    invoice_id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    third_party_id INT NOT NULL,
    invoice_number VARCHAR(50) NOT NULL,
    invoice_type ENUM('customer_invoice', 'supplier_invoice') NOT NULL,
    invoice_date DATE NOT NULL,
    due_date DATE NOT NULL,
    amount DECIMAL(15, 2) NOT NULL,
    tax_amount DECIMAL(15, 2) DEFAULT 0.00,
    total_amount DECIMAL(15, 2) NOT NULL,
    currency VARCHAR(3) NOT NULL DEFAULT 'EUR',
    status ENUM('draft', 'sent', 'partial', 'paid', 'overdue', 'cancelled') DEFAULT 'draft',
    paid_amount DECIMAL(15, 2) DEFAULT 0.00,
    category_id INT,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (company_id) REFERENCES companies(company_id) ON DELETE CASCADE,
    FOREIGN KEY (third_party_id) REFERENCES third_parties(third_party_id) ON DELETE RESTRICT,
    FOREIGN KEY (category_id) REFERENCES categories(category_id) ON DELETE SET NULL,
    UNIQUE KEY unique_invoice_number (company_id, invoice_number),
    INDEX idx_company (company_id),
    INDEX idx_third_party (third_party_id),
    INDEX idx_invoice_date (invoice_date),
    INDEX idx_due_date (due_date),
    INDEX idx_status (status),
    INDEX idx_type (invoice_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: transactions
-- Description: Transactions bancaires réelles
-- =====================================================
CREATE TABLE transactions (
    transaction_id INT AUTO_INCREMENT PRIMARY KEY,
    account_id INT NOT NULL,
    company_id INT NOT NULL,
    third_party_id INT,
    invoice_id INT,
    category_id INT,
    transaction_date DATE NOT NULL,
    value_date DATE,
    amount DECIMAL(15, 2) NOT NULL,
    type ENUM('debit', 'credit') NOT NULL,
    description TEXT,
    reference VARCHAR(100),
    is_reconciled BOOLEAN DEFAULT FALSE,
    reconciliation_date TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (account_id) REFERENCES bank_accounts(account_id) ON DELETE CASCADE,
    FOREIGN KEY (company_id) REFERENCES companies(company_id) ON DELETE CASCADE,
    FOREIGN KEY (third_party_id) REFERENCES third_parties(third_party_id) ON DELETE SET NULL,
    FOREIGN KEY (invoice_id) REFERENCES invoices(invoice_id) ON DELETE SET NULL,
    FOREIGN KEY (category_id) REFERENCES categories(category_id) ON DELETE SET NULL,
    INDEX idx_account (account_id),
    INDEX idx_company (company_id),
    INDEX idx_transaction_date (transaction_date),
    INDEX idx_value_date (value_date),
    INDEX idx_type (type),
    INDEX idx_third_party (third_party_id),
    INDEX idx_reconciled (is_reconciled)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: payment_behavior_patterns
-- Description: Patterns de comportement de paiement
-- =====================================================
CREATE TABLE payment_behavior_patterns (
    pattern_id INT AUTO_INCREMENT PRIMARY KEY,
    third_party_id INT NOT NULL,
    company_id INT NOT NULL,
    pattern_type ENUM('payment_delay', 'seasonality', 'amount_trend') NOT NULL,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    average_delay_days DECIMAL(5, 2),
    median_delay_days INT,
    standard_deviation DECIMAL(5, 2),
    on_time_payment_rate DECIMAL(5, 4) COMMENT 'Pourcentage de paiements à temps',
    sample_size INT COMMENT 'Nombre de transactions analysées',
    confidence_score DECIMAL(3, 2) COMMENT 'Score de confiance 0-1',
    seasonal_factor DECIMAL(5, 4) COMMENT 'Facteur de saisonnalité',
    trend_direction ENUM('increasing', 'stable', 'decreasing'),
    notes TEXT,
    calculated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (third_party_id) REFERENCES third_parties(third_party_id) ON DELETE CASCADE,
    FOREIGN KEY (company_id) REFERENCES companies(company_id) ON DELETE CASCADE,
    INDEX idx_third_party (third_party_id),
    INDEX idx_company (company_id),
    INDEX idx_pattern_type (pattern_type),
    INDEX idx_period (period_start, period_end),
    INDEX idx_calculated (calculated_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: forecasts
-- Description: Prévisions de trésorerie
-- =====================================================
CREATE TABLE forecasts (
    forecast_id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    account_id INT,
    forecast_date DATE NOT NULL,
    scenario_type ENUM('optimistic', 'realistic', 'pessimistic') DEFAULT 'realistic',
    predicted_balance DECIMAL(15, 2) NOT NULL,
    predicted_inflow DECIMAL(15, 2) DEFAULT 0.00,
    predicted_outflow DECIMAL(15, 2) DEFAULT 0.00,
    confidence_level DECIMAL(5, 4) COMMENT 'Niveau de confiance 0-1',
    base_amount DECIMAL(15, 2) COMMENT 'Montant de base avant ajustements',
    model_version VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    created_by INT,
    notes TEXT,
    FOREIGN KEY (company_id) REFERENCES companies(company_id) ON DELETE CASCADE,
    FOREIGN KEY (account_id) REFERENCES bank_accounts(account_id) ON DELETE SET NULL,
    FOREIGN KEY (created_by) REFERENCES users(user_id) ON DELETE SET NULL,
    INDEX idx_company (company_id),
    INDEX idx_account (account_id),
    INDEX idx_forecast_date (forecast_date),
    INDEX idx_scenario (scenario_type),
    INDEX idx_created (created_at),
    UNIQUE KEY unique_forecast (company_id, account_id, forecast_date, scenario_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: forecast_adjustments
-- Description: Ajustements manuels des prévisions
-- =====================================================
CREATE TABLE forecast_adjustments (
    adjustment_id INT AUTO_INCREMENT PRIMARY KEY,
    forecast_id INT NOT NULL,
    adjustment_date DATE NOT NULL,
    adjustment_amount DECIMAL(15, 2) NOT NULL,
    adjustment_type ENUM('manual_override', 'exceptional_event', 'correction') NOT NULL,
    reason TEXT NOT NULL,
    created_by INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (forecast_id) REFERENCES forecasts(forecast_id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(user_id) ON DELETE RESTRICT,
    INDEX idx_forecast (forecast_id),
    INDEX idx_adjustment_date (adjustment_date),
    INDEX idx_type (adjustment_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- TABLE: alerts
-- Description: Alertes et notifications
-- =====================================================
CREATE TABLE alerts (
    alert_id INT AUTO_INCREMENT PRIMARY KEY,
    company_id INT NOT NULL,
    alert_type ENUM('low_balance', 'overdue_payment', 'unusual_pattern', 'threshold_breach') NOT NULL,
    severity ENUM('info', 'warning', 'critical') NOT NULL,
    title VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    related_entity_type ENUM('invoice', 'transaction', 'forecast', 'third_party') NULL,
    related_entity_id INT NULL,
    threshold_value DECIMAL(15, 2),
    current_value DECIMAL(15, 2),
    is_read BOOLEAN DEFAULT FALSE,
    is_resolved BOOLEAN DEFAULT FALSE,
    resolved_at TIMESTAMP NULL,
    resolved_by INT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (company_id) REFERENCES companies(company_id) ON DELETE CASCADE,
    FOREIGN KEY (resolved_by) REFERENCES users(user_id) ON DELETE SET NULL,
    INDEX idx_company (company_id),
    INDEX idx_type (alert_type),
    INDEX idx_severity (severity),
    INDEX idx_read (is_read),
    INDEX idx_resolved (is_resolved),
    INDEX idx_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- VUES UTILES
-- =====================================================

-- Vue: Résumé de trésorerie par compte
CREATE OR REPLACE VIEW v_account_summary AS
SELECT 
    ba.account_id,
    ba.company_id,
    ba.account_name,
    ba.current_balance,
    COUNT(DISTINCT t.transaction_id) AS transaction_count,
    SUM(CASE WHEN t.type = 'credit' THEN t.amount ELSE 0 END) AS total_inflow,
    SUM(CASE WHEN t.type = 'debit' THEN t.amount ELSE 0 END) AS total_outflow,
    MAX(t.transaction_date) AS last_transaction_date
FROM bank_accounts ba
LEFT JOIN transactions t ON ba.account_id = t.account_id
GROUP BY ba.account_id, ba.company_id, ba.account_name, ba.current_balance;

-- Vue: Factures en attente de paiement
CREATE OR REPLACE VIEW v_outstanding_invoices AS
SELECT 
    i.invoice_id,
    i.company_id,
    i.invoice_number,
    i.invoice_type,
    tp.name AS third_party_name,
    i.invoice_date,
    i.due_date,
    i.total_amount,
    i.paid_amount,
    (i.total_amount - i.paid_amount) AS outstanding_amount,
    DATEDIFF(CURDATE(), i.due_date) AS days_overdue,
    CASE 
        WHEN i.due_date < CURDATE() THEN 'overdue'
        WHEN i.due_date <= DATE_ADD(CURDATE(), INTERVAL 7 DAY) THEN 'due_soon'
        ELSE 'pending'
    END AS payment_status
FROM invoices i
INNER JOIN third_parties tp ON i.third_party_id = tp.third_party_id
WHERE i.status NOT IN ('paid', 'cancelled')
    AND (i.total_amount - i.paid_amount) > 0;

-- Vue: Performance des prévisions
CREATE OR REPLACE VIEW v_forecast_accuracy AS
SELECT 
    f.forecast_id,
    f.company_id,
    f.forecast_date,
    f.scenario_type,
    f.predicted_balance,
    ba.current_balance AS actual_balance,
    ABS(f.predicted_balance - ba.current_balance) AS variance,
    CASE 
        WHEN ba.current_balance != 0 THEN 
            (ABS(f.predicted_balance - ba.current_balance) / ABS(ba.current_balance)) * 100
        ELSE NULL 
    END AS variance_percentage
FROM forecasts f
INNER JOIN bank_accounts ba ON f.account_id = ba.account_id
WHERE f.forecast_date <= CURDATE();

-- =====================================================
-- DONNÉES D'EXEMPLE (optionnel)
-- =====================================================

-- Insertion d'un utilisateur admin par défaut
INSERT INTO users (email, password_hash, first_name, last_name, role)
VALUES ('admin@cashflow.com', '$2y$10$example_hash', 'Admin', 'System', 'admin');

-- Insertion d'une entreprise exemple
INSERT INTO companies (name, legal_name, currency, fiscal_year_start)
VALUES ('TechFlow SAS', 'TechFlow Société par Actions Simplifiée', 'EUR', '2024-01-01');

-- =====================================================
-- FIN DU SCRIPT
-- =====================================================
