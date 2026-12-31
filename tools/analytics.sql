BEGIN READ ONLY;
SET LOCAL statement_timeout = '20s';
SET LOCAL TIME ZONE 'UTC';
WITH bounds AS (
  SELECT current_date - (:days - 1) AS since
), games AS (
  SELECT user_id, key, value::jsonb AS v, create_time::date AS d
  FROM storage, bounds WHERE collection='analytics_game' AND create_time >= since
), visits AS (
  SELECT user_id, create_time::date AS d FROM storage,bounds
  WHERE collection='analytics_day' AND create_time >= since
  UNION SELECT user_id,d FROM games
), cohorts AS (
  SELECT u.id, v.d FROM users u JOIN visits v ON v.user_id=u.id AND v.d=u.create_time::date
), retention AS (
  SELECT n, count(c.id) AS eligible, count(v.user_id) AS returned,
    round(100.0 * count(v.user_id) / nullif(count(c.id),0),1) AS pct
  FROM (VALUES (1),(7),(30)) AS horizons(n)
  LEFT JOIN cohorts c ON c.d+n < current_date
  LEFT JOIN visits v ON v.user_id=c.id AND v.d=c.d+n
  GROUP BY n ORDER BY n
), daily AS (
  SELECT day::date AS day, count(v.user_id) AS active, count(c.id) AS new_accounts
  FROM bounds CROSS JOIN generate_series(since,current_date,'1 day') day
  LEFT JOIN visits v ON v.d=day LEFT JOIN cohorts c ON c.id=v.user_id AND c.d=day
  GROUP BY day ORDER BY day DESC
), onboarding AS (
  SELECT count(*) AS accounts, count(*) FILTER (WHERE (p.value->>'lessonDone')::boolean) AS lesson,
    count(*) FILTER (WHERE played>=1) AS first_game, count(*) FILTER (WHERE played>=2) AS second_game
  FROM cohorts c LEFT JOIN storage p ON p.collection='bluff' AND p.key='profile' AND p.user_id=c.id
  LEFT JOIN (SELECT user_id,count(*) AS played FROM games WHERE v->>'duration' IS NOT NULL
    AND (v->>'completed')::boolean GROUP BY user_id) f ON f.user_id=c.id
), speed AS (
  SELECT count(*) AS reached,
    round((percentile_cont(0.5) WITHIN GROUP (ORDER BY hours))::numeric,1) AS hours_to_2
  FROM (SELECT c.id,extract(epoch FROM (min(g.update_time)-u.create_time))/3600 AS hours
    FROM cohorts c JOIN users u ON u.id=c.id
    JOIN storage g ON g.user_id=c.id AND g.collection='analytics_game'
    WHERE (g.value->>'level')::int >= 2 GROUP BY c.id,u.create_time) milestones
), modes AS (
  SELECT v->>'kind' AS kind,v->>'mode' AS mode,(v->>'size')::int AS seats,
    (v->>'fee')::int AS fee,(v->>'rematch')::boolean AS rematch,
    count(distinct key) AS tables, count(distinct user_id) AS players,
    round((percentile_cont(0.5) within group (order by (v->>'duration')::float)/1000)::numeric,1) AS median_s,
    count(*) FILTER (WHERE (v->>'completed')::boolean) AS completed,
    count(*) AS entries, count(v->>'duration') AS finished,
    count(*) FILTER (WHERE v->>'exit'='forfeit') AS forfeits,
    count(*) FILTER (WHERE v->>'exit'='surrender') AS surrenders,
    count(*) FILTER (WHERE v->>'exit'='free') AS free_exits,
    count(*) FILTER (WHERE (v->>'lost')::boolean) AS lost_link,
    count(*) FILTER (WHERE (v->>'away')::boolean) AS away
  FROM games GROUP BY 1,2,3,4,5 ORDER BY tables DESC
), search AS (
  SELECT (v->>'budget')::numeric AS seconds, count(distinct key) AS tables,
    count(distinct key) FILTER (WHERE v->>'humans'=v->>'size') AS full_human,
    count(distinct key) FILTER (WHERE v->>'humans'='1') AS solo,
    round((percentile_cont(0.5) within group (order by (v->>'wait')::float)/1000)::numeric,1) AS median_s,
    round((percentile_cont(0.9) within group (order by (v->>'wait')::float)/1000)::numeric,1) AS p90_s
  FROM games WHERE v->>'wait' IS NOT NULL GROUP BY 1 ORDER BY 1
), cancellations AS (
  SELECT value->>'reason' AS reason, count(*) AS total,
    round(avg((value->>'wait')::numeric)/1000,1) AS avg_s FROM storage,bounds
  WHERE collection='analytics_cancel' AND create_time>=since GROUP BY 1
), levels AS (
  SELECT user_id, sum((v->>'xp')::int) AS xp, max((v->>'level')::int) AS level
  FROM games WHERE v->>'xp' IS NOT NULL GROUP BY user_id
), progression AS (
  SELECT count(*) AS players,round(avg(xp),1) AS avg_xp,
    count(*) FILTER (WHERE level>=2) AS level_2, count(*) FILTER (WHERE level>=5) AS level_5,
    count(*) FILTER (WHERE level>=10) AS level_10 FROM levels
), economy AS (
  SELECT coalesce(metadata->>'reason','other') AS reason, count(*) AS operations,
    sum(greatest(0,(changeset->>'chips')::bigint)) AS earned,
    sum(least(0,(changeset->>'chips')::bigint)) AS spent,
    sum((changeset->>'chips')::bigint) AS net FROM wallet_ledger,bounds
  WHERE create_time>=since AND changeset->>'chips' IS NOT NULL GROUP BY 1 ORDER BY 2 DESC
), balances AS (
  SELECT count(*) AS players,round(avg((wallet->>'chips')::numeric)) AS mean,
    percentile_disc(0.5) within group (order by (wallet->>'chips')::bigint) AS median,
    count(*) FILTER (WHERE (wallet->>'chips')::bigint<=0) AS empty
  FROM users WHERE id IN (SELECT user_id FROM visits)
)
SELECT json_build_object('first_day',(SELECT min(create_time)::date FROM storage WHERE collection IN ('analytics_day','analytics_game')),'since',(SELECT since FROM bounds),'utc',now(),
  'daily',(SELECT json_agg(daily) FROM daily),'retention',(SELECT json_agg(retention) FROM retention),
  'onboarding',(SELECT json_agg(onboarding) FROM onboarding),'modes',(SELECT json_agg(modes) FROM modes),
  'search',(SELECT json_agg(search) FROM search),'cancellations',(SELECT json_agg(cancellations) FROM cancellations),
  'speed',(SELECT json_agg(speed) FROM speed),'progression',(SELECT json_agg(progression) FROM progression),'economy',(SELECT json_agg(economy) FROM economy),
  'balances',(SELECT json_agg(balances) FROM balances));
COMMIT;
