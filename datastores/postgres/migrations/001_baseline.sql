-- +goose Up
-- Baseline: the production schema as of 2026-12-21, captured with pg_dump -s. Earlier history is not replayed; production already has everything here.

CREATE SCHEMA IF NOT EXISTS api_access;

CREATE SCHEMA IF NOT EXISTS cache;

CREATE SCHEMA IF NOT EXISTS clan;

CREATE SCHEMA IF NOT EXISTS core;

CREATE SCHEMA IF NOT EXISTS definitions;

CREATE SCHEMA IF NOT EXISTS extended;

CREATE SCHEMA IF NOT EXISTS flagging;

CREATE SCHEMA IF NOT EXISTS leaderboard;

CREATE SCHEMA IF NOT EXISTS raw;

CREATE SCHEMA IF NOT EXISTS subscriptions;

CREATE TYPE definitions."WeaponAmmoType" AS ENUM (
    'Primary',
    'Special',
    'Heavy'
);

CREATE TYPE definitions."WeaponElement" AS ENUM (
    'Kinetic',
    'Arc',
    'Solar',
    'Void',
    'Stasis',
    'Strand'
);

CREATE TYPE definitions."WeaponRarity" AS ENUM (
    'Common',
    'Uncommon',
    'Rare',
    'Legendary',
    'Exotic'
);

CREATE TYPE definitions."WeaponSlot" AS ENUM (
    'Kinetic',
    'Energy',
    'Power'
);

CREATE TYPE definitions."WeaponType" AS ENUM (
    'Auto Rifle',
    'Shotgun',
    'Machine Gun',
    'Hand Cannon',
    'Rocket Launcher',
    'Fusion Rifle',
    'Sniper Rifle',
    'Pulse Rifle',
    'Scout Rifle',
    'Sidearm',
    'Sword',
    'Linear Fusion Rifle',
    'Grenade Launcher',
    'Submachine Gun',
    'Trace Rifle',
    'Bow',
    'Glaive'
);

CREATE TYPE public."BlacklistReportSource" AS ENUM (
    'Manual',
    'WebReport',
    'CheatCheck',
    'BlacklistedPlayerCascade'
);

CREATE TYPE public."WorldFirstLeaderboardType" AS ENUM (
    'Normal',
    'Challenge',
    'Prestige',
    'Master'
);

-- +goose StatementBegin
CREATE FUNCTION definitions.get_ammo_type(ammotype integer) RETURNS definitions."WeaponAmmoType"
    LANGUAGE plpgsql IMMUTABLE
    AS $$
DECLARE
    ammo "WeaponAmmoType";
BEGIN
    CASE ammoType
        WHEN 1 THEN ammo := 'Primary';
        WHEN 2 THEN ammo := 'Special';
        WHEN 3 THEN ammo := 'Heavy';
        ELSE RAISE EXCEPTION 'Invalid ammoType';
    END CASE;
    
    RETURN ammo;
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION definitions.get_element(default_damage_type integer) RETURNS definitions."WeaponElement"
    LANGUAGE plpgsql IMMUTABLE
    AS $$
DECLARE
    element "WeaponElement";
BEGIN
    CASE default_damage_type
        WHEN 1 THEN element := 'Kinetic';
        WHEN 2 THEN element := 'Arc';
        WHEN 3 THEN element := 'Solar';
        WHEN 4 THEN element := 'Void';
        WHEN 6 THEN element := 'Stasis';
        WHEN 7 THEN element := 'Strand';
        ELSE RAISE EXCEPTION 'Invalid defaultDamageType';
    END CASE;
    
    RETURN element;
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION definitions.get_season(start_date_utc timestamp with time zone) RETURNS integer
    LANGUAGE plpgsql IMMUTABLE
    AS $$
DECLARE
    season_id INTEGER;
BEGIN
    SELECT ("id") INTO season_id FROM "definitions"."season"
    WHERE "definitions"."season"."start_date" < start_date_utc
    ORDER BY "definitions"."season"."start_date" DESC
    LIMIT 1;

    -- If no season found, raise an error - this indicates missing season data
    IF season_id IS NULL THEN
        RAISE EXCEPTION 'No season found for date %', start_date_utc;
    END IF;

    RETURN season_id;
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION definitions.get_slot(equipmentslottypehash bigint) RETURNS definitions."WeaponSlot"
    LANGUAGE plpgsql IMMUTABLE
    AS $$
DECLARE
    slot "WeaponSlot";
BEGIN
    CASE equipmentSlotTypeHash
        WHEN 1498876634 THEN slot := 'Kinetic';
        WHEN 2465295065 THEN slot := 'Energy';
        WHEN 953998645 THEN slot := 'Power';
        ELSE RAISE EXCEPTION 'Invalid equipmentSlotTypeHash';
    END CASE;
    
    RETURN slot;
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION definitions.get_weapon_type(itemsubtype integer) RETURNS definitions."WeaponType"
    LANGUAGE plpgsql IMMUTABLE
    AS $$
DECLARE
    weapon_type "WeaponType";
BEGIN
    CASE itemSubType
        WHEN 6 THEN weapon_type := 'Auto Rifle';
        WHEN 7 THEN weapon_type := 'Shotgun';
        WHEN 8 THEN weapon_type := 'Machine Gun';
        WHEN 9 THEN weapon_type := 'Hand Cannon';
        WHEN 10 THEN weapon_type := 'Rocket Launcher';
        WHEN 11 THEN weapon_type := 'Fusion Rifle';
        WHEN 12 THEN weapon_type := 'Sniper Rifle';
        WHEN 13 THEN weapon_type := 'Pulse Rifle';
        WHEN 14 THEN weapon_type := 'Scout Rifle';
        WHEN 17 THEN weapon_type := 'Sidearm';
        WHEN 18 THEN weapon_type := 'Sword';
        WHEN 22 THEN weapon_type := 'Linear Fusion Rifle';
        WHEN 23 THEN weapon_type := 'Grenade Launcher';
        WHEN 24 THEN weapon_type := 'Submachine Gun';
        WHEN 25 THEN weapon_type := 'Trace Rifle';
        WHEN 31 THEN weapon_type := 'Bow';
        WHEN 33 THEN weapon_type := 'Glaive';
        ELSE
            RAISE EXCEPTION 'Invalid itemSubType: %', itemSubType;
    END CASE;
    
    RETURN weapon_type;
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION public.create_individual_leaderboard_view(stat_column text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  EXECUTE FORMAT('
    CREATE MATERIALIZED VIEW individual_leaderboard_%I AS
    SELECT
      membership_id,
      raid_id,
      ROW_NUMBER() OVER (PARTITION BY raid_id ORDER BY %I DESC, membership_id ASC) AS position,
      RANK() OVER (PARTITION BY raid_id ORDER BY %I DESC) AS rank
    FROM player_stats
    WHERE %I > 0;
    
    CREATE INDEX idx_individual_leaderboard_%I ON individual_leaderboard_%I (raid_id, position ASC);
    CREATE INDEX idx_individual_leaderboard_%I_membership_id ON individual_leaderboard_%I (membership_id);',
    stat_column, stat_column, stat_column, stat_column,
    stat_column, stat_column, stat_column, stat_column);
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION public.create_individual_leaderboard_view(stat_column text, cron text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  EXECUTE FORMAT('
    CREATE MATERIALIZED VIEW public.individual_leaderboard_%I AS
    SELECT
      membership_id,
      raid_id,
      %I as value,
      ROW_NUMBER() OVER (PARTITION BY raid_id ORDER BY %I DESC, membership_id ASC) AS position,
      RANK() OVER (PARTITION BY raid_id ORDER BY %I DESC) AS rank
    FROM player_stats
    WHERE %I > 0;

    CREATE UNIQUE INDEX idx_individual_leaderboard_%I_position ON public.individual_leaderboard_%I (raid_id, position ASC);
    CREATE UNIQUE INDEX idx_individual_leaderboard_%I_membership_id ON public.individual_leaderboard_%I (raid_id, membership_id);
    
    
    ',
    stat_column, stat_column, stat_column, stat_column,
    stat_column, stat_column, stat_column, stat_column,
    stat_column);
    
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION public.decrement_clears_trigger() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- Check if player_activity.completed is true
    IF OLD.completed = true THEN
        -- Decrement the clears column in the player table 
        UPDATE player SET clears = clears - 1
        WHERE membership_id = OLD.membership_id;
    END IF;
    RETURN OLD;
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION public.get_season(sd timestamp without time zone) RETURNS integer
    LANGUAGE plpgsql IMMUTABLE
    AS $$
DECLARE
    season_id INTEGER;
BEGIN
    SELECT ("id") INTO season_id FROM "season"
    WHERE "season"."start_date" < sd AT TIME ZONE 'UTC'
    ORDER BY "season"."start_date" DESC
    LIMIT 1;

    RETURN season_id;
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION public.get_season(sd timestamp with time zone) RETURNS integer
    LANGUAGE plpgsql IMMUTABLE
    AS $$
DECLARE
    season_id INTEGER;
BEGIN
    SELECT ("id") INTO season_id FROM "season"
    WHERE "season"."start_date" AT TIME ZONE 'UTC' < sd 
    ORDER BY "season"."start_date" AT TIME ZONE 'UTC' DESC 
    LIMIT 1;

    RETURN season_id;
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION public.season(p_input_completion_date timestamp with time zone) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_season_number integer;
    v_season_dates timestamp with time zone[] := ARRAY[
        '2017-12-05T17:00:00Z',
        '2018-05-08T18:00:00Z',
        '2018-09-04T17:00:00Z',
        '2018-11-27T17:00:00Z',
        '2019-03-05T17:00:00Z',
        '2019-06-04T17:00:00Z',
        '2019-10-01T17:00:00Z',
        '2019-12-10T17:00:00Z',
        '2020-03-10T17:00:00Z',
        '2020-06-09T17:00:00Z',
        '2020-11-10T17:00:00Z',
        '2021-02-09T17:00:00Z',
        '2021-05-11T17:00:00Z',
        '2021-08-24T17:00:00Z',
        '2022-02-22T17:00:00Z',
        '2022-05-24T17:00:00Z',
        '2022-08-23T17:00:00Z',
        '2022-12-06T17:00:00Z',
        '2023-02-28T17:00:00Z',
        '2023-05-23T17:00:00Z',
        '2023-08-22T17:00:00Z',
        '2023-11-28T17:00:00Z',
        '2024-06-04T17:00:00Z',
        -- add new seasons here
        '2099-12-31T17:00:00Z'
    ];
    v_low integer := 1;
    v_high integer := array_length(v_season_dates, 1);
BEGIN
    WHILE v_low <= v_high LOOP
        DECLARE
            v_mid integer := floor((v_low + v_high) / 2);
        BEGIN
            IF p_input_completion_date >= v_season_dates[v_mid] THEN
                v_low := v_mid + 1;
            ELSE
                v_high := v_mid - 1;
            END IF;
        END;
    END LOOP;

    v_season_number := v_high + 1;

    RETURN v_season_number;
END;
$$;
-- +goose StatementEnd

-- +goose StatementBegin
CREATE FUNCTION public.update_wfr_scores() RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    updated_count INTEGER;
BEGIN
    -- Lock the player table to avoid deadlocks during concurrent updates
    LOCK TABLE player IN SHARE ROW EXCLUSIVE MODE;

    -- Reset scores
    UPDATE player SET wfr_score = 0 WHERE wfr_score <> 0;

    -- Compute new scores
    WITH unnested_entries AS (
        SELECT
            world_first_contest_leaderboard.*,
            jsonb_array_elements(membership_ids)::bigint AS membership_id
        FROM world_first_contest_leaderboard
    ), pscores AS (
        SELECT DISTINCT ON (membership_id, activity_id)
            membership_id,
            ((1 / SQRT(rank)) * POWER(1.25, activity_id - 1)) AS score
        FROM unnested_entries
        ORDER BY membership_id, activity_id, rank ASC
    ), total_scores AS (
        SELECT
            membership_id,
            SUM(score) AS wfr_score
        FROM pscores
        GROUP BY membership_id
    )
    -- Apply new scores
    UPDATE player
    SET wfr_score = total_scores.wfr_score
    FROM total_scores
    WHERE player.membership_id = total_scores.membership_id;

    -- Return number of affected players
    GET DIAGNOSTICS updated_count = ROW_COUNT;
    RETURN updated_count;
END;
$$;
-- +goose StatementEnd

CREATE TABLE api_access.consumer (
    id bigint NOT NULL,
    name text NOT NULL,
    kind text NOT NULL,
    tier_id text NOT NULL,
    owner_membership_id bigint,
    contact text,
    status text DEFAULT 'active'::text NOT NULL,
    created_at timestamp(3) with time zone DEFAULT now() NOT NULL,
    updated_at timestamp(3) with time zone DEFAULT now() NOT NULL,
    CONSTRAINT consumer_kind_chk CHECK ((kind = ANY (ARRAY['first_party'::text, 'third_party'::text, 'bot'::text, 'admin'::text]))),
    CONSTRAINT consumer_status_chk CHECK ((status = ANY (ARRAY['active'::text, 'suspended'::text, 'revoked'::text])))
);

CREATE SEQUENCE api_access.consumer_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE api_access.consumer_id_seq OWNED BY api_access.consumer.id;

CREATE TABLE api_access.key (
    id bigint NOT NULL,
    consumer_id bigint NOT NULL,
    key_hash bytea NOT NULL,
    key_prefix text NOT NULL,
    origins text[],
    expires_at timestamp(3) with time zone,
    revoked_at timestamp(3) with time zone,
    last_used_at timestamp(3) with time zone,
    created_at timestamp(3) with time zone DEFAULT now() NOT NULL,
    CONSTRAINT key_hash_len_chk CHECK ((octet_length(key_hash) = 32))
);

CREATE SEQUENCE api_access.key_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE api_access.key_id_seq OWNED BY api_access.key.id;

CREATE TABLE api_access.tier (
    id text NOT NULL,
    scopes text[] NOT NULL,
    requests_per_minute integer NOT NULL,
    heavy_requests_per_minute integer NOT NULL,
    CONSTRAINT tier_limits_chk CHECK (((requests_per_minute > 0) AND (heavy_requests_per_minute > 0)))
);

CREATE TABLE core.player (
    membership_type integer,
    icon_path text,
    display_name text,
    bungie_global_display_name text,
    bungie_global_display_name_code text,
    last_seen timestamp(3) with time zone NOT NULL,
    membership_id bigint NOT NULL,
    clears integer DEFAULT 0 NOT NULL,
    fresh_clears integer DEFAULT 0 NOT NULL,
    sherpas integer DEFAULT 0 NOT NULL,
    sum_of_best integer,
    last_crawled timestamp(3) with time zone,
    bungie_name text GENERATED ALWAYS AS (
CASE
    WHEN ((bungie_global_display_name IS NOT NULL) AND (bungie_global_display_name_code IS NOT NULL)) THEN ((bungie_global_display_name || '#'::text) || bungie_global_display_name_code)
    ELSE display_name
END) STORED,
    cheat_level smallint DEFAULT 0 NOT NULL,
    is_private boolean DEFAULT false NOT NULL,
    history_last_crawled timestamp(3) with time zone,
    total_time_played_seconds integer DEFAULT 0 NOT NULL,
    first_seen timestamp(3) with time zone DEFAULT now(),
    is_whitelisted boolean DEFAULT false,
    wfr_score double precision DEFAULT 0 NOT NULL,
    updated_at timestamp(3) with time zone DEFAULT now(),
    _search_score double precision GENERATED ALWAYS AS (((sqrt(((clears + 1))::double precision) * power((2)::double precision, GREATEST((0)::double precision, (date_part('epoch'::text, (last_seen - '2017-08-27 00:00:00+00'::timestamp with time zone)) / (20000000)::double precision)))) * sqrt((wfr_score + (1)::double precision)))) STORED,
    CONSTRAINT cheat_level_range CHECK (((cheat_level >= 0) AND (cheat_level <= 4)))
);

CREATE MATERIALIZED VIEW cache._global_leaderboard_cache AS
 SELECT player.membership_id,
    player.clears,
    player.fresh_clears,
    player.sherpas,
    player.sum_of_best,
    player.total_time_played_seconds,
    player.wfr_score,
    (count(*) OVER ())::numeric AS total_count
   FROM core.player
  WHERE ((player.clears > 0) AND (NOT player.is_private) AND (player.cheat_level < 2))
  WITH DATA;

CREATE TABLE core.player_stats (
    membership_id bigint NOT NULL,
    activity_id integer NOT NULL,
    fresh_clears integer DEFAULT 0 NOT NULL,
    sherpas integer DEFAULT 0 NOT NULL,
    clears integer DEFAULT 0 NOT NULL,
    fastest_instance_id bigint,
    total_time_played_seconds integer DEFAULT 0 NOT NULL
);

CREATE MATERIALIZED VIEW cache._individual_activity_leaderboard_cache AS
 SELECT ps.activity_id,
    ps.membership_id,
    ps.clears,
    ps.fresh_clears,
    ps.sherpas,
    ps.total_time_played_seconds,
    count(*) OVER (PARTITION BY ps.activity_id) AS total_count
   FROM (core.player_stats ps
     JOIN core.player p ON ((p.membership_id = ps.membership_id)))
  WHERE ((ps.clears > 0) AND (NOT p.is_private) AND (p.cheat_level < 2))
  WITH DATA;

CREATE TABLE clan.clan (
    group_id bigint NOT NULL,
    name text NOT NULL,
    motto text NOT NULL,
    call_sign text NOT NULL,
    clan_banner_data jsonb NOT NULL,
    updated_at timestamp(3) with time zone NOT NULL
);

CREATE TABLE clan.clan_members (
    group_id bigint NOT NULL,
    membership_id bigint NOT NULL
);

CREATE TABLE core.instance (
    flawless boolean,
    completed boolean NOT NULL,
    fresh boolean,
    player_count integer NOT NULL,
    date_started timestamp(0) with time zone NOT NULL,
    date_completed timestamp(0) with time zone NOT NULL,
    instance_id bigint NOT NULL,
    hash bigint NOT NULL,
    platform_type integer NOT NULL,
    duration integer NOT NULL,
    score integer DEFAULT 0 NOT NULL,
    is_whitelisted boolean DEFAULT false,
    skull_hashes bigint[] DEFAULT ARRAY[]::bigint[] NOT NULL,
    season_id integer GENERATED ALWAYS AS (definitions.get_season(date_started)) STORED NOT NULL
);

CREATE TABLE core.instance_player (
    completed boolean NOT NULL,
    time_played_seconds integer DEFAULT 0 NOT NULL,
    instance_id bigint NOT NULL,
    membership_id bigint NOT NULL,
    is_first_clear boolean DEFAULT false,
    sherpas integer DEFAULT 0
);

CREATE TABLE definitions.activity_definition (
    id integer NOT NULL,
    name text NOT NULL,
    is_sunset boolean DEFAULT false NOT NULL,
    is_raid boolean DEFAULT true NOT NULL,
    path text NOT NULL,
    release_date timestamp(0) with time zone NOT NULL,
    contest_end timestamp(0) with time zone,
    week_one_end timestamp(0) with time zone,
    milestone_hash bigint,
    day_one_end timestamp(0) with time zone GENERATED ALWAYS AS ((timezone('UTC'::text, release_date) + '1 day'::interval)) STORED,
    splash_path text NOT NULL
);

CREATE TABLE definitions.activity_feat_definition (
    hash bigint NOT NULL,
    skull_hash bigint NOT NULL,
    name text NOT NULL,
    name_short text GENERATED ALWAYS AS (btrim(regexp_replace(name, '^Feat:\s*'::text, ''::text, 'i'::text))) STORED,
    description text NOT NULL,
    icon_path text NOT NULL,
    description_short text NOT NULL,
    modifier_power_contribution integer NOT NULL,
    created_at timestamp(3) with time zone DEFAULT now() NOT NULL
);

CREATE TABLE definitions.activity_version (
    hash bigint NOT NULL,
    activity_id integer NOT NULL,
    version_id integer NOT NULL,
    is_world_first boolean DEFAULT false NOT NULL,
    release_date_override timestamp(0) with time zone,
    is_contest_eligible boolean DEFAULT false NOT NULL
);

CREATE TABLE definitions.class_definition (
    hash bigint NOT NULL,
    name text NOT NULL
);

CREATE TABLE definitions.season (
    id integer NOT NULL,
    short_name text NOT NULL,
    long_name text NOT NULL,
    dlc text NOT NULL,
    start_date timestamp(0) with time zone NOT NULL
);

CREATE TABLE definitions.version_definition (
    id integer NOT NULL,
    name text NOT NULL,
    associated_activity_id integer,
    path text NOT NULL,
    is_challenge_mode boolean DEFAULT false NOT NULL
);

CREATE TABLE definitions.weapon_definition (
    hash bigint NOT NULL,
    name text NOT NULL,
    icon_path text NOT NULL,
    weapon_type definitions."WeaponType" NOT NULL,
    element definitions."WeaponElement" NOT NULL,
    slot definitions."WeaponSlot" NOT NULL,
    ammo_type definitions."WeaponAmmoType" NOT NULL,
    rarity definitions."WeaponRarity" NOT NULL
);

CREATE TABLE extended.instance_character (
    instance_id bigint NOT NULL,
    membership_id bigint NOT NULL,
    character_id bigint NOT NULL,
    class_hash bigint,
    emblem_hash bigint,
    completed boolean NOT NULL,
    score integer DEFAULT 0 NOT NULL,
    kills integer DEFAULT 0 NOT NULL,
    assists integer DEFAULT 0 NOT NULL,
    deaths integer DEFAULT 0 NOT NULL,
    precision_kills integer DEFAULT 0 NOT NULL,
    super_kills integer DEFAULT 0 NOT NULL,
    grenade_kills integer DEFAULT 0 NOT NULL,
    melee_kills integer DEFAULT 0 NOT NULL,
    time_played_seconds integer NOT NULL,
    start_seconds integer NOT NULL
);

CREATE TABLE extended.instance_character_weapon (
    instance_id bigint NOT NULL,
    membership_id bigint NOT NULL,
    character_id bigint NOT NULL,
    weapon_hash bigint NOT NULL,
    kills integer DEFAULT 0 NOT NULL,
    precision_kills integer DEFAULT 0 NOT NULL
);

CREATE TABLE flagging.blacklist_instance (
    instance_id bigint NOT NULL,
    report_source public."BlacklistReportSource" NOT NULL,
    report_id bigint,
    cheat_check_version text,
    reason text NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);

CREATE TABLE flagging.blacklist_instance_player (
    instance_id bigint NOT NULL,
    membership_id bigint NOT NULL,
    reason text NOT NULL
);

CREATE TABLE flagging.flag_instance (
    instance_id bigint NOT NULL,
    cheat_check_version text NOT NULL,
    cheat_check_bitmask bigint NOT NULL,
    flagged_at timestamp with time zone DEFAULT now() NOT NULL,
    cheat_probability numeric,
    CONSTRAINT flag_instance_cheat_probability_check CHECK (((cheat_probability >= (0)::numeric) AND (cheat_probability <= (1)::numeric)))
);

CREATE TABLE flagging.flag_instance_player (
    instance_id bigint NOT NULL,
    membership_id bigint NOT NULL,
    cheat_check_version text NOT NULL,
    cheat_check_bitmask bigint NOT NULL,
    flagged_at timestamp with time zone DEFAULT now() NOT NULL,
    cheat_probability numeric,
    CONSTRAINT flag_instance_player_cheat_probability_check CHECK (((cheat_probability >= (0)::numeric) AND (cheat_probability <= (1)::numeric)))
);

CREATE MATERIALIZED VIEW leaderboard.clan_leaderboard AS
 WITH ranked_players AS (
         SELECT cm.group_id,
            p.membership_id,
            p.clears,
            p.fresh_clears,
            p.sherpas,
            p.total_time_played_seconds,
            p.wfr_score,
            row_number() OVER (PARTITION BY cm.group_id ORDER BY p.wfr_score DESC) AS rn
           FROM ((clan.clan_members cm
             JOIN core.player p USING (membership_id))
             JOIN clan.clan USING (group_id))
        )
 SELECT rp.group_id,
    count(rp.membership_id) AS known_member_count,
    sum(rp.clears) AS clears,
    round(avg(rp.clears)) AS average_clears,
    sum(rp.fresh_clears) AS fresh_clears,
    round(avg(rp.fresh_clears)) AS average_fresh_clears,
    sum(rp.sherpas) AS sherpas,
    round(avg(rp.sherpas)) AS average_sherpas,
    sum(rp.total_time_played_seconds) AS time_played_seconds,
    round(avg(rp.total_time_played_seconds)) AS average_time_played_seconds,
    sum(rp.wfr_score) AS total_contest_score,
    (((3)::double precision * sum((rp.wfr_score * (power(0.9, ((rp.rn - 6))::numeric))::double precision))) / (power(((1 + count(rp.membership_id)))::numeric, (1.0 / (3)::numeric)))::double precision) AS weighted_contest_score
   FROM ranked_players rp
  GROUP BY rp.group_id
  WITH DATA;

CREATE MATERIALIZED VIEW leaderboard.individual_global_leaderboard AS
 WITH base AS (
         SELECT _global_leaderboard_cache.membership_id,
            _global_leaderboard_cache.clears,
            _global_leaderboard_cache.fresh_clears,
            _global_leaderboard_cache.sherpas,
            _global_leaderboard_cache.sum_of_best,
            _global_leaderboard_cache.total_time_played_seconds,
            _global_leaderboard_cache.wfr_score,
            _global_leaderboard_cache.total_count
           FROM cache._global_leaderboard_cache
        ), total_count AS (
         SELECT DISTINCT base_1.total_count AS cnt
           FROM base base_1
         LIMIT 1
        ), clears_ranked AS (
         SELECT base_1.membership_id,
            base_1.clears,
            row_number() OVER (ORDER BY base_1.clears DESC, base_1.membership_id) AS clears_position,
            rank() OVER (ORDER BY base_1.clears DESC) AS clears_rank,
            (1.0 - (((rank() OVER (ORDER BY base_1.clears DESC) - 1))::numeric / (tc.cnt - (1)::numeric))) AS clears_percentile
           FROM base base_1,
            total_count tc
        ), fresh_clears_ranked AS (
         SELECT base_1.membership_id,
            base_1.fresh_clears,
            row_number() OVER (ORDER BY base_1.fresh_clears DESC, base_1.membership_id) AS fresh_clears_position,
            rank() OVER (ORDER BY base_1.fresh_clears DESC) AS fresh_clears_rank,
            (1.0 - (((rank() OVER (ORDER BY base_1.fresh_clears DESC) - 1))::numeric / (tc.cnt - (1)::numeric))) AS fresh_clears_percentile
           FROM base base_1,
            total_count tc
        ), sherpas_ranked AS (
         SELECT base_1.membership_id,
            base_1.sherpas,
            row_number() OVER (ORDER BY base_1.sherpas DESC, base_1.membership_id) AS sherpas_position,
            rank() OVER (ORDER BY base_1.sherpas DESC) AS sherpas_rank,
            (1.0 - (((rank() OVER (ORDER BY base_1.sherpas DESC) - 1))::numeric / (tc.cnt - (1)::numeric))) AS sherpas_percentile
           FROM base base_1,
            total_count tc
        ), speed_ranked AS (
         SELECT base_1.membership_id,
            base_1.sum_of_best AS speed,
            row_number() OVER (ORDER BY base_1.sum_of_best, base_1.membership_id) AS speed_position,
            rank() OVER (ORDER BY base_1.sum_of_best) AS speed_rank,
            (1.0 - (((rank() OVER (ORDER BY base_1.sum_of_best) - 1))::numeric / (tc.cnt - (1)::numeric))) AS speed_percentile
           FROM base base_1,
            total_count tc
        ), total_time_played_ranked AS (
         SELECT base_1.membership_id,
            base_1.total_time_played_seconds AS total_time_played,
            row_number() OVER (ORDER BY base_1.total_time_played_seconds DESC, base_1.membership_id) AS total_time_played_position,
            rank() OVER (ORDER BY base_1.total_time_played_seconds DESC) AS total_time_played_rank,
            (1.0 - (((rank() OVER (ORDER BY base_1.total_time_played_seconds DESC) - 1))::numeric / (tc.cnt - (1)::numeric))) AS total_time_played_percentile
           FROM base base_1,
            total_count tc
        ), wfr_score_ranked AS (
         SELECT base_1.membership_id,
            base_1.wfr_score,
            row_number() OVER (ORDER BY base_1.wfr_score DESC, base_1.membership_id) AS wfr_score_position,
            rank() OVER (ORDER BY base_1.wfr_score DESC) AS wfr_score_rank,
            (1.0 - (((rank() OVER (ORDER BY base_1.wfr_score DESC) - 1))::numeric / (tc.cnt - (1)::numeric))) AS wfr_score_percentile
           FROM base base_1,
            total_count tc
        )
 SELECT base.membership_id,
    clears_ranked.clears,
    clears_ranked.clears_position,
    clears_ranked.clears_rank,
    clears_ranked.clears_percentile,
    fresh_clears_ranked.fresh_clears,
    fresh_clears_ranked.fresh_clears_position,
    fresh_clears_ranked.fresh_clears_rank,
    fresh_clears_ranked.fresh_clears_percentile,
    sherpas_ranked.sherpas,
    sherpas_ranked.sherpas_position,
    sherpas_ranked.sherpas_rank,
    sherpas_ranked.sherpas_percentile,
    speed_ranked.speed,
    speed_ranked.speed_position,
    speed_ranked.speed_rank,
    speed_ranked.speed_percentile,
    total_time_played_ranked.total_time_played,
    total_time_played_ranked.total_time_played_position,
    total_time_played_ranked.total_time_played_rank,
    total_time_played_ranked.total_time_played_percentile,
    wfr_score_ranked.wfr_score,
    wfr_score_ranked.wfr_score_position,
    wfr_score_ranked.wfr_score_rank,
    wfr_score_ranked.wfr_score_percentile
   FROM ((((((base
     JOIN clears_ranked USING (membership_id))
     JOIN fresh_clears_ranked USING (membership_id))
     JOIN sherpas_ranked USING (membership_id))
     JOIN speed_ranked USING (membership_id))
     JOIN total_time_played_ranked USING (membership_id))
     JOIN wfr_score_ranked USING (membership_id))
  WITH DATA;

CREATE MATERIALIZED VIEW leaderboard.individual_pantheon_version_leaderboard AS
 WITH pantheon_base AS (
         SELECT ip.membership_id,
            av.version_id,
            count(*) AS clears,
            count(*) FILTER (WHERE i.fresh) AS fresh_clears,
            sum(COALESCE(i.score, 0)) AS score
           FROM (((core.instance_player ip
             JOIN core.instance i ON ((i.instance_id = ip.instance_id)))
             JOIN core.player p ON ((p.membership_id = ip.membership_id)))
             JOIN definitions.activity_version av ON ((av.hash = i.hash)))
          WHERE ((av.activity_id = ANY (ARRAY[101, 102])) AND ip.completed AND i.completed AND (NOT p.is_private) AND (p.cheat_level < 2))
          GROUP BY ip.membership_id, av.version_id
        )
 SELECT pantheon_base.membership_id,
    pantheon_base.version_id,
    pantheon_base.clears,
    row_number() OVER (PARTITION BY pantheon_base.version_id ORDER BY pantheon_base.clears DESC, pantheon_base.membership_id) AS clears_position,
    rank() OVER (PARTITION BY pantheon_base.version_id ORDER BY pantheon_base.clears DESC) AS clears_rank,
    pantheon_base.fresh_clears,
    row_number() OVER (PARTITION BY pantheon_base.version_id ORDER BY pantheon_base.fresh_clears DESC, pantheon_base.membership_id) AS fresh_clears_position,
    rank() OVER (PARTITION BY pantheon_base.version_id ORDER BY pantheon_base.fresh_clears DESC) AS fresh_clears_rank,
    pantheon_base.score,
    row_number() OVER (PARTITION BY pantheon_base.version_id ORDER BY pantheon_base.score DESC, pantheon_base.membership_id) AS score_position,
    rank() OVER (PARTITION BY pantheon_base.version_id ORDER BY pantheon_base.score DESC) AS score_rank
   FROM pantheon_base
  WHERE (pantheon_base.clears > 0)
  WITH DATA;

CREATE MATERIALIZED VIEW leaderboard.individual_raid_leaderboard AS
 WITH base AS (
         SELECT _individual_activity_leaderboard_cache.activity_id,
            _individual_activity_leaderboard_cache.membership_id,
            _individual_activity_leaderboard_cache.clears,
            _individual_activity_leaderboard_cache.fresh_clears,
            _individual_activity_leaderboard_cache.sherpas,
            _individual_activity_leaderboard_cache.total_time_played_seconds,
            _individual_activity_leaderboard_cache.total_count
           FROM cache._individual_activity_leaderboard_cache
          WHERE (_individual_activity_leaderboard_cache.activity_id IN ( SELECT activity_definition.id
                   FROM definitions.activity_definition
                  WHERE (activity_definition.is_raid = true)))
        ), ranked AS (
         SELECT base.activity_id,
            base.membership_id,
            base.clears,
            row_number() OVER (PARTITION BY base.activity_id ORDER BY base.clears DESC, base.membership_id) AS clears_position,
            rank() OVER (PARTITION BY base.activity_id ORDER BY base.clears DESC) AS clears_rank,
            base.fresh_clears,
            row_number() OVER (PARTITION BY base.activity_id ORDER BY base.fresh_clears DESC, base.membership_id) AS fresh_clears_position,
            rank() OVER (PARTITION BY base.activity_id ORDER BY base.fresh_clears DESC) AS fresh_clears_rank,
            base.sherpas,
            row_number() OVER (PARTITION BY base.activity_id ORDER BY base.sherpas DESC, base.membership_id) AS sherpas_position,
            rank() OVER (PARTITION BY base.activity_id ORDER BY base.sherpas DESC) AS sherpas_rank,
            base.total_time_played_seconds AS total_time_played,
            row_number() OVER (PARTITION BY base.activity_id ORDER BY base.total_time_played_seconds DESC, base.membership_id) AS total_time_played_position,
            rank() OVER (PARTITION BY base.activity_id ORDER BY base.total_time_played_seconds DESC) AS total_time_played_rank,
            NULLIF((base.total_count - 1), 0) AS count_minus_one
           FROM base
        )
 SELECT ranked.activity_id,
    ranked.membership_id,
    ranked.clears,
    ranked.clears_position,
    ranked.clears_rank,
    (1.0 - (((ranked.clears_rank - 1))::numeric / (ranked.count_minus_one)::numeric)) AS clears_percentile,
    ranked.fresh_clears,
    ranked.fresh_clears_position,
    ranked.fresh_clears_rank,
    (1.0 - (((ranked.fresh_clears_rank - 1))::numeric / (ranked.count_minus_one)::numeric)) AS fresh_clears_percentile,
    ranked.sherpas,
    ranked.sherpas_position,
    ranked.sherpas_rank,
    (1.0 - (((ranked.sherpas_rank - 1))::numeric / (ranked.count_minus_one)::numeric)) AS sherpas_percentile,
    ranked.total_time_played,
    ranked.total_time_played_position,
    ranked.total_time_played_rank,
    (1.0 - (((ranked.total_time_played_rank - 1))::numeric / (ranked.count_minus_one)::numeric)) AS total_time_played_percentile
   FROM ranked
  WITH DATA;

CREATE TABLE leaderboard.pantheon_custom_race_snapshot (
    "position" integer NOT NULL,
    rank integer NOT NULL,
    value double precision NOT NULL,
    instance_id bigint NOT NULL
);

CREATE MATERIALIZED VIEW leaderboard.team_activity_version_leaderboard AS
 WITH raw AS (
         SELECT av.activity_id,
            av.version_id,
            ci.instance_id,
            date_part('epoch'::text, (ci.date_completed - COALESCE(av.release_date_override, ad.release_date))) AS value,
            row_number() OVER (PARTITION BY av.activity_id, av.version_id ORDER BY ci.date_completed) AS "position",
            rank() OVER (PARTITION BY av.activity_id, av.version_id ORDER BY ci.date_completed) AS rank
           FROM ((( SELECT activity_version.hash,
                    activity_version.activity_id,
                    activity_version.version_id,
                    activity_version.release_date_override
                   FROM definitions.activity_version
                  WHERE (activity_version.version_id <> 2)
                  ORDER BY activity_version.activity_id, activity_version.version_id
                 LIMIT 100) av
             JOIN definitions.activity_definition ad ON ((ad.id = av.activity_id)))
             LEFT JOIN LATERAL ( SELECT ci_1.instance_id,
                    ci_1.date_completed
                   FROM (core.instance ci_1
                     LEFT JOIN flagging.blacklist_instance b ON ((b.instance_id = ci_1.instance_id)))
                  WHERE ((ci_1.hash = av.hash) AND ci_1.completed AND (b.instance_id IS NULL))
                  ORDER BY ci_1.date_completed
                 LIMIT 1000) ci ON (true))
        )
 SELECT raw.activity_id,
    raw.version_id,
    raw.instance_id,
    raw.value,
    raw."position",
    raw.rank,
    players.membership_ids
   FROM (raw
     LEFT JOIN LATERAL ( SELECT jsonb_agg(ip.membership_id) AS membership_ids
           FROM core.instance_player ip
          WHERE ((ip.instance_id = raw.instance_id) AND ip.completed)
         LIMIT 12) players ON (true))
  WHERE (raw."position" <= 1000)
  WITH DATA;

CREATE MATERIALIZED VIEW leaderboard.world_first_contest_leaderboard AS
 WITH entries AS (
         SELECT av.activity_id,
            row_number() OVER (PARTITION BY av.activity_id ORDER BY i.date_completed) AS "position",
            rank() OVER (PARTITION BY av.activity_id ORDER BY i.date_completed) AS rank,
            i.instance_id,
            i.date_completed,
            date_part('epoch'::text, (i.date_completed - COALESCE(av.release_date_override, ad.release_date))) AS time_after_launch,
            vd.is_challenge_mode
           FROM (((definitions.activity_version av
             JOIN definitions.activity_definition ad ON ((ad.id = av.activity_id)))
             JOIN definitions.version_definition vd ON ((vd.id = av.version_id)))
             LEFT JOIN LATERAL ( SELECT ci.instance_id,
                    ci.date_completed
                   FROM (core.instance ci
                     LEFT JOIN flagging.blacklist_instance b ON ((b.instance_id = ci.instance_id)))
                  WHERE ((ci.hash = av.hash) AND ci.completed AND (b.instance_id IS NULL) AND (ci.date_started < COALESCE(ad.contest_end, now())) AND (ci.date_completed < ad.week_one_end))
                  ORDER BY ci.date_completed
                 LIMIT 100000) i ON (true))
          WHERE (av.is_world_first = true)
        )
 SELECT e.activity_id,
    e."position",
    e.rank,
    e.instance_id,
    e.date_completed,
    e.time_after_launch,
    e.is_challenge_mode,
    players.membership_ids
   FROM (entries e
     LEFT JOIN LATERAL ( SELECT jsonb_agg(ip.membership_id) AS membership_ids
           FROM core.instance_player ip
          WHERE ((ip.instance_id = e.instance_id) AND ip.completed)
         LIMIT 25) players ON (true))
  WITH DATA;

CREATE MATERIALIZED VIEW public.player_connection_edges AS
 WITH players_in_instances AS (
         SELECT instance_player.instance_id,
            array_agg(ROW(instance_player.membership_id, instance_player.time_played_seconds) ORDER BY instance_player.time_played_seconds) AS players
           FROM core.instance_player
          GROUP BY instance_player.instance_id
        )
 SELECT i.instance_id,
    ip1.membership_id AS membership_id_1,
    ip2.membership_id AS membership_id_2,
    sum((LEAST(ip1.time_played_seconds, ip2.time_played_seconds) *
        CASE
            WHEN i.completed THEN 3
            ELSE 1
        END)) AS weight
   FROM (((core.instance i
     JOIN players_in_instances pi ON ((pi.instance_id = i.instance_id)))
     JOIN LATERAL ( SELECT player_2_data.membership_id,
            player_2_data.time_played_seconds
           FROM unnest(pi.players) player_2_data(membership_id bigint, time_played_seconds integer)
         LIMIT 10) ip1 ON (true))
     JOIN LATERAL ( SELECT player_2_data.membership_id,
            player_2_data.time_played_seconds
           FROM unnest(pi.players) player_2_data(membership_id bigint, time_played_seconds integer)
         LIMIT 10) ip2 ON ((true AND (ip1.membership_id < ip2.membership_id))))
  GROUP BY i.instance_id, ip1.membership_id, ip2.membership_id
  ORDER BY i.instance_id, (sum((LEAST(ip1.time_played_seconds, ip2.time_played_seconds) *
        CASE
            WHEN i.completed THEN 3
            ELSE 1
        END))) DESC
  WITH DATA;

CREATE TABLE raw.pgcr (
    instance_id bigint NOT NULL,
    data bytea NOT NULL,
    date_crawled timestamp without time zone DEFAULT now()
);

CREATE TABLE subscriptions.destination (
    id bigint NOT NULL,
    channel_type text NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp(3) with time zone DEFAULT now() NOT NULL,
    updated_at timestamp(3) with time zone DEFAULT now() NOT NULL,
    consecutive_delivery_failures integer DEFAULT 0 NOT NULL,
    last_delivery_success_at timestamp(3) with time zone,
    last_delivery_failure_at timestamp(3) with time zone,
    last_delivery_error text,
    deactivated_at timestamp(3) with time zone,
    deactivation_reason text,
    CONSTRAINT destination_channel_type_chk CHECK ((channel_type = ANY (ARRAY['discord_webhook'::text, 'http_callback'::text])))
);

CREATE SEQUENCE subscriptions.destination_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE subscriptions.destination_id_seq OWNED BY subscriptions.destination.id;

CREATE TABLE subscriptions.discord_destination_config (
    destination_id bigint NOT NULL,
    guild_id text NOT NULL,
    channel_id text NOT NULL,
    webhook_id text NOT NULL,
    webhook_token text NOT NULL,
    created_at timestamp(3) with time zone DEFAULT now() NOT NULL,
    updated_at timestamp(3) with time zone DEFAULT now() NOT NULL
);

CREATE TABLE subscriptions.http_callback_destination_config (
    destination_id bigint NOT NULL,
    callback_url text NOT NULL,
    created_at timestamp(3) with time zone DEFAULT now() NOT NULL,
    updated_at timestamp(3) with time zone DEFAULT now() NOT NULL
);

CREATE TABLE subscriptions.rule (
    id bigint NOT NULL,
    destination_id bigint NOT NULL,
    scope text NOT NULL,
    membership_id bigint,
    group_id bigint,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp(3) with time zone DEFAULT now() NOT NULL,
    require_fresh boolean DEFAULT false NOT NULL,
    require_flawless boolean DEFAULT false NOT NULL,
    require_completed boolean DEFAULT false NOT NULL,
    activity_raid_bitmap bigint DEFAULT 0 NOT NULL,
    updated_at timestamp(3) with time zone DEFAULT now() NOT NULL,
    CONSTRAINT rule_scope_chk CHECK ((scope = ANY (ARRAY['player'::text, 'clan'::text]))),
    CONSTRAINT rule_target_chk CHECK ((((scope = 'player'::text) AND (membership_id IS NOT NULL) AND (group_id IS NULL)) OR ((scope = 'clan'::text) AND (group_id IS NOT NULL) AND (membership_id IS NULL))))
);

CREATE SEQUENCE subscriptions.rule_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE subscriptions.rule_id_seq OWNED BY subscriptions.rule.id;

ALTER TABLE ONLY api_access.consumer ALTER COLUMN id SET DEFAULT nextval('api_access.consumer_id_seq'::regclass);

ALTER TABLE ONLY api_access.key ALTER COLUMN id SET DEFAULT nextval('api_access.key_id_seq'::regclass);

ALTER TABLE ONLY subscriptions.destination ALTER COLUMN id SET DEFAULT nextval('subscriptions.destination_id_seq'::regclass);

ALTER TABLE ONLY subscriptions.rule ALTER COLUMN id SET DEFAULT nextval('subscriptions.rule_id_seq'::regclass);

ALTER TABLE ONLY api_access.consumer
    ADD CONSTRAINT consumer_pkey PRIMARY KEY (id);

ALTER TABLE ONLY api_access.key
    ADD CONSTRAINT key_pkey PRIMARY KEY (id);

ALTER TABLE ONLY api_access.tier
    ADD CONSTRAINT tier_pkey PRIMARY KEY (id);

ALTER TABLE ONLY clan.clan_members
    ADD CONSTRAINT clan_members_pkey PRIMARY KEY (group_id, membership_id);

ALTER TABLE ONLY clan.clan
    ADD CONSTRAINT clan_pkey PRIMARY KEY (group_id);

ALTER TABLE ONLY core.instance
    ADD CONSTRAINT activity_pkey PRIMARY KEY (instance_id);

ALTER TABLE ONLY core.instance_player
    ADD CONSTRAINT player_activity_instance_id_membership_id_pkey PRIMARY KEY (instance_id, membership_id);

ALTER TABLE ONLY core.player
    ADD CONSTRAINT player_pkey PRIMARY KEY (membership_id);

ALTER TABLE ONLY core.player_stats
    ADD CONSTRAINT player_stats_pkey PRIMARY KEY (membership_id, activity_id);

ALTER TABLE ONLY definitions.activity_feat_definition
    ADD CONSTRAINT activity_feat_definition_pkey PRIMARY KEY (hash);

ALTER TABLE ONLY definitions.class_definition
    ADD CONSTRAINT class_definition_pkey PRIMARY KEY (hash);

ALTER TABLE ONLY definitions.activity_version
    ADD CONSTRAINT raid_definition_pkey PRIMARY KEY (hash);

ALTER TABLE ONLY definitions.activity_definition
    ADD CONSTRAINT raid_pkey PRIMARY KEY (id);

ALTER TABLE ONLY definitions.version_definition
    ADD CONSTRAINT raid_version_pkey PRIMARY KEY (id);

ALTER TABLE ONLY definitions.season
    ADD CONSTRAINT season_pkey PRIMARY KEY (id);

ALTER TABLE ONLY definitions.weapon_definition
    ADD CONSTRAINT weapon_definition_pkey PRIMARY KEY (hash);

ALTER TABLE ONLY extended.instance_character
    ADD CONSTRAINT activity_character_pkey PRIMARY KEY (instance_id, membership_id, character_id);

ALTER TABLE ONLY extended.instance_character_weapon
    ADD CONSTRAINT activity_character_weapon_pkey PRIMARY KEY (instance_id, membership_id, character_id, weapon_hash);

ALTER TABLE ONLY flagging.blacklist_instance
    ADD CONSTRAINT blacklist_instance_pkey PRIMARY KEY (instance_id);

ALTER TABLE ONLY flagging.blacklist_instance_player
    ADD CONSTRAINT blacklist_instance_player_pkey PRIMARY KEY (instance_id, membership_id);

ALTER TABLE ONLY flagging.flag_instance
    ADD CONSTRAINT flag_instance_pkey PRIMARY KEY (instance_id, cheat_check_version);

ALTER TABLE ONLY flagging.flag_instance_player
    ADD CONSTRAINT flag_instance_player_pkey PRIMARY KEY (instance_id, membership_id, cheat_check_version);

ALTER TABLE ONLY leaderboard.pantheon_custom_race_snapshot
    ADD CONSTRAINT pantheon_custom_race_snapshot_instance_id_key UNIQUE (instance_id);

ALTER TABLE ONLY leaderboard.pantheon_custom_race_snapshot
    ADD CONSTRAINT pantheon_custom_race_snapshot_pkey PRIMARY KEY ("position");

ALTER TABLE ONLY raw.pgcr
    ADD CONSTRAINT pgcr_pkey PRIMARY KEY (instance_id);

ALTER TABLE ONLY subscriptions.destination
    ADD CONSTRAINT destination_pkey PRIMARY KEY (id);

ALTER TABLE ONLY subscriptions.discord_destination_config
    ADD CONSTRAINT discord_destination_config_pkey PRIMARY KEY (destination_id);

ALTER TABLE ONLY subscriptions.http_callback_destination_config
    ADD CONSTRAINT http_callback_destination_config_pkey PRIMARY KEY (destination_id);

ALTER TABLE ONLY subscriptions.rule
    ADD CONSTRAINT rule_pkey PRIMARY KEY (id);

CREATE UNIQUE INDEX idx_consumer_self_serve_owner ON api_access.consumer USING btree (owner_membership_id) WHERE ((kind = 'third_party'::text) AND (owner_membership_id IS NOT NULL));

CREATE INDEX idx_key_consumer_id ON api_access.key USING btree (consumer_id);

CREATE UNIQUE INDEX idx_key_key_hash ON api_access.key USING btree (key_hash);

CREATE UNIQUE INDEX idx_global_leaderboard_cache_membership_id ON cache._global_leaderboard_cache USING btree (membership_id);

CREATE UNIQUE INDEX idx_individual_activity_leaderboard_cache_activity_membership ON cache._individual_activity_leaderboard_cache USING btree (activity_id, membership_id);

CREATE INDEX hash_date_completed_index_partial ON core.instance USING btree (hash, date_completed) WHERE completed;

CREATE INDEX idx_membership_id ON core.instance_player USING btree (membership_id);

CREATE INDEX primary_search_idx ON core.player USING btree (lower(bungie_name) text_pattern_ops, _search_score DESC);

CREATE INDEX score_idx_partial ON core.instance USING btree (hash, score DESC) WHERE (completed AND fresh AND (score > 0));

CREATE INDEX secondary_search_idx ON core.player USING btree (lower(display_name) text_pattern_ops, _search_score DESC);

CREATE INDEX speedrun_index_partial ON core.instance USING btree (hash, duration) WHERE (completed AND fresh);

CREATE INDEX tag_index ON core.instance USING btree (completed, player_count, fresh, flawless);

CREATE INDEX tag_index_partial ON core.instance USING btree (hash, player_count, fresh, flawless) WHERE (completed AND ((player_count <= 3) OR flawless));

CREATE INDEX idx_raid_definition_raid_id ON definitions.activity_version USING btree (activity_id);

CREATE INDEX idx_raid_definition_version_id ON definitions.activity_version USING btree (version_id);

CREATE INDEX season_idx_date ON definitions.season USING btree (start_date DESC);

CREATE INDEX "acCONCURRENTLY tivity_character_idx_membership_id" ON extended.instance_character USING btree (membership_id);

CREATE INDEX activity_character_weapon_idx_weapon_hash ON extended.instance_character_weapon USING btree (weapon_hash);

CREATE INDEX blacklist_instance_player_membership_id ON flagging.blacklist_instance_player USING btree (membership_id);

CREATE INDEX flag_instance_flagged_at ON flagging.flag_instance USING btree (flagged_at DESC);

CREATE INDEX flag_instance_player_flagged_at ON flagging.flag_instance_player USING btree (flagged_at DESC);

CREATE INDEX flag_instance_player_membership_id ON flagging.flag_instance_player USING btree (membership_id);

CREATE UNIQUE INDEX idx_clan_leaderboard_group_id ON leaderboard.clan_leaderboard USING btree (group_id);

CREATE INDEX idx_clan_leaderboard_total_clears ON leaderboard.clan_leaderboard USING btree (clears DESC, group_id);

CREATE INDEX idx_clan_leaderboard_total_contest_score ON leaderboard.clan_leaderboard USING btree (total_contest_score DESC, group_id);

CREATE INDEX idx_clan_leaderboard_total_fresh_clears ON leaderboard.clan_leaderboard USING btree (fresh_clears DESC, group_id);

CREATE INDEX idx_clan_leaderboard_total_members ON leaderboard.clan_leaderboard USING btree (known_member_count DESC, group_id);

CREATE INDEX idx_clan_leaderboard_total_sherpas ON leaderboard.clan_leaderboard USING btree (sherpas DESC, group_id);

CREATE INDEX idx_clan_leaderboard_total_time ON leaderboard.clan_leaderboard USING btree (time_played_seconds DESC, group_id);

CREATE INDEX idx_clan_leaderboard_weighted_score ON leaderboard.clan_leaderboard USING btree (weighted_contest_score DESC, group_id);

CREATE UNIQUE INDEX idx_global_leaderboard_clears ON leaderboard.individual_global_leaderboard USING btree (clears_position);

CREATE UNIQUE INDEX idx_global_leaderboard_fresh_clears ON leaderboard.individual_global_leaderboard USING btree (fresh_clears_position);

CREATE UNIQUE INDEX idx_global_leaderboard_membership_id ON leaderboard.individual_global_leaderboard USING btree (membership_id);

CREATE UNIQUE INDEX idx_global_leaderboard_sherpas ON leaderboard.individual_global_leaderboard USING btree (sherpas_position);

CREATE UNIQUE INDEX idx_global_leaderboard_speed ON leaderboard.individual_global_leaderboard USING btree (speed_position);

CREATE UNIQUE INDEX idx_global_leaderboard_total_time_played ON leaderboard.individual_global_leaderboard USING btree (total_time_played_position);

CREATE UNIQUE INDEX idx_global_leaderboard_wfr_score ON leaderboard.individual_global_leaderboard USING btree (wfr_score_position);

CREATE UNIQUE INDEX idx_individual_pantheon_version_leaderboard_clears ON leaderboard.individual_pantheon_version_leaderboard USING btree (version_id, clears_position);

CREATE UNIQUE INDEX idx_individual_pantheon_version_leaderboard_fresh_clears ON leaderboard.individual_pantheon_version_leaderboard USING btree (version_id, fresh_clears_position);

CREATE UNIQUE INDEX idx_individual_pantheon_version_leaderboard_membership_id ON leaderboard.individual_pantheon_version_leaderboard USING btree (version_id, membership_id);

CREATE UNIQUE INDEX idx_individual_pantheon_version_leaderboard_score ON leaderboard.individual_pantheon_version_leaderboard USING btree (version_id, score_position);

CREATE UNIQUE INDEX idx_raid_leaderboard_activity_membership ON leaderboard.individual_raid_leaderboard USING btree (activity_id, membership_id);

CREATE UNIQUE INDEX idx_raid_leaderboard_clears ON leaderboard.individual_raid_leaderboard USING btree (activity_id, clears_position);

CREATE UNIQUE INDEX idx_raid_leaderboard_fresh_clears ON leaderboard.individual_raid_leaderboard USING btree (activity_id, fresh_clears_position);

CREATE UNIQUE INDEX idx_raid_leaderboard_sherpas ON leaderboard.individual_raid_leaderboard USING btree (activity_id, sherpas_position);

CREATE UNIQUE INDEX idx_raid_leaderboard_total_time_played ON leaderboard.individual_raid_leaderboard USING btree (activity_id, total_time_played_position);

CREATE INDEX idx_team_activity_version_leaderboard_membership_id ON leaderboard.team_activity_version_leaderboard USING gin (membership_ids);

CREATE UNIQUE INDEX idx_team_activity_version_leaderboard_position ON leaderboard.team_activity_version_leaderboard USING btree (activity_id, version_id, "position");

CREATE UNIQUE INDEX idx_world_first_contest_leaderboard_instance ON leaderboard.world_first_contest_leaderboard USING btree (instance_id);

CREATE INDEX idx_world_first_contest_leaderboard_membership_ids ON leaderboard.world_first_contest_leaderboard USING gin (membership_ids);

CREATE INDEX idx_world_first_contest_leaderboard_rank ON leaderboard.world_first_contest_leaderboard USING btree (activity_id, "position");

CREATE INDEX player_connection_edges_instance_id_idx ON public.player_connection_edges USING btree (instance_id);

CREATE UNIQUE INDEX idx_discord_destination_config_channel_id ON subscriptions.discord_destination_config USING btree (channel_id);

CREATE UNIQUE INDEX idx_discord_destination_config_webhook_id ON subscriptions.discord_destination_config USING btree (webhook_id);

CREATE UNIQUE INDEX idx_http_callback_destination_config_callback_url ON subscriptions.http_callback_destination_config USING btree (callback_url);

CREATE UNIQUE INDEX idx_rule_clan_unique ON subscriptions.rule USING btree (group_id, destination_id) WHERE ((scope = 'clan'::text) AND is_active);

CREATE UNIQUE INDEX idx_rule_player_unique ON subscriptions.rule USING btree (membership_id, destination_id) WHERE ((scope = 'player'::text) AND is_active);

CREATE TRIGGER player_activity_delete_trigger BEFORE DELETE ON core.instance_player FOR EACH ROW EXECUTE FUNCTION public.decrement_clears_trigger();

ALTER TABLE ONLY api_access.consumer
    ADD CONSTRAINT consumer_tier_fkey FOREIGN KEY (tier_id) REFERENCES api_access.tier(id);

ALTER TABLE ONLY api_access.key
    ADD CONSTRAINT key_consumer_fkey FOREIGN KEY (consumer_id) REFERENCES api_access.consumer(id) ON DELETE CASCADE;

ALTER TABLE ONLY clan.clan_members
    ADD CONSTRAINT fk_clan_members_group_id FOREIGN KEY (group_id) REFERENCES clan.clan(group_id);

ALTER TABLE ONLY clan.clan_members
    ADD CONSTRAINT fk_clan_members_membership_id FOREIGN KEY (membership_id) REFERENCES core.player(membership_id);

ALTER TABLE ONLY core.instance
    ADD CONSTRAINT activity_hash_fk FOREIGN KEY (hash) REFERENCES definitions.activity_version(hash);

ALTER TABLE ONLY core.instance_player
    ADD CONSTRAINT player_activity_instance_id_fkey FOREIGN KEY (instance_id) REFERENCES core.instance(instance_id) ON DELETE RESTRICT;

ALTER TABLE ONLY core.instance_player
    ADD CONSTRAINT player_activity_membership_id_fkey FOREIGN KEY (membership_id) REFERENCES core.player(membership_id) ON DELETE RESTRICT;

ALTER TABLE ONLY core.player_stats
    ADD CONSTRAINT player_membership_id_fkey FOREIGN KEY (membership_id) REFERENCES core.player(membership_id) ON DELETE RESTRICT;

ALTER TABLE ONLY core.player_stats
    ADD CONSTRAINT player_stats_activity_id_fkey FOREIGN KEY (activity_id) REFERENCES definitions.activity_definition(id) ON DELETE RESTRICT;

ALTER TABLE ONLY core.player_stats
    ADD CONSTRAINT player_stats_fastest_instance_id_fkey FOREIGN KEY (fastest_instance_id) REFERENCES core.instance(instance_id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY definitions.activity_version
    ADD CONSTRAINT raid_definition_raid_id_fkey FOREIGN KEY (activity_id) REFERENCES definitions.activity_definition(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY definitions.activity_version
    ADD CONSTRAINT raid_definition_version_id_fkey FOREIGN KEY (version_id) REFERENCES definitions.version_definition(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY definitions.version_definition
    ADD CONSTRAINT raid_version_associated_raid_id_fkey FOREIGN KEY (associated_activity_id) REFERENCES definitions.activity_definition(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY extended.instance_character
    ADD CONSTRAINT activity_character_instance_id_membership_id_fkey FOREIGN KEY (instance_id, membership_id) REFERENCES core.instance_player(instance_id, membership_id) ON DELETE RESTRICT;

ALTER TABLE ONLY extended.instance_character_weapon
    ADD CONSTRAINT activity_character_weapon_fkey FOREIGN KEY (instance_id, membership_id, character_id) REFERENCES extended.instance_character(instance_id, membership_id, character_id) ON DELETE RESTRICT;

ALTER TABLE ONLY flagging.blacklist_instance
    ADD CONSTRAINT blacklist_instance_instance_id_fkey FOREIGN KEY (instance_id) REFERENCES core.instance(instance_id) ON DELETE RESTRICT;

ALTER TABLE ONLY flagging.blacklist_instance_player
    ADD CONSTRAINT blacklist_instance_player_fkey FOREIGN KEY (instance_id, membership_id) REFERENCES core.instance_player(instance_id, membership_id) ON DELETE RESTRICT;

ALTER TABLE ONLY flagging.blacklist_instance_player
    ADD CONSTRAINT blacklist_instance_player_instance_id_membership_id_fkey FOREIGN KEY (instance_id, membership_id) REFERENCES core.instance_player(instance_id, membership_id) ON DELETE RESTRICT;

ALTER TABLE ONLY flagging.flag_instance
    ADD CONSTRAINT flag_instance_instance_id_fkey FOREIGN KEY (instance_id) REFERENCES core.instance(instance_id) ON DELETE RESTRICT;

ALTER TABLE ONLY flagging.flag_instance_player
    ADD CONSTRAINT flag_instance_player_instance_id_membership_id_fkey FOREIGN KEY (instance_id, membership_id) REFERENCES core.instance_player(instance_id, membership_id) ON DELETE RESTRICT;

ALTER TABLE ONLY subscriptions.discord_destination_config
    ADD CONSTRAINT discord_destination_config_destination_fkey FOREIGN KEY (destination_id) REFERENCES subscriptions.destination(id) ON DELETE CASCADE;

ALTER TABLE ONLY subscriptions.http_callback_destination_config
    ADD CONSTRAINT http_callback_destination_config_destination_fkey FOREIGN KEY (destination_id) REFERENCES subscriptions.destination(id) ON DELETE CASCADE;

ALTER TABLE ONLY subscriptions.rule
    ADD CONSTRAINT rule_destination_fkey FOREIGN KEY (destination_id) REFERENCES subscriptions.destination(id) ON DELETE CASCADE;
