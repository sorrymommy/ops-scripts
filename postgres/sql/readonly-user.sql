-- 여러 스키마에 걸친 읽기 전용 계정
-- <...> 부분을 바꿔서, 대상 DB 에 접속한 상태(op postgres psql <DB>)에서 실행
--
-- 왜 이렇게 여러 줄이 필요한가
--   PostgreSQL 권한은 DB → 스키마 → 테이블 순서로 모두 열려야 조회가 된다.
--   GRANT ... ON ALL TABLES 는 "지금 있는" 테이블에만 적용되고,
--   앞으로 생길 테이블은 ALTER DEFAULT PRIVILEGES 로 따로 지정해야 한다.
--   DEFAULT PRIVILEGES 는 "누가 만든 테이블이냐" 기준이므로 FOR ROLE <테이블 만드는 계정> 이 중요하다.

-- 1) 계정 (비밀번호는 실행 후 \password <계정> 으로 바꾸는 편이 안전: 쿼리 로그에 안 남음)
CREATE ROLE <readonly_user> LOGIN;
\password <readonly_user>

-- 2) DB 접속
GRANT CONNECT ON DATABASE <db> TO <readonly_user>;

-- 3) 스키마별 반복
GRANT USAGE ON SCHEMA <schema> TO <readonly_user>;
GRANT SELECT ON ALL TABLES IN SCHEMA <schema> TO <readonly_user>;
GRANT SELECT ON ALL SEQUENCES IN SCHEMA <schema> TO <readonly_user>;
ALTER DEFAULT PRIVILEGES FOR ROLE <table_owner> IN SCHEMA <schema>
  GRANT SELECT ON TABLES TO <readonly_user>;
ALTER DEFAULT PRIVILEGES FOR ROLE <table_owner> IN SCHEMA <schema>
  GRANT SELECT ON SEQUENCES TO <readonly_user>;

-- (PG14+) DB 전체 읽기 전용이 필요하면 내장 롤을 쓰는 방법도 있다
--   스키마·미래 테이블까지 자동 적용되지만, 해당 DB 뿐 아니라 접속 가능한 모든 DB 에 적용됨
-- GRANT pg_read_all_data TO <readonly_user>;

-- 확인 (셸에서): op postgres user-grants <readonly_user> <db>
