-- models/stg_ga4_events.sql
-- This is your GA4 staging model — flattens the raw nested data

SELECT
    user_pseudo_id,
    event_name,
    TIMESTAMP_MICROS(event_timestamp) AS event_time,
    event_date,

    -- Extract session ID from nested event_params
    (SELECT value.int_value
     FROM UNNEST(event_params)
     WHERE key = 'ga_session_id') AS session_id,

    -- Extract page URL
    (SELECT value.string_value
     FROM UNNEST(event_params)
     WHERE key = 'page_location') AS page_url,

    -- Extract engagement time
    (SELECT value.int_value
     FROM UNNEST(event_params)
     WHERE key = 'engagement_time_msec') AS engagement_time_msec,

    -- Purchase revenue (only populated for purchase events)
    ecommerce.purchase_revenue AS revenue,

    -- Device and geography
    device.category AS device_category,
    device.operating_system AS os,
    geo.country AS country

FROM
    `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`

WHERE
    event_name IN ('session_start', 'page_view', 'add_to_cart', 'purchase')