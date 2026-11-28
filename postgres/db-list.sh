#!/usr/bin/env bash
# 설명: DB 목록과 용량, 큰 테이블 상위 10 — [DB] [-c 컨테이너]
source "$(dirname "$(readlink -f "$0")")/_lib.sh"
pg_parse_args "$@"
set -- "${ARGS[@]+"${ARGS[@]}"}"
DB="${1:-}"
[ -n "$DB" ] && pg_check_name "DB" "$DB"
pg_resolve_container

echo "=== [$PG_CONTAINER] DB 목록과 용량 ==="
pg_psql <<'SQL'
SELECT datname AS "DB",
       pg_get_userbyid(datdba) AS "소유자",
       pg_encoding_to_char(encoding) AS "인코딩",
       pg_size_pretty(pg_database_size(datname)) AS "용량"
FROM pg_database
WHERE NOT datistemplate
ORDER BY pg_database_size(datname) DESC;
SQL

if [ -n "$DB" ]; then
  pg_db_exists "$DB" || die "DB '$DB' 가 없습니다"
  echo
  echo "=== $DB 큰 테이블 상위 10 (전체 = 테이블 + 인덱스 + TOAST) ==="
  pg_psql_db "$DB" <<'SQL'
SELECT format('%I.%I', n.nspname, c.relname) AS "테이블",
       pg_size_pretty(pg_total_relation_size(c.oid)) AS "전체",
       pg_size_pretty(pg_relation_size(c.oid))       AS "데이터",
       pg_size_pretty(pg_indexes_size(c.oid))        AS "인덱스",
       c.reltuples::bigint AS "행 수(추정)"
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind IN ('r', 'p')
  AND n.nspname NOT IN ('pg_catalog', 'information_schema')
ORDER BY pg_total_relation_size(c.oid) DESC
LIMIT 10;
SQL
else
  echo "(DB 이름을 주면 큰 테이블 상위 10 도 보여줍니다: op postgres db-list <DB>)"
fi
