-- 04_evaluation.sql

-- периоды: подбор порогов, проверка, низкий трафик
CREATE OR REPLACE VIEW tx_period AS
SELECT id,
       day,
       is_fraud,
       CASE WHEN day <= 10 THEN '1_train'
            WHEN day <= 17 THEN '2_test'
            ELSE '3_low_traffic'
       END AS period
FROM tx;


-- метрики правил по периодам
WITH period_total AS (
    SELECT period,
           SUM(is_fraud)       AS fraud,
           COUNT(DISTINCT day) AS days
    FROM tx_period
    GROUP BY period
),
hits AS (
    SELECT a.rule,
           p.period,
           COUNT(*)        AS alerts,
           SUM(p.is_fraud) AS tp
    FROM alerts a
    JOIN tx_period p ON p.id = a.id
    GROUP BY a.rule, p.period
)
SELECT h.rule,
       h.period,
       h.alerts,
       h.tp,
       h.alerts - h.tp                      AS fp,
       ROUND(100.0 * h.tp / h.alerts, 2)    AS precision_pct,
       ROUND(100.0 * h.tp / t.fraud, 2)     AS recall_pct,
       ROUND(1.0 * h.alerts / t.days)       AS alerts_per_day
FROM hits h
JOIN period_total t USING (period)
ORDER BY h.rule, h.period;


-- подбор порога суммы для R4 на днях 1–10
SELECT t.threshold,
       COUNT(*)      AS alerts,
       SUM(x.is_fraud) AS tp,
       ROUND(100.0 * SUM(x.is_fraud) / COUNT(*), 2) AS precision_pct,
       ROUND(100.0 * SUM(x.is_fraud)
             / (SELECT SUM(is_fraud) FROM tx WHERE day <= 10), 2) AS recall_pct
FROM (VALUES (0), (50000), (100000), (200000), (500000), (1000000)) AS t(threshold)
JOIN tx x
  ON x.amount >= t.threshold
WHERE x.type IN ('TRANSFER', 'CASH_OUT')
  AND x.hour BETWEEN 1 AND 6
  AND x.day <= 10
GROUP BY t.threshold
ORDER BY t.threshold;


-- фрод, который пропускает COMBO (дни 1–17)
SELECT x.type,
       COUNT(*)              AS missed,
       ROUND(AVG(x.amount))  AS avg_amount,
       MIN(x.amount)         AS min_amount,
       MAX(x.amount)         AS max_amount
FROM tx x
WHERE x.is_fraud = 1
  AND x.day <= 17
  AND NOT EXISTS (
      SELECT 1
      FROM alerts a
      WHERE a.rule = 'COMBO'
        AND a.id = x.id
  )
GROUP BY x.type;


-- разбор срабатываний R3 на днях 11–17: лимитная сумма и размер группы
WITH g AS (
    SELECT step,
           amount,
           COUNT(*) FILTER (WHERE type = 'TRANSFER') AS n_transfer,
           COUNT(*) FILTER (WHERE type = 'CASH_OUT') AS n_cash_out
    FROM tx
    WHERE type IN ('TRANSFER', 'CASH_OUT')
      AND day BETWEEN 11 AND 17
    GROUP BY step, amount
)
SELECT x.is_fraud,
       x.amount = 10000000                         AS limit_amount,
       (g.n_transfer = 1 AND g.n_cash_out = 1)     AS single_pair,
       COUNT(*)                                    AS alerts
FROM alerts a
JOIN tx x ON x.id = a.id
JOIN g    ON g.step = x.step AND g.amount = x.amount
WHERE a.rule = 'R3a_pair_any'
  AND x.day BETWEEN 11 AND 17
GROUP BY 1, 2, 3
ORDER BY 1, 2, 3;
