#!/usr/bin/env bash
# 설명: 계정 비밀번호 변경 — <계정> [-c 컨테이너]
source "$(dirname "$(readlink -f "$0")")/_lib.sh"
pg_parse_args "$@"
set -- "${ARGS[@]+"${ARGS[@]}"}"
[ $# -ge 1 ] || die "사용법: user-passwd <계정> [-c 컨테이너]"
USER_NAME="$1"
pg_check_name "계정" "$USER_NAME"
pg_resolve_container
pg_role_exists "$USER_NAME" || die "계정 '$USER_NAME' 이 없습니다"

echo "[$PG_CONTAINER] '$USER_NAME' 비밀번호 변경"
pg_read_password
echo "ALTER ROLE \"$USER_NAME\" PASSWORD '$PG_PW';" | pg_psql -q
echo "✔ 변경 완료 — 이 계정을 쓰는 앱 설정(.env 등)도 함께 바꾸고 재시작하세요"
