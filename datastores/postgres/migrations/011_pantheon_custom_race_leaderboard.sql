-- +goose Up
-- Pantheon community raid race (5-feat Insurrection Prime Revolutionary, launched 2026-06-13 17:00 UTC).
-- The race has ended; its final standings are kept as a snapshot table.

CREATE TABLE leaderboard.pantheon_custom_race_snapshot (
    "position" integer NOT NULL,
    rank integer NOT NULL,
    value double precision NOT NULL,
    instance_id bigint NOT NULL
);

ALTER TABLE ONLY leaderboard.pantheon_custom_race_snapshot
    ADD CONSTRAINT pantheon_custom_race_snapshot_instance_id_key UNIQUE (instance_id);

ALTER TABLE ONLY leaderboard.pantheon_custom_race_snapshot
    ADD CONSTRAINT pantheon_custom_race_snapshot_pkey PRIMARY KEY ("position");
