--Route-Level Expansion & Crew / Sim Planning Proxy

WITH RouteComparison AS (
    SELECT
        destination,
        SUM(CASE WHEN airline = 'HKE' THEN 1 ELSE 0 END) AS hke_weekly_flights,
        COUNT(*) AS all_airlines_weekly_flights,
        COUNT(DISTINCT airline) AS competing_airlines_cnt,
        CAST(AVG(CASE WHEN airline = 'HKE' AND status_type = 'Dep' THEN delay_minutes_floor_zero END) AS DECIMAL(6,2)) AS hke_avg_delay_mins
    FROM vw_flight_delays_no_duplicated_flights
    GROUP BY destination
)
SELECT
    destination,
    hke_weekly_flights,
    all_airlines_weekly_flights,
    competing_airlines_cnt,
    CAST(100.0 * hke_weekly_flights / NULLIF(all_airlines_weekly_flights, 0) AS DECIMAL(5,2)) AS hke_route_share_pct,
    hke_avg_delay_mins,
    DENSE_RANK() OVER (ORDER BY hke_weekly_flights DESC, destination ASC) AS hke_route_volume_rank
FROM RouteComparison
WHERE hke_weekly_flights > 0
ORDER BY hke_route_volume_rank, destination;