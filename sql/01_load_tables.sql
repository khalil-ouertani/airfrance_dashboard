CREATE OR REPLACE TABLE flights_2023 AS
SELECT * FROM read_csv_auto('../data/FLIGHTS_2023.csv', delim=';');

CREATE OR REPLACE TABLE flights_2024 AS
SELECT * FROM read_csv_auto('../data/FLIGHTS_2024.csv', delim=';');

CREATE OR REPLACE TABLE ref_aircraft AS
SELECT * FROM read_csv_auto('../data/REF_AIRCRAFT.csv', delim=';');

CREATE OR REPLACE TABLE ref_airlines AS
SELECT * FROM read_csv_auto('../data/REF_AIRLINES.csv', delim=';');

CREATE OR REPLACE TABLE ref_delay AS
SELECT * FROM read_csv_auto('../data/REF_DELAY.csv', delim=';');

CREATE OR REPLACE TABLE airport_ref AS
SELECT * FROM read_csv_auto('../data/airport_ref.csv', delim=',');