--rank the average dealy minutes from different airlines

SELECT
    airline,
    COUNT(delay_minutes_floor_zero) AS departed_flights,
    ROUND(AVG(CAST(delay_minutes_floor_zero AS FLOAT)), 2) AS avg_delay_minutes,
    DENSE_RANK() OVER (ORDER BY ROUND(AVG(CAST(delay_minutes_floor_zero AS FLOAT)), 2) DESC) AS rank_delay_minutes
FROM vw_flight_delays_no_duplicated_flights
GROUP BY airline;

