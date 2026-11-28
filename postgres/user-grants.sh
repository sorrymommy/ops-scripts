#!/usr/bin/env bash
# 설명: 특정 계정이 특정 DB에서 가진 권한 보기 — <계정> <DB> [-c 컨테이너]
source "$(dirname "$(readlink -f "$0")")/_lib.sh"
pg_parse_args "$@"
set -- "${ARGS[@]+"${ARGS[@]}"}"
[ $# -ge 2 ] || die "사용법: user-grants <계정> <DB> [-c 컨테이너]"
USER_NAME="$1"; DB="$2"
pg_check_name "계정" "$USER_NAME"; pg_check_name "DB" "$DB"
pg_resolve_container
pg_role_exists "$USER_NAME" || die "계정 '$USER_NAME' 이 없습니다"
pg_db_exists "$DB" || die "DB '$DB' 가 없습니다"

echo "=== [$PG_CONTAINER] $USER_NAME @ $DB : 스키마 권한 ==="
pg_psql_db "$DB" <<SQL
SELECT n.nspname AS "스키마",
       CASE WHEN has_schema_privilege('$USER_NAME', n.oid, 'USAGE')  THEN 'O' ELSE '-' END AS "USAGE",
       CASE WHEN has_schema_privilege('$USER_NAME', n.oid, 'CREATE') THEN 'O' ELSE '-' END AS "CREATE"
FROM pg_namespace n
WHERE n.nspname NOT LIKE 'pg\_%' AND n.nspname <> 'information_schema'
ORDER BY 1;
SQL

echo
echo "=== 테이블 권한 요약 (테이블 수 기준) ==="
pg_psql_db "$DB" <<SQL
SELECT table_schema AS "스키마",
       count(*) AS "전체 테이블",
       count(*) FILTER (WHERE has_table_privilege('$USER_NAME', format('%I.%I', table_schema, table_name), 'SELECT')) AS "SELECT",
       count(*) FILTER (WHERE has_table_privilege('$USER_NAME', format('%I.%I', table_schema, table_name), 'INSERT')) AS "INSERT",
       count(*) FILTER (WHERE has_table_privilege('$USER_NAME', format('%I.%I', table_schema, table_name), 'UPDATE')) AS "UPDATE",
       count(*) FILTER (WHERE has_table_privilege('$USER_NAME', format('%I.%I', table_schema, table_name), 'DELETE')) AS "DELETE"
FROM information_schema.tables
WHERE table_schema NOT IN ('pg_catalog', 'information_schema')
GROUP BY 1 ORDER BY 1;
SQL
