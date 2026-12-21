-- +goose Up
-- RaidHub Services - Leaderboards Schema Migration
-- Computed leaderboards and rankings

-- =============================================================================
-- CACHE VIEWS (Pre-filtered base data for faster leaderboard refreshes)
-- =============================================================================

-- Cache for global leaderboard (filters once, reused by individual_global_leaderboard)
CREATE MATERIALIZED VIEW "cache"."_global_leaderboard_cache" AS
SELECT
  membership_id,
  clears,
  fresh_clears,
  sherpas,
  sum_of_best,
  total_time_played_seconds,
  wfr_score,
  COUNT(*) OVER ()::numeric AS total_count
FROM "core"."player"
WHERE clears > 0 AND NOT is_private AND cheat_level < 2;

CREATE UNIQUE INDEX idx_global_leaderboard_cache_membership_id ON "cache"."_global_leaderboard_cache" (membership_id ASC);

-- Cache for raid leaderboard (filters once, reused by individual_raid_leaderboard)
CREATE MATERIALIZED VIEW "cache"."_individual_activity_leaderboard_cache" AS
SELECT
  ps.activity_id,
  ps.membership_id,
  ps.clears,
  ps.fresh_clears,
  ps.sherpas,
  ps.total_time_played_seconds,
  COUNT(*) OVER (PARTITION BY ps.activity_id) AS total_count
FROM "core"."player_stats" ps
JOIN "core"."player" p ON p.membership_id = ps.membership_id
WHERE ps.clears > 0
  AND NOT p.is_private
  AND p.cheat_level < 2;

CREATE UNIQUE INDEX idx_individual_activity_leaderboard_cache_activity_membership ON "cache"."_individual_activity_leaderboard_cache" (activity_id ASC, membership_id ASC);

-- =============================================================================
-- LEADERBOARD VIEWS
-- =============================================================================

-- Clan leaderboard
CREATE MATERIALIZED VIEW "leaderboard"."clan_leaderboard" AS
WITH ranked_players AS (
    SELECT
        cm."group_id",
        p."membership_id",
        p."clears",
        p."fresh_clears",
        p."sherpas",
        p."total_time_played_seconds",
        p."wfr_score",
        ROW_NUMBER() OVER (PARTITION BY cm."group_id" ORDER BY p."wfr_score" DESC) AS rn
    FROM "clan"."clan_members" cm
    JOIN "core"."player" p USING ("membership_id")
    JOIN "clan"."clan" USING ("group_id")
)
SELECT 
    rp."group_id",
    COUNT(rp."membership_id") AS "known_member_count",
    SUM(rp."clears") AS "clears",
    ROUND(AVG(rp."clears")) AS "average_clears",
    SUM(rp."fresh_clears") AS "fresh_clears",
    ROUND(AVG(rp."fresh_clears")) AS "average_fresh_clears",
    SUM(rp."sherpas") AS "sherpas",
    ROUND(AVG(rp."sherpas")) AS "average_sherpas",
    SUM(rp."total_time_played_seconds") AS "time_played_seconds",
    ROUND(AVG(rp."total_time_played_seconds")) AS "average_time_played_seconds",
    SUM(rp."wfr_score") AS "total_contest_score",
    3 * SUM(rp."wfr_score" * POWER(0.9, rp.rn - 6))::DOUBLE PRECISION / (POWER(1 + COUNT(rp."membership_id"), (1.0 / 3))) AS "weighted_contest_score"
FROM ranked_players rp
GROUP BY rp."group_id";

CREATE UNIQUE INDEX idx_clan_leaderboard_group_id ON "leaderboard"."clan_leaderboard" (group_id);
CREATE INDEX idx_clan_leaderboard_weighted_score ON "leaderboard"."clan_leaderboard" (weighted_contest_score DESC, group_id);
CREATE INDEX idx_clan_leaderboard_total_contest_score ON "leaderboard"."clan_leaderboard" (total_contest_score DESC, group_id);
CREATE INDEX idx_clan_leaderboard_total_sherpas ON "leaderboard"."clan_leaderboard" (sherpas DESC, group_id);
CREATE INDEX idx_clan_leaderboard_total_fresh_clears ON "leaderboard"."clan_leaderboard" (fresh_clears DESC, group_id);
CREATE INDEX idx_clan_leaderboard_total_clears ON "leaderboard"."clan_leaderboard" (clears DESC, group_id);
CREATE INDEX idx_clan_leaderboard_total_time ON "leaderboard"."clan_leaderboard" (time_played_seconds DESC, group_id);
CREATE INDEX idx_clan_leaderboard_total_members ON leaderboard.clan_leaderboard USING btree (known_member_count DESC, group_id);

-- World first contest leaderboard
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

CREATE INDEX idx_world_first_contest_leaderboard_rank ON "leaderboard"."world_first_contest_leaderboard" (activity_id, position ASC);
CREATE UNIQUE INDEX idx_world_first_contest_leaderboard_instance ON "leaderboard"."world_first_contest_leaderboard" (instance_id);
CREATE INDEX idx_world_first_contest_leaderboard_membership_ids ON "leaderboard"."world_first_contest_leaderboard" USING GIN (membership_ids);

-- Team activity version leaderboard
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

CREATE UNIQUE INDEX idx_team_activity_version_leaderboard_position ON "leaderboard"."team_activity_version_leaderboard" (activity_id ASC, version_id ASC, position ASC);
CREATE INDEX idx_team_activity_version_leaderboard_membership_id ON "leaderboard"."team_activity_version_leaderboard" USING GIN (membership_ids);

-- Individual global leaderboard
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

CREATE UNIQUE INDEX idx_global_leaderboard_membership_id ON "leaderboard"."individual_global_leaderboard" (membership_id ASC);
CREATE UNIQUE INDEX idx_global_leaderboard_clears ON "leaderboard"."individual_global_leaderboard" (clears_position ASC);
CREATE UNIQUE INDEX idx_global_leaderboard_fresh_clears ON "leaderboard"."individual_global_leaderboard" (fresh_clears_position ASC);
CREATE UNIQUE INDEX idx_global_leaderboard_sherpas ON "leaderboard"."individual_global_leaderboard" (sherpas_position ASC);
CREATE UNIQUE INDEX idx_global_leaderboard_speed ON "leaderboard"."individual_global_leaderboard" (speed_position ASC);
CREATE UNIQUE INDEX idx_global_leaderboard_total_time_played ON "leaderboard"."individual_global_leaderboard" (total_time_played_position ASC);
CREATE UNIQUE INDEX idx_global_leaderboard_wfr_score ON "leaderboard"."individual_global_leaderboard" (wfr_score_position ASC);

-- Individual raid leaderboard (per activity)
CREATE MATERIALIZED VIEW "leaderboard"."individual_raid_leaderboard" AS
WITH base AS (
  SELECT
    activity_id,
    membership_id,
    clears,
    fresh_clears,
    sherpas,
    total_time_played_seconds,
    total_count
  FROM "cache"."_individual_activity_leaderboard_cache"
  WHERE activity_id IN (
    SELECT id FROM "definitions"."activity_definition" WHERE is_raid = true
  )
),
ranked AS (
  SELECT
    activity_id,
    membership_id,
    clears,
    ROW_NUMBER() OVER (PARTITION BY activity_id ORDER BY clears DESC, membership_id ASC) AS clears_position,
    RANK() OVER (PARTITION BY activity_id ORDER BY clears DESC) AS clears_rank,
    fresh_clears,
    ROW_NUMBER() OVER (PARTITION BY activity_id ORDER BY fresh_clears DESC, membership_id ASC) AS fresh_clears_position,
    RANK() OVER (PARTITION BY activity_id ORDER BY fresh_clears DESC) AS fresh_clears_rank,
    sherpas,
    ROW_NUMBER() OVER (PARTITION BY activity_id ORDER BY sherpas DESC, membership_id ASC) AS sherpas_position,
    RANK() OVER (PARTITION BY activity_id ORDER BY sherpas DESC) AS sherpas_rank,
    total_time_played_seconds AS total_time_played,
    ROW_NUMBER() OVER (PARTITION BY activity_id ORDER BY total_time_played_seconds DESC, membership_id ASC) AS total_time_played_position,
    RANK() OVER (PARTITION BY activity_id ORDER BY total_time_played_seconds DESC) AS total_time_played_rank,
    NULLIF(total_count - 1, 0) AS count_minus_one
  FROM base
)
SELECT
  activity_id,
  membership_id,
  clears,
  clears_position,
  clears_rank,
  1.0 - ((clears_rank - 1)::numeric / count_minus_one) AS clears_percentile,
  fresh_clears,
  fresh_clears_position,
  fresh_clears_rank,
  1.0 - ((fresh_clears_rank - 1)::numeric / count_minus_one) AS fresh_clears_percentile,
  sherpas,
  sherpas_position,
  sherpas_rank,
  1.0 - ((sherpas_rank - 1)::numeric / count_minus_one) AS sherpas_percentile,
  total_time_played,
  total_time_played_position,
  total_time_played_rank,
  1.0 - ((total_time_played_rank - 1)::numeric / count_minus_one) AS total_time_played_percentile
FROM ranked;

CREATE UNIQUE INDEX idx_raid_leaderboard_activity_membership ON "leaderboard"."individual_raid_leaderboard" (activity_id ASC, membership_id ASC);
CREATE UNIQUE INDEX idx_raid_leaderboard_clears ON "leaderboard"."individual_raid_leaderboard" (activity_id ASC, clears_position ASC);
CREATE UNIQUE INDEX idx_raid_leaderboard_fresh_clears ON "leaderboard"."individual_raid_leaderboard" (activity_id ASC, fresh_clears_position ASC);
CREATE UNIQUE INDEX idx_raid_leaderboard_sherpas ON "leaderboard"."individual_raid_leaderboard" (activity_id ASC, sherpas_position ASC);
CREATE UNIQUE INDEX idx_raid_leaderboard_total_time_played ON "leaderboard"."individual_raid_leaderboard" (activity_id ASC, total_time_played_position ASC);

CREATE MATERIALIZED VIEW "leaderboard"."individual_pantheon_version_leaderboard" AS
WITH pantheon_base AS (
    SELECT
        ip."membership_id",
        av."version_id",
        COUNT(*) AS clears,
        COUNT(*) FILTER (WHERE i."fresh") AS fresh_clears,
        SUM(COALESCE(i."score", 0)) AS score
    FROM "core"."instance_player" ip
    JOIN "core"."instance" i ON i."instance_id" = ip."instance_id"
    JOIN "core"."player" p ON p."membership_id" = ip."membership_id"
    JOIN "definitions"."activity_version" av ON av."hash" = i."hash"
    WHERE av."activity_id" = 101
      AND ip."completed"
      AND i."completed"
      AND NOT p."is_private"
      AND p."cheat_level" < 2
    GROUP BY ip."membership_id", av."version_id"
)
SELECT
    membership_id,
    version_id,
    clears,
    ROW_NUMBER() OVER (PARTITION BY version_id ORDER BY clears DESC, membership_id ASC) AS clears_position,
    RANK() OVER (PARTITION BY version_id ORDER BY clears DESC) AS clears_rank,
    fresh_clears,
    ROW_NUMBER() OVER (PARTITION BY version_id ORDER BY fresh_clears DESC, membership_id ASC) AS fresh_clears_position,
    RANK() OVER (PARTITION BY version_id ORDER BY fresh_clears DESC) AS fresh_clears_rank,
    score,
    ROW_NUMBER() OVER (PARTITION BY version_id ORDER BY score DESC, membership_id ASC) AS score_position,
    RANK() OVER (PARTITION BY version_id ORDER BY score DESC) AS score_rank
FROM pantheon_base
WHERE clears > 0;

CREATE UNIQUE INDEX idx_individual_pantheon_version_leaderboard_membership_id ON "leaderboard"."individual_pantheon_version_leaderboard" (version_id ASC, membership_id ASC);
CREATE UNIQUE INDEX idx_individual_pantheon_version_leaderboard_clears ON "leaderboard"."individual_pantheon_version_leaderboard" (version_id ASC, clears_position ASC);
CREATE UNIQUE INDEX idx_individual_pantheon_version_leaderboard_fresh_clears ON "leaderboard"."individual_pantheon_version_leaderboard" (version_id ASC, fresh_clears_position ASC);
CREATE UNIQUE INDEX idx_individual_pantheon_version_leaderboard_score ON "leaderboard"."individual_pantheon_version_leaderboard" (version_id ASC, score_position ASC);

-- Objects production has alongside the leaderboards
CREATE TYPE public."WorldFirstLeaderboardType" AS ENUM (
    'Normal',
    'Challenge',
    'Prestige',
    'Master'
);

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

CREATE INDEX player_connection_edges_instance_id_idx ON public.player_connection_edges USING btree (instance_id);
