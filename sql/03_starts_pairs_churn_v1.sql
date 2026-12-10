SELECT event, EXTRACT(YEAR FROM meet_date) year_perf, COUNT(DISTINCT name) uniq_athlets, 
       COUNT(*) all_perf, COUNT(CASE WHEN sex='M' THEN 1 END) men_perf_count, 
       COUNT(CASE WHEN sex='F' THEN 1 END) women_perf_count
FROM bench_dedup
GROUP BY event, EXTRACT(YEAR FROM meet_date);

SELECT event, sex,
       COUNT(*) AS n,
       ROUND(AVG(best3_bench_kg), 1) AS mean_bench,
       ROUND(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY best3_bench_kg)::numeric, 1) AS p25,
       ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY best3_bench_kg)::numeric, 1) AS median,
       ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY best3_bench_kg)::numeric, 1) AS p75
FROM bench_dedup
WHERE meet_date >= '2012-01-01'
GROUP BY event, sex
ORDER BY sex, event;

SELECT event, sex,
       COUNT(*) AS n,
       ROUND(AVG(bodyweight_kg), 1) AS mean_weight,
       ROUND(AVG(age), 1) AS mean_age,
       COUNT(age) AS n_with_age
FROM bench_dedup
WHERE meet_date >= '2012-01-01' AND sex IN ('M', 'F')
GROUP BY event, sex
ORDER BY sex, event;

WITH s AS (
  SELECT name,
         COUNT(*) AS starts,
         COUNT(DISTINCT event) AS n_formats
  FROM bench_dedup
  WHERE meet_date >= '2012-01-01' AND sex IN ('M', 'F')
  GROUP BY name
)
SELECT CASE WHEN starts >= 5 THEN '5+' ELSE starts::text END AS starts_group,
       COUNT(*) AS athletes,
       SUM(starts) AS rows_total,
       COUNT(*) FILTER (WHERE n_formats = 2) AS in_both_formats
FROM s
GROUP BY 1
ORDER BY 1;