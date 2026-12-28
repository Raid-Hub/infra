-- +goose Up
-- Every insert, update and delete on the instance tables queues the instance in clickhouse_sync.instance_outbox, in the same
-- transaction, whichever program or person made the change.
-- Give up quickly instead of holding up ingest behind a long transaction.
SET LOCAL lock_timeout = '5s';

-- SECURITY DEFINER lets any role that may write the instance tables queue a change without rights on the outbox.
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION "clickhouse_sync"."queue_instance_change"() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    INSERT INTO clickhouse_sync.instance_outbox (instance_id) SELECT DISTINCT instance_id FROM changed_rows;
    RETURN NULL;
END
$$;
-- +goose StatementEnd

-- ClickHouse identifies a run by date_completed and instance_id. When the instance row is updated or deleted, the date it
-- had before is the only way to find the ClickHouse row to remove.
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION "clickhouse_sync"."queue_instance_with_old_date"() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    INSERT INTO clickhouse_sync.instance_outbox (instance_id, old_date_completed) SELECT instance_id, date_completed FROM changed_rows;
    RETURN NULL;
END
$$;
-- +goose StatementEnd

-- TRUNCATE names no rows, so it could not be copied.
-- +goose StatementBegin
CREATE OR REPLACE FUNCTION "clickhouse_sync"."refuse_instance_truncate"() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '%.% cannot be truncated because ClickHouse would keep its rows', TG_TABLE_SCHEMA, TG_TABLE_NAME
        USING HINT = 'Use DELETE.';
END
$$;
-- +goose StatementEnd

-- Only missing triggers are created: dropping one, even IF EXISTS, takes a lock that waits for every reader of the table.
-- +goose StatementBegin
DO $$
DECLARE
    target regclass;
    operation text;
BEGIN
    FOREACH target IN ARRAY ARRAY['core.instance', 'core.instance_player', 'extended.instance_character', 'extended.instance_character_weapon']::regclass[] LOOP
        FOREACH operation IN ARRAY ARRAY['insert', 'update', 'delete'] LOOP
            CONTINUE WHEN EXISTS (SELECT FROM pg_trigger WHERE tgrelid = target AND tgname = 'instance_outbox_' || operation);
            EXECUTE format(
                'CREATE TRIGGER %I AFTER %s ON %s REFERENCING %s TABLE AS changed_rows FOR EACH STATEMENT EXECUTE FUNCTION %s()',
                'instance_outbox_' || operation, operation, target,
                CASE operation WHEN 'insert' THEN 'NEW' ELSE 'OLD' END,
                CASE WHEN target = 'core.instance'::regclass AND operation <> 'insert' THEN 'clickhouse_sync.queue_instance_with_old_date' ELSE 'clickhouse_sync.queue_instance_change' END);
        END LOOP;
        CONTINUE WHEN EXISTS (SELECT FROM pg_trigger WHERE tgrelid = target AND tgname = 'instance_outbox_truncate');
        EXECUTE format('CREATE TRIGGER instance_outbox_truncate BEFORE TRUNCATE ON %s FOR EACH STATEMENT EXECUTE FUNCTION clickhouse_sync.refuse_instance_truncate()', target);
    END LOOP;
END
$$;
-- +goose StatementEnd

-- +goose Down
DROP FUNCTION IF EXISTS "clickhouse_sync"."queue_instance_change"() CASCADE;
DROP FUNCTION IF EXISTS "clickhouse_sync"."queue_instance_with_old_date"() CASCADE;
DROP FUNCTION IF EXISTS "clickhouse_sync"."refuse_instance_truncate"() CASCADE;
