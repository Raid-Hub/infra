-- +goose Up
ALTER MATERIALIZED VIEW leaderboard.individual_pantheon_version_leaderboard OWNER TO raidhub_user;

-- +goose Down
ALTER MATERIALIZED VIEW leaderboard.individual_pantheon_version_leaderboard OWNER TO postgres;
