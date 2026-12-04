-- 01_load.sql

DROP TABLE IF EXISTS tx;

-- транзакции PaySim
CREATE TABLE tx (
    step             int,            -- 1 шаг = 1 час
    type             text,
    amount           numeric(14,2),
    name_orig        text,
    oldbalance_org   numeric(14,2),
    newbalance_orig  numeric(14,2),
    name_dest        text,
    oldbalance_dest  numeric(14,2),
    newbalance_dest  numeric(14,2),
    is_fraud         smallint,
    is_flagged_fraud smallint
);

\copy tx FROM 'data/paysim.csv' WITH (FORMAT csv, HEADER true)

-- id для порядка операций, час суток и номер дня
ALTER TABLE tx
    ADD COLUMN id   bigserial PRIMARY KEY,
    ADD COLUMN hour int GENERATED ALWAYS AS ((step - 1) % 24) STORED,
    ADD COLUMN day  int GENERATED ALWAYS AS ((step - 1) / 24 + 1) STORED;

CREATE INDEX idx_tx_type      ON tx (type);
CREATE INDEX idx_tx_step      ON tx (step);
CREATE INDEX idx_tx_dest_step ON tx (name_dest, step);
CREATE INDEX idx_tx_orig_step ON tx (name_orig, step);

ANALYZE tx;

-- проверка загрузки
SELECT COUNT(*)      AS total_rows,
       SUM(is_fraud) AS fraud_rows,
       MIN(step)     AS first_step,
       MAX(step)     AS last_step
FROM tx;
