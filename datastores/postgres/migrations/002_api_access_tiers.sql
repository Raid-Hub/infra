-- +goose Up
INSERT INTO api_access.tier (id, scopes, requests_per_minute, heavy_requests_per_minute) VALUES
    ('public',      ARRAY['public:read'],                       300,  30),
    ('first_party', ARRAY['public:read', 'player:private'],    6000, 600),
    ('bot',         ARRAY['public:read'],                      1200, 120),
    ('admin',       ARRAY['public:read', 'admin:*'],           1200, 120)
ON CONFLICT (id) DO NOTHING;
