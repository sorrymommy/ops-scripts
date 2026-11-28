#!/usr/bin/env bash
# 설명: 현재 접속 세션과 오래 걸리는 쿼리 보기 — [-c 컨테이너]
source "$(dirname "$(readlink -f "$0")")/_lib.sh"
pg_parse_args "$@"
pg_resolve_container

echo "=== [$PG_CONTAINER] 접속 수 (볼 곳: 사용 중 / 최대) ==="
pg_psql <<'SQL'
SELECT count(*) AS "현재 접속",
       current_setting('max_connections') AS "최대 접속"
FROM pg_stat_activity WHERE backend_type = 'client backend';
SQL

echo
echo "=== 계정·DB별 세션 (볼 곳: idle in transaction 이 많으면 앱이 트랜잭션을 안 닫는 것) ==="
pg_psql <<'SQL'
SELECT usename AS "계정", datname AS "DB", state AS "상태", count(*) AS "세션"
FROM pg_stat_activity
WHERE backend_type = 'client backend'
GROUP BY 1, 2, 3
ORDER BY 4 DESC;
SQL

echo
echo "=== 5초 넘게 실행 중인 쿼리 ==="
pg_psql <<'SQL'
SELECT pid, usename AS "계정", datname AS "DB",
       date_trunc('second', now() - query_start) AS "경과",
       state AS "상태",
       left(regexp_replace(query, '\s+', ' ', 'g'), 80) AS "쿼리"
FROM pg_stat_activity
WHERE backend_type = 'client backend'
  AND state <> 'idle'
  AND now() - query_start > interval '5 seconds'
  AND pid <> pg_backend_pid()
ORDER BY query_start;
SQL
echo "(쿼리 중단: SELECT pg_cancel_backend(<pid>);  세션 강제 종료: SELECT pg_terminate_backend(<pid>);)"
