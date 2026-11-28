#!/usr/bin/env bash
# 설명: 계정 목록과 DB별 접속 권한 보기 — [-c 컨테이너]
source "$(dirname "$(readlink -f "$0")")/_lib.sh"
pg_parse_args "$@"
pg_resolve_container

echo "=== [$PG_CONTAINER] 계정 목록 (볼 곳: 로그인 가능 여부, 슈퍼유저 여부) ==="
pg_psql <<'SQL'
SELECT rolname                        AS "계정",
       CASE WHEN rolcanlogin THEN 'O' ELSE '-' END AS "로그인",
       CASE WHEN rolsuper    THEN 'O' ELSE '-' END AS "슈퍼유저",
       CASE WHEN rolcreatedb THEN 'O' ELSE '-' END AS "DB생성",
       COALESCE(to_char(rolvaliduntil, 'YYYY-MM-DD'), '') AS "만료일"
FROM pg_roles
WHERE rolname NOT LIKE 'pg\_%'
ORDER BY rolname;
SQL

echo
echo "=== DB별 소유자와 접속(CONNECT) 가능한 계정 ==="
pg_psql <<'SQL'
SELECT d.datname AS "DB",
       pg_get_userbyid(d.datdba) AS "소유자",
       COALESCE((
         SELECT string_agg(r.rolname, ', ' ORDER BY r.rolname)
         FROM pg_roles r
         WHERE r.rolcanlogin
           AND NOT r.rolsuper
           AND r.oid <> d.datdba
           AND has_database_privilege(r.oid, d.oid, 'CONNECT')
       ), '') AS "접속 가능 계정(소유자·슈퍼유저 제외)"
FROM pg_database d
WHERE NOT d.datistemplate
ORDER BY d.datname;
SQL
echo "(참고: CONNECT 는 기본적으로 PUBLIC 에 열려 있어 모든 계정이 나올 수 있음 — 실제 테이블 권한은 op postgres user-grants <계정> <DB> 로 확인)"
