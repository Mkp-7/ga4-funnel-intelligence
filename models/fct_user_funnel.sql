-- models/fct_user_funnel.sql
-- Assigns each user to their deepest funnel stage
-- This is the Segment-style user profile table

WITH user_events AS (
    SELECT
        user_pseudo_id,
        MAX(CASE WHEN event_name = 'session_start' THEN 1 ELSE 0 END) AS has_session,
        MAX(CASE WHEN event_name = 'page_view'     THEN 1 ELSE 0 END) AS has_pageview,
        MAX(CASE WHEN event_name = 'add_to_cart'   THEN 1 ELSE 0 END) AS has_cart,
        MAX(CASE WHEN event_name = 'purchase'      THEN 1 ELSE 0 END) AS has_purchase,
        MIN(event_time) AS first_seen,
        MAX(event_time) AS last_seen,
        COUNT(DISTINCT session_id) AS total_sessions,
        SUM(revenue) AS total_revenue
    FROM {{ ref('stg_ga4_events') }}
    GROUP BY user_pseudo_id
)

SELECT
    user_pseudo_id,
    first_seen,
    last_seen,
    total_sessions,
    ROUND(COALESCE(total_revenue, 0), 2) AS total_revenue,

    -- Deepest funnel stage reached
    CASE
        WHEN has_purchase = 1 THEN '4_purchased'
        WHEN has_cart     = 1 THEN '3_cart_abandoner'
        WHEN has_pageview = 1 THEN '2_browse_only'
        ELSE                       '1_session_only'
    END AS funnel_stage,

    -- Klaviyo-style segment label
    CASE
        WHEN has_purchase = 1 AND total_revenue > 100 THEN 'high_value_buyer'
        WHEN has_purchase = 1                         THEN 'buyer'
        WHEN has_cart     = 1                         THEN 'cart_abandoner'
        WHEN has_pageview = 1                         THEN 'browser'
        ELSE                                               'ghost_session'
    END AS segment_label

FROM user_events