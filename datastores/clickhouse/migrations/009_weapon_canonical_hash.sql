-- +goose Up
CREATE OR REPLACE TABLE weapon_definition
(
    hash Int64,
    name String,
    icon_path String,
    element String,
    slot String,
    ammo_type String,
    rarity String,
    weapon_type String,
    canonical_hash Int64
)
ENGINE = PostgreSQL(postgres_creds, database='raidhub', schema='definitions', table='weapon_definition');

-- +goose Down
CREATE OR REPLACE TABLE weapon_definition
(
    hash Int64,
    name String,
    icon_path String,
    element String,
    slot String,
    ammo_type String,
    rarity String,
    weapon_type String
)
ENGINE = PostgreSQL(postgres_creds, database='raidhub', schema='definitions', table='weapon_definition');
