-- +goose Up
-- Per-emblem cheat signal for cheaterAccountChance, recomputed daily from the last 30 days of instances.

-- The column list is explicit because ClickHouse cannot infer core.player's structure: the table has dropped columns.
CREATE TABLE IF NOT EXISTS player_cheat
(
    membership_id UInt64,
    cheat_level Int16,
    is_whitelisted Bool
)
ENGINE = PostgreSQL(postgres_creds, database='raidhub', schema='core', table='player');

-- Cheaters are level 3+ accounts. Clean players are below level 2 and not whitelisted. An emblem needs 4 cheater
-- wearers and a lift of at least 5 to be listed, and weight reaches its 0.03 ceiling at a lift of 20.
CREATE MATERIALIZED VIEW IF NOT EXISTS emblem_signal
REFRESH EVERY 1 DAY
ENGINE = MergeTree
ORDER BY emblem_hash
AS
WITH
    (SELECT groupUniqArray(membership_id) FROM player_cheat WHERE cheat_level >= 3) AS cheaters,
    (SELECT groupUniqArray(membership_id) FROM player_cheat WHERE cheat_level >= 2 OR is_whitelisted) AS not_clean,
    (
        SELECT (uniqExactIf(p.membership_id, has(cheaters, p.membership_id)), uniqExactIf(p.membership_id, NOT has(not_clean, p.membership_id)))
        FROM instance
        ARRAY JOIN players AS p
        WHERE date_completed > now() - INTERVAL 30 DAY AND date_completed <= now()
    ) AS totals
SELECT
    emblem_hash,
    cheater_players,
    clean_players,
    (cheater_players / totals.1) / ((clean_players + 1) / totals.2) AS lift,
    least(0.03, 0.03 * lift / 20) AS weight,
    now() AS computed_at
FROM
(
    SELECT
        ch.emblem_hash AS emblem_hash,
        uniqExactIf(p.membership_id, has(cheaters, p.membership_id)) AS cheater_players,
        uniqExactIf(p.membership_id, NOT has(not_clean, p.membership_id)) AS clean_players
    FROM instance
    ARRAY JOIN players AS p
    ARRAY JOIN p.characters AS ch
    WHERE date_completed > now() - INTERVAL 30 DAY AND date_completed <= now() AND ch.emblem_hash != 0
    GROUP BY emblem_hash
    HAVING cheater_players >= 4
)
WHERE lift >= 5
ORDER BY lift DESC
LIMIT 15;
