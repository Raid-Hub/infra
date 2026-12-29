-- +goose Up
-- emblem_signal reads instance_live, so corrected and deleted runs are reflected. The old weights stay readable
-- until the refresh finishes.
ALTER TABLE emblem_signal MODIFY QUERY
WITH
    (SELECT groupUniqArray(membership_id) FROM player_cheat WHERE cheat_level >= 3) AS cheaters,
    (SELECT groupUniqArray(membership_id) FROM player_cheat WHERE cheat_level >= 2 OR is_whitelisted) AS not_clean,
    (
        SELECT (uniqExactIf(p.membership_id, has(cheaters, p.membership_id)), uniqExactIf(p.membership_id, NOT has(not_clean, p.membership_id)))
        FROM instance_live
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
    FROM instance_live
    ARRAY JOIN players AS p
    ARRAY JOIN p.characters AS ch
    WHERE date_completed > now() - INTERVAL 30 DAY AND date_completed <= now() AND ch.emblem_hash != 0
    GROUP BY emblem_hash
    HAVING cheater_players >= 4
)
WHERE lift >= 5
ORDER BY lift DESC
LIMIT 15;

SYSTEM REFRESH VIEW emblem_signal;

-- +goose Down
ALTER TABLE emblem_signal MODIFY QUERY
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

SYSTEM REFRESH VIEW emblem_signal;
