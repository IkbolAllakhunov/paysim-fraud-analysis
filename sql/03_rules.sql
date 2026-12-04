-- 03_rules.sql

DROP TABLE IF EXISTS alerts;

CREATE TABLE alerts (
    id   bigint,
    rule text
);

-- R1: CASH_OUT выше максимума обычных CASH_OUT за дни 1–10
INSERT INTO alerts
SELECT id, 'R1_cash_out_large'
FROM tx
WHERE type = 'CASH_OUT'
  AND amount > (
      SELECT MAX(amount)
      FROM tx
      WHERE type = 'CASH_OUT'
        AND is_fraud = 0
        AND day BETWEEN 1 AND 10
  );

-- R2: сумма ровно 10 000 000, лимит одной операции
INSERT INTO alerts
SELECT id, 'R2_amount_limit'
FROM tx
WHERE type IN ('TRANSFER', 'CASH_OUT')
  AND amount = 10000000;

-- R3a: TRANSFER и CASH_OUT на одну и ту же сумму в один час
INSERT INTO alerts
SELECT t.id, 'R3a_pair_any'
FROM tx t
JOIN (
    SELECT step, amount
    FROM tx
    WHERE type IN ('TRANSFER', 'CASH_OUT')
    GROUP BY step, amount
    HAVING COUNT(*) FILTER (WHERE type = 'TRANSFER') > 0
       AND COUNT(*) FILTER (WHERE type = 'CASH_OUT') > 0
) p ON p.step = t.step AND p.amount = t.amount
WHERE t.type IN ('TRANSFER', 'CASH_OUT');

-- R3b: ровно один TRANSFER и один CASH_OUT на одну сумму в один час
INSERT INTO alerts
SELECT t.id, 'R3b_pair_single'
FROM tx t
JOIN (
    SELECT step, amount
    FROM tx
    WHERE type IN ('TRANSFER', 'CASH_OUT')
    GROUP BY step, amount
    HAVING COUNT(*) FILTER (WHERE type = 'TRANSFER') = 1
       AND COUNT(*) FILTER (WHERE type = 'CASH_OUT') = 1
) p ON p.step = t.step AND p.amount = t.amount
WHERE t.type IN ('TRANSFER', 'CASH_OUT');

-- R4: крупная операция в часы минимальной активности
INSERT INTO alerts
SELECT id, 'R4_night_large'
FROM tx
WHERE type IN ('TRANSFER', 'CASH_OUT')
  AND hour BETWEEN 1 AND 6
  AND amount >= 200000;

-- R5: получатель принял 3 и более операций за 24 часа
INSERT INTO alerts
SELECT id, 'R5_dest_burst'
FROM (
    SELECT id,
           COUNT(*) OVER (
               PARTITION BY name_dest
               ORDER BY step
               RANGE BETWEEN 23 PRECEDING AND CURRENT ROW
           ) AS cnt_24h
    FROM tx
    WHERE type IN ('TRANSFER', 'CASH_OUT')
) w
WHERE cnt_24h >= 3;

-- R6: стоп-лист получателей, фрод на счёт подтверждён в один из прошлых дней
INSERT INTO alerts
SELECT t.id, 'R6_dest_stoplist'
FROM tx t
WHERE t.type IN ('TRANSFER', 'CASH_OUT')
  AND EXISTS (
      SELECT 1
      FROM tx f
      WHERE f.name_dest = t.name_dest
        AND f.is_fraud = 1
        AND f.day < t.day
  );

-- COMBO: R1 и R3b вместе
INSERT INTO alerts
SELECT DISTINCT id, 'COMBO'
FROM alerts
WHERE rule IN ('R1_cash_out_large', 'R3b_pair_single');

-- базовый флаг симулятора
INSERT INTO alerts
SELECT id, 'BASE_is_flagged_fraud'
FROM tx
WHERE is_flagged_fraud = 1;

-- L1: опустошение счёта по балансам, утечка данных, только для сравнения
INSERT INTO alerts
SELECT id, 'L1_balance_drain'
FROM tx
WHERE type IN ('TRANSFER', 'CASH_OUT')
  AND amount > 0
  AND amount = oldbalance_org;

CREATE INDEX idx_alerts_rule_id ON alerts (rule, id);
ANALYZE alerts;

-- количество срабатываний по правилам
SELECT rule, COUNT(*) AS alerts
FROM alerts
GROUP BY rule
ORDER BY rule;
