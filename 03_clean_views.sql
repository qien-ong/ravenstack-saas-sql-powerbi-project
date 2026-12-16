CREATE OR REPLACE VIEW accounts_clean AS
SELECT
    account_id,
    INITCAP(TRIM(account_name)) AS account_name,
    INITCAP(TRIM(industry)) AS industry,
    CASE 
        WHEN LENGTH(TRIM(country)) <= 3 THEN UPPER(TRIM(country))
        ELSE INITCAP(TRIM(country))
    END AS country,
    signup_date,
    INITCAP(TRIM(referral_source)) AS referral_source,
    INITCAP(TRIM(plan_tier)) AS plan_tier,
    seats,
    is_trial,
    churn_flag
FROM accounts_staged;

CREATE OR REPLACE VIEW subscriptions_clean AS
SELECT
    subscription_id,
    account_id,
    start_date,
    end_date,
    INITCAP(TRIM(plan_tier)) AS plan_tier,
    seats,
    mrr_amount,
    arr_amount,
    is_trial,
    upgrade_flag,
    downgrade_flag,
    churn_flag,
    INITCAP(TRIM(billing_frequency)) AS billing_frequency,
    auto_renew_flag,
    (end_date IS NULL) AS is_currently_active
FROM subscriptions_staged;

CREATE OR REPLACE VIEW feature_usage_clean AS
SELECT
    f.id AS usage_id,
    f.subscription_id,
    s.account_id,
    f.usage_date,
    INITCAP(REPLACE(TRIM(f.feature_name), '_', ' ')) AS feature_name,
    f.usage_count,
    f.usage_duration_secs,
    f.error_count,
    f.is_beta_feature,
    -- Timeline flags for Power BI filtering:
    (f.usage_date >= a.signup_date) AS is_post_signup
FROM feature_usage_staged f
LEFT JOIN subscriptions_staged s ON f.subscription_id = s.subscription_id
LEFT JOIN accounts_staged a ON s.account_id = a.account_id;

CREATE OR REPLACE VIEW support_tickets_clean AS
SELECT
    t.ticket_id,
    t.account_id,
    t.submitted_at,
    t.submitted_at::date AS submitted_date,
    t.closed_at,
    t.closed_at::date AS closed_date,
    t.resolution_time_hours,
    INITCAP(TRIM(t.priority)) AS priority,
    t.first_response_time_minutes,
    t.satisfaction_score,
    t.escalation_flag,
    -- Flag whether ticket occurred after account signup:
    (t.submitted_at::date >= a.signup_date) AS is_post_signup
FROM support_tickets_staged t
LEFT JOIN accounts_staged a ON t.account_id = a.account_id;

CREATE OR REPLACE VIEW churn_events_clean AS
SELECT
    churn_event_id,
    account_id,
    churn_date,
    INITCAP(REPLACE(TRIM(reason_code), '_', ' ')) AS reason_code,
    refund_amount_usd,
    preceding_upgrade_flag,
    preceding_downgrade_flag,
    is_reactivation,
    CASE 
        WHEN feedback_text IS NULL THEN 'No feedback given'
        ELSE UPPER(LEFT(TRIM(feedback_text), 1)) || LOWER(SUBSTRING(TRIM(feedback_text), 2))
    END AS feedback_text
FROM churn_events_staged;
