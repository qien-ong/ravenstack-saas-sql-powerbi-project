# RavenStack SaaS Analytics: PostgreSQL Data Engineering & Cleaning Pipeline

An end-to-end SQL data ingestion, validation, and modeling pipeline built in **PostgreSQL** to prepare the **RavenStack B2B SaaS Dataset** (33,100 total records across 5 relational tables) for downstream business intelligence and DAX modeling in **Power BI**.

---

## 📊 Dataset Overview

The dataset models a B2B SaaS product lifecycle across five core entities:

| Table | Row Count | Grain / Primary Key | Description |
| :--- | :---: | :--- | :--- |
| **`accounts`** | 500 | 1 row per company (`account_id`) | Customer firmographics, signup dates, initial plan tiers, and churn flags. |
| **`subscriptions`** | 5,000 | 1 row per subscription instance (`subscription_id`) | Plan tiers, seat counts, MRR/ARR amounts, billing frequency, and lifecycle dates. |
| **`feature_usage`** | 25,000 | 1 row per usage event (`id` surrogate PK) | Product interaction logs, session counts, durations, errors, and beta feature flags. |
| **`support_tickets`** | 2,000 | 1 row per support ticket (`ticket_id`) | Ticket timestamps, resolution times, priority levels, escalations, and CSAT scores. |
| **`churn_events`** | 600 | 1 row per churn event (`churn_event_id`) | Churn dates, reason codes, refunds, reactivations, and qualitative customer feedback. |

---

## 🗂️ Repository Structure

1. **`01_setup_and_import.sql`** *(Schema Creation & Bulk Ingestion)*
   * Drops and recreates normalized PostgreSQL tables in foreign-key dependency order (`accounts` → `subscriptions` → `feature_usage`, `support_tickets`, `churn_events`).
   * Implements a `BIGSERIAL` surrogate primary key (`id`) on `feature_usage` to safely ingest all 25,000 rows without primary key collision failures.
   * Bulk-loads raw CSV files via `\copy`, casts decimal `satisfaction_score` values (`4.0`–`5.0`) into `SMALLINT`, and builds lookup indexes on all foreign keys.

2. **`02_data_validation_and_audit.sql`** *(Staging & Quality Auditing)*
   * Clones raw tables into `*_staged` tables (`LIKE ... INCLUDING ALL`) to keep source data immutable.
   * Audits row grain, primary/natural key uniqueness, pseudo-null strings across all text columns, categorical consistency, numerical bounds (`MRR * 12 = ARR`, seat counts, CSAT ranges), and cross-table date logic.

3. **`03_clean_views.sql`** *(Presentation Layer for Power BI)*
   * Creates five non-destructive `*_clean` views (`accounts_clean`, `subscriptions_clean`, `feature_usage_clean`, `support_tickets_clean`, `churn_events_clean`) ready for direct import into Power BI.

---

## 🔍 Key Data Quality Findings & Engineering Decisions

Running comprehensive SQL audits uncovered several critical data anomalies—including discrepancies between the dataset's source documentation and actual table behavior:

* **1. Primary Key Collisions in `feature_usage` (`usage_id`):**
  * **Finding:** Out of 25,000 usage rows, only 24,979 unique `usage_id` strings existed (21 colliding IDs). Inspection showed that colliding rows belonged to completely different `subscription_id`s with distinct usage counts and durations—indicating truncated hash collisions rather than duplicate records.
  * **Resolution:** Preserved all 25,000 events and promoted the surrogate `BIGSERIAL` `id` column as `usage_id` in `feature_usage_clean` so Power BI maintains a clean `1-to-Many` relationship without data loss.

* **2. Synthetic Timeline Drift in Child Event Tables:**
  * **Finding:** While core account and subscription timelines (`signup_date ≤ start_date ≤ churn_date`) were valid, **52.8% of `feature_usage` rows (13,198 / 25,000)** and **53.9% of `support_tickets` rows (1,077 / 2,000)** had timestamps predating the parent account's `signup_date` (generated uniformly across the 2023–2024 calendar window).
  * **Resolution:** Rather than deleting over half the telemetry dataset, added an `is_post_signup` boolean flag to both `feature_usage_clean` and `support_tickets_clean` so Power BI measures can toggle between full telemetry volume and strictly post-signup cohorts.

* **3. SCD Type 2 / Multi-Subscription Lifecycle Modeling:**
  * **Finding:** `subscriptions_staged` contains same-day and 1-day subscription records where customers upgraded, downgraded, or adjusted seat counts mid-cycle, alongside parallel departmental subscriptions.
  * **Resolution:** Added an `is_currently_active` boolean flag (`end_date IS NULL`) in `subscriptions_clean` to prevent double-counting active MRR/ARR in Power BI while retaining full historical state changes.

* **4. Standardization & Null Handling:**
  * **Finding:** A full scan for pseudo-nulls (`''`, `'null'`, `'N/A'`, `'nan'`, `'-'`) confirmed zero fake nulls across all text columns; the 148 missing values in `churn_events.feedback_text` were genuine SQL `NULL`s.
  * **Resolution:** Standardized categorical dimensions to Title Case (`INITCAP`), formatted `churn_events.feedback_text` to Sentence Case (replacing `NULL` with `'No feedback given'` for clean dashboard visuals), and normalized `feature_name` and `reason_code` underscores into readable spaces.

---

## 🛠️ Tech Stack

* **Database:** PostgreSQL 19 (`psql` & pgAdmin 4)
* **BI & Visualization (Next Phase):** Power BI Desktop (Star Schema modeling & DAX)
