
CREATE TABLE accounts_staged (LIKE accounts INCLUDING ALL);

INSERT INTO accounts_staged
SELECT *
FROM accounts;

CREATE TABLE churn_events_staged (LIKE churn_events INCLUDING ALL);

INSERT INTO churn_events_staged
SELECT *
FROM churn_events;

CREATE TABLE feature_usage_staged (LIKE feature_usage INCLUDING ALL);

INSERT INTO feature_usage_staged
SELECT *
FROM feature_usage;

CREATE TABLE subscriptions_staged (LIKE subscriptions INCLUDING ALL);

INSERT INTO subscriptions_staged
SELECT *
FROM subscriptions;

CREATE TABLE support_tickets_staged (LIKE support_tickets INCLUDING ALL);

INSERT INTO support_tickets_staged
SELECT *
FROM support_tickets;

-- -----------------------------------------------------------------------------
-- STEP 1: ROW GRAIN & SCHEMA
-- -----------------------------------------------------------------------------

-- 1.1 Check total row counts and distinct primary/business key counts per staged table to confirm grain
SELECT 'accounts_staged' AS table_name, 
COUNT(*) AS total_rows, 
COUNT(DISTINCT account_id) AS distinct_key_count 

FROM accounts_staged

UNION ALL
SELECT 'subscriptions_staged',
COUNT(*), 
COUNT(DISTINCT subscription_id) FROM subscriptions_staged

UNION ALL
SELECT 'feature_usage_staged',
COUNT(*), 
COUNT(DISTINCT usage_id) FROM feature_usage_staged

UNION ALL

SELECT 'support_tickets_staged',
COUNT(*), 
COUNT(DISTINCT ticket_id) FROM support_tickets_staged

UNION ALL
SELECT 'churn_events_staged',
COUNT(*), 
COUNT(DISTINCT churn_event_id) FROM churn_events_staged;

-- -----------------------------------------------------------------------------
-- STEP 2: DEDUPLICATION AUDIT
-- -----------------------------------------------------------------------------

-- 2.1 Preview duplicate usage_id rows in feature_usage_staged
WITH ranked_usage AS (
    SELECT
        id,
        usage_id,
        subscription_id,
        usage_date,
        feature_name,
        usage_count,
        usage_duration_secs,
        error_count,
        is_beta_feature,
        COUNT(*) OVER (PARTITION BY usage_id) AS cnt
    FROM feature_usage_staged
)
SELECT *
FROM ranked_usage
WHERE cnt > 1
ORDER BY usage_id, id;

-- 2.2 Check candidate natural keys for hidden semantic duplicates
SELECT 'accounts_staged (account_name)' AS natural_key, COUNT(*) AS dup_groups
FROM (
	SELECT account_name 
	FROM accounts_staged 
	GROUP BY account_name 
	HAVING COUNT(*) > 1) t
UNION ALL
SELECT 'subscriptions_staged (account_id, start_date, plan_tier)', COUNT(*)
FROM (	
	SELECT account_id, start_date, plan_tier 
	FROM subscriptions_staged 
	GROUP BY account_id, start_date, plan_tier 
	HAVING COUNT(*) > 1) t
UNION ALL
SELECT 'feature_usage_staged (subscription_id, usage_date, feature_name)', COUNT(*)
FROM (
	SELECT subscription_id, usage_date, feature_name 
	FROM feature_usage_staged 
	GROUP BY subscription_id, usage_date, feature_name 
	HAVING COUNT(*) > 1) t
UNION ALL
SELECT 'support_tickets_staged (account_id, submitted_at, priority)', COUNT(*)
FROM (
	SELECT account_id, submitted_at, priority 
	FROM support_tickets_staged 
	GROUP BY account_id, submitted_at, priority 
	HAVING COUNT(*) > 1) t
UNION ALL
SELECT 'churn_events_staged (account_id, churn_date)', COUNT(*)
FROM (
	SELECT account_id, churn_date 
	FROM churn_events_staged 
	GROUP BY account_id, churn_date 
	HAVING COUNT(*) > 1) t;

SELECT *
FROM subscriptions_staged;

-- 2.3 Preview duplicate natural-key rows in feature_usage_staged (same subscription_id, usage_date, feature_name)
WITH ranked_nat AS (
    SELECT
        id,
        usage_id,
        subscription_id,
        usage_date,
        feature_name,
        usage_count,
        usage_duration_secs,
        error_count,
        COUNT(*) OVER (PARTITION BY subscription_id, usage_date, feature_name) AS cnt
    FROM feature_usage_staged
)
SELECT *
FROM ranked_nat
WHERE cnt > 1
ORDER BY subscription_id, usage_date, feature_name, id;

-- -----------------------------------------------------------------------------
-- STEP 3: MISSING & PLACEHOLDER VALUES
-- -----------------------------------------------------------------------------

-- 3.1 Find nulls/pseudo-nulls in all columns
SELECT 'accounts_staged' AS table_name, 'account_id' AS column_name, COALESCE(quote_literal(account_id), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.accounts_staged
         WHERE account_id IS NULL
            OR TRIM(account_id) = ''
            OR LOWER(TRIM(account_id)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'accounts_staged' AS table_name, 'account_name' AS column_name, COALESCE(quote_literal(account_name), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.accounts_staged
         WHERE account_name IS NULL
            OR TRIM(account_name) = ''
            OR LOWER(TRIM(account_name)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'accounts_staged' AS table_name, 'industry' AS column_name, COALESCE(quote_literal(industry), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.accounts_staged
         WHERE industry IS NULL
            OR TRIM(industry) = ''
            OR LOWER(TRIM(industry)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'accounts_staged' AS table_name, 'country' AS column_name, COALESCE(quote_literal(country), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.accounts_staged
         WHERE country IS NULL
            OR TRIM(country) = ''
            OR LOWER(TRIM(country)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'accounts_staged' AS table_name, 'referral_source' AS column_name, COALESCE(quote_literal(referral_source), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.accounts_staged
         WHERE referral_source IS NULL
            OR TRIM(referral_source) = ''
            OR LOWER(TRIM(referral_source)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'accounts_staged' AS table_name, 'plan_tier' AS column_name, COALESCE(quote_literal(plan_tier), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.accounts_staged
         WHERE plan_tier IS NULL
            OR TRIM(plan_tier) = ''
            OR LOWER(TRIM(plan_tier)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'churn_events_staged' AS table_name, 'churn_event_id' AS column_name, COALESCE(quote_literal(churn_event_id), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.churn_events_staged
         WHERE churn_event_id IS NULL
            OR TRIM(churn_event_id) = ''
            OR LOWER(TRIM(churn_event_id)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'churn_events_staged' AS table_name, 'account_id' AS column_name, COALESCE(quote_literal(account_id), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.churn_events_staged
         WHERE account_id IS NULL
            OR TRIM(account_id) = ''
            OR LOWER(TRIM(account_id)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'churn_events_staged' AS table_name, 'reason_code' AS column_name, COALESCE(quote_literal(reason_code), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.churn_events_staged
         WHERE reason_code IS NULL
            OR TRIM(reason_code) = ''
            OR LOWER(TRIM(reason_code)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'churn_events_staged' AS table_name, 'feedback_text' AS column_name, COALESCE(quote_literal(feedback_text), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.churn_events_staged
         WHERE feedback_text IS NULL
            OR TRIM(feedback_text) = ''
            OR LOWER(TRIM(feedback_text)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'feature_usage_staged' AS table_name, 'usage_id' AS column_name, COALESCE(quote_literal(usage_id), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.feature_usage_staged
         WHERE usage_id IS NULL
            OR TRIM(usage_id) = ''
            OR LOWER(TRIM(usage_id)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'feature_usage_staged' AS table_name, 'subscription_id' AS column_name, COALESCE(quote_literal(subscription_id), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.feature_usage_staged
         WHERE subscription_id IS NULL
            OR TRIM(subscription_id) = ''
            OR LOWER(TRIM(subscription_id)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'feature_usage_staged' AS table_name, 'feature_name' AS column_name, COALESCE(quote_literal(feature_name), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.feature_usage_staged
         WHERE feature_name IS NULL
            OR TRIM(feature_name) = ''
            OR LOWER(TRIM(feature_name)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'subscriptions_staged' AS table_name, 'subscription_id' AS column_name, COALESCE(quote_literal(subscription_id), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.subscriptions_staged
         WHERE subscription_id IS NULL
            OR TRIM(subscription_id) = ''
            OR LOWER(TRIM(subscription_id)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'subscriptions_staged' AS table_name, 'account_id' AS column_name, COALESCE(quote_literal(account_id), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.subscriptions_staged
         WHERE account_id IS NULL
            OR TRIM(account_id) = ''
            OR LOWER(TRIM(account_id)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'subscriptions_staged' AS table_name, 'plan_tier' AS column_name, COALESCE(quote_literal(plan_tier), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.subscriptions_staged
         WHERE plan_tier IS NULL
            OR TRIM(plan_tier) = ''
            OR LOWER(TRIM(plan_tier)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'subscriptions_staged' AS table_name, 'billing_frequency' AS column_name, COALESCE(quote_literal(billing_frequency), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.subscriptions_staged
         WHERE billing_frequency IS NULL
            OR TRIM(billing_frequency) = ''
            OR LOWER(TRIM(billing_frequency)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'support_tickets_staged' AS table_name, 'ticket_id' AS column_name, COALESCE(quote_literal(ticket_id), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.support_tickets_staged
         WHERE ticket_id IS NULL
            OR TRIM(ticket_id) = ''
            OR LOWER(TRIM(ticket_id)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'support_tickets_staged' AS table_name, 'account_id' AS column_name, COALESCE(quote_literal(account_id), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.support_tickets_staged
         WHERE account_id IS NULL
            OR TRIM(account_id) = ''
            OR LOWER(TRIM(account_id)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
UNION ALL
SELECT 'support_tickets_staged' AS table_name, 'priority' AS column_name, COALESCE(quote_literal(priority), 'NULL') AS found_value, COUNT(*) AS total_rows
         FROM public.support_tickets_staged
         WHERE priority IS NULL
            OR TRIM(priority) = ''
            OR LOWER(TRIM(priority)) IN ('null', 'none', 'n/a', 'na', 'nan', 'unknown', 'undefined', '-', '--', '?', 'missing', 'tbd', 'other')
         GROUP BY 1, 2, 3
ORDER BY table_name, column_name, total_rows DESC;

-- 3.2 Check for distinct values of columns
SELECT 'accounts.industry' AS col, industry AS val, COUNT(*) FROM accounts_staged GROUP BY 2
UNION ALL
SELECT 'accounts.country', country, COUNT(*) FROM accounts_staged GROUP BY 2
UNION ALL
SELECT 'accounts.referral_source', referral_source, COUNT(*) FROM accounts_staged GROUP BY 2
UNION ALL
SELECT 'accounts.plan_tier', plan_tier, COUNT(*) FROM accounts_staged GROUP BY 2
UNION ALL
SELECT 'subscriptions.plan_tier', plan_tier, COUNT(*) FROM subscriptions_staged GROUP BY 2
UNION ALL
SELECT 'subscriptions.billing_frequency', billing_frequency, COUNT(*) FROM subscriptions_staged GROUP BY 2
UNION ALL
SELECT 'support_tickets.priority', priority, COUNT(*) FROM support_tickets_staged GROUP BY 2
UNION ALL
SELECT 'churn_events.reason_code', reason_code, COUNT(*) FROM churn_events_staged GROUP BY 2
ORDER BY 1, 2;

-- 3.3 Logic check for dates within tables
WITH checks AS (
    SELECT 'subscriptions: end_date < start_date' AS check_name, COUNT(*) AS bad_rows
    FROM subscriptions_staged
    WHERE end_date < start_date
    UNION ALL
    SELECT 'subscriptions: start_date < signup_date', COUNT(*)
    FROM subscriptions_staged s
    JOIN accounts_staged a ON s.account_id = a.account_id
    WHERE s.start_date < a.signup_date
    UNION ALL
    SELECT 'support_tickets: closed_at < submitted_at', COUNT(*)
    FROM support_tickets_staged
    WHERE closed_at < submitted_at
    UNION ALL
    SELECT 'churn_events: churn_date < signup_date', COUNT(*)
    FROM churn_events_staged c
    JOIN accounts_staged a ON c.account_id = a.account_id
    WHERE c.churn_date < a.signup_date
)
SELECT * FROM checks;

-- 3.4 Logic check for inter-table dates
SELECT 'subscriptions: end_date < start_date' AS check_name, COUNT(*) AS bad_rows
FROM subscriptions_staged
WHERE end_date < start_date
UNION ALL
SELECT 'subscriptions: start_date < account signup_date', COUNT(*)
FROM subscriptions_staged s
JOIN accounts_staged a ON s.account_id = a.account_id
WHERE s.start_date < a.signup_date
UNION ALL
SELECT 'feature_usage: usage_date outside subscription window', COUNT(*)
FROM feature_usage_staged f
JOIN subscriptions_staged s ON f.subscription_id = s.subscription_id
WHERE f.usage_date < s.start_date 
   OR (s.end_date IS NOT NULL AND f.usage_date > s.end_date)
UNION ALL
SELECT 'support_tickets: closed_at < submitted_at', COUNT(*)
FROM support_tickets_staged
WHERE closed_at < submitted_at
UNION ALL
SELECT 'churn_events: churn_date < account signup_date', COUNT(*)
FROM churn_events_staged c
JOIN accounts_staged a ON c.account_id = a.account_id
WHERE c.churn_date < a.signup_date;

-- 3.5 Investigate how many usage rows occur before subscriptions/accounts were created
SELECT 
    COUNT(*) AS total_usage_rows,
    COUNT(*) FILTER (WHERE f.usage_date < s.start_date) AS before_sub_start,
    COUNT(*) FILTER (WHERE f.usage_date < a.signup_date) AS before_account_signup
FROM feature_usage_staged f
JOIN subscriptions_staged s ON f.subscription_id = s.subscription_id
JOIN accounts_staged a ON s.account_id = a.account_id;

SELECT 
    'support_tickets: before signup' AS check_name,
    COUNT(*) FILTER (WHERE t.submitted_at::date < a.signup_date) AS flagged_rows,
    COUNT(*) AS total_rows
FROM support_tickets_staged t
JOIN accounts_staged a ON t.account_id = a.account_id
UNION ALL
SELECT 
    'support_tickets: closed before submitted',
    COUNT(*) FILTER (WHERE closed_at < submitted_at),
    COUNT(*)
FROM support_tickets_staged
UNION ALL
SELECT 
    'churn_events: before signup',
    COUNT(*) FILTER (WHERE c.churn_date < a.signup_date),
    COUNT(*)
FROM churn_events_staged c
JOIN accounts_staged a ON c.account_id = a.account_id;

-- 3.6 Investigate how many usage rows occur before subscriptions were created that are
-- atrributed to the same account
SELECT COUNT(*) AS matches_another_sub_on_same_account
FROM feature_usage_staged f
JOIN subscriptions_staged s_orig ON f.subscription_id = s_orig.subscription_id
WHERE (f.usage_date < s_orig.start_date OR f.usage_date > s_orig.end_date)
  AND EXISTS (
      SELECT 1
      FROM subscriptions_staged s_other
      WHERE s_other.account_id = s_orig.account_id
        AND f.usage_date >= s_other.start_date
        AND (s_other.end_date IS NULL OR f.usage_date <= s_other.end_date)
  );

-- 3.7 Final number checks
WITH num_checks AS (
    SELECT 'subscriptions: seats <= 0 or mrr/arr < 0' AS check_name, COUNT(*) AS bad_rows
    FROM subscriptions_staged
    WHERE seats <= 0 OR mrr_amount < 0 OR arr_amount < 0
    UNION ALL
    SELECT 'subscriptions: arr != mrr * 12', COUNT(*)
    FROM subscriptions_staged
    WHERE ROUND(arr_amount, 2) <> ROUND(mrr_amount * 12, 2)
    UNION ALL
    SELECT 'subscriptions: trial with mrr > 0', COUNT(*)
    FROM subscriptions_staged
    WHERE is_trial = TRUE AND mrr_amount > 0
    UNION ALL
    SELECT 'feature_usage: negative counts/duration', COUNT(*)
    FROM feature_usage_staged
    WHERE usage_count < 0 OR usage_duration_secs < 0 OR error_count < 0
    UNION ALL
    SELECT 'support_tickets: score outside 1-5', COUNT(*)
    FROM support_tickets_staged
    WHERE satisfaction_score IS NOT NULL AND (satisfaction_score < 1 OR satisfaction_score > 5)
    UNION ALL
    SELECT 'churn_events: negative refund', COUNT(*)
    FROM churn_events_staged
    WHERE refund_amount_usd < 0
)
SELECT * FROM num_checks;