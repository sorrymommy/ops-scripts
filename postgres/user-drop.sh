#!/usr/bin/env bash
# 설명: 계정 삭제 (권한 정리 후 삭제, 이름 재입력 확인) — <계정> [-c 컨테이너]
#
# 계정이 소유한 객체(테이블·DB)가 있으면 삭제하지 않고 멈춘다.
# (소유 객체를 다른 계정에 넘기려면: REASSIGN OWNED BY <계정> TO <새 소유자>; 를 각 DB 에서 먼저 실행)
source "$(dirname "$(readlink -f "$0")")/_lib.sh"
pg_parse_args "$@"
set -- "${ARGS[@]+"${ARGS[@]}"}"
[ $# -ge 1 ] || die "사용법: user-drop <계정> [-c 컨테이너]"
USER_NAME="$1"
pg_check_name "계정" "$USER_NAME"
pg_resolve_container
pg_role_exists "$USER_NAME" || die "계정 '$USER_NAME' 이 없습니다"

OWNED_DB="$(echo "SELECT string_agg(datname, ', ') FROM pg_database WHERE pg_get_userbyid(datdba) = '$USER_NAME';" | pg_psql -tA)"
[ -z "$OWNED_DB" ] || die "'$USER_NAME' 이 소유한 DB 가 있습니다: $OWNED_DB — 소유자를 먼저 바꾸세요 (ALTER DATABASE <DB> OWNER TO <계정>)"

SESS="$(echo "SELECT count(*) FROM pg_stat_activity WHERE usename = '$USER_NAME';" | pg_psql -tA)"
[ "$SESS" = "0" ] || echo "⚠ 현재 '$USER_NAME' 으로 접속 중인 세션이 ${SESS}개 있습니다"

pg_confirm "$USER_NAME" "[$PG_CONTAINER] 계정 '$USER_NAME' 을 삭제합니다. 되돌릴 수 없습니다."

# 각 DB 에서 이 계정에 준 권한/기본권한 정리 (소유 객체가 있으면 여기서 오류로 멈춤)
DBS="$(echo "SELECT datname FROM pg_database WHERE datallowconn AND NOT datistemplate;" | pg_psql -tA)"
for d in $DBS; do
  OWNED="$(echo "SELECT count(*) FROM pg_class c WHERE pg_get_userbyid(c.relowner) = '$USER_NAME';" | pg_psql_db "$d" -tA)"
  [ "$OWNED" = "0" ] || die "'$d' DB 에 '$USER_NAME' 소유 테이블 등이 ${OWNED}개 있습니다 — REASSIGN OWNED 로 먼저 넘기세요"
  echo "DROP OWNED BY \"$USER_NAME\";" | pg_psql_db "$d" -q
done
echo "DROP ROLE \"$USER_NAME\";" | pg_psql -q
echo "✔ '$USER_NAME' 삭제 완료"
