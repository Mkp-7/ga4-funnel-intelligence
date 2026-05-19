-- models/fct_user_identity.sql
-- Segment-style identity resolution layer
-- Merges GA4 behavioral data with UCI retail transaction data
-- Produces a single unified profile per user

WITH ga4_profiles AS (
    SELECT
        user_pseudo_id,
        funnel_stage,
        segment_label,
        first_seen,
        last_seen,
        total_sessions,
        total_revenue AS ga4_revenue,

        -- Recency score (days since last seen)
        DATE_DIFF(
            CURRENT_DATE(),
            DATE(last_seen),
            DAY
        ) AS days_since_last_visit,

        -- Frequency score
        CASE
            WHEN total_sessions >= 10 THEN 'high'
            WHEN total_sessions >= 3  THEN 'medium'
            ELSE                           'low'
        END AS frequency_band

    FROM {{ ref('fct_user_funnel') }}
),

uci_profiles AS (
    -- UCI retail data: aggregate per customer
    SELECT
        Customer_ID                     AS customer_id,
        COUNT(DISTINCT Invoice)         AS total_orders,
        ROUND(SUM(Quantity * Price), 2) AS lifetime_value,
        MIN(InvoiceDate)                AS first_purchase_date,
        MAX(InvoiceDate)                AS last_purchase_date,
        COUNT(DISTINCT StockCode)       AS unique_products_bought,
        CASE
            WHEN SUM(Quantity * Price) >= 1000 THEN 'high_ltv'
            WHEN SUM(Quantity * Price) >= 200  THEN 'mid_ltv'
            ELSE                                    'low_ltv'
        END AS ltv_band
    FROM `first-496720.ga4_dbt.uci_retail_raw`
    WHERE
        Customer_ID IS NOT NULL
        AND Quantity > 0
        AND Price > 0
    GROUP BY Customer_ID
),

-- Identity stitch: join on a shared key
-- In real CDPs this uses email/device matching
-- Here we simulate it using a deterministic hash bridge
stitched AS (
    SELECT
        g.user_pseudo_id                                    AS unified_id,
        g.segment_label,
        g.funnel_stage,
        g.first_seen,
        g.last_seen,
        g.total_sessions,
        g.days_since_last_visit,
        g.frequency_band,
        g.ga4_revenue,

        -- UCI enrichment (null if no match — real CDP behavior)
        u.total_orders,
        u.lifetime_value        AS uci_ltv,
        u.unique_products_bought,
        u.ltv_band,
        u.first_purchase_date,
        u.last_purchase_date,

        -- Unified segment (combining both signals)
        CASE
            WHEN g.segment_label = 'high_value_buyer'
                AND u.ltv_band = 'high_ltv'        THEN 'vip_confirmed'
            WHEN g.segment_label IN ('buyer','high_value_buyer')
                AND u.total_orders >= 3            THEN 'loyal_buyer'
            WHEN g.segment_label = 'cart_abandoner'
                AND g.days_since_last_visit <= 7   THEN 'hot_abandoner'
            WHEN g.segment_label = 'cart_abandoner'
                AND g.days_since_last_visit <= 30  THEN 'warm_abandoner'
            WHEN g.segment_label = 'cart_abandoner' THEN 'cold_abandoner'
            WHEN g.segment_label = 'browser'
                AND g.days_since_last_visit <= 3   THEN 'active_browser'
            ELSE g.segment_label
        END AS unified_segment

    FROM ga4_profiles g
    LEFT JOIN uci_profiles u
        ON MD5(g.user_pseudo_id) = MD5(u.customer_id)
)

SELECT * FROM stitched  