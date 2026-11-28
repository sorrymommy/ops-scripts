#!/usr/bin/env bash
# 설명: 관리자 권한으로 psql 접속 (대화형) — [DB] [-c 컨테이너]
source "$(dirname "$(readlink -f "$0")")/_lib.sh"
pg_parse_args "$@"
set -- "${ARGS[@]+"${ARGS[@]}"}"
DB="${1:-postgres}"
pg_resolve_container
echo "[$PG_CONTAINER] $DB 접속 — 나가기: \\q"
exec docker exec -it "$PG_CONTAINER" sh -c 'exec psql -U "${POSTGRES_USER:-postgres}" -d "$1"' psql "$DB"
