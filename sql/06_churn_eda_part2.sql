WITH q AS (
  SELECT sex, is_last, cur_weight,
         NTILE(5) OVER (PARTITION BY sex ORDER BY cur_weight) AS w_q
  FROM churn_features_v2
  WHERE cur_weight IS NOT NULL
)
SELECT sex, w_q, COUNT(*) AS starts,
       MIN(cur_weight) AS from_kg, MAX(cur_weight) AS to_kg,
       ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM q
GROUP BY sex, w_q
ORDER BY sex, w_q;

SELECT CASE WHEN days_since_prev IS NULL THEN '0 первый'
            WHEN days_since_prev <= 90  THEN '1 до 3 мес'
            WHEN days_since_prev <= 180 THEN '2 3-6 мес'
            WHEN days_since_prev <= 365 THEN '3 6-12 мес'
            WHEN days_since_prev <= 730 THEN '4 1-2 года'
            ELSE '5 больше 2 лет' END AS gap,
       COUNT(*) AS starts,
       ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM churn_features_v2
GROUP BY 1
ORDER BY 1;

SELECT federation, COUNT(*) AS starts,
       ROUND(100.0 * AVG(is_last), 1) AS pct_last
FROM churn_features_v2
GROUP BY federation
ORDER BY starts DESC
LIMIT 15;

WITH w AS (
  SELECT name, federation, meet_date,
         LEAD(meet_date) OVER (PARTITION BY name
              ORDER BY meet_date, meet_name) AS next_any,
         LEAD(meet_date) OVER (PARTITION BY name, federation
              ORDER BY meet_date, meet_name) AS next_same,
         MAX(meet_date) OVER (PARTITION BY federation) AS fed_last
  FROM bench_starts
  WHERE sex IN ('M', 'F') AND federation <> 'WPPO'
)
SELECT CASE WHEN next_same - meet_date <= 730 THEN '1 остался'
            WHEN next_any  - meet_date <= 730 THEN '2 сменил федерацию'
            ELSE '3 ушёл из спорта' END AS outcome,
       COUNT(*) AS starts,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM w
WHERE meet_date >= '2012-01-01'
  AND meet_date <= LEAST(DATE '2024-11-01', fed_last - 730)
GROUP BY 1
ORDER BY 1;

WITH w AS (
  SELECT name, federation, meet_date,
         LEAD(meet_date) OVER (PARTITION BY name
              ORDER BY meet_date, meet_name) AS next_any,
         LEAD(meet_date) OVER (PARTITION BY name, federation
              ORDER BY meet_date, meet_name) AS next_same,
         MAX(meet_date) OVER (PARTITION BY federation) AS fed_last
  FROM bench_starts
  WHERE sex IN ('M', 'F') AND federation <> 'WPPO'
),
o AS (
  SELECT federation,
         CASE WHEN next_same - meet_date <= 730 THEN 1
              WHEN next_any  - meet_date <= 730 THEN 2
              ELSE 3 END AS outcome
  FROM w
  WHERE meet_date >= '2012-01-01'
    AND meet_date <= LEAST(DATE '2024-11-01', fed_last - 730)
)
SELECT federation, COUNT(*) AS starts,
       ROUND(100.0 * COUNT(*) FILTER (WHERE outcome = 1) / COUNT(*), 1) AS stayed,
       ROUND(100.0 * COUNT(*) FILTER (WHERE outcome = 2) / COUNT(*), 1) AS switched,
       ROUND(100.0 * COUNT(*) FILTER (WHERE outcome = 3) / COUNT(*), 1) AS quit
FROM o
GROUP BY federation
ORDER BY starts DESC
LIMIT 15;

WITH w AS (
  SELECT name, federation, meet_date,
         LEAD(meet_date)  OVER a AS next_any,
         LEAD(federation) OVER a AS next_fed,
         LEAD(meet_date) OVER (PARTITION BY name, federation
              ORDER BY meet_date, meet_name) AS next_same,
         MAX(meet_date) OVER (PARTITION BY federation) AS fed_last
  FROM bench_starts
  WHERE sex IN ('M', 'F') AND federation <> 'WPPO'
  WINDOW a AS (PARTITION BY name ORDER BY meet_date, meet_name)
),
s AS (
  SELECT federation AS from_fed, next_fed AS to_fed, COUNT(*) AS n
  FROM w
  WHERE meet_date >= '2012-01-01'
    AND meet_date <= LEAST(DATE '2024-11-01', fed_last - 730)
    AND (next_same IS NULL OR next_same - meet_date > 730)
    AND next_any - meet_date <= 730
    AND federation IN ('WRPF', 'WPC', 'WPC-RUS', 'RPU', 'NAP', 'USPA')
  GROUP BY 1, 2
),
t AS (
  SELECT *,
         ROUND(100.0 * n / SUM(n) OVER (PARTITION BY from_fed), 1) AS pct,
         ROW_NUMBER() OVER (PARTITION BY from_fed ORDER BY n DESC) AS rn
  FROM s
)
SELECT from_fed, to_fed, n, pct
FROM t
WHERE rn <= 3
ORDER BY from_fed, n DESC;