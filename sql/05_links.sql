-- 05_links.sql

-- связь TRANSFER → CASH_OUT: выводит ли получатель мошеннического перевода деньги дальше
SELECT COUNT(*) AS fraud_transfers,
       COUNT(*) FILTER (WHERE EXISTS (
           SELECT 1
           FROM tx c
           WHERE c.name_orig = t.name_dest
             AND c.type = 'CASH_OUT'
       )) AS dest_has_cash_out,
       COUNT(*) FILTER (WHERE EXISTS (
           SELECT 1
           FROM tx c
           WHERE c.name_orig = t.name_dest
       )) AS dest_has_any_outgoing
FROM tx t
WHERE t.type = 'TRANSFER'
  AND t.is_fraud = 1;


-- повторное использование счетов-получателей во фроде
SELECT n_fraud,
       COUNT(*) AS accounts
FROM (
    SELECT name_dest, COUNT(*) AS n_fraud
    FROM tx
    WHERE is_fraud = 1
    GROUP BY name_dest
) d
GROUP BY n_fraud
ORDER BY n_fraud;


-- все операции на счета, которые хоть раз получали фрод
WITH fraud_dest AS (
    SELECT DISTINCT name_dest
    FROM tx
    WHERE is_fraud = 1
)
SELECT t.type,
       t.is_fraud,
       COUNT(*) AS operations
FROM tx t
JOIN fraud_dest d USING (name_dest)
GROUP BY t.type, t.is_fraud
ORDER BY t.type, t.is_fraud;
