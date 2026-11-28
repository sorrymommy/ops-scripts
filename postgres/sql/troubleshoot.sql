-- 문제 상황 조사용 쿼리

-- 1) 락 때문에 기다리는 쿼리와, 그 락을 잡고 있는 쿼리
SELECT w.pid               AS waiting_pid,
       left(w.query, 60)   AS waiting_query,
       b.pid               AS blocking_pid,
       left(b.query, 60)   AS blocking_query,
       b.state             AS blocking_state,
       now() - b.xact_start AS blocking_xact_age
FROM pg_stat_activity w
JOIN LATERAL unnest(pg_blocking_pids(w.pid)) AS bp(pid) ON true
JOIN pg_stat_activity b ON b.pid = bp.pid;
-- blocking_state 가 'idle in transaction' 이면 앱이 트랜잭션을 열어놓고 안 닫은 것

-- 2) 죽은 행(dead tuple)이 많은 테이블 — VACUUM 이 따라가지 못하는지
SELECT relname, n_live_tup, n_dead_tup,
       round(100.0 * n_dead_tup / nullif(n_live_tup + n_dead_tup, 0), 1) AS dead_pct,
       last_autovacuum
FROM pg_stat_user_tables
ORDER BY n_dead_tup DESC
LIMIT 10;

-- 3) 한 번도 안 쓰인 인덱스 (용량 큰 순) — 삭제 후보 검토용, 통계 리셋 이후 기준임에 주의
SELECT s.relname AS table_name, s.indexrelname AS index_name,
       pg_size_pretty(pg_relation_size(s.indexrelid)) AS size, s.idx_scan
FROM pg_stat_user_indexes s
JOIN pg_index i ON i.indexrelid = s.indexrelid
WHERE s.idx_scan = 0 AND NOT i.indisunique AND NOT i.indisprimary
ORDER BY pg_relation_size(s.indexrelid) DESC
LIMIT 10;
