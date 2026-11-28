#!/usr/bin/env bash
# 설명: DB 삭제 (삭제 전 백업 선택, 이름 재입력 확인) — <DB> [-c 컨테이너]
#
# 순서
#   1) DB 정보(소유자·용량·접속 세션) 표시
#   2) 백업 여부 질문 → 기본은 백업 (현재 디렉토리에 <DB>_<날짜시각>.dump, pg_dump -Fc 형식)
#   3) DB 이름 재입력 확인
#   4) 접속 중인 세션이 있으면 강제 종료 후 삭제 (PG13+: DROP DATABASE ... WITH (FORCE))
#
# 소유 계정은 지우지 않는다 (다른 DB 에서 쓰고 있을 수 있음) → 필요하면 user-drop 으로 따로.
# 백업 복원: op postgres psql 로 빈 DB 를 만든 뒤
#   docker exec -i <컨테이너> pg_restore -U <관리자> -d <DB> --no-owner < <파일>.dump
source "$(dirname "$(readlink -f "$0")")/_lib.sh"
pg_parse_args "$@"
set -- "${ARGS[@]+"${ARGS[@]}"}"
[ $# -ge 1 ] || die "사용법: db-drop <DB> [-c 컨테이너]"
DB="$1"
pg_check_name "DB" "$DB"
case "$DB" in postgres|template0|template1) die "'$DB' 는 시스템 DB 라 삭제할 수 없습니다" ;; esac
pg_resolve_container
pg_db_exists "$DB" || die "DB '$DB' 가 없습니다"

echo "=== [$PG_CONTAINER] 삭제 대상 ==="
pg_psql <<SQL
SELECT datname AS "DB",
       pg_get_userbyid(datdba) AS "소유자",
       pg_size_pretty(pg_database_size(datname)) AS "용량",
       (SELECT count(*) FROM pg_stat_activity a WHERE a.datname = d.datname) AS "접속 세션"
FROM pg_database d WHERE datname = '$DB';
SQL

SESS="$(echo "SELECT count(*) FROM pg_stat_activity WHERE datname = '$DB';" | pg_psql -tA)"
if [ "$SESS" != "0" ]; then
  echo "⚠ 접속 중인 세션 ${SESS}개 — 삭제 시 강제로 끊깁니다. 이 DB 를 쓰는 앱(컨테이너)을 먼저 멈추는 것을 권장합니다."
  echo "  계정별:"
  echo "SELECT '    ' || usename || ' : ' || count(*) FROM pg_stat_activity WHERE datname = '$DB' GROUP BY usename;" | pg_psql -tA
fi
echo

read -r -p "삭제 전에 백업할까요? [Y/n] " ans
case "${ans:-Y}" in
  [Nn]*) echo "백업하지 않습니다." ;;
  *)
    FILE="$PWD/${DB}_$(date +%Y%m%d_%H%M%S).dump"
    echo "백업 중 → $FILE"
    if docker exec "$PG_CONTAINER" sh -c 'exec pg_dump -U "${POSTGRES_USER:-postgres}" -Fc -d "$1"' pg_dump "$DB" > "$FILE"; then
      echo "✔ 백업 완료 ($(du -h "$FILE" | cut -f1))"
    else
      rm -f "$FILE" 2>/dev/null
      die "백업 실패 — 삭제를 중단합니다"
    fi
    ;;
esac
echo

pg_confirm "$DB" "[$PG_CONTAINER] DB '$DB' 를 삭제합니다. 모든 테이블과 데이터가 사라지며 되돌릴 수 없습니다."

VER="$(echo "SHOW server_version_num;" | pg_psql -tA)"
if [ "${VER:-0}" -ge 130000 ]; then
  echo "DROP DATABASE \"$DB\" WITH (FORCE);" | pg_psql -q
else
  echo "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '$DB' AND pid <> pg_backend_pid();" | pg_psql -q >/dev/null
  echo "DROP DATABASE \"$DB\";" | pg_psql -q
fi
echo "✔ DB '$DB' 삭제 완료"
echo "소유 계정은 남아 있습니다. 필요 없으면: op postgres user-drop <계정>"
