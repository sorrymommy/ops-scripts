#!/usr/bin/env bash
# 설명: 컨테이너 로그 보기 — 사용법: docker-logs.sh <컨테이너> [줄수=200] (Ctrl+C 로 종료)
set -u

if [ $# -lt 1 ]; then
  echo "사용법: $(basename "$0") <컨테이너이름> [줄수]"
  echo
  echo "실행 중인 컨테이너:"
  docker ps --format '  {{.Names}}' 2>/dev/null
  exit 1
fi

NAME="$1"
LINES="${2:-200}"
docker logs --tail "$LINES" -f --timestamps "$NAME"
