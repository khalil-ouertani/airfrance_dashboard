CREATE OR REPLACE TABLE flights_enriched AS
SELECT
       -- Identification du vol
    al.LIB_CIE_FRA,
    m.FLIGHT_NUMBER,
    a.AIRCRAFT_TYPE,

       -- Aéroports de départ
    m.LEG_SCH_DEP_AIRPORT,
    dep.AIRPORT_NAME AS dep_airport_name,
    dep.CITY_NAME AS dep_city,
    dep.COUNTRY_NAME AS dep_country,
    dep.geo_code AS dep_geo_code,

    -- Aéroports d'arrviée
    m.LEG_SCH_ARR_AIRPORT,
    arr.AIRPORT_NAME AS arr_airport_name,
    arr.CITY_NAME AS arr_city,
    arr.COUNTRY_NAME AS arr_country,
    arr.geo_code AS arr_geo_code,

    (m.LEG_SCH_DEP_AIRPORT || '-' || m.LEG_SCH_ARR_AIRPORT) AS route_code,
    (dep.CITY_NAME || '-' || arr.CITY_NAME) AS route_name,

    -- Horaires
    m.LEG_SCH_DEP_DATE_UTC,
    m.LEG_SCH_DEP_TIME_UTC,
    m.LEG_ACT_DEP_DATE_UTC,
    m.LEG_ACT_DEP_TIME_UTC,

    m.LEG_SCH_ARR_DATE_UTC,
    m.LEG_SCH_ARR_TIME_UTC,
    m.LEG_ACT_ARR_DATE_UTC,
    m.LEG_ACT_ARR_TIME_UTC,

    -- Colonnes temporelles calculées
    CASE
        WHEN m.LEG_ACT_DEP_DATE_UTC IS NOT NULL AND m.LEG_ACT_DEP_TIME_UTC IS NOT NULL
        THEN DATE_DIFF(
                 'minute',
                 CAST(m.LEG_SCH_DEP_DATE_UTC || ' ' || m.LEG_SCH_DEP_TIME_UTC AS TIMESTAMP),
                 CAST(m.LEG_ACT_DEP_DATE_UTC || ' ' || m.LEG_ACT_DEP_TIME_UTC AS TIMESTAMP)
             )
        ELSE NULL
    END AS dep_delay_min,

    CASE
        WHEN m.LEG_ACT_ARR_DATE_UTC IS NOT NULL AND m.LEG_ACT_ARR_TIME_UTC IS NOT NULL
        THEN DATE_DIFF(
                 'minute',
                 CAST(m.LEG_SCH_ARR_DATE_UTC || ' ' || m.LEG_SCH_ARR_TIME_UTC AS TIMESTAMP),
                 CAST(m.LEG_ACT_ARR_DATE_UTC || ' ' || m.LEG_ACT_ARR_TIME_UTC AS TIMESTAMP)
             )
        ELSE NULL
    END AS arr_delay_min,

    CAST(
        CASE
            WHEN DATE_DIFF(
                     'minute',
                     CAST(m.LEG_SCH_DEP_DATE_UTC || ' ' || m.LEG_SCH_DEP_TIME_UTC AS TIMESTAMP),
                     CAST(m.LEG_ACT_DEP_DATE_UTC || ' ' || m.LEG_ACT_DEP_TIME_UTC AS TIMESTAMP)
                 ) <= 0
            THEN 1 ELSE 0
        END AS INT
    ) AS dep_on_time,

    CAST(
        CASE
            WHEN DATE_DIFF(
                     'minute',
                     CAST(m.LEG_SCH_ARR_DATE_UTC || ' ' || m.LEG_SCH_ARR_TIME_UTC AS TIMESTAMP),
                     CAST(m.LEG_ACT_ARR_DATE_UTC || ' ' || m.LEG_ACT_ARR_TIME_UTC AS TIMESTAMP)
                 ) <= 0
            THEN 1 ELSE 0
        END AS INT
    ) AS arr_on_time,

      -- Vols annulés (0 ou 1)
    CAST(CASE WHEN m.LEG_ACT_DEP_DATE_UTC IS NULL OR m.LEG_ACT_DEP_TIME_UTC IS NULL THEN 1 ELSE 0 END AS INT) AS is_cancelled,

       -- Cause du retard
    m.LEG_DELAY_CODE_1,
    d1.LIB_CSE_DLY_FRA AS delay1_label,
    d1.COD_CLA_DLY AS delay1_class,

       -- Temps exploded
    YEAR(m.LEG_SCH_DEP_DATE_UTC) AS year,
    QUARTER(m.LEG_SCH_DEP_DATE_UTC) AS dep_quarter,
    MONTH(m.LEG_SCH_DEP_DATE_UTC) AS dep_month,
    DAY(m.LEG_SCH_DEP_DATE_UTC) AS dep_day,
    STRFTIME(m.LEG_SCH_DEP_DATE_UTC, '%w') AS dep_day_of_week,
    EXTRACT(HOUR FROM m.LEG_SCH_DEP_TIME_UTC) AS dep_hour

FROM flights_merged m

LEFT JOIN ref_airlines al
    ON UPPER(TRIM(m.FLIGHT_CARRIER_CODE)) = UPPER(TRIM(al.COD_CIE_IAT_2CA))

LEFT JOIN ref_aircraft a
    ON m.FLIGHT_CARRIER_CODE = a.FLIGHT_CARRIER_CODE
   AND m.FLIGHT_NUMBER = a.FLIGHT_NUMBER

LEFT JOIN airport_ref dep
    ON m.LEG_SCH_DEP_AIRPORT = dep.AIRPORT_CODE
LEFT JOIN airport_ref arr
    ON m.LEG_SCH_ARR_AIRPORT = arr.AIRPORT_CODE

LEFT JOIN ref_delay d1
    ON m.LEG_DELAY_CODE_1 = d1.NUM_CSE_DLY;
