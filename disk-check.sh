#!/usr/bin/env bash
# 설명: 디스크 용량, 큰 디렉토리, Docker 디스크 사용량 점검 (인자: 조사할 경로, 기본 /)
set -u
TARGET="${1:-/}"

echo "=== 파일시스템별 용량 (볼 곳: Use% 80% 이상 주의, 90% 이상 위험) ==="
df -hT -x tmpfs -x devtmpfs -x overlay 2>/dev/null || df -h
echo

echo "=== inode 사용률 (볼 곳: IUse% 가 높으면 용량이 남아도 파일 생성 불가) ==="
df -i -x tmpfs -x devtmpfs -x overlay 2>/dev/null | awk 'NR==1 || $5+0 >= 50'
echo

echo "=== $TARGET 아래 큰 디렉토리 상위 10 (같은 파일시스템만) ==="
du -xh --max-depth=2 "$TARGET" 2>/dev/null | sort -rh | head -10
echo

echo "=== Docker 디스크 사용량 (볼 곳: RECLAIMABLE = 정리 가능 용량) ==="
docker system df 2>/dev/null || echo "(docker 없음 또는 권한 없음 → sudo 로 실행)"
