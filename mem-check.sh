#!/usr/bin/env bash
# 설명: 메모리 종합 점검 (free, 상위 프로세스, 컨테이너별, 메모리 압박, OOM 이력)
set -u

echo "=== 전체 메모리 (볼 곳: available = 실제 여유, Swap used가 계속 늘면 부족) ==="
free -h
echo

echo "=== 메모리 상위 10개 프로세스 (볼 곳: RSS = 실제 물리 메모리, KB) ==="
ps aux --sort=-%mem | head -11
echo

echo "=== Docker 컨테이너별 (볼 곳: MEM USAGE / LIMIT, MEM %) ==="
docker stats --no-stream 2>/dev/null || echo "(docker 없음 또는 권한 없음 → sudo 로 실행)"
echo

echo "=== 메모리 압박 PSI (볼 곳: avg10/avg60 이 0에 가까우면 정상) ==="
cat /proc/pressure/memory 2>/dev/null || echo "(PSI 미지원 커널)"
echo

echo "=== 스왑 입출력 3초 (볼 곳: si/so 가 계속 0보다 크면 스와핑 중) ==="
vmstat 1 3
echo

echo "=== 최근 OOM Killer 이력 (결과가 있으면 메모리 부족으로 강제 종료된 적 있음) ==="
OOM="$(dmesg -T 2>/dev/null | grep -i -E 'killed process|out of memory' | tail -5)"
if [ -n "$OOM" ]; then
  echo "$OOM"
elif ! dmesg >/dev/null 2>&1; then
  echo "(dmesg 권한 없음 → sudo 로 실행)"
else
  echo "(없음)"
fi
