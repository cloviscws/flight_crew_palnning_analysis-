--Daily Network & Crew Utilization Load
--Shows daily departure volume, HK Express (HKE) share of airport departures, 
--and peak departure hours—useful for spotting crew wave peaks and standby/reserve pressure.


WITH DailyTotals AS (
    SELECT
        flight_date,
        COUNT(*) AS total_airport_deps,
        SUM(CASE WHEN airline = 'HKE' THEN 1 ELSE 0 END) AS hke_deps,
        SUM(CASE WHEN airline = 'HKE' AND status_type = 'Cancelled' THEN 1 ELSE 0 END) AS hke_cancelled
    FROM vw_flight_delays_no_duplicated_flights
    GROUP BY flight_date
)
SELECT
    flight_date,
    hke_deps,
    total_airport_deps,
    CAST(100.0 * hke_deps / NULLIF(total_airport_deps, 0) AS DECIMAL(5,2)) AS hke_share_pct,
    hke_cancelled,
    SUM(hke_deps) OVER (ORDER BY flight_date ROWS UNBOUNDED PRECEDING) AS cumulative_7d_hke_deps
FROM DailyTotals
ORDER BY flight_date;