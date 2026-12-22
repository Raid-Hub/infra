-- +goose Up
-- RaidHub Services - audit snapshots of the cheat flag, blacklist and cheat level tables.
-- audit.take_flagging_snapshot() copies the current rows under a new snapshot id so a repair can be reversed.
-- Snapshot tables have no foreign keys into core, so a snapshot survives later deletes there.

CREATE SCHEMA IF NOT EXISTS "audit";

CREATE TABLE IF NOT EXISTS "audit"."snapshot" (
    "snapshot_id" BIGSERIAL PRIMARY KEY,
    "taken_at" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    "label" TEXT NOT NULL,
    CONSTRAINT "snapshot_label_chk" CHECK (char_length("label") >= 1)
);

CREATE TABLE IF NOT EXISTS "audit"."flag_instance" (
    "snapshot_id" BIGINT NOT NULL REFERENCES "audit"."snapshot"("snapshot_id") ON DELETE CASCADE,
    LIKE "flagging"."flag_instance",
    PRIMARY KEY ("snapshot_id", "instance_id", "cheat_check_version")
);

CREATE TABLE IF NOT EXISTS "audit"."flag_instance_player" (
    "snapshot_id" BIGINT NOT NULL REFERENCES "audit"."snapshot"("snapshot_id") ON DELETE CASCADE,
    LIKE "flagging"."flag_instance_player",
    PRIMARY KEY ("snapshot_id", "instance_id", "membership_id", "cheat_check_version")
);
CREATE INDEX IF NOT EXISTS "audit_flag_instance_player_membership_id" ON "audit"."flag_instance_player"("membership_id");

CREATE TABLE IF NOT EXISTS "audit"."blacklist_instance" (
    "snapshot_id" BIGINT NOT NULL REFERENCES "audit"."snapshot"("snapshot_id") ON DELETE CASCADE,
    LIKE "flagging"."blacklist_instance",
    PRIMARY KEY ("snapshot_id", "instance_id")
);

CREATE TABLE IF NOT EXISTS "audit"."blacklist_instance_player" (
    "snapshot_id" BIGINT NOT NULL REFERENCES "audit"."snapshot"("snapshot_id") ON DELETE CASCADE,
    LIKE "flagging"."blacklist_instance_player",
    PRIMARY KEY ("snapshot_id", "instance_id", "membership_id")
);
CREATE INDEX IF NOT EXISTS "audit_blacklist_instance_player_membership_id" ON "audit"."blacklist_instance_player"("membership_id");

-- Only players above level 0 are stored: level 0 is the default, so a restore resets everyone absent from the snapshot to 0.
CREATE TABLE IF NOT EXISTS "audit"."player_cheat_level" (
    "snapshot_id" BIGINT NOT NULL REFERENCES "audit"."snapshot"("snapshot_id") ON DELETE CASCADE,
    "membership_id" BIGINT NOT NULL,
    "cheat_level" SMALLINT NOT NULL,
    PRIMARY KEY ("snapshot_id", "membership_id"),
    CONSTRAINT "audit_cheat_level_range" CHECK ("cheat_level" > 0 AND "cheat_level" <= 4)
);

-- The five copies must describe one moment, so the caller has to be in a REPEATABLE READ or SERIALIZABLE
-- transaction: BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT audit.take_flagging_snapshot('label'); COMMIT;
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION "audit"."take_flagging_snapshot"(p_label TEXT) RETURNS BIGINT
LANGUAGE plpgsql AS $$
DECLARE
    v_snapshot_id BIGINT;
BEGIN
    IF current_setting('transaction_isolation') NOT IN ('repeatable read', 'serializable') THEN
        RAISE EXCEPTION 'take_flagging_snapshot must run in a REPEATABLE READ or SERIALIZABLE transaction, not %', current_setting('transaction_isolation');
    END IF;

    INSERT INTO "audit"."snapshot" ("label") VALUES (p_label) RETURNING "snapshot_id" INTO v_snapshot_id;

    INSERT INTO "audit"."flag_instance" SELECT v_snapshot_id, f.* FROM "flagging"."flag_instance" f;
    INSERT INTO "audit"."flag_instance_player" SELECT v_snapshot_id, f.* FROM "flagging"."flag_instance_player" f;
    INSERT INTO "audit"."blacklist_instance" SELECT v_snapshot_id, b.* FROM "flagging"."blacklist_instance" b;
    INSERT INTO "audit"."blacklist_instance_player" SELECT v_snapshot_id, b.* FROM "flagging"."blacklist_instance_player" b;
    INSERT INTO "audit"."player_cheat_level" SELECT v_snapshot_id, p."membership_id", p."cheat_level" FROM "core"."player" p WHERE p."cheat_level" > 0;

    RETURN v_snapshot_id;
END;
$$;
-- +goose StatementEnd
