select 'tbl|' || name || '|' || engine from system.tables
where database = currentDatabase() and name not in ('_migrations', 'goose_db_version') and name not like '.inner%'
union all
select 'col|' || table || '.' || name || '|' || type from system.columns
where database = currentDatabase() and table not in ('_migrations', 'goose_db_version') and table not like '.inner%'
order by 1
