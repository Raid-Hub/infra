-- +goose Up
-- The refresh runs as raidhub_user, which exists on production but not in every development database.
-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        ALTER MATERIALIZED VIEW leaderboard.individual_pantheon_version_leaderboard OWNER TO raidhub_user;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
ALTER MATERIALIZED VIEW leaderboard.individual_pantheon_version_leaderboard OWNER TO CURRENT_USER;
