CREATE TABLE churn_features AS
WITH w AS (
  SELECT name, sex, tested,
         meet_date AS cur_date,
         event AS cur_event,
         best3_bench_kg AS cur_bench,
         bodyweight_kg AS cur_weight,
         age AS cur_age,
         LAG(best3_bench_kg) OVER o AS prev_bench,
         (ROW_NUMBER() OVER o) - 1 AS meets_before,
         meet_date - LAG(meet_date) OVER o AS days_since_prev,
         meet_date - FIRST_VALUE(meet_date) OVER o AS career_days,
         MAX(best3_bench_kg) OVER (
           PARTITION BY name ORDER BY meet_date, meet_name
           ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS max_prev_bench,
         LEAD(meet_date) OVER o AS next_date
  FROM bench_starts
  WHERE sex IN ('M', 'F')
  WINDOW o AS (PARTITION BY name ORDER BY meet_date, meet_name)
)
SELECT name, sex, tested, cur_date, cur_event,
       cur_bench, cur_weight, cur_age,
       prev_bench, max_prev_bench, meets_before,
       days_since_prev, career_days,
       ROUND(cur_bench / NULLIF(cur_weight, 0), 3) AS bench_per_kg,
       CASE WHEN max_prev_bench IS NULL THEN NULL
            WHEN cur_bench > max_prev_bench THEN 1 ELSE 0 END AS is_pr,
       ROUND(cur_bench / NULLIF(max_prev_bench, 0), 3) AS bench_vs_max,
       CASE WHEN next_date IS NULL OR next_date - cur_date > 730
            THEN 1 ELSE 0 END AS is_last
FROM w
WHERE cur_date >= '2012-01-01'
  AND cur_date <= '2024-11-01';

SELECT is_last, COUNT(*) AS starts,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM churn_features
GROUP BY is_last;

SELECT COUNT(*) AS rows_total, COUNT(DISTINCT name) AS athletes,
       MIN(cur_date) AS first_date, MAX(cur_date) AS last_date
FROM churn_features;

SELECT federation, COUNT(*) AS starts, MAX(meet_date) AS last_meet
FROM bench_starts
GROUP BY federation
ORDER BY COUNT(*) DESC
LIMIT 15;

ALTER TABLE churn_features RENAME TO churn_features_v1;

CREATE TABLE churn_features_v2 AS
WITH w AS (
  SELECT name, sex, tested, federation,
         meet_date AS cur_date,
         event AS cur_event,
         best3_bench_kg AS cur_bench,
         bodyweight_kg AS cur_weight,
         age AS cur_age,
         LAG(best3_bench_kg) OVER o AS prev_bench,
         (ROW_NUMBER() OVER o) - 1 AS meets_before,
         meet_date - LAG(meet_date) OVER o AS days_since_prev,
         meet_date - FIRST_VALUE(meet_date) OVER o AS career_days,
         MAX(best3_bench_kg) OVER (
           PARTITION BY name ORDER BY meet_date, meet_name
           ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS max_prev_bench,
         LEAD(meet_date) OVER o AS next_date,
         MAX(meet_date) OVER (PARTITION BY federation) AS fed_last
  FROM bench_starts
  WHERE sex IN ('M', 'F')
  WINDOW o AS (PARTITION BY name ORDER BY meet_date, meet_name)
)
SELECT name, sex, tested, federation, cur_date, cur_event,
       cur_bench, cur_weight, cur_age,
       prev_bench, max_prev_bench, meets_before,
       days_since_prev, career_days,
       ROUND(cur_bench / NULLIF(cur_weight, 0), 3) AS bench_per_kg,
       CASE WHEN max_prev_bench IS NULL THEN NULL
            WHEN cur_bench > max_prev_bench THEN 1 ELSE 0 END AS is_pr,
       ROUND(cur_bench / NULLIF(max_prev_bench, 0), 3) AS bench_vs_max,
       CASE WHEN next_date IS NULL OR next_date - cur_date > 730
            THEN 1 ELSE 0 END AS is_last
FROM w
WHERE cur_date >= '2012-01-01'
  AND cur_date <= LEAST(DATE '2024-11-01', fed_last - 730);

SELECT 'v1' AS ver, COUNT(*) AS starts, COUNT(DISTINCT name) AS athletes,
       ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM churn_features_v1
UNION ALL
SELECT 'v2', COUNT(*), COUNT(DISTINCT name),
       ROUND(100.0 * AVG(is_last), 1)
FROM churn_features_v2;

SELECT column_name
FROM information_schema.columns
WHERE table_name = 'bench_starts'
ORDER BY ordinal_position;

CREATE OR REPLACE FUNCTION wilks_coef(p_sex text, p_bw numeric)
RETURNS numeric
LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN p_bw IS NULL OR p_bw <= 0 THEN NULL
    WHEN p_sex = 'M' THEN 500 / (-216.0475144 + 16.2606339*x
         - 0.002388645*x^2 - 0.00113732*x^3
         + 7.01863e-06*x^4 - 1.291e-08*x^5)
    WHEN p_sex = 'F' THEN 500 / (594.31747775582 - 27.23842536447*x
         + 0.82112226871*x^2 - 0.00930733913*x^3
         + 4.731582e-05*x^4 - 9.054e-08*x^5)
  END
  FROM (SELECT CASE WHEN p_sex = 'M'
                    THEN LEAST(GREATEST(p_bw, 40), 201.9)
                    ELSE LEAST(GREATEST(p_bw, 26.51), 154.53)
               END AS x) t
$$;

SELECT wilks_coef('M', 93) AS m100,
       wilks_coef('F', 60)  AS f60;

ALTER TABLE churn_features_v2 ADD COLUMN bench_wilks NUMERIC;

UPDATE churn_features_v2
SET bench_wilks = ROUND(cur_bench * wilks_coef(sex, cur_weight::numeric), 2);

SELECT COUNT(*) AS total,
       COUNT(*) FILTER (WHERE bench_wilks IS NULL) AS no_wilks,
       ROUND(AVG(bench_wilks), 1) AS avg_wilks
FROM churn_features_v2;

SELECT CASE WHEN meets_before >= 4 THEN '4+'
            ELSE meets_before::text END AS prior_starts,
       COUNT(*) AS starts,
       ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM churn_features_v2
GROUP BY 1
ORDER BY 1;

SELECT CASE WHEN cur_age IS NULL THEN 'нет'
            WHEN cur_age < 18 THEN '<18'
            WHEN cur_age < 24 THEN '18-23'
            WHEN cur_age < 35 THEN '24-34'
            WHEN cur_age < 45 THEN '35-44'
            WHEN cur_age < 55 THEN '45-54'
            ELSE '55+' END AS age_group,
       COUNT(*) AS starts,
       ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM churn_features_v2
GROUP BY 1
ORDER BY MIN(cur_age) NULLS LAST;

WITH q AS (
  SELECT sex, is_last, bench_wilks,
         NTILE(5) OVER (PARTITION BY sex ORDER BY bench_wilks) AS wilks_q
  FROM churn_features_v2
  WHERE bench_wilks IS NOT NULL
)
SELECT sex, wilks_q,
       COUNT(*) AS starts,
       MIN(bench_wilks) AS from_w,
       MAX(bench_wilks) AS to_w,
       ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM q
GROUP BY sex, wilks_q
ORDER BY sex, wilks_q;

SELECT sex,
       COUNT(*) FILTER (WHERE bench_wilks < 20) AS too_low,
       COUNT(*) FILTER (WHERE sex = 'F' AND bench_wilks > 140) AS f_high,
       COUNT(*) FILTER (WHERE sex = 'M' AND bench_wilks > 180) AS m_high
FROM churn_features_v2
GROUP BY sex;

SELECT name, cur_bench, cur_weight, cur_age,
       bench_wilks, federation, cur_date
FROM churn_features_v2
WHERE sex = 'F' AND bench_wilks > 140
ORDER BY bench_wilks DESC
LIMIT 15;

SELECT name, sex, cur_bench, cur_weight, cur_age,
       bench_wilks, federation, cur_date
FROM churn_features_v2
WHERE bench_wilks < 20
ORDER BY bench_wilks
LIMIT 15;

SELECT
  COUNT(*) FILTER (WHERE federation = 'WPPO') AS para_starts,
  ROUND(100.0 * AVG(is_last) FILTER (WHERE federation = 'WPPO'), 1) AS para_pct_last,
  COUNT(*) FILTER (WHERE cur_bench < 20
                     AND (cur_age IS NULL OR cur_age >= 16)) AS bad_bench
FROM churn_features_v2;

DELETE FROM churn_features_v2
WHERE federation = 'WPPO';

DELETE FROM churn_features_v2
WHERE cur_bench < 20
  AND (cur_age IS NULL OR cur_age >= 16);

SELECT COUNT(*) AS starts,
       COUNT(DISTINCT name) AS athletes,
       ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM churn_features_v2;

SELECT 'tested' AS feature, COALESCE(tested::text, 'нет') AS value,
       COUNT(*) AS starts, ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM churn_features_v2 GROUP BY 2
UNION ALL
SELECT 'event', cur_event,
       COUNT(*), ROUND(100.0 * AVG(is_last), 1)
FROM churn_features_v2 GROUP BY 2
UNION ALL
SELECT 'is_pr', COALESCE(is_pr::text, 'первый старт'),
       COUNT(*), ROUND(100.0 * AVG(is_last), 1)
FROM churn_features_v2 GROUP BY 2
ORDER BY 1, 2;

SELECT CASE WHEN meets_before >= 4 THEN '4+'
            ELSE meets_before::text END AS prior_starts,
       is_pr,
       COUNT(*) AS starts,
       ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM churn_features_v2
WHERE is_pr IS NOT NULL
GROUP BY 1, 2
ORDER BY 1, 2;