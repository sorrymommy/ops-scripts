#!/usr/bin/env bash
# 설명: 컨테이너 상태와 리소스 사용량 (중지·재시작 반복 컨테이너 확인)
set -u

if ! docker info >/dev/null 2>&1; then
  echo "docker 에 접근할 수 없습니다 (미설치 또는 권한 없음 → sudo 로 실행)"
  exit 1
fi

echo "=== 전체 컨테이너 (볼 곳: STATUS 가 Exited/Restarting 인 것) ==="
docker ps -a --format 'table {{.Names}}\t{{.Status}}\t{{.Image}}\t{{.Ports}}'
echo

echo "=== 재시작 횟수 (볼 곳: 0 이 아니면 비정상 종료 후 재시작된 것) ==="
docker ps -aq | xargs -r docker inspect --format '{{.Name}}  restarts={{.RestartCount}}  oomkilled={{.State.OOMKilled}}' | sed 's#^/##'
echo

echo "=== 리소스 사용량 ==="
docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}\t{{.NetIO}}'
