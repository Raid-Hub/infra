-- +goose Up
-- Master raid modifiers from before the hourly collector (Services#174), for the weeks with solid evidence.
-- Sources and the confidence of each week: https://github.com/Raid-Hub/Services/issues/174
-- Weeks without solid evidence have no row, so a lookup in them finds nothing.
-- Since Edge of Fate surges change Tuesday 00:00 UTC; before it, at the Tuesday 17:00 reset.
-- One pair is applied to every Master raid, which is likely but not proven.
-- The last range ends at the 2026-12-29 reset, where the collector's own ranges start.
-- Inserts nothing where the activity definitions are not loaded (an empty development database).

-- Vault of Glass before Lightfall: a fixed set with no surges.
-- Champion Foes (two hashes), Match Game, Chaff, Air Superiority.
INSERT INTO "definitions"."activity_modifier" ("activity_id", "version_id", "starts_at", "ends_at", "modifier_hashes")
SELECT 9, 4, '2021-07-06 17:00+00', '2023-02-28 17:00+00', '{68890788,197794292,1990363418,2751349583,3101164718}'::bigint[]
WHERE EXISTS (SELECT 1 FROM "definitions"."activity_definition" WHERE id = 9)
  AND EXISTS (SELECT 1 FROM "definitions"."version_definition" WHERE id = 4)
ON CONFLICT DO NOTHING;

-- Season of Defiance: Strand all season (Bungie); Solar and Void alternate weekly.
INSERT INTO "definitions"."activity_modifier" ("activity_id", "version_id", "starts_at", "ends_at", "modifier_hashes")
SELECT a.id, 4, w.starts_at::timestamptz, w.ends_at::timestamptz, w.hashes
FROM (VALUES
    ('2023-02-28 17:00+00', '2023-03-07 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-03-07 17:00+00', '2023-03-14 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-03-14 17:00+00', '2023-03-21 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-03-21 17:00+00', '2023-03-28 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-03-28 17:00+00', '2023-04-04 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-04-04 17:00+00', '2023-04-11 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-04-11 17:00+00', '2023-04-18 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-04-18 17:00+00', '2023-04-25 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-04-25 17:00+00', '2023-05-02 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-05-02 17:00+00', '2023-05-09 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-05-09 17:00+00', '2023-05-16 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-05-16 17:00+00', '2023-05-23 17:00+00', '{3196075844,3810297122}'::bigint[]) -- Void + Strand
) AS w(starts_at, ends_at, hashes)
JOIN "definitions"."activity_definition" a ON a.id IN (9, 10, 11)
WHERE EXISTS (SELECT 1 FROM "definitions"."version_definition" WHERE id = 4)
ON CONFLICT DO NOTHING;

-- Season of Defiance, Root of Nightmares: from the week its Master version opened.
INSERT INTO "definitions"."activity_modifier" ("activity_id", "version_id", "starts_at", "ends_at", "modifier_hashes")
SELECT a.id, 4, w.starts_at::timestamptz, w.ends_at::timestamptz, w.hashes
FROM (VALUES
    ('2023-03-28 17:00+00', '2023-04-04 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-04-04 17:00+00', '2023-04-11 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-04-11 17:00+00', '2023-04-18 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-04-18 17:00+00', '2023-04-25 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-04-25 17:00+00', '2023-05-02 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-05-02 17:00+00', '2023-05-09 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-05-09 17:00+00', '2023-05-16 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-05-16 17:00+00', '2023-05-23 17:00+00', '{3196075844,3810297122}'::bigint[]) -- Void + Strand
) AS w(starts_at, ends_at, hashes)
JOIN "definitions"."activity_definition" a ON a.id IN (12)
WHERE EXISTS (SELECT 1 FROM "definitions"."version_definition" WHERE id = 4)
ON CONFLICT DO NOTHING;

-- Season of the Witch: Strand all season; Void, Arc, Solar weekly.
INSERT INTO "definitions"."activity_modifier" ("activity_id", "version_id", "starts_at", "ends_at", "modifier_hashes")
SELECT a.id, 4, w.starts_at::timestamptz, w.ends_at::timestamptz, w.hashes
FROM (VALUES
    ('2023-09-05 17:00+00', '2023-09-12 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-09-12 17:00+00', '2023-09-19 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2023-09-19 17:00+00', '2023-09-26 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-09-26 17:00+00', '2023-10-03 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-10-03 17:00+00', '2023-10-10 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2023-10-10 17:00+00', '2023-10-17 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-10-17 17:00+00', '2023-10-24 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-10-24 17:00+00', '2023-10-31 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2023-10-31 17:00+00', '2023-11-07 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-11-07 17:00+00', '2023-11-14 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-11-14 17:00+00', '2023-11-21 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2023-11-21 17:00+00', '2023-11-28 17:00+00', '{426976067,3810297122}'::bigint[]) -- Solar + Strand
) AS w(starts_at, ends_at, hashes)
JOIN "definitions"."activity_definition" a ON a.id IN (9, 10, 11, 12)
WHERE EXISTS (SELECT 1 FROM "definitions"."version_definition" WHERE id = 4)
ON CONFLICT DO NOTHING;

-- Season of the Witch, Crota's End: from the week its Master version opened.
INSERT INTO "definitions"."activity_modifier" ("activity_id", "version_id", "starts_at", "ends_at", "modifier_hashes")
SELECT a.id, 4, w.starts_at::timestamptz, w.ends_at::timestamptz, w.hashes
FROM (VALUES
    ('2023-09-19 17:00+00', '2023-09-26 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-09-26 17:00+00', '2023-10-03 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-10-03 17:00+00', '2023-10-10 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2023-10-10 17:00+00', '2023-10-17 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-10-17 17:00+00', '2023-10-24 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-10-24 17:00+00', '2023-10-31 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2023-10-31 17:00+00', '2023-11-07 17:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2023-11-07 17:00+00', '2023-11-14 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2023-11-14 17:00+00', '2023-11-21 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2023-11-21 17:00+00', '2023-11-28 17:00+00', '{426976067,3810297122}'::bigint[]) -- Solar + Strand
) AS w(starts_at, ends_at, hashes)
JOIN "definitions"."activity_definition" a ON a.id IN (13)
WHERE EXISTS (SELECT 1 FROM "definitions"."version_definition" WHERE id = 4)
ON CONFLICT DO NOTHING;

-- Season of the Wish: Solar all season; Stasis and Strand alternate weekly.
INSERT INTO "definitions"."activity_modifier" ("activity_id", "version_id", "starts_at", "ends_at", "modifier_hashes")
SELECT a.id, 4, w.starts_at::timestamptz, w.ends_at::timestamptz, w.hashes
FROM (VALUES
    ('2023-11-28 17:00+00', '2023-12-05 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2023-12-05 17:00+00', '2023-12-12 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2023-12-12 17:00+00', '2023-12-19 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2023-12-19 17:00+00', '2023-12-26 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2023-12-26 17:00+00', '2024-01-02 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-01-02 17:00+00', '2024-01-09 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-01-09 17:00+00', '2024-01-16 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-01-16 17:00+00', '2024-01-23 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-01-23 17:00+00', '2024-01-30 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-01-30 17:00+00', '2024-02-06 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-02-06 17:00+00', '2024-02-13 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-02-13 17:00+00', '2024-02-20 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-02-20 17:00+00', '2024-02-27 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-02-27 17:00+00', '2024-03-05 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-03-05 17:00+00', '2024-03-12 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-03-12 17:00+00', '2024-03-19 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-03-19 17:00+00', '2024-03-26 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-03-26 17:00+00', '2024-04-02 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-04-02 17:00+00', '2024-04-09 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-04-09 17:00+00', '2024-04-16 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-04-16 17:00+00', '2024-04-23 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-04-23 17:00+00', '2024-04-30 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-04-30 17:00+00', '2024-05-07 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-05-07 17:00+00', '2024-05-14 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-05-14 17:00+00', '2024-05-21 17:00+00', '{426976067,3809788899}'::bigint[]), -- Stasis + Solar
    ('2024-05-21 17:00+00', '2024-05-28 17:00+00', '{426976067,3810297122}'::bigint[]), -- Strand + Solar
    ('2024-05-28 17:00+00', '2024-06-04 17:00+00', '{426976067,3809788899}'::bigint[]) -- Stasis + Solar
) AS w(starts_at, ends_at, hashes)
JOIN "definitions"."activity_definition" a ON a.id IN (9, 10, 11, 12, 13)
WHERE EXISTS (SELECT 1 FROM "definitions"."version_definition" WHERE id = 4)
ON CONFLICT DO NOTHING;

-- Season of Heresy: Strand all season; Arc and Void alternate weekly. Only dated weeks before May, where the order is unclear.
INSERT INTO "definitions"."activity_modifier" ("activity_id", "version_id", "starts_at", "ends_at", "modifier_hashes")
SELECT a.id, 4, w.starts_at::timestamptz, w.ends_at::timestamptz, w.hashes
FROM (VALUES
    ('2025-03-04 17:00+00', '2025-03-11 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-03-25 17:00+00', '2025-04-01 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2025-04-29 17:00+00', '2025-05-06 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2025-05-06 17:00+00', '2025-05-13 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-05-13 17:00+00', '2025-05-20 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2025-05-20 17:00+00', '2025-05-27 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-05-27 17:00+00', '2025-06-03 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2025-06-03 17:00+00', '2025-06-10 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-06-10 17:00+00', '2025-06-17 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2025-06-17 17:00+00', '2025-06-24 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-06-24 17:00+00', '2025-07-01 17:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2025-07-01 17:00+00', '2025-07-08 17:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-07-08 17:00+00', '2025-07-15 17:00+00', '{3196075844,3810297122}'::bigint[]) -- Void + Strand
) AS w(starts_at, ends_at, hashes)
JOIN "definitions"."activity_definition" a ON a.id IN (9, 10, 11, 12, 13, 14)
WHERE EXISTS (SELECT 1 FROM "definitions"."version_definition" WHERE id = 4)
ON CONFLICT DO NOTHING;

-- Edge of Fate onwards.
INSERT INTO "definitions"."activity_modifier" ("activity_id", "version_id", "starts_at", "ends_at", "modifier_hashes")
SELECT a.id, 4, w.starts_at::timestamptz, w.ends_at::timestamptz, w.hashes
FROM (VALUES
    ('2025-08-05 00:00+00', '2025-08-12 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2025-08-12 00:00+00', '2025-08-19 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2025-08-19 00:00+00', '2025-08-26 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2025-08-26 00:00+00', '2025-09-02 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-09-02 00:00+00', '2025-09-09 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2025-09-09 00:00+00', '2025-09-16 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-09-16 00:00+00', '2025-09-23 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2025-09-23 00:00+00', '2025-09-30 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2025-09-30 00:00+00', '2025-10-07 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2025-10-07 00:00+00', '2025-10-14 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2025-10-14 00:00+00', '2025-10-21 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2025-10-21 00:00+00', '2025-10-28 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2025-10-28 00:00+00', '2025-11-04 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2025-11-04 00:00+00', '2025-11-11 00:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2025-11-11 00:00+00', '2025-11-18 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2025-11-18 00:00+00', '2025-11-25 00:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2025-11-25 00:00+00', '2025-12-02 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2025-12-02 00:00+00', '2025-12-09 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-12-09 00:00+00', '2025-12-16 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-12-16 00:00+00', '2025-12-23 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2025-12-23 00:00+00', '2025-12-30 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2026-01-06 00:00+00', '2026-01-13 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2026-01-13 00:00+00', '2026-01-20 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2026-01-20 00:00+00', '2026-01-27 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-01-27 00:00+00', '2026-02-03 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-02-03 00:00+00', '2026-02-10 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-02-10 00:00+00', '2026-02-17 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-02-17 00:00+00', '2026-02-24 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-02-24 00:00+00', '2026-03-03 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2026-03-03 00:00+00', '2026-03-10 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2026-03-10 00:00+00', '2026-03-17 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-03-17 00:00+00', '2026-03-24 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2026-03-24 00:00+00', '2026-03-31 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2026-03-31 00:00+00', '2026-04-07 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2026-04-07 00:00+00', '2026-04-14 00:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2026-04-14 00:00+00', '2026-04-21 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-05-05 00:00+00', '2026-05-12 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-05-12 00:00+00', '2026-05-19 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2026-05-19 00:00+00', '2026-05-26 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-05-26 00:00+00', '2026-06-02 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-06-02 00:00+00', '2026-06-09 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2026-06-09 00:00+00', '2026-06-16 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-06-16 00:00+00', '2026-06-23 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2026-06-23 00:00+00', '2026-06-30 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-06-30 00:00+00', '2026-07-07 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2026-07-07 00:00+00', '2026-07-14 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-07-14 00:00+00', '2026-07-21 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2026-07-21 00:00+00', '2026-07-28 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-07-28 00:00+00', '2026-08-04 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-08-04 00:00+00', '2026-08-11 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2026-08-11 00:00+00', '2026-08-18 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-08-18 00:00+00', '2026-08-25 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2026-08-25 00:00+00', '2026-09-01 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-09-01 00:00+00', '2026-09-08 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-09-08 00:00+00', '2026-09-15 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-09-15 00:00+00', '2026-09-22 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2026-09-22 00:00+00', '2026-09-29 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-09-29 00:00+00', '2026-10-06 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-10-06 00:00+00', '2026-10-13 00:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2026-10-13 00:00+00', '2026-10-20 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2026-10-20 00:00+00', '2026-10-27 00:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2026-10-27 00:00+00', '2026-11-03 00:00+00', '{426976067,3809788899}'::bigint[]), -- Solar + Stasis
    ('2026-11-03 00:00+00', '2026-11-10 00:00+00', '{2691200658,3809788899}'::bigint[]), -- Arc + Stasis
    ('2026-11-10 00:00+00', '2026-11-17 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2026-11-17 00:00+00', '2026-11-24 00:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2026-11-24 00:00+00', '2026-12-01 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2026-12-01 00:00+00', '2026-12-08 00:00+00', '{3196075844,3810297122}'::bigint[]), -- Void + Strand
    ('2026-12-08 00:00+00', '2026-12-15 00:00+00', '{426976067,3810297122}'::bigint[]), -- Solar + Strand
    ('2026-12-15 00:00+00', '2026-12-22 00:00+00', '{3196075844,3809788899}'::bigint[]), -- Void + Stasis
    ('2026-12-22 00:00+00', '2026-12-29 00:00+00', '{2691200658,3810297122}'::bigint[]), -- Arc + Strand
    ('2026-12-29 00:00+00', '2026-12-29 17:00+00', '{426976067,3810297122}'::bigint[]) -- Solar + Strand
) AS w(starts_at, ends_at, hashes)
JOIN "definitions"."activity_definition" a ON a.id IN (9, 10, 11, 12, 13, 14)
WHERE EXISTS (SELECT 1 FROM "definitions"."version_definition" WHERE id = 4)
ON CONFLICT DO NOTHING;

-- +goose Down
DELETE FROM "definitions"."activity_modifier"
WHERE "version_id" = 4 AND "starts_at" < '2026-12-29 17:00+00';
