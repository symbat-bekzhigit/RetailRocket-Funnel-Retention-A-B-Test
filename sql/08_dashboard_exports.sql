COPY (
    SELECT *
    FROM funnel_summary
    ORDER BY stage_order
) TO 'exports/funnel.csv' (HEADER, DELIMITER ',');

COPY (
    SELECT
        bucket_order,
        depth_bucket,
        visitors,
        pct_of_visitors,
        carted,
        cart_rate_pct
    FROM depth_summary
    ORDER BY bucket_order
) TO 'exports/depth.csv' (HEADER, DELIMITER ',');

COPY (
    SELECT
        cohort_week,
        week_num,
        cohort_size,
        active_visitors,
        retention_pct,
        is_partial_cohort_week
    FROM weekly_cohorts
    ORDER BY cohort_week, week_num
) TO 'exports/cohorts.csv' (HEADER, DELIMITER ',');

COPY (
    WITH cart_stats AS (
        SELECT
            'Session 1 Cart Status' AS segment_type,
            had_cart_s1 + 1 AS segment_order,
            CASE WHEN had_cart_s1 = 0 THEN 'No cart in S1' ELSE 'Cart in S1' END AS segment_label,
            COUNT(*) AS visitors,
            ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_visitors,
            SUM(returned_7d) AS returned,
            ROUND(100.0 * SUM(returned_7d) / SUM(SUM(returned_7d)) OVER (), 2) AS pct_of_returners,
            ROUND(100.0 * SUM(returned_7d) / COUNT(*), 2) AS return_7d_pct
        FROM first_session_retention
        GROUP BY had_cart_s1
    ),
    depth_stats AS (
        SELECT
            'Session 1 Items Viewed' AS segment_type,
            s1_depth_order + 1 AS segment_order,
            CASE WHEN s1_depth_bucket = '0' THEN '0 (no view)' ELSE s1_depth_bucket END AS segment_label,
            COUNT(*) AS visitors,
            ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_visitors,
            SUM(returned_7d) AS returned,
            ROUND(100.0 * SUM(returned_7d) / SUM(SUM(returned_7d)) OVER (), 2) AS pct_of_returners,
            ROUND(100.0 * SUM(returned_7d) / COUNT(*), 2) AS return_7d_pct
        FROM first_session_retention
        GROUP BY s1_depth_order, s1_depth_bucket
    )
    SELECT * FROM cart_stats
    UNION ALL
    SELECT * FROM depth_stats
    ORDER BY segment_type, segment_order
) TO 'exports/first_session_return.csv' (HEADER, DELIMITER ',');