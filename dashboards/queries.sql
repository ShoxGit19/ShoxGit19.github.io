-- National Health Analysis: 55 500 ta yozuv ustida SQL tahlil

-- 1. Year-over-year billing growth (CTE · LAG())
WITH yearly AS (
    SELECT year,
           COUNT(*)              AS patients,
           ROUND(SUM(billing))   AS total_billing
    FROM patients
    GROUP BY year
)
SELECT year,
       patients,
       total_billing,
       ROUND(100.0 * (total_billing - LAG(total_billing) OVER (ORDER BY year))
             / LAG(total_billing) OVER (ORDER BY year), 1) AS growth_pct
FROM yearly
ORDER BY year;

-- 2. Top 2 hospitals by billing for each condition (RANK() OVER (PARTITION BY))
WITH totals AS (
    SELECT condition, hospital,
           ROUND(SUM(billing)) AS total_billing
    FROM patients
    GROUP BY condition, hospital
),
ranked AS (
    SELECT *,
           RANK() OVER (PARTITION BY condition
                        ORDER BY total_billing DESC) AS place
    FROM totals
)
SELECT condition, place, hospital, total_billing
FROM ranked
WHERE place <= 2
ORDER BY condition, place;

-- 3. Running total of billing in 2023 (SUM() OVER)
WITH monthly AS (
    SELECT month,
           COUNT(*)            AS patients,
           ROUND(SUM(billing)) AS billing
    FROM patients
    WHERE year = 2023
    GROUP BY month
)
SELECT month,
       patients,
       billing,
       SUM(billing) OVER (ORDER BY month) AS running_total
FROM monthly
ORDER BY month;

-- 4. Stay and cost by age group (CASE · GROUP BY)
SELECT CASE
           WHEN age < 25 THEN '18-24'
           WHEN age < 35 THEN '25-34'
           WHEN age < 50 THEN '35-49'
           WHEN age < 65 THEN '50-64'
           ELSE '65+'
       END                              AS age_group,
       COUNT(*)                         AS patients,
       ROUND(AVG(length_of_stay), 1)    AS avg_stay_days,
       ROUND(AVG(billing))              AS avg_billing
FROM patients
GROUP BY age_group
ORDER BY age_group;

-- 5. Patients whose bill is 1.5× above their hospital average (CTE · JOIN · CASE)
WITH hospital_avg AS (
    SELECT hospital, AVG(billing) AS avg_bill
    FROM patients
    GROUP BY hospital
)
SELECT p.hospital,
       ROUND(h.avg_bill)                                   AS avg_billing,
       SUM(CASE WHEN p.billing > 1.5 * h.avg_bill
                THEN 1 ELSE 0 END)                         AS expensive_cases,
       ROUND(100.0 * SUM(CASE WHEN p.billing > 1.5 * h.avg_bill
                              THEN 1 ELSE 0 END) / COUNT(*), 1) AS share_pct
FROM patients p
JOIN hospital_avg h ON h.hospital = p.hospital
GROUP BY p.hospital, h.avg_bill
ORDER BY share_pct DESC;

-- 6. Each insurer's share of total billing (SUM(SUM()) OVER ())
SELECT insurance,
       COUNT(*)                                   AS patients,
       ROUND(SUM(billing))                        AS total_billing,
       ROUND(100.0 * SUM(billing)
             / SUM(SUM(billing)) OVER (), 1)      AS share_pct
FROM patients
GROUP BY insurance
ORDER BY total_billing DESC;
