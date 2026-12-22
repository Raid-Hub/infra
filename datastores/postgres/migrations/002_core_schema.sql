-- +goose Up
-- RaidHub Services - Core Schema Migration
-- Core game data: players, instances, participation

-- =============================================================================
-- CORE TABLES
-- =============================================================================

-- Player table
CREATE TABLE "core"."player" (
    "membership_id" BIGINT NOT NULL PRIMARY KEY,
    "membership_type" INTEGER,
    "icon_path" TEXT,
    "display_name" TEXT,
    "bungie_global_display_name" TEXT,
    "bungie_global_display_name_code" TEXT,
    "bungie_name" TEXT GENERATED ALWAYS AS (
        CASE
            WHEN "bungie_global_display_name" IS NOT NULL AND "bungie_global_display_name_code" IS NOT NULL THEN
                "bungie_global_display_name" || '#' || "bungie_global_display_name_code"
            ELSE
                "display_name"
        END
    ) STORED, 
    "last_seen" TIMESTAMPTZ(3) NOT NULL,
    "first_seen" TIMESTAMPTZ(3) DEFAULT NOW(),
    "clears" INTEGER NOT NULL DEFAULT 0,
    "fresh_clears" INTEGER NOT NULL DEFAULT 0,
    "sherpas" INTEGER NOT NULL DEFAULT 0,
    "total_time_played_seconds" INTEGER NOT NULL DEFAULT 0,
    "sum_of_best" INTEGER,
    "last_crawled" TIMESTAMPTZ(3),
    "wfr_score" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "cheat_level" SMALLINT NOT NULL DEFAULT 0,
    "is_private" BOOLEAN NOT NULL DEFAULT false,
    "is_whitelisted" BOOLEAN DEFAULT false,
    "history_last_crawled" TIMESTAMPTZ(3),
    "updated_at" TIMESTAMPTZ(3) DEFAULT NOW(),
    "_search_score" DOUBLE PRECISION GENERATED ALWAYS AS (sqrt("clears" + 1) * power(2, GREATEST(0, EXTRACT(EPOCH FROM ("last_seen" - TIMESTAMPTZ '2017-08-27')) / 20000000)) * sqrt("wfr_score" + 1)) STORED,
    CONSTRAINT "cheat_level_range" CHECK (((cheat_level >= 0) AND (cheat_level <= 4)))
);
CREATE INDEX "primary_search_idx" ON "core"."player"(lower("bungie_name") text_pattern_ops, "_search_score" DESC);
CREATE INDEX "secondary_search_idx" ON "core"."player"(lower("display_name") text_pattern_ops, "_search_score" DESC);

-- Instances
CREATE TABLE "core"."instance" (
    "instance_id" BIGINT NOT NULL CONSTRAINT "activity_pkey" PRIMARY KEY,
    "hash" BIGINT NOT NULL,
    "score" INT NOT NULL DEFAULT 0,
    "flawless" BOOLEAN,
    "completed" BOOLEAN NOT NULL,
    "fresh" BOOLEAN,
    "player_count" INTEGER NOT NULL,
    "date_started" TIMESTAMPTZ(0) NOT NULL,
    "date_completed" TIMESTAMPTZ(0) NOT NULL,
    "duration" INTEGER NOT NULL,
    "platform_type" INTEGER NOT NULL,
    "season_id" INTEGER NOT NULL GENERATED ALWAYS AS ("definitions".get_season("date_started")) STORED,
    "is_whitelisted" BOOLEAN DEFAULT false,
    "skull_hashes" BIGINT[] NOT NULL DEFAULT ARRAY[]::BIGINT[],
    CONSTRAINT "activity_hash_fk" FOREIGN KEY ("hash") REFERENCES "definitions"."activity_version"("hash")
);

CREATE INDEX "hash_date_completed_index_partial" ON "core"."instance"("hash", "date_completed") WHERE "completed";
CREATE INDEX tag_index ON core.instance USING btree (completed, player_count, fresh, flawless);
CREATE INDEX "tag_index_partial" ON "core"."instance"("hash", "player_count", "fresh", "flawless") WHERE "completed" AND ("player_count" <= 3 OR "flawless");
CREATE INDEX "speedrun_index_partial" ON "core"."instance"("hash", "duration") WHERE "completed" AND "fresh";
CREATE INDEX "score_idx_partial" ON "core"."instance"("hash", "score" DESC) WHERE "completed" AND "fresh" AND "score" > 0;

-- Instance players
CREATE TABLE "core"."instance_player" (
    "instance_id" BIGINT NOT NULL,
    "membership_id" BIGINT NOT NULL,
    "completed" BOOLEAN NOT NULL,
    "time_played_seconds" INTEGER NOT NULL DEFAULT 0,
    "sherpas" INTEGER DEFAULT 0,
    "is_first_clear" BOOLEAN DEFAULT false,
    CONSTRAINT "player_activity_instance_id_membership_id_pkey" PRIMARY KEY ("instance_id","membership_id"),
    CONSTRAINT "player_activity_instance_id_fkey" FOREIGN KEY ("instance_id") REFERENCES "core"."instance"("instance_id") ON DELETE RESTRICT ON UPDATE NO ACTION,
    CONSTRAINT "player_activity_membership_id_fkey" FOREIGN KEY ("membership_id") REFERENCES "core"."player"("membership_id") ON DELETE RESTRICT ON UPDATE NO ACTION
);
CREATE INDEX "idx_membership_id" ON "core"."instance_player"("membership_id");

-- Keeps player clears in step when an instance_player row is deleted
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
CREATE TRIGGER player_activity_delete_trigger BEFORE DELETE ON core.instance_player FOR EACH ROW EXECUTE FUNCTION public.decrement_clears_trigger();

-- Player stats
CREATE TABLE "core"."player_stats" (
    "membership_id" BIGINT NOT NULL,
    "activity_id" INTEGER NOT NULL,
    "clears" INTEGER NOT NULL DEFAULT 0,
    "fresh_clears" INTEGER NOT NULL DEFAULT 0,
    "sherpas" INTEGER NOT NULL DEFAULT 0,
    "fastest_instance_id" BIGINT,
    "total_time_played_seconds" INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT "player_stats_pkey" PRIMARY KEY ("membership_id","activity_id"),
    CONSTRAINT "player_membership_id_fkey" FOREIGN KEY ("membership_id") REFERENCES "core"."player"("membership_id") ON DELETE RESTRICT ON UPDATE NO ACTION,
    CONSTRAINT "player_stats_activity_id_fkey" FOREIGN KEY ("activity_id") REFERENCES "definitions"."activity_definition"("id") ON DELETE RESTRICT ON UPDATE NO ACTION,
    CONSTRAINT "player_stats_fastest_instance_id_fkey" FOREIGN KEY ("fastest_instance_id") REFERENCES "core"."instance"("instance_id") ON DELETE SET NULL ON UPDATE CASCADE
);
