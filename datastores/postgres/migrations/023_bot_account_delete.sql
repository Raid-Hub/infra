-- +goose Up
-- Lets the admin pages remove a row that no past run still depends on.
-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT DELETE ON "core"."bot_account" TO raidhub_user;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        REVOKE DELETE ON "core"."bot_account" FROM raidhub_user;
    END IF;
END
$$;
-- +goose StatementEnd
