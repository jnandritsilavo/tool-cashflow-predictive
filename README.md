# Cash Flow Forecast

A predictive cash flow forecasting system based on the real payment behavior of customers and suppliers.

## About

Cash Flow Forecast is a database-centered forecasting system. It analyzes behavioral patterns of customers and suppliers to produce accurate and actionable financial forecasts.

Unlike traditional tools that rely on linear projections, it takes into account:

- the actual payment history of each third party,
- seasonal variations detected automatically,
- trends in behavior over time,
- personalized reliability scores.

The project was built as a portfolio demonstration of skills in complex database modeling, time-series analysis, forecasting system architecture and scoring algorithm design. Its current status is a concept: the data model and SQL scripts are complete, and the application layers are planned.

## Contents

- [The problem](#the-problem)
- [The approach](#the-approach)
- [Features](#features)
- [Architecture](#architecture)
- [Database](#database)
- [Installation](#installation)
- [Usage](#usage)
- [Analysis methodology](#analysis-methodology)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

## The problem

Small and growing businesses face recurring cash management challenges:

- **Inaccurate forecasts**: linear projections ignore real payment delays.
- **Unexpected overdrafts**: little visibility on short-term liquidity risk.
- **Time lost**: manual analysis is slow and error-prone.
- **Siloed data**: information is scattered across accounting, banking and invoicing.

The consequences are high bank costs, sub-optimal treasury decisions, weaker negotiating positions with banks and missed investment opportunities.

## The approach

The solution works in four steps:

1. **Collect**: aggregate transaction data.
2. **Analyze**: detect behavioral patterns.
3. **Forecast**: build predictive models.
4. **Act**: raise alerts and recommendations.

| | Traditional method | Cash Flow Forecast |
|---|---|---|
| Basis | Contractual due dates | Actual historical behavior |
| Granularity | Global | Per customer and supplier |
| Seasonality | Manual | Automatic detection |
| Scenarios | One | Several (optimistic, realistic, pessimistic) |
| Confidence | Not measured | Confidence score from 0 to 100% |
| Adjustments | Difficult | Dedicated interface |

## Features

### Data management

- Automated import from accounting systems (API, CSV, Excel).
- Smart transaction categorization and automatic bank reconciliation.
- Multi-company and multi-currency support.

### Pattern analysis

- Behavioral profiles: average payment delay per third party.
- Seasonality detection: recurring cycles identified automatically.
- Reliability score from 0 to 1 measuring predictability.
- Trend analysis over time.

### Forecasting

- Multi-horizon projections: 30, 60 and 90 days.
- Optimistic, realistic and pessimistic scenarios.
- Global or per-segment view.
- Manual overrides for exceptional events.
- Confidence level for each forecast.

### Alerts

- Cash thresholds: notification when an overdraft is likely.
- Reminders for large upcoming payments.
- Anomaly detection and scheduled reports.

### Dashboard

- Projected balance curve.
- Financial KPIs: DSO, DPO and liquidity ratios.
- Forecast versus actual accuracy tracking.
- Drill-down to detail.

## Architecture

Planned three-layer architecture:

- **Presentation layer**: interactive dashboard (React or Vue.js), charts (Chart.js or D3.js), PDF and Excel exports.
- **Application layer**: REST API (Node.js, Python or C#), pattern analysis engine, forecasting algorithms and alert system.
- **Data layer**: MySQL, PostgreSQL or SQL Server, an optimized relational model, analytical views and performance indexes.

## Database

The data model has 11 main tables in four domains.

**Reference data**

- `users`: system users
- `companies`: managed companies
- `bank_accounts`: bank accounts
- `categories`: cash flow categories

**Transactions**

- `third_parties`: customers and suppliers
- `invoices`: issued and received invoices
- `transactions`: bank movements

**Analysis**

- `payment_behavior_patterns`: detected patterns

**Forecasts**

- `forecasts`: generated forecasts
- `forecast_adjustments`: manual adjustments
- `alerts`: alerts and notifications

Design notes:

- **Performance**: indexes on transaction dates and due dates, composite indexes for analytical queries, optional partitioning by period.
- **Integrity**: foreign keys with ON DELETE actions, CHECK constraints on enumerations, UNIQUE constraints to avoid duplicates.
- **Flexibility**: multi-currency support, hierarchical categories, extensible patterns.

### SQL scripts

| Engine | Script |
|---|---|
| MySQL | `cash_flow_forecast_mysql.sql` |
| PostgreSQL | `cash_flow_forecast_postgresql.sql` |
| SQL Server | `cash_flow_forecast_sqlserver.sql` |

Each script creates the tables, constraints and indexes, audit triggers and useful analytical views, and loads sample data.

## Installation

### Requirements

- MySQL 8.0+, PostgreSQL 13+ or SQL Server 2019+
- A database client (MySQL Workbench, pgAdmin or SSMS)
- Git

### Steps

1. Clone the repository.

```bash
git clone https://github.com/jnandritsilavo/tool-cashflow-predictive.git
cd tool-cashflow-predictive
```

2. Create the database with the script for your engine.

```bash
# MySQL
mysql -u root -p < cash_flow_forecast_mysql.sql

# PostgreSQL
psql -U postgres -f cash_flow_forecast_postgresql.sql

# SQL Server
sqlcmd -S localhost -i cash_flow_forecast_sqlserver.sql
```

3. Check the installation.

```sql
-- List the created tables (adapt the schema name to your engine)
SELECT TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'CashFlowForecast';

-- Check the sample data
SELECT * FROM users;
SELECT * FROM companies;
```

## Usage

The examples below use MySQL syntax.

### 1. Initial setup

```sql
INSERT INTO companies (name, legal_name, currency)
VALUES ('My Company', 'My Company Ltd', 'EUR');

INSERT INTO bank_accounts (company_id, account_name, account_number, current_balance)
VALUES (1, 'Main account', 'FR76XXXX', 50000.00);
```

### 2. Import historical data

```sql
INSERT INTO third_parties (company_id, name, type, payment_terms_days)
VALUES
    (1, 'Customer A', 'customer', 30),
    (1, 'Customer B', 'customer', 45),
    (1, 'Supplier X', 'supplier', 30);

INSERT INTO invoices (company_id, third_party_id, invoice_number,
                      invoice_type, invoice_date, due_date, total_amount)
VALUES
    (1, 1, 'FA-2024-001', 'customer_invoice', '2024-01-15', '2024-02-14', 5000.00),
    (1, 2, 'FA-2024-002', 'customer_invoice', '2024-01-20', '2024-03-05', 8000.00);
```

### 3. Analyze payment patterns

```sql
INSERT INTO payment_behavior_patterns
    (third_party_id, company_id, pattern_type, period_start, period_end,
     average_delay_days, on_time_payment_rate, confidence_score)
SELECT
    tp.third_party_id,
    tp.company_id,
    'payment_delay',
    DATE_SUB(CURDATE(), INTERVAL 12 MONTH),
    CURDATE(),
    AVG(DATEDIFF(t.transaction_date, i.due_date)),
    SUM(CASE WHEN t.transaction_date <= i.due_date THEN 1 ELSE 0 END) / COUNT(*),
    CASE
        WHEN COUNT(*) >= 10 THEN 0.9
        WHEN COUNT(*) >= 5 THEN 0.7
        ELSE 0.5
    END
FROM third_parties tp
JOIN invoices i ON tp.third_party_id = i.third_party_id
JOIN transactions t ON i.invoice_id = t.invoice_id
WHERE tp.third_party_id = 1
GROUP BY tp.third_party_id, tp.company_id;
```

### 4. Review results

```sql
-- Treasury overview
SELECT * FROM v_account_summary;

-- Overdue invoices
SELECT * FROM v_outstanding_invoices
WHERE payment_status = 'overdue';

-- Accuracy of past forecasts
SELECT forecast_date, predicted_balance, actual_balance, variance_percentage
FROM v_forecast_accuracy
ORDER BY forecast_date DESC
LIMIT 10;
```

### Days Sales Outstanding (DSO) analysis

```sql
SELECT
    YEAR(i.invoice_date) AS year,
    MONTH(i.invoice_date) AS month,
    AVG(DATEDIFF(t.transaction_date, i.invoice_date)) AS avg_collection_days,
    COUNT(DISTINCT i.invoice_id) AS invoice_count,
    SUM(i.total_amount) AS total_revenue
FROM invoices i
LEFT JOIN transactions t ON i.invoice_id = t.invoice_id
WHERE i.invoice_type = 'customer_invoice'
    AND i.status = 'paid'
GROUP BY YEAR(i.invoice_date), MONTH(i.invoice_date)
ORDER BY year DESC, month DESC;
```

## Analysis methodology

### Average payment delay

```text
average_delay = sum(payment_date - due_date) / number_of_transactions
```

- Below 0: early payments
- 0 to 5 days: excellent payer
- 5 to 15 days: good payer
- 15 to 30 days: moderate delays
- Above 30 days: significant delays

### Reliability score

```text
reliability_score = (on_time_payments / total_payments)
                    x (1 - delay_standard_deviation / 30)
                    x min(1, number_of_transactions / 10)
```

The score combines punctuality (0 to 1), regularity (penalizes high variance) and maturity (adjusted by the length of the history).

### Seasonality factor

```text
seasonal_factor = period_average / overall_average
```

A factor of 1.2 or more marks a high period, between 0.8 and 1.2 a normal period and below 0.8 a low period.

### Forecast generation

Base formula:

```text
forecast(t) = current_balance + sum(expected_inflows) - sum(expected_outflows)
```

With behavioral adjustment:

```text
expected_inflow = invoice_amount
                  x (1 + average_customer_delay / 30)
                  x seasonal_factor
                  x reliability_score
```

Confidence level:

```text
confidence_level = min(0.95,
                       reliability_score
                       x (1 - historical_variance / mean)
                       x (number_of_patterns / 100))
```

## Roadmap

### Phase 1: MVP (done)

- [x] Complete data model
- [x] Multi-engine SQL scripts
- [x] Technical documentation
- [x] Basic analytical queries

### Phase 2: Backend (in progress)

- [ ] REST API in Node.js or Python
- [ ] CRUD endpoints for all entities
- [ ] Pattern calculation engine
- [ ] Forecasting algorithm
- [ ] Alert system

### Phase 3: Frontend (planned)

- [ ] Interactive dashboard
- [ ] Treasury charts
- [ ] Adjustment management interface
- [ ] Reporting module

### Phase 4: Intelligence (future)

- [ ] Machine learning forecasts
- [ ] Advanced anomaly detection
- [ ] Automatic recommendations
- [ ] Bank API integration

### Phase 5: Enterprise (vision)

- [ ] Multi-tenant SaaS
- [ ] ERP connectors (SAP, Oracle)
- [ ] Mobile app
- [ ] Integrated BI (Power BI, Tableau)

## Target metrics

These are design targets for a future implementation, not measured results.

| Metric | Baseline | Target |
|---|---|---|
| 30-day forecast accuracy | 45% | 85% |
| Monthly analysis time | 8 hours | 30 minutes |
| Overdraft incidents | 4 per year | 1 per year |
| Alert delay | 48 hours | Real time |

## Contributing

1. Fork the project.
2. Create a feature branch.
3. Commit your changes.
4. Push the branch and open a pull request.

Standards: documented code, unit tests for new features, SQL naming and indentation conventions, and updated documentation. Contributions are welcome on bug fixes, documentation, test datasets, interface mockups and CI/CD or Docker setup.

## License

Released under the MIT license. See [LICENSE](LICENSE).

## Author

Jean Narivelo - [LinkedIn](https://www.linkedin.com/in/jnarivelo/)
