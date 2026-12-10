SELECT event, COUNT(*) AS cnt
FROM lifts_raw
GROUP BY event
ORDER BY cnt DESC;

SELECT event, COUNT(*) AS total_rows,
              COUNT(best3_bench_kg) AS with_bench,
              MIN(best3_bench_kg) AS min_bench,
              MAX(best3_bench_kg) AS max_bench
FROM lifts_raw
WHERE event IN ('B', 'SBD')
GROUP BY event;

SELECT event,
       COUNT(*) FILTER (WHERE best3_bench_kg < 0) AS negative,
       COUNT(*) FILTER (WHERE best3_bench_kg = 0) AS zero,
       COUNT(*) FILTER (WHERE best3_bench_kg > 0) AS positive
FROM lifts_raw
WHERE event IN ('B', 'SBD')
GROUP BY event;

SELECT name, event, equipment, best3_bench_kg,
       bodyweight_kg, federation, meet_date
FROM lifts_raw
WHERE event IN ('B', 'SBD') and best3_bench_kg is not null
ORDER BY best3_bench_kg DESC
LIMIT 15;

SELECT event, equipment, sanctioned, COUNT(*) AS cnt
FROM lifts_raw
WHERE event IN ('B', 'SBD') AND best3_bench_kg > 0
GROUP BY event, equipment, sanctioned
ORDER BY event, cnt DESC;

SELECT event, equipment, sanctioned, COUNT(*) AS cnt
FROM lifts_raw
WHERE event IN ('B', 'SBD') AND best3_bench_kg > 0
GROUP BY event, equipment, sanctioned
ORDER BY event, cnt DESC;

CREATE TABLE bench_clean AS
SELECT name, sex, event, equipment, age,
       bodyweight_kg, best3_bench_kg,
       meet_date, federation, parent_federation,
       meet_country, meet_name, tested
FROM lifts_raw
WHERE event IN ('B', 'SBD')
  AND equipment = 'Raw'
  AND sanctioned = 'Yes'
  AND best3_bench_kg > 0;

SELECT event, COUNT(*) AS cnt
FROM bench_clean
GROUP BY event;

SELECT COUNT(*) AS rows_total,
       COUNT(DISTINCT name) AS athletes,
       COUNT(*) FILTER (WHERE age IS NULL) AS age_null,
       COUNT(*) FILTER (WHERE bodyweight_kg IS NULL) AS weight_null,
       COUNT(*) FILTER (WHERE sex IS NULL) AS sex_null,
       COUNT(*) FILTER (WHERE meet_date IS NULL) AS date_null
FROM bench_clean;

SELECT COUNT(*) AS dup_groups, SUM(cnt) AS rows_in_groups
FROM (
  SELECT name, meet_date, meet_name, event, COUNT(*) AS cnt
  FROM bench_clean
  GROUP BY name, meet_date, meet_name, event
  HAVING COUNT(*) > 1
) t;

WITH d AS (
  SELECT name, meet_date, meet_name, event
  FROM bench_clean
  GROUP BY name, meet_date, meet_name, event
  HAVING COUNT(*) > 1
  LIMIT 10
)
SELECT r.name, r.meet_date, r.meet_name, r.event, r.division,
       r.best3_bench_kg, r.bodyweight_kg, r.age
FROM lifts_raw r
JOIN d ON r.name = d.name AND r.meet_date = d.meet_date
      AND r.meet_name = d.meet_name AND r.event = d.event
WHERE r.equipment = 'Raw' AND r.sanctioned = 'Yes'
  AND r.best3_bench_kg > 0
ORDER BY r.name, r.meet_date;

SELECT COUNT(*) FILTER (WHERE n_values = 1) AS same_bench,
       COUNT(*) FILTER (WHERE n_values > 1) AS different_bench
FROM (
  SELECT COUNT(DISTINCT best3_bench_kg) AS n_values
  FROM bench_clean
  GROUP BY name, meet_date, meet_name, event
  HAVING COUNT(*) > 1
) t;

WITH d AS (
  SELECT name, meet_date, meet_name, event
  FROM bench_clean
  GROUP BY name, meet_date, meet_name, event
  HAVING COUNT(DISTINCT best3_bench_kg) > 1
  LIMIT 10
)
SELECT r.name, r.meet_date, r.meet_name, r.event, r.division,
       r.weight_class_kg, r.best3_bench_kg, r.bodyweight_kg,
       r.age, r.federation
FROM lifts_raw r
JOIN d ON r.name = d.name AND r.meet_date = d.meet_date
      AND r.meet_name = d.meet_name AND r.event = d.event
WHERE r.equipment = 'Raw' AND r.sanctioned = 'Yes'
  AND r.best3_bench_kg > 0
ORDER BY r.name, r.meet_date;

CREATE TABLE bench_dedup AS
SELECT DISTINCT ON (name, meet_date, meet_name, event) b.*
FROM bench_clean b
JOIN (
  SELECT name, meet_date, meet_name, event
  FROM bench_clean
  GROUP BY name, meet_date, meet_name, event
  HAVING COUNT(DISTINCT best3_bench_kg) = 1
) ok USING (name, meet_date, meet_name, event)
ORDER BY name, meet_date, meet_name, event;


SELECT COUNT(*) FROM bench_dedup;

SELECT COUNT(*) FROM (
  SELECT 1 FROM bench_dedup
  GROUP BY name, meet_date, meet_name, event
  HAVING COUNT(*) > 1
) t;

SELECT name, MAX(best3_bench_kg) AS max_kg
FROM bench_clean
WHERE sex='F' AND event='B' AND tested='Yes'
GROUP BY name
ORDER BY max_kg;