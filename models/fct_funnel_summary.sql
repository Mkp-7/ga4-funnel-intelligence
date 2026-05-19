-- models/fct_funnel_summary.sql
-- Clean funnel using browse_only as top of funnel
-- session_only (180 users) excluded as it's a data artifact

WITH stage_counts AS (
    SELECT
        funnel_stage,
        COUNT(*) AS users
    FROM {{ ref('fct_user_funnel') }}
    WHERE funnel_stage != '1_session_only'  -- exclude artifact
    GROUP BY funnel_stage
),

total AS (
    SELECT users AS top_of_funnel
    FROM stage_counts
    WHERE funnel_stage = '2_browse_only'
)

SELECT
    s.funnel_stage,
    s.users,
    ROUND(s.users * 100.0 / t.top_of_funnel, 1) AS pct_of_total,
    ROUND(100.0 - (s.users * 100.0 / t.top_of_funnel), 1) AS drop_off_pct,

    CASE funnel_stage
        WHEN '2_browse_only'    THEN '1. Viewed Product'
        WHEN '3_cart_abandoner' THEN '2. Added to Cart'
        WHEN '4_purchased'      THEN '3. Purchased'
    END AS stage_label,

    -- Stage order for correct sorting in Looker Studio
    CASE funnel_stage
        WHEN '2_browse_only'    THEN 1
        WHEN '3_cart_abandoner' THEN 2
        WHEN '4_purchased'      THEN 3
    END AS stage_order

FROM stage_counts s
CROSS JOIN total t
ORDER BY stage_order