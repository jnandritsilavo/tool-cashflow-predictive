-- =====================================================
-- OUTIL DE PRÉVISION DE TRÉSORERIE
-- Base de données SQL Server
-- Version: 1.0
-- =====================================================

USE master;
GO

-- Création de la base de données (si elle n'existe pas)
IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = 'CashFlowForecast')
BEGIN
    CREATE DATABASE CashFlowForecast;
END
GO

USE CashFlowForecast;
GO

-- =====================================================
-- Suppression des tables existantes (dans l'ordre des dépendances)
-- =====================================================
IF OBJECT_ID('dbo.forecast_adjustments', 'U') IS NOT NULL DROP TABLE dbo.forecast_adjustments;
IF OBJECT_ID('dbo.payment_behavior_patterns', 'U') IS NOT NULL DROP TABLE dbo.payment_behavior_patterns;
IF OBJECT_ID('dbo.forecasts', 'U') IS NOT NULL DROP TABLE dbo.forecasts;
IF OBJECT_ID('dbo.alerts', 'U') IS NOT NULL DROP TABLE dbo.alerts;
IF OBJECT_ID('dbo.transactions', 'U') IS NOT NULL DROP TABLE dbo.transactions;
IF OBJECT_ID('dbo.invoices', 'U') IS NOT NULL DROP TABLE dbo.invoices;
IF OBJECT_ID('dbo.third_parties', 'U') IS NOT NULL DROP TABLE dbo.third_parties;
IF OBJECT_ID('dbo.categories', 'U') IS NOT NULL DROP TABLE dbo.categories;
IF OBJECT_ID('dbo.bank_accounts', 'U') IS NOT NULL DROP TABLE dbo.bank_accounts;
IF OBJECT_ID('dbo.companies', 'U') IS NOT NULL DROP TABLE dbo.companies;
IF OBJECT_ID('dbo.users', 'U') IS NOT NULL DROP TABLE dbo.users;
GO

-- =====================================================
-- TABLE: users
-- Description: Utilisateurs du système
-- =====================================================
CREATE TABLE dbo.users (
    user_id INT IDENTITY(1,1) PRIMARY KEY,
    email NVARCHAR(255) NOT NULL UNIQUE,
    password_hash NVARCHAR(255) NOT NULL,
    first_name NVARCHAR(100) NOT NULL,
    last_name NVARCHAR(100) NOT NULL,
    role NVARCHAR(20) NOT NULL DEFAULT 'viewer' CHECK (role IN ('admin', 'manager', 'analyst', 'viewer')),
    is_active BIT DEFAULT 1,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    last_login DATETIME2 NULL
);

CREATE INDEX idx_users_email ON dbo.users(email);
CREATE INDEX idx_users_role ON dbo.users(role);
CREATE INDEX idx_users_active ON dbo.users(is_active);
GO

-- =====================================================
-- TABLE: companies
-- Description: Entreprises/entités gérées
-- =====================================================
CREATE TABLE dbo.companies (
    company_id INT IDENTITY(1,1) PRIMARY KEY,
    name NVARCHAR(255) NOT NULL,
    legal_name NVARCHAR(255),
    registration_number NVARCHAR(50),
    tax_id NVARCHAR(50),
    currency NVARCHAR(3) NOT NULL DEFAULT 'EUR',
    fiscal_year_start DATE,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    is_active BIT DEFAULT 1
);

CREATE INDEX idx_companies_name ON dbo.companies(name);
CREATE INDEX idx_companies_active ON dbo.companies(is_active);
GO

-- =====================================================
-- TABLE: bank_accounts
-- Description: Comptes bancaires de l'entreprise
-- =====================================================
CREATE TABLE dbo.bank_accounts (
    account_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id INT NOT NULL,
    account_name NVARCHAR(255) NOT NULL,
    account_number NVARCHAR(50) NOT NULL,
    bank_name NVARCHAR(255),
    iban NVARCHAR(34),
    swift_bic NVARCHAR(11),
    currency NVARCHAR(3) NOT NULL DEFAULT 'EUR',
    current_balance DECIMAL(15, 2) DEFAULT 0.00,
    minimum_balance_threshold DECIMAL(15, 2),
    is_active BIT DEFAULT 1,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    CONSTRAINT fk_bank_accounts_company 
        FOREIGN KEY (company_id) REFERENCES dbo.companies(company_id) ON DELETE CASCADE
);

CREATE INDEX idx_bank_accounts_company ON dbo.bank_accounts(company_id);
CREATE INDEX idx_bank_accounts_active ON dbo.bank_accounts(is_active);
CREATE INDEX idx_bank_accounts_number ON dbo.bank_accounts(account_number);
GO

-- =====================================================
-- TABLE: categories
-- Description: Catégories de transactions
-- =====================================================
CREATE TABLE dbo.categories (
    category_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id INT NOT NULL,
    name NVARCHAR(100) NOT NULL,
    type NVARCHAR(20) NOT NULL CHECK (type IN ('income', 'expense')),
    parent_category_id INT NULL,
    description NVARCHAR(MAX),
    is_active BIT DEFAULT 1,
    created_at DATETIME2 DEFAULT GETDATE(),
    CONSTRAINT fk_categories_company 
        FOREIGN KEY (company_id) REFERENCES dbo.companies(company_id) ON DELETE CASCADE,
    CONSTRAINT fk_categories_parent 
        FOREIGN KEY (parent_category_id) REFERENCES dbo.categories(category_id)
);

CREATE INDEX idx_categories_company ON dbo.categories(company_id);
CREATE INDEX idx_categories_type ON dbo.categories(type);
CREATE INDEX idx_categories_parent ON dbo.categories(parent_category_id);
GO

-- =====================================================
-- TABLE: third_parties
-- Description: Clients et fournisseurs
-- =====================================================
CREATE TABLE dbo.third_parties (
    third_party_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id INT NOT NULL,
    name NVARCHAR(255) NOT NULL,
    type NVARCHAR(20) NOT NULL CHECK (type IN ('customer', 'supplier', 'both')),
    registration_number NVARCHAR(50),
    tax_id NVARCHAR(50),
    email NVARCHAR(255),
    phone NVARCHAR(50),
    address NVARCHAR(MAX),
    payment_terms_days INT DEFAULT 30,
    credit_limit DECIMAL(15, 2),
    reliability_score DECIMAL(3, 2) DEFAULT NULL,
    is_active BIT DEFAULT 1,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    CONSTRAINT fk_third_parties_company 
        FOREIGN KEY (company_id) REFERENCES dbo.companies(company_id) ON DELETE CASCADE
);

EXEC sp_addextendedproperty 
    @name = N'MS_Description', @value = 'Score 0-1 basé sur historique de paiement',
    @level0type = N'SCHEMA', @level0name = 'dbo',
    @level1type = N'TABLE', @level1name = 'third_parties',
    @level2type = N'COLUMN', @level2name = 'reliability_score';

CREATE INDEX idx_third_parties_company ON dbo.third_parties(company_id);
CREATE INDEX idx_third_parties_type ON dbo.third_parties(type);
CREATE INDEX idx_third_parties_name ON dbo.third_parties(name);
CREATE INDEX idx_third_parties_active ON dbo.third_parties(is_active);
CREATE INDEX idx_third_parties_reliability ON dbo.third_parties(reliability_score);
GO

-- =====================================================
-- TABLE: invoices
-- Description: Factures clients et fournisseurs
-- =====================================================
CREATE TABLE dbo.invoices (
    invoice_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id INT NOT NULL,
    third_party_id INT NOT NULL,
    invoice_number NVARCHAR(50) NOT NULL,
    invoice_type NVARCHAR(30) NOT NULL CHECK (invoice_type IN ('customer_invoice', 'supplier_invoice')),
    invoice_date DATE NOT NULL,
    due_date DATE NOT NULL,
    amount DECIMAL(15, 2) NOT NULL,
    tax_amount DECIMAL(15, 2) DEFAULT 0.00,
    total_amount DECIMAL(15, 2) NOT NULL,
    currency NVARCHAR(3) NOT NULL DEFAULT 'EUR',
    status NVARCHAR(20) DEFAULT 'draft' CHECK (status IN ('draft', 'sent', 'partial', 'paid', 'overdue', 'cancelled')),
    paid_amount DECIMAL(15, 2) DEFAULT 0.00,
    category_id INT,
    description NVARCHAR(MAX),
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    CONSTRAINT fk_invoices_company 
        FOREIGN KEY (company_id) REFERENCES dbo.companies(company_id) ON DELETE CASCADE,
    CONSTRAINT fk_invoices_third_party 
        FOREIGN KEY (third_party_id) REFERENCES dbo.third_parties(third_party_id),
    CONSTRAINT fk_invoices_category 
        FOREIGN KEY (category_id) REFERENCES dbo.categories(category_id),
    CONSTRAINT unique_invoice_number UNIQUE (company_id, invoice_number)
);

CREATE INDEX idx_invoices_company ON dbo.invoices(company_id);
CREATE INDEX idx_invoices_third_party ON dbo.invoices(third_party_id);
CREATE INDEX idx_invoices_invoice_date ON dbo.invoices(invoice_date);
CREATE INDEX idx_invoices_due_date ON dbo.invoices(due_date);
CREATE INDEX idx_invoices_status ON dbo.invoices(status);
CREATE INDEX idx_invoices_type ON dbo.invoices(invoice_type);
GO

-- =====================================================
-- TABLE: transactions
-- Description: Transactions bancaires réelles
-- =====================================================
CREATE TABLE dbo.transactions (
    transaction_id INT IDENTITY(1,1) PRIMARY KEY,
    account_id INT NOT NULL,
    company_id INT NOT NULL,
    third_party_id INT,
    invoice_id INT,
    category_id INT,
    transaction_date DATE NOT NULL,
    value_date DATE,
    amount DECIMAL(15, 2) NOT NULL,
    type NVARCHAR(10) NOT NULL CHECK (type IN ('debit', 'credit')),
    description NVARCHAR(MAX),
    reference NVARCHAR(100),
    is_reconciled BIT DEFAULT 0,
    reconciliation_date DATETIME2 NULL,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    CONSTRAINT fk_transactions_account 
        FOREIGN KEY (account_id) REFERENCES dbo.bank_accounts(account_id) ON DELETE CASCADE,
    CONSTRAINT fk_transactions_company 
        FOREIGN KEY (company_id) REFERENCES dbo.companies(company_id),
    CONSTRAINT fk_transactions_third_party 
        FOREIGN KEY (third_party_id) REFERENCES dbo.third_parties(third_party_id),
    CONSTRAINT fk_transactions_invoice 
        FOREIGN KEY (invoice_id) REFERENCES dbo.invoices(invoice_id),
    CONSTRAINT fk_transactions_category 
        FOREIGN KEY (category_id) REFERENCES dbo.categories(category_id)
);

CREATE INDEX idx_transactions_account ON dbo.transactions(account_id);
CREATE INDEX idx_transactions_company ON dbo.transactions(company_id);
CREATE INDEX idx_transactions_transaction_date ON dbo.transactions(transaction_date);
CREATE INDEX idx_transactions_value_date ON dbo.transactions(value_date);
CREATE INDEX idx_transactions_type ON dbo.transactions(type);
CREATE INDEX idx_transactions_third_party ON dbo.transactions(third_party_id);
CREATE INDEX idx_transactions_reconciled ON dbo.transactions(is_reconciled);
GO

-- =====================================================
-- TABLE: payment_behavior_patterns
-- Description: Patterns de comportement de paiement
-- =====================================================
CREATE TABLE dbo.payment_behavior_patterns (
    pattern_id INT IDENTITY(1,1) PRIMARY KEY,
    third_party_id INT NOT NULL,
    company_id INT NOT NULL,
    pattern_type NVARCHAR(20) NOT NULL CHECK (pattern_type IN ('payment_delay', 'seasonality', 'amount_trend')),
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    average_delay_days DECIMAL(5, 2),
    median_delay_days INT,
    standard_deviation DECIMAL(5, 2),
    on_time_payment_rate DECIMAL(5, 4),
    sample_size INT,
    confidence_score DECIMAL(3, 2),
    seasonal_factor DECIMAL(5, 4),
    trend_direction NVARCHAR(20) CHECK (trend_direction IN ('increasing', 'stable', 'decreasing')),
    notes NVARCHAR(MAX),
    calculated_at DATETIME2 DEFAULT GETDATE(),
    CONSTRAINT fk_patterns_third_party 
        FOREIGN KEY (third_party_id) REFERENCES dbo.third_parties(third_party_id) ON DELETE CASCADE,
    CONSTRAINT fk_patterns_company 
        FOREIGN KEY (company_id) REFERENCES dbo.companies(company_id)
);

EXEC sp_addextendedproperty 
    @name = N'MS_Description', @value = 'Pourcentage de paiements à temps',
    @level0type = N'SCHEMA', @level0name = 'dbo',
    @level1type = N'TABLE', @level1name = 'payment_behavior_patterns',
    @level2type = N'COLUMN', @level2name = 'on_time_payment_rate';

EXEC sp_addextendedproperty 
    @name = N'MS_Description', @value = 'Nombre de transactions analysées',
    @level0type = N'SCHEMA', @level0name = 'dbo',
    @level1type = N'TABLE', @level1name = 'payment_behavior_patterns',
    @level2type = N'COLUMN', @level2name = 'sample_size';

CREATE INDEX idx_patterns_third_party ON dbo.payment_behavior_patterns(third_party_id);
CREATE INDEX idx_patterns_company ON dbo.payment_behavior_patterns(company_id);
CREATE INDEX idx_patterns_type ON dbo.payment_behavior_patterns(pattern_type);
CREATE INDEX idx_patterns_period ON dbo.payment_behavior_patterns(period_start, period_end);
CREATE INDEX idx_patterns_calculated ON dbo.payment_behavior_patterns(calculated_at);
GO

-- =====================================================
-- TABLE: forecasts
-- Description: Prévisions de trésorerie
-- =====================================================
CREATE TABLE dbo.forecasts (
    forecast_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id INT NOT NULL,
    account_id INT,
    forecast_date DATE NOT NULL,
    scenario_type NVARCHAR(20) DEFAULT 'realistic' CHECK (scenario_type IN ('optimistic', 'realistic', 'pessimistic')),
    predicted_balance DECIMAL(15, 2) NOT NULL,
    predicted_inflow DECIMAL(15, 2) DEFAULT 0.00,
    predicted_outflow DECIMAL(15, 2) DEFAULT 0.00,
    confidence_level DECIMAL(5, 4),
    base_amount DECIMAL(15, 2),
    model_version NVARCHAR(50),
    created_at DATETIME2 DEFAULT GETDATE(),
    created_by INT,
    notes NVARCHAR(MAX),
    CONSTRAINT fk_forecasts_company 
        FOREIGN KEY (company_id) REFERENCES dbo.companies(company_id) ON DELETE CASCADE,
    CONSTRAINT fk_forecasts_account 
        FOREIGN KEY (account_id) REFERENCES dbo.bank_accounts(account_id),
    CONSTRAINT fk_forecasts_created_by 
        FOREIGN KEY (created_by) REFERENCES dbo.users(user_id),
    CONSTRAINT unique_forecast UNIQUE (company_id, account_id, forecast_date, scenario_type)
);

EXEC sp_addextendedproperty 
    @name = N'MS_Description', @value = 'Niveau de confiance 0-1',
    @level0type = N'SCHEMA', @level0name = 'dbo',
    @level1type = N'TABLE', @level1name = 'forecasts',
    @level2type = N'COLUMN', @level2name = 'confidence_level';

EXEC sp_addextendedproperty 
    @name = N'MS_Description', @value = 'Montant de base avant ajustements',
    @level0type = N'SCHEMA', @level0name = 'dbo',
    @level1type = N'TABLE', @level1name = 'forecasts',
    @level2type = N'COLUMN', @level2name = 'base_amount';

CREATE INDEX idx_forecasts_company ON dbo.forecasts(company_id);
CREATE INDEX idx_forecasts_account ON dbo.forecasts(account_id);
CREATE INDEX idx_forecasts_forecast_date ON dbo.forecasts(forecast_date);
CREATE INDEX idx_forecasts_scenario ON dbo.forecasts(scenario_type);
CREATE INDEX idx_forecasts_created ON dbo.forecasts(created_at);
GO

-- =====================================================
-- TABLE: forecast_adjustments
-- Description: Ajustements manuels des prévisions
-- =====================================================
CREATE TABLE dbo.forecast_adjustments (
    adjustment_id INT IDENTITY(1,1) PRIMARY KEY,
    forecast_id INT NOT NULL,
    adjustment_date DATE NOT NULL,
    adjustment_amount DECIMAL(15, 2) NOT NULL,
    adjustment_type NVARCHAR(30) NOT NULL CHECK (adjustment_type IN ('manual_override', 'exceptional_event', 'correction')),
    reason NVARCHAR(MAX) NOT NULL,
    created_by INT NOT NULL,
    created_at DATETIME2 DEFAULT GETDATE(),
    CONSTRAINT fk_adjustments_forecast 
        FOREIGN KEY (forecast_id) REFERENCES dbo.forecasts(forecast_id) ON DELETE CASCADE,
    CONSTRAINT fk_adjustments_created_by 
        FOREIGN KEY (created_by) REFERENCES dbo.users(user_id)
);

CREATE INDEX idx_adjustments_forecast ON dbo.forecast_adjustments(forecast_id);
CREATE INDEX idx_adjustments_adjustment_date ON dbo.forecast_adjustments(adjustment_date);
CREATE INDEX idx_adjustments_type ON dbo.forecast_adjustments(adjustment_type);
GO

-- =====================================================
-- TABLE: alerts
-- Description: Alertes et notifications
-- =====================================================
CREATE TABLE dbo.alerts (
    alert_id INT IDENTITY(1,1) PRIMARY KEY,
    company_id INT NOT NULL,
    alert_type NVARCHAR(30) NOT NULL CHECK (alert_type IN ('low_balance', 'overdue_payment', 'unusual_pattern', 'threshold_breach')),
    severity NVARCHAR(20) NOT NULL CHECK (severity IN ('info', 'warning', 'critical')),
    title NVARCHAR(255) NOT NULL,
    message NVARCHAR(MAX) NOT NULL,
    related_entity_type NVARCHAR(20) NULL CHECK (related_entity_type IN ('invoice', 'transaction', 'forecast', 'third_party')),
    related_entity_id INT NULL,
    threshold_value DECIMAL(15, 2),
    current_value DECIMAL(15, 2),
    is_read BIT DEFAULT 0,
    is_resolved BIT DEFAULT 0,
    resolved_at DATETIME2 NULL,
    resolved_by INT NULL,
    created_at DATETIME2 DEFAULT GETDATE(),
    CONSTRAINT fk_alerts_company 
        FOREIGN KEY (company_id) REFERENCES dbo.companies(company_id) ON DELETE CASCADE,
    CONSTRAINT fk_alerts_resolved_by 
        FOREIGN KEY (resolved_by) REFERENCES dbo.users(user_id)
);

CREATE INDEX idx_alerts_company ON dbo.alerts(company_id);
CREATE INDEX idx_alerts_type ON dbo.alerts(alert_type);
CREATE INDEX idx_alerts_severity ON dbo.alerts(severity);
CREATE INDEX idx_alerts_read ON dbo.alerts(is_read);
CREATE INDEX idx_alerts_resolved ON dbo.alerts(is_resolved);
CREATE INDEX idx_alerts_created ON dbo.alerts(created_at);
GO

-- =====================================================
-- TRIGGERS POUR updated_at
-- =====================================================
CREATE TRIGGER trg_users_updated_at ON dbo.users
AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.users
    SET updated_at = GETDATE()
    FROM dbo.users u
    INNER JOIN inserted i ON u.user_id = i.user_id;
END;
GO

CREATE TRIGGER trg_companies_updated_at ON dbo.companies
AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.companies
    SET updated_at = GETDATE()
    FROM dbo.companies c
    INNER JOIN inserted i ON c.company_id = i.company_id;
END;
GO

CREATE TRIGGER trg_bank_accounts_updated_at ON dbo.bank_accounts
AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.bank_accounts
    SET updated_at = GETDATE()
    FROM dbo.bank_accounts ba
    INNER JOIN inserted i ON ba.account_id = i.account_id;
END;
GO

CREATE TRIGGER trg_third_parties_updated_at ON dbo.third_parties
AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.third_parties
    SET updated_at = GETDATE()
    FROM dbo.third_parties tp
    INNER JOIN inserted i ON tp.third_party_id = i.third_party_id;
END;
GO

CREATE TRIGGER trg_invoices_updated_at ON dbo.invoices
AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.invoices
    SET updated_at = GETDATE()
    FROM dbo.invoices inv
    INNER JOIN inserted i ON inv.invoice_id = i.invoice_id;
END;
GO

CREATE TRIGGER trg_transactions_updated_at ON dbo.transactions
AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.transactions
    SET updated_at = GETDATE()
    FROM dbo.transactions t
    INNER JOIN inserted i ON t.transaction_id = i.transaction_id;
END;
GO

-- =====================================================
-- VUES UTILES
-- =====================================================

-- Vue: Résumé de trésorerie par compte
CREATE VIEW dbo.v_account_summary AS
SELECT 
    ba.account_id,
    ba.company_id,
    ba.account_name,
    ba.current_balance,
    COUNT(DISTINCT t.transaction_id) AS transaction_count,
    SUM(CASE WHEN t.type = 'credit' THEN t.amount ELSE 0 END) AS total_inflow,
    SUM(CASE WHEN t.type = 'debit' THEN t.amount ELSE 0 END) AS total_outflow,
    MAX(t.transaction_date) AS last_transaction_date
FROM dbo.bank_accounts ba
LEFT JOIN dbo.transactions t ON ba.account_id = t.account_id
GROUP BY ba.account_id, ba.company_id, ba.account_name, ba.current_balance;
GO

-- Vue: Factures en attente de paiement
CREATE VIEW dbo.v_outstanding_invoices AS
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
    DATEDIFF(DAY, i.due_date, GETDATE()) AS days_overdue,
    CASE 
        WHEN i.due_date < CAST(GETDATE() AS DATE) THEN 'overdue'
        WHEN i.due_date <= DATEADD(DAY, 7, CAST(GETDATE() AS DATE)) THEN 'due_soon'
        ELSE 'pending'
    END AS payment_status
FROM dbo.invoices i
INNER JOIN dbo.third_parties tp ON i.third_party_id = tp.third_party_id
WHERE i.status NOT IN ('paid', 'cancelled')
    AND (i.total_amount - i.paid_amount) > 0;
GO

-- Vue: Performance des prévisions
CREATE VIEW dbo.v_forecast_accuracy AS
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
FROM dbo.forecasts f
INNER JOIN dbo.bank_accounts ba ON f.account_id = ba.account_id
WHERE f.forecast_date <= CAST(GETDATE() AS DATE);
GO

-- =====================================================
-- DONNÉES D'EXEMPLE (optionnel)
-- =====================================================

-- Insertion d'un utilisateur admin par défaut
INSERT INTO dbo.users (email, password_hash, first_name, last_name, role)
VALUES ('admin@cashflow.com', '$2y$10$example_hash', 'Admin', 'System', 'admin');

-- Insertion d'une entreprise exemple
INSERT INTO dbo.companies (name, legal_name, currency, fiscal_year_start)
VALUES ('TechFlow SAS', N'TechFlow Société par Actions Simplifiée', 'EUR', '2024-01-01');
GO

-- =====================================================
-- FIN DU SCRIPT
-- =====================================================
