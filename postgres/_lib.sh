#!/usr/bin/env bash
# postgres 스크립트 공통 함수 (직접 실행하지 않음, 각 스크립트가 source 해서 사용)
#
# 대상 컨테이너 결정 순서
#   1) -c <컨테이너> 옵션
#   2) 환경변수 PG_CONTAINER
#   3) 실행 중인 컨테이너 중 이미지 이름에 postgres 가 들어간 것이 1개면 자동 선택
#
# 관리자 접속: 컨테이너 안에서 $POSTGRES_USER(공식 이미지의 슈퍼유저)로
#   로컬 소켓 접속 → 비밀번호 불필요.

set -u

PG_CONTAINER="${PG_CONTAINER:-}"

# -c 옵션을 뽑아내고 나머지 인자를 ARGS 배열에 담는다
ARGS=()
pg_parse_args() {
  while [ $# -gt 0 ]; do
    case "$1" in
      -c) PG_CONTAINER="${2:-}"; shift 2 ;;
      -c=*) PG_CONTAINER="${1#-c=}"; shift ;;
      *) ARGS+=("$1"); shift ;;
    esac
  done
}

die() { echo "오류: $*" >&2; exit 1; }

pg_resolve_container() {
  docker info >/dev/null 2>&1 || die "docker 에 접근할 수 없습니다 (sudo 로 실행하세요)"
  if [ -n "$PG_CONTAINER" ]; then
    docker ps --format '{{.Names}}' | grep -qx "$PG_CONTAINER" \
      || die "실행 중인 컨테이너 '$PG_CONTAINER' 가 없습니다"
    pg_check_conn
    return
  fi
  local found
  found="$(docker ps --format '{{.Names}} {{.Image}}' | awk '$2 ~ /postgres/ {print $1}')"
  local n
  n="$(printf '%s\n' "$found" | grep -c . || true)"
  if [ "$n" -eq 1 ]; then
    PG_CONTAINER="$found"
  elif [ "$n" -eq 0 ]; then
    die "postgres 컨테이너를 찾지 못했습니다. -c <컨테이너> 로 지정하세요"
  else
    echo "postgres 컨테이너가 여러 개입니다. -c <컨테이너> 로 지정하세요:" >&2
    printf '  %s\n' $found >&2
    exit 1
  fi
  pg_check_conn
}

# 접속 확인 — 실패를 "DB/계정이 없다"로 잘못 판단하지 않도록 먼저 검사
pg_check_conn() {
  echo "SELECT 1;" | pg_psql -tA >/dev/null \
    || die "[$PG_CONTAINER] postgres 에 접속하지 못했습니다 (컨테이너 상태: op docker-status)"
}

# psql 실행: SQL 은 표준입력으로 전달 (비밀번호가 ps 목록에 노출되지 않도록)
# 사용: echo "SELECT 1;" | pg_psql [psql 옵션...]
pg_psql() {
  docker exec -i "$PG_CONTAINER" sh -c \
    'exec psql -X -v ON_ERROR_STOP=1 -U "${POSTGRES_USER:-postgres}" -d postgres "$@"' psql "$@"
}

# 특정 DB 에 접속해서 실행
pg_psql_db() {
  local db="$1"; shift
  docker exec -i "$PG_CONTAINER" sh -c \
    'exec psql -X -v ON_ERROR_STOP=1 -U "${POSTGRES_USER:-postgres}" "$@"' psql -d "$db" "$@"
}

# 계정/DB 이름 검사: 소문자, 숫자, _ 만 허용 (따옴표·SQL 주입 문제 방지)
pg_check_name() {
  [[ "$2" =~ ^[a-z_][a-z0-9_]{0,62}$ ]] \
    || die "$1 '$2' 는 사용할 수 없습니다 (소문자로 시작, 소문자·숫자·_ 만, 63자 이하)"
}

# 비밀번호 입력 (화면 표시 안 됨). 결과는 PG_PW 변수에, SQL 용으로 ' 를 '' 로 이스케이프
pg_read_password() {
  local p1 p2
  read -r -s -p "비밀번호: " p1; echo
  read -r -s -p "비밀번호 확인: " p2; echo
  [ -n "$p1" ] || die "비밀번호가 비어 있습니다"
  [ "$p1" = "$p2" ] || die "비밀번호가 일치하지 않습니다"
  PG_PW="${p1//\'/\'\'}"
}

# 위험 작업 확인: 대상 이름을 그대로 다시 입력해야 진행
pg_confirm() {
  local target="$1" msg="$2" ans
  echo "$msg"
  read -r -p "계속하려면 '$target' 를 입력하세요: " ans
  [ "$ans" = "$target" ] || die "취소했습니다"
}

pg_role_exists() {
  [ "$(echo "SELECT 1 FROM pg_roles WHERE rolname = '$1';" | pg_psql -tA)" = "1" ]
}

pg_db_exists() {
  [ "$(echo "SELECT 1 FROM pg_database WHERE datname = '$1';" | pg_psql -tA)" = "1" ]
}
