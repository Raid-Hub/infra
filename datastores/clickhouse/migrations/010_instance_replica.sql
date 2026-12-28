-- +goose Up
-- Copy of the Postgres instance tables that also follows updates and deletes. Query instance_live, not this table:
-- it holds superseded and deleted rows until ClickHouse merges them away.
CREATE TABLE IF NOT EXISTS instance_replica
(
    instance_id Int64,
    hash UInt32,
    completed UInt8,
    player_count UInt32,
    fresh UInt8,
    flawless UInt8,
    date_started DateTime,
    date_completed DateTime,
    platform_type UInt16,
    duration UInt32,
    score Int32,
    players Nested(
        membership_id Int64,
        completed UInt8,
        time_played_seconds UInt32,
        sherpas UInt32,
        is_first_clear UInt8,
        characters Nested(
            character_id Int64,
            class_hash UInt32,
            emblem_hash UInt32,
            completed UInt8,
            score Int32,
            kills UInt32,
            assists UInt32,
            deaths UInt32,
            precision_kills UInt32,
            super_kills UInt32,
            grenade_kills UInt32,
            melee_kills UInt32,
            time_played_seconds UInt32,
            start_seconds UInt32,
            weapons Nested(
                weapon_hash UInt32,
                kills UInt32,
                precision_kills UInt32
            )
        )
    ),
    is_whitelisted UInt8,
    season_id UInt16,
    skull_hashes Array(UInt32),
    version UInt64,
    is_deleted UInt8
)
ENGINE = ReplacingMergeTree(version, is_deleted)
PRIMARY KEY (date_completed, instance_id)
ORDER BY (date_completed, instance_id)
SETTINGS index_granularity = 8192;

CREATE VIEW IF NOT EXISTS instance_live AS
SELECT * EXCEPT (version, is_deleted)
FROM instance_replica FINAL;

-- The hourly views store nothing, so a corrected or deleted instance is never counted twice.
CREATE VIEW IF NOT EXISTS player_population_by_hour_live AS
SELECT
    arrayJoin(arrayMap(x -> CAST(x, 'DateTime'), range(toUnixTimestamp(toStartOfHour(i.date_started)), toUnixTimestamp(i.date_completed), 3600))) AS hour,
    av.activity_id AS activity_id,
    sum(i.player_count) AS player_count
FROM instance_live AS i
INNER JOIN activity_version AS av ON CAST(i.hash AS Int64) = av.hash
WHERE i.player_count < 50 AND i.date_completed > now() - INTERVAL 1 MONTH
GROUP BY
    hour,
    activity_id;

CREATE VIEW IF NOT EXISTS weapon_meta_by_hour_live AS
SELECT
    toStartOfHour(i.date_completed) AS hour,
    av.activity_id AS activity_id,
    weapon.weapon_hash AS weapon_hash,
    count() AS usage_count,
    sum(weapon.kills) AS kill_count,
    sum(weapon.precision_kills) AS precision_kill_count
FROM instance_live AS i
INNER JOIN activity_version AS av ON CAST(i.hash AS Int64) = av.hash
ARRAY JOIN arrayFlatten(arrayMap(p -> arrayMap(c -> c.weapons, p.characters), i.players)) AS weapon
WHERE i.date_completed > now() - INTERVAL 1 MONTH
GROUP BY
    hour,
    activity_id,
    weapon_hash;

-- +goose Down
DROP VIEW IF EXISTS weapon_meta_by_hour_live;
DROP VIEW IF EXISTS player_population_by_hour_live;
DROP VIEW IF EXISTS instance_live;
DROP TABLE IF EXISTS instance_replica;
