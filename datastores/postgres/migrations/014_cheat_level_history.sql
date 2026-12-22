-- +goose Up
-- RaidHub Services - append-only history of cheat level changes.
-- One row per change to core.player.cheat_level, written by the code that makes the change in the same transaction,
-- so a rolled back change leaves no row. No foreign keys: history outlives the player and instance rows it describes.
-- Idempotent because CI re-applies migrations after adopting a database that already has the schema.

CREATE TABLE IF NOT EXISTS "audit"."cheat_level_history" (
    "history_id" BIGSERIAL PRIMARY KEY,
    "membership_id" BIGINT NOT NULL,
    "previous_level" SMALLINT NOT NULL,
    "new_level" SMALLINT NOT NULL,
    "source" TEXT NOT NULL,
    "reason" TEXT NOT NULL,
    "evidence" JSONB NOT NULL DEFAULT '{}'::jsonb,
    "changed_at" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT "cheat_level_history_levels_chk" CHECK ("previous_level" BETWEEN 0 AND 4 AND "new_level" BETWEEN 0 AND 4 AND "previous_level" <> "new_level"),
    CONSTRAINT "cheat_level_history_source_chk" CHECK ("source" IN ('automatic_detection', 'clear_flags', 'clear_player')),
    CONSTRAINT "cheat_level_history_reason_chk" CHECK (char_length("reason") >= 1)
);
CREATE INDEX IF NOT EXISTS "cheat_level_history_membership_id" ON "audit"."cheat_level_history"("membership_id", "changed_at" DESC);

-- +goose StatementBegin
CREATE OR REPLACE FUNCTION "audit"."forbid_cheat_level_history_mutation"() RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'audit.cheat_level_history is append-only';
END;
$$;
-- +goose StatementEnd

DROP TRIGGER IF EXISTS "cheat_level_history_append_only" ON "audit"."cheat_level_history";
CREATE TRIGGER "cheat_level_history_append_only"
BEFORE UPDATE OR DELETE ON "audit"."cheat_level_history"
FOR EACH ROW EXECUTE FUNCTION "audit"."forbid_cheat_level_history_mutation"();
