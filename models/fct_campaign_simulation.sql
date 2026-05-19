-- models/fct_campaign_simulation.sql
WITH cart_abandoners AS (
    SELECT
        unified_id,
        first_seen,
        last_seen,
        total_sessions,
        days_since_last_visit,
        ga4_revenue,
        unified_segment
    FROM {{ ref('fct_user_identity') }}
    WHERE unified_segment = 'cold_abandoner'
),

split AS (
    SELECT
        *,
        CASE
            WHEN DATE(last_seen) < '2020-12-15'
            THEN 'campaign_group'
            ELSE 'control_group'
        END AS group_label
    FROM cart_abandoners
),

simulated AS (
    SELECT
        group_label,
        COUNT(*)                            AS total_abandoners,
        CASE
            WHEN group_label = 'campaign_group'
            THEN CAST(ROUND(COUNT(*) * 0.23) AS INT64)
            ELSE CAST(ROUND(COUNT(*) * 0.08) AS INT64)
        END                                 AS simulated_recoveries,
        CASE
            WHEN group_label = 'campaign_group'
            THEN CAST(ROUND(COUNT(*) * 0.23 * 42.11) AS INT64)
            ELSE CAST(ROUND(COUNT(*) * 0.08 * 42.11) AS INT64)
        END                                 AS simulated_revenue_recovered,
        ROUND(AVG(total_sessions), 1)       AS avg_sessions,
        ROUND(AVG(days_since_last_visit), 0) AS avg_days_inactive
    FROM split
    GROUP BY group_label
)

SELECT
    group_label,
    CAST(total_abandoners AS FLOAT64)            AS total_abandoners,
    CAST(simulated_recoveries AS FLOAT64)        AS simulated_recoveries,
    CAST(simulated_revenue_recovered AS FLOAT64) AS simulated_revenue_recovered,
    CAST(avg_sessions AS FLOAT64)                AS avg_sessions,
    CAST(avg_days_inactive AS FLOAT64)           AS avg_days_inactive,
    ROUND(simulated_recoveries * 100.0 / total_abandoners, 1) AS recovery_rate_pct,
    ROUND((simulated_recoveries * 100.0 / total_abandoners) - 8.0, 1) AS lift_over_control_pct
FROM simulated