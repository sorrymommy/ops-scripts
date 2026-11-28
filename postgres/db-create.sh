#!/usr/bin/env bash
# 설명: 새 DB와 소유 계정을 함께 생성 (새 서비스용) — <DB> <계정> [-c 컨테이너]
#
# 새 서비스를 올릴 때 가장 흔한 형태: 서비스 전용 DB + 그 DB 의 소유자 계정.
# 계정이 이미 있으면 비밀번호는 묻지 않고 소유자로만 지정한다.
# 다른 계정의 접속을 막기 위해 PUBLIC 의 CONNECT 권한을 회수한다.
source "$(dirname "$(readlink -f "$0")")/_lib.sh"
pg_parse_args "$@"
set -- "${ARGS[@]+"${ARGS[@]}"}"
[ $# -ge 2 ] || die "사용법: db-create <DB> <계정> [-c 컨테이너]"
DB="$1"; USER_NAME="$2"
pg_check_name "DB" "$DB"; pg_check_name "계정" "$USER_NAME"
pg_resolve_container
pg_db_exists "$DB" && die "DB '$DB' 가 이미 있습니다"

echo "대상 컨테이너: $PG_CONTAINER"
echo "생성할 DB    : $DB (UTF8)"
if pg_role_exists "$USER_NAME"; then
  echo "소유 계정    : $USER_NAME (기존 계정 사용)"
else
  echo "소유 계정    : $USER_NAME (새로 생성)"
  pg_read_password
  echo "CREATE ROLE \"$USER_NAME\" LOGIN PASSWORD '$PG_PW';" | pg_psql -q
  echo "✔ 계정 생성"
fi

echo "CREATE DATABASE \"$DB\" OWNER \"$USER_NAME\" ENCODING 'UTF8' TEMPLATE template0;" | pg_psql -q
pg_psql -q <<SQL
REVOKE CONNECT ON DATABASE "$DB" FROM PUBLIC;
GRANT CONNECT ON DATABASE "$DB" TO "$USER_NAME";
SQL
# PG15+ 는 public 스키마 소유자가 pg_database_owner 라 DB 소유자가 자동으로 권한을 가짐.
# PG14 이하 대비로 명시적으로 넘겨준다.
echo "ALTER SCHEMA public OWNER TO \"$USER_NAME\";" | pg_psql_db "$DB" -q
echo "✔ DB '$DB' 생성 (소유자: $USER_NAME, 다른 일반 계정 접속 차단)"
echo
echo "접속 문자열 예: postgresql://$USER_NAME:<비밀번호>@<호스트>:5432/$DB"
echo "다른 계정에 권한 주기: op postgres user-create <계정> $DB [--readonly]"
