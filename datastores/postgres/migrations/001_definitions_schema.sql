-- +goose Up
-- RaidHub Services - Definitions Schema Migration
-- Game definitions and catalog data

-- =============================================================================
-- DEFINITION TABLES
-- =============================================================================

-- Activity definitions
CREATE TABLE "definitions"."activity_definition" (
    "id" INTEGER NOT NULL CONSTRAINT "raid_pkey" PRIMARY KEY,
    "name" TEXT NOT NULL,
    "is_sunset" BOOLEAN NOT NULL DEFAULT false,
    "is_raid" BOOLEAN NOT NULL DEFAULT true,
    "path" TEXT NOT NULL,
    "release_date" TIMESTAMPTZ(0) NOT NULL,
    "day_one_end" TIMESTAMPTZ(0) GENERATED ALWAYS AS ("release_date" AT TIME ZONE 'UTC' + INTERVAL '1 day') STORED,
    "contest_end" TIMESTAMPTZ(0),
    "week_one_end" TIMESTAMPTZ(0),
    "milestone_hash" BIGINT,
    "splash_path" TEXT NOT NULL
);

-- Version definitions
CREATE TABLE "definitions"."version_definition" (
    "id" INTEGER NOT NULL CONSTRAINT "raid_version_pkey" PRIMARY KEY,
    "name" TEXT NOT NULL,
    "associated_activity_id" INTEGER,
    "path" TEXT NOT NULL,
    "is_challenge_mode" BOOLEAN NOT NULL DEFAULT false,
    CONSTRAINT "raid_version_associated_raid_id_fkey" FOREIGN KEY ("associated_activity_id") REFERENCES "definitions"."activity_definition"("id") ON DELETE SET NULL ON UPDATE CASCADE
);

-- Activity versions
CREATE TABLE "definitions"."activity_version" (
    "hash" BIGINT NOT NULL CONSTRAINT "raid_definition_pkey" PRIMARY KEY,
    "activity_id" INTEGER NOT NULL,
    "version_id" INTEGER NOT NULL,
    "is_world_first" BOOLEAN NOT NULL DEFAULT false,
    "release_date_override" TIMESTAMPTZ(0),
    "is_contest_eligible" BOOLEAN NOT NULL DEFAULT false,
    CONSTRAINT "raid_definition_raid_id_fkey" FOREIGN KEY ("activity_id") REFERENCES "definitions"."activity_definition"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "raid_definition_version_id_fkey" FOREIGN KEY ("version_id") REFERENCES "definitions"."version_definition"("id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE INDEX "idx_raid_definition_raid_id" ON "definitions"."activity_version"("activity_id");
CREATE INDEX "idx_raid_definition_version_id" ON "definitions"."activity_version"("version_id");

-- Seasons
CREATE TABLE "definitions"."season" (
    "id" INTEGER NOT NULL PRIMARY KEY,
    "short_name" TEXT NOT NULL,
    "long_name" TEXT NOT NULL,
    "dlc" TEXT NOT NULL,
    "start_date" TIMESTAMPTZ(0) NOT NULL
);
CREATE INDEX "season_idx_date" ON "definitions"."season"(start_date DESC);

-- Season function
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION "definitions".get_season(start_date_utc TIMESTAMPTZ)
RETURNS INTEGER AS $$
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
$$ LANGUAGE plpgsql IMMUTABLE;
-- +goose StatementEnd

-- Season helpers in the public schema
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

-- Weapon enums
CREATE TYPE "definitions"."WeaponElement" AS ENUM ('Kinetic', 'Arc', 'Solar', 'Void', 'Stasis', 'Strand');
CREATE TYPE "definitions"."WeaponSlot" AS ENUM ('Kinetic', 'Energy', 'Power');
CREATE TYPE "definitions"."WeaponAmmoType" AS ENUM ('Primary', 'Special', 'Heavy');
CREATE TYPE "definitions"."WeaponRarity" AS ENUM ('Common', 'Uncommon', 'Rare', 'Legendary', 'Exotic');
CREATE TYPE "definitions"."WeaponType" AS ENUM (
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

-- Weapon definitions table
CREATE TABLE "definitions"."weapon_definition" (
    "hash" BIGINT NOT NULL PRIMARY KEY,
    "name" TEXT NOT NULL,
    "icon_path" TEXT NOT NULL,
    "weapon_type" "definitions"."WeaponType" NOT NULL,
    "element" "definitions"."WeaponElement" NOT NULL,
    "slot" "definitions"."WeaponSlot" NOT NULL,
    "ammo_type" "definitions"."WeaponAmmoType" NOT NULL,
    "rarity" "definitions"."WeaponRarity" NOT NULL
);

-- Weapon helper functions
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

-- Class definitions
CREATE TABLE "definitions"."class_definition" (
    "hash" BIGINT NOT NULL PRIMARY KEY,
    "name" TEXT NOT NULL
);

-- Activity feat definitions
CREATE TABLE "definitions"."activity_feat_definition" (
    "hash" BIGINT NOT NULL PRIMARY KEY,
    "skull_hash" BIGINT NOT NULL,
    "name" TEXT NOT NULL,
    "name_short" TEXT GENERATED ALWAYS AS (
        trim(both from regexp_replace(name, '^Feat:\s*', '', 'i'))
    ) STORED,
    "description" TEXT NOT NULL,
    "icon_path" TEXT NOT NULL,
    "description_short" TEXT NOT NULL,
    "modifier_power_contribution" INT NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT NOW()
);

