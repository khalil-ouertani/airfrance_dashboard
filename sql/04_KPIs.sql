-- % de vol réalisés avec un départ à l'heure sur l'année
CREATE OR REPLACE VIEW v_pct_dep_on_time_year AS
SELECT
    year,
    ROUND(
        100.0 * SUM(CASE WHEN is_cancelled = 0 AND dep_on_time = 1 THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN is_cancelled = 0 THEN 1 ELSE 0 END), 0),
        2
    ) AS pct_dep_on_time
FROM flights_enriched
GROUP BY year
ORDER BY year;

-- Retard moyen à l'arrivée par type avion
CREATE OR REPLACE VIEW v_avg_arr_delay_by_aircraft_type AS
SELECT
    AIRCRAFT_TYPE,
    ROUND(AVG(arr_delay_min), 2) AS avg_arr_delay_min,
    COUNT(*) AS flights_count
FROM flights_enriched
WHERE is_cancelled = 0
GROUP BY AIRCRAFT_TYPE
ORDER BY avg_arr_delay_min DESC;

-- Le top 3 des causes retard sur les vols nationaux
CREATE OR REPLACE VIEW top_causes_dom AS
SELECT
  delay1_label AS cause,
  COUNT(*) AS nb_occurrences
FROM flights_enriched
WHERE is_cancelled = 0
  AND dep_country = arr_country
  AND delay1_label IS NOT NULL
GROUP BY delay1_label
ORDER BY nb_occurrences DESC
LIMIT 3;
