-- 소유자 관련 작업

-- DB 소유자 변경 (postgres DB 에서 실행)
ALTER DATABASE <db> OWNER TO <new_owner>;

-- 계정 삭제 전: 그 계정이 소유한 테이블 등을 다른 계정에 넘기기
-- (해당 DB 마다 접속해서 각각 실행해야 함 — 객체는 DB 별로 따로 존재)
REASSIGN OWNED BY <old_user> TO <new_owner>;
DROP OWNED BY <old_user>;      -- 남은 권한·기본권한 정리
-- 모든 DB 에서 위를 마친 뒤 postgres DB 에서:
DROP ROLE <old_user>;

-- 어떤 계정이 무엇을 소유하는지 확인 (현재 DB 기준)
SELECT n.nspname AS schema, c.relname AS name, c.relkind AS kind
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE pg_get_userbyid(c.relowner) = '<user>'
  AND n.nspname NOT IN ('pg_catalog', 'information_schema')
ORDER BY 1, 2;
-- relkind: r=테이블, i=인덱스, S=시퀀스, v=뷰, m=구체화뷰, p=파티션 테이블
