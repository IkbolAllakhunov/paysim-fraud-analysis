-- 02_eda.sql

-- сколько всего операций и какая доля фрода
SELECT COUNT(*)                                     AS total,
       SUM(is_fraud)                                AS fraud,
       ROUND(100.0 * SUM(is_fraud) / COUNT(*), 3)   AS fraud_pct
FROM tx;


-- фрод по типам операций
SELECT type,
       COUNT(*)                                     AS total,
       SUM(is_fraud)                                AS fraud,
       ROUND(100.0 * SUM(is_fraud) / COUNT(*), 3)   AS fraud_pct,
       ROUND(AVG(amount))                           AS avg_amount
FROM tx
GROUP BY type
ORDER BY fraud DESC;


-- суммы: фрод против обычных операций (только TRANSFER и CASH_OUT)
SELECT type,
       is_fraud,
       COUNT(*)                                                        AS n,
       ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY amount)::numeric) AS median,
       ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY amount)::numeric) AS p95,
       MAX(amount)                                                     AS max
FROM tx
WHERE type IN ('TRANSFER', 'CASH_OUT')
GROUP BY type, is_fraud
ORDER BY type, is_fraud;


-- фрод по часам суток: правда ли, что ночью его доля выше?
SELECT hour,
       COUNT(*)                                     AS total,
       SUM(is_fraud)                                AS fraud,
       ROUND(100.0 * SUM(is_fraud) / COUNT(*), 3)   AS fraud_pct
FROM tx
GROUP BY hour
ORDER BY hour;


-- фрод по дням: равномерен ли он во времени
SELECT day,
       COUNT(*)       AS total,
       SUM(is_fraud)  AS fraud
FROM tx
GROUP BY day
ORDER BY day;


-- базовый уровень: насколько хорош встроенный флаг is_flagged_fraud.
SELECT SUM(CASE WHEN is_flagged_fraud = 1 AND is_fraud = 1 THEN 1 ELSE 0 END) AS true_pos,
       SUM(CASE WHEN is_flagged_fraud = 1 AND is_fraud = 0 THEN 1 ELSE 0 END) AS false_pos,
       SUM(CASE WHEN is_flagged_fraud = 0 AND is_fraud = 1 THEN 1 ELSE 0 END) AS missed,
       ROUND(100.0 * SUM(CASE WHEN is_flagged_fraud = 1 AND is_fraud = 1 THEN 1 ELSE 0 END)
             / NULLIF(SUM(is_flagged_fraud), 0), 2)                            AS precision_pct,
       ROUND(100.0 * SUM(CASE WHEN is_flagged_fraud = 1 AND is_fraud = 1 THEN 1 ELSE 0 END)
             / NULLIF(SUM(is_fraud), 0), 2)                                    AS recall_pct
FROM tx;


-- самые частые суммы фрода: есть ли «круглые» суммы или потолок
SELECT amount,
       COUNT(*) AS n
FROM tx
WHERE is_fraud = 1
GROUP BY amount
ORDER BY n DESC
LIMIT 10;


-- парность: идёт ли за мошенническим TRANSFER такой же CASH_OUT
SELECT COUNT(*) AS fraud_transfers,
       SUM(CASE WHEN EXISTS (
               SELECT 1
               FROM tx c
               WHERE c.type   = 'CASH_OUT'
                 AND c.step   = t.step
                 AND c.amount = t.amount
                 AND c.is_fraud = 1
           ) THEN 1 ELSE 0 END) AS with_matching_cash_out
FROM tx t
WHERE t.type = 'TRANSFER'
  AND t.is_fraud = 1;


-- повторяются ли счета: сколько операций обычно у одного отправителя и получателя
SELECT 'name_orig' AS col,
       COUNT(*)                                      AS accounts,
       SUM(CASE WHEN n > 1 THEN 1 ELSE 0 END)        AS repeated
FROM (SELECT name_orig, COUNT(*) AS n FROM tx GROUP BY name_orig) a
UNION ALL
SELECT 'name_dest',
       COUNT(*),
       SUM(CASE WHEN n > 1 THEN 1 ELSE 0 END)
FROM (SELECT name_dest, COUNT(*) AS n FROM tx GROUP BY name_dest) b;
