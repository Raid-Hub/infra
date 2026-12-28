-- +goose Up
-- Utility accounts, such as checkpoint shuttles, that are left out of team size once approved.
-- Idempotent because CI re-applies migrations after adopting a database that already has the schema.
CREATE TABLE IF NOT EXISTS "core"."bot_account" (
    "membership_id" BIGINT PRIMARY KEY,
    "status" TEXT NOT NULL,
    "evidence" JSONB NOT NULL DEFAULT '{}'::jsonb,
    "decided_by" TEXT,
    "decided_at" TIMESTAMPTZ,
    "recounted_at" TIMESTAMPTZ,
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT "bot_account_status_chk" CHECK ("status" IN ('candidate', 'approved', 'rejected')),
    CONSTRAINT "bot_account_decided_chk" CHECK ("status" = 'candidate' OR "decided_at" IS NOT NULL)
);

-- +goose StatementBegin
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'raidhub_user') THEN
        GRANT SELECT, INSERT, UPDATE ON "core"."bot_account" TO raidhub_user;
    END IF;
END
$$;
-- +goose StatementEnd

-- +goose Down
DROP TABLE IF EXISTS "core"."bot_account";
