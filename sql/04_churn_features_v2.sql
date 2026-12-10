SELECT b.name, b.sex, b.event, b.bodyweight_kg, b.best3_bench_kg, b.meet_date
FROM bench_dedup b
WHERE b.event IN ('B', 'SBD')
      AND EXISTS (SELECT 1
                  FROM bench_dedup bd
                  WHERE bd.name = b.name
                        AND bd.event <> b.event
                        AND bd.meet_date BETWEEN b.meet_date - INTERVAL '180 days'
                                         AND b.meet_date + INTERVAL '180 days')
ORDER BY name, meet_date, event;

SELECT COUNT(*) AS same_day_pairs,
       COUNT(*) FILTER (WHERE b.best3_bench_kg = s.best3_bench_kg) AS same_value,
       COUNT(*) FILTER (WHERE b.best3_bench_kg <> s.best3_bench_kg) AS different_value
FROM bench_dedup b
JOIN bench_dedup s ON s.name = b.name
                  AND s.meet_date = b.meet_date
                  AND s.meet_name = b.meet_name
WHERE b.event = 'B' AND s.event = 'SBD';

CREATE INDEX idx_bd_name_date ON bench_dedup (name, meet_date);

CREATE TABLE bench_starts AS
SELECT b.*
FROM bench_dedup b
WHERE NOT (
  b.event = 'B'
  AND EXISTS (
    SELECT 1 FROM bench_dedup s
    WHERE s.name = b.name
      AND s.meet_date = b.meet_date
      AND s.meet_name = b.meet_name
      AND s.event = 'SBD'
  )
);

SELECT COUNT(*) FROM bench_starts;

CREATE INDEX idx_bs_name_date ON bench_starts (name, meet_date);

CREATE TABLE bench_pairs AS
WITH cand AS (
  SELECT b.name, b.sex, b.meet_name,
         b.meet_date AS b_date, b.best3_bench_kg AS b_bench,
         b.bodyweight_kg AS b_weight,
         s.meet_date AS s_date, s.best3_bench_kg AS s_bench,
         s.bodyweight_kg AS s_weight,
         ABS(s.meet_date - b.meet_date) AS gap_days,
         ROW_NUMBER() OVER (
           PARTITION BY b.name, b.meet_date, b.meet_name
           ORDER BY ABS(s.meet_date - b.meet_date), s.meet_date
         ) AS rn
  FROM bench_starts b
  JOIN bench_starts s
    ON s.name = b.name
   AND s.event = 'SBD'
   AND s.meet_date <> b.meet_date
   AND s.meet_date BETWEEN b.meet_date - 180 AND b.meet_date + 180
  WHERE b.event = 'B'
    AND b.sex IN ('M', 'F')
    AND b.meet_date >= '2012-01-01'
)
SELECT name, sex, meet_name, b_date, b_bench, b_weight,
       s_date, s_bench, s_weight, gap_days
FROM cand
WHERE rn = 1;

SELECT COUNT(*) AS pairs, COUNT(DISTINCT name) AS athletes
FROM bench_pairs;

SELECT sex,
       COUNT(*) AS pairs,
       COUNT(DISTINCT name) AS athletes,
       ROUND(AVG(b_bench - s_bench), 2) AS mean_diff,
       ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY b_bench - s_bench)::numeric, 2) AS median_diff,
       ROUND(AVG(100.0 * (b_bench - s_bench) / s_bench), 2) AS mean_diff_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE b_bench > s_bench) / COUNT(*), 1) AS pct_b_higher,
       ROUND(100.0 * COUNT(*) FILTER (WHERE b_bench = s_bench) / COUNT(*), 1) AS pct_equal,
       ROUND(100.0 * COUNT(*) FILTER (WHERE b_bench < s_bench) / COUNT(*), 1) AS pct_b_lower
FROM bench_pairs
GROUP BY sex
ORDER BY sex;

WITH g AS (
  SELECT name, meet_date, sex,
         meet_date - LAG(meet_date) OVER (
           PARTITION BY name ORDER BY meet_date, meet_name
         ) AS gap_days
  FROM bench_starts
  WHERE sex IN ('M', 'F')
)
SELECT CASE WHEN gap_days IS NULL THEN '0 первый старт'
            WHEN gap_days = 0 THEN '1 в тот же день'
            WHEN gap_days <= 30 THEN '2 до 30 дней'
            WHEN gap_days <= 90 THEN '3 31-90 дней'
            WHEN gap_days <= 180 THEN '4 91-180 дней'
            WHEN gap_days <= 365 THEN '5 181-365 дней'
            WHEN gap_days <= 730 THEN '6 1-2 года'
            ELSE '7 больше 2 лет' END AS gap_group,
       COUNT(*) AS starts,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM g
WHERE meet_date >= '2012-01-01'
GROUP BY 1
ORDER BY 1;