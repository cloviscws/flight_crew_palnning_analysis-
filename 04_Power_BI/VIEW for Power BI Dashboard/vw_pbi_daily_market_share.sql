CREATE OR ALTER VIEW dbo.vw_pbi_daily_market_share AS
SELECT
    flight_date,
    COUNT(*) AS total_airport_deps,
    SUM(CASE WHEN airline = 'HKE' THEN 1 ELSE 0 END) AS hke_deps,
    SUM(CASE WHEN airline = 'HKE' AND status_type = 'Cancelled' THEN 1 ELSE 0 END) AS hke_cancelled,
    CAST(
        100.0 * SUM(CASE WHEN airline = 'HKE' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0)
        AS DECIMAL(5,2)
    ) AS hke_share_pct
FROM dbo.vw_flight_delays_no_duplicated_flights
GROUP BY flight_date;
GO