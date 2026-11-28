#!/usr/bin/env bash
# 설명: 계정 생성 (+ DB 권한 부여) — <계정> [DB] [--readonly] [-c 컨테이너]
#
# 동작
#   user-create appuser               로그인 계정만 생성
#   user-create appuser mydb          mydb 의 public 스키마 읽기/쓰기 권한 (앱용)
#   user-create report mydb --readonly mydb 의 public 스키마 읽기 전용
#
# 기존 테이블뿐 아니라 "앞으로 DB 소유자가 만들 테이블"에도 같은 권한이 가도록
# ALTER DEFAULT PRIVILEGES FOR ROLE <DB 소유자> 를 함께 설정한다.
# 대상 스키마는 public 하나 (다른 스키마를 쓰면 sql/ 의 예시를 참고해 수동으로).
source "$(dirname "$(readlink -f "$0")")/_lib.sh"

READONLY=0
RAW=()
for a in "$@"; do
  if [ "$a" = "--readonly" ]; then READONLY=1; else RAW+=("$a"); fi
done
pg_parse_args "${RAW[@]+"${RAW[@]}"}"
set -- "${ARGS[@]+"${ARGS[@]}"}"
[ $# -ge 1 ] || die "사용법: user-create <계정> [DB] [--readonly] [-c 컨테이너]"
USER_NAME="$1"; DB="${2:-}"
pg_check_name "계정" "$USER_NAME"
[ -n "$DB" ] && pg_check_name "DB" "$DB"
[ "$READONLY" -eq 1 ] && [ -z "$DB" ] && die "--readonly 는 DB 를 함께 지정해야 합니다"

pg_resolve_container
pg_role_exists "$USER_NAME" && die "계정 '$USER_NAME' 이 이미 있습니다 (비밀번호 변경은 user-passwd)"
if [ -n "$DB" ]; then
  pg_db_exists "$DB" || die "DB '$DB' 가 없습니다 (새 DB 와 소유 계정을 함께 만들려면 db-create)"
fi

echo "대상 컨테이너: $PG_CONTAINER"
echo "생성할 계정  : $USER_NAME"
if [ -n "$DB" ]; then
  if [ "$READONLY" -eq 1 ]; then echo "권한         : $DB.public 읽기 전용"; else echo "권한         : $DB.public 읽기/쓰기"; fi
fi
pg_read_password

echo "CREATE ROLE \"$USER_NAME\" LOGIN PASSWORD '$PG_PW';" | pg_psql -q
echo "✔ 계정 생성"

if [ -n "$DB" ]; then
  OWNER="$(echo "SELECT pg_get_userbyid(datdba) FROM pg_database WHERE datname = '$DB';" | pg_psql -tA)"
  if [ "$READONLY" -eq 1 ]; then
    TBL="SELECT"; SEQ="SELECT"; SCH="USAGE"
  else
    TBL="SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER"; SEQ="USAGE, SELECT, UPDATE"; SCH="USAGE"
  fi
  pg_psql -q <<SQL
GRANT CONNECT ON DATABASE "$DB" TO "$USER_NAME";
SQL
  pg_psql_db "$DB" -q <<SQL
GRANT $SCH ON SCHEMA public TO "$USER_NAME";
GRANT $TBL ON ALL TABLES IN SCHEMA public TO "$USER_NAME";
GRANT $SEQ ON ALL SEQUENCES IN SCHEMA public TO "$USER_NAME";
ALTER DEFAULT PRIVILEGES FOR ROLE "$OWNER" IN SCHEMA public GRANT $TBL ON TABLES TO "$USER_NAME";
ALTER DEFAULT PRIVILEGES FOR ROLE "$OWNER" IN SCHEMA public GRANT $SEQ ON SEQUENCES TO "$USER_NAME";
SQL
  echo "✔ $DB 권한 부여 (DB 소유자 '$OWNER' 가 앞으로 만드는 테이블 포함)"
  echo
  echo "확인: op postgres user-grants $USER_NAME $DB"
fi
