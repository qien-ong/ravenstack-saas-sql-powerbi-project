-- RavenStack SaaS Dataset: Schema Creation & CSV Import Script
-- Database: saas_project (PostgreSQL 19)
-- Run with:
--   & "C:\Program Files\PostgreSQL\19\bin\psql.exe" -h localhost -U postgres -d saas_project -v ON_ERROR_STOP=1 -f "c:\Users\<your_user>\Documents\SaaS_Dataset\setup_and_import.sql"

BEGIN;

-- Drop existing tables in dependency order if re-running
DROP TABLE IF EXISTS feature_usage;
DROP TABLE IF EXISTS support_tickets;
DROP TABLE IF EXISTS churn_events;
DROP TABLE IF EXISTS subscriptions;
DROP TABLE IF EXISTS accounts;

-- 1. Accounts (500 rows)
CREATE TABLE accounts (
    account_id      VARCHAR(20) PRIMARY KEY,
    account_name    VARCHAR(100) NOT NULL,
    industry        VARCHAR(50) NOT NULL,
    country         CHAR(2) NOT NULL,
    signup_date     DATE NOT NULL,
    referral_source VARCHAR(50) NOT NULL,
    plan_tier       VARCHAR(50) NOT NULL,
    seats           INTEGER NOT NULL,
    is_trial        BOOLEAN NOT NULL,
    churn_flag      BOOLEAN NOT NULL
);

-- 2. Subscriptions (5,000 rows)
CREATE TABLE subscriptions (
    subscription_id   VARCHAR(20) PRIMARY KEY,
    account_id        VARCHAR(20) NOT NULL REFERENCES accounts(account_id),
    start_date        DATE NOT NULL,
    end_date          DATE,
    plan_tier         VARCHAR(50) NOT NULL,
    seats             INTEGER NOT NULL,
    mrr_amount        NUMERIC(12, 2) NOT NULL,
    arr_amount        NUMERIC(12, 2) NOT NULL,
    is_trial          BOOLEAN NOT NULL,
    upgrade_flag      BOOLEAN NOT NULL,
    downgrade_flag    BOOLEAN NOT NULL,
    churn_flag        BOOLEAN NOT NULL,
    billing_frequency VARCHAR(20) NOT NULL,
    auto_renew_flag   BOOLEAN NOT NULL
);

-- 3. Feature Usage (25,000 rows)
-- Uses surrogate PK `id` because `usage_id` has 21 ID collisions across 25,000 distinct events.
CREATE TABLE feature_usage (
    id                  BIGSERIAL PRIMARY KEY,
    usage_id            VARCHAR(20) NOT NULL,
    subscription_id     VARCHAR(20) NOT NULL REFERENCES subscriptions(subscription_id),
    usage_date          DATE NOT NULL,
    feature_name        VARCHAR(50) NOT NULL,
    usage_count         INTEGER NOT NULL,
    usage_duration_secs INTEGER NOT NULL,
    error_count         INTEGER NOT NULL,
    is_beta_feature     BOOLEAN NOT NULL
);

-- 4. Support Tickets (2,000 rows)
-- `satisfaction_score` is loaded as NUMERIC(3,1) to accept "4.0"/"5.0" from CSV, then converted to SMALLINT.
CREATE TABLE support_tickets (
    ticket_id                   VARCHAR(20) PRIMARY KEY,
    account_id                  VARCHAR(20) NOT NULL REFERENCES accounts(account_id),
    submitted_at                TIMESTAMP NOT NULL,
    closed_at                   TIMESTAMP,
    resolution_time_hours       NUMERIC(10, 2),
    priority                    VARCHAR(20) NOT NULL,
    first_response_time_minutes INTEGER NOT NULL,
    satisfaction_score          NUMERIC(3, 1),
    escalation_flag             BOOLEAN NOT NULL
);

-- 5. Churn Events (600 rows)
CREATE TABLE churn_events (
    churn_event_id           VARCHAR(20) PRIMARY KEY,
    account_id               VARCHAR(20) NOT NULL REFERENCES accounts(account_id),
    churn_date               DATE NOT NULL,
    reason_code              VARCHAR(50) NOT NULL,
    refund_amount_usd        NUMERIC(10, 2) NOT NULL,
    preceding_upgrade_flag   BOOLEAN NOT NULL,
    preceding_downgrade_flag BOOLEAN NOT NULL,
    is_reactivation          BOOLEAN NOT NULL,
    feedback_text            TEXT
);

-- Import CSVs in foreign-key dependency order
\copy accounts FROM 'C:/Users/<your_user>/Documents/SaaS_Dataset/ravenstack_accounts.csv' WITH (FORMAT csv, HEADER true, NULL '');
\copy subscriptions FROM 'C:/Users/<your_user>/Documents/SaaS_Dataset/ravenstack_subscriptions.csv' WITH (FORMAT csv, HEADER true, NULL '');
\copy feature_usage (usage_id, subscription_id, usage_date, feature_name, usage_count, usage_duration_secs, error_count, is_beta_feature) FROM 'C:/Users/<your_user>/Documents/SaaS_Dataset/ravenstack_feature_usage.csv' WITH (FORMAT csv, HEADER true, NULL '');
\copy support_tickets FROM 'C:/Users/<your_user>/Documents/SaaS_Dataset/ravenstack_support_tickets.csv' WITH (FORMAT csv, HEADER true, NULL '');
\copy churn_events FROM 'C:/Users/<your_user>/Documents/SaaS_Dataset/ravenstack_churn_events.csv' WITH (FORMAT csv, HEADER true, NULL '');

-- Convert satisfaction_score from 4.0/5.0 to clean SMALLINT (1-5)
ALTER TABLE support_tickets
    ALTER COLUMN satisfaction_score TYPE SMALLINT
    USING satisfaction_score::SMALLINT;

-- Helpful indexes on foreign keys and lookup columns
CREATE INDEX idx_subscriptions_account_id ON subscriptions(account_id);
CREATE INDEX idx_feature_usage_subscription_id ON feature_usage(subscription_id);
CREATE INDEX idx_feature_usage_usage_id ON feature_usage(usage_id);
CREATE INDEX idx_support_tickets_account_id ON support_tickets(account_id);
CREATE INDEX idx_churn_events_account_id ON churn_events(account_id);

COMMIT;

-- Verify imported row counts
SELECT 'accounts' AS table_name, COUNT(*) AS row_count FROM accounts
UNION ALL
SELECT 'subscriptions', COUNT(*) FROM subscriptions
UNION ALL
SELECT 'feature_usage', COUNT(*) FROM feature_usage
UNION ALL
SELECT 'support_tickets', COUNT(*) FROM support_tickets
UNION ALL
SELECT 'churn_events', COUNT(*) FROM churn_events;
