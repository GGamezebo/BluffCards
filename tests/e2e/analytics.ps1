$ErrorActionPreference = "Stop"
$sql = Get-Content (Join-Path $PSScriptRoot '../../tools/analytics.sql') -Raw
$seed=@"
WITH users AS (
 SELECT id,current_date::timestamp - age*interval '1 day' AS create_time,'{"chips":100}'::jsonb AS wallet FROM (values (1,40),(2,40),(3,1),(4,0)) AS u(id,age)
),storage AS (
 SELECT id AS user_id,'analytics_day' AS collection,'d' AS key,'{}'::jsonb AS value,current_date-age AS create_time,current_date-age AS update_time
 FROM (values(1,40),(1,39),(1,33),(1,10),(2,40),(2,39),(3,1),(3,0),(4,0)) AS d(id,age)
),wallet_ledger AS (
 SELECT current_date AS create_time,'{}'::jsonb AS metadata,'{}'::jsonb AS changeset WHERE false
),bounds AS (
"@
$r=$sql.Replace('WITH bounds AS (',$seed) | docker exec -i bluffcards-postgres sh -c 'psql -XqAt -v ON_ERROR_STOP=1 -v days=45 -U postgres -d "$POSTGRES_DB"' | ConvertFrom-Json
$r.retention | Format-Table
if ($LASTEXITCODE -ne 0 -or ($r.retention.returned -join ',') -ne '2,1,1' -or ($r.retention.eligible -join ',') -ne '2,2,2') {throw 'cohort mismatch'}
