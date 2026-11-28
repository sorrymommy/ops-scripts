# postgres SQL 메모

스크립트로 만들기 애매한, 가끔 쓰는 SQL 모음. `op postgres psql <DB>` 로 접속해서 복사·수정해 실행한다.

| 파일 | 내용 |
|---|---|
| `readonly-user.sql` | 여러 스키마에 걸친 읽기 전용 계정 (스크립트는 public 만 처리) |
| `ownership.sql` | 소유자 변경, 계정 삭제 전 소유 객체 넘기기 |
| `troubleshoot.sql` | 락 대기, 테이블 bloat, 인덱스 사용 여부 |
