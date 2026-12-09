# ops-scripts

서버 운영할 때 자주 쓰는 명령어를 **작업별 셸 스크립트**로 모아둔 저장소입니다.
명령어를 외우지 않고 `op` 한 번으로 목록을 보고, 필요한 스크립트를 실행합니다.

---

## 1. 설치 (서버마다 한 번)

### 1-1. 클론

저장소 이름은 `ops-scripts`지만, 서버에서는 짧게 쓰기 위해 **`~/op` 폴더로 클론**합니다.

```bash
# SSH 방식 (서버에 GitHub SSH 키가 등록된 경우)
git clone git@github.com:sorrymommy/ops-scripts.git ~/op

# HTTPS 방식 (private 저장소라 Personal Access Token 필요)
git clone https://github.com/sorrymommy/ops-scripts.git ~/op
```

> private 저장소이므로 서버에서 GitHub 인증이 필요합니다.
> 서버별로 **Deploy Key(읽기 전용)** 를 등록하는 방식을 권장합니다.
>
> ```bash
> ssh-keygen -t ed25519 -C "ops-scripts@$(hostname)" -f ~/.ssh/ops_scripts
> cat ~/.ssh/ops_scripts.pub   # GitHub 저장소 Settings → Deploy keys 에 등록 (Allow write 체크 해제)
> ```
>
> `~/.ssh/config` 에 추가:
>
> ```
> Host github-ops
>     HostName github.com
>     User git
>     IdentityFile ~/.ssh/ops_scripts
> ```
>
> 그 다음 `git clone git@github-ops:sorrymommy/ops-scripts.git ~/op`

### 1-2. 실행 권한 + PATH 등록

```bash
echo 'export PATH="$HOME/op:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

이제 어느 디렉토리에서든 `op` 를 바로 실행할 수 있습니다.
하위 폴더(`postgres/` 등)는 PATH 에 넣지 않고 `op postgres ...` 로 실행하므로 추가 설정이 필요 없습니다.

> 실행 권한은 저장소에 포함돼 있습니다. 혹시 `Permission denied` 가 나면: `chmod +x ~/op/op ~/op/*.sh ~/op/*/*.sh`

---

## 2. 사용법

**기억할 것은 `op` 하나.** 목록을 보고 따라가면 된다.

```bash
op                               # 전체 목록 (공통 + 하위 폴더)
op mem-check                     # 공통 스크립트 실행 (.sh 생략 가능)
op postgres                      # postgres 스크립트 목록만
op postgres user-create appuser mydb   # 하위 폴더 스크립트 실행
```

### 구조

```
~/op/
├── op                  # 목록 / 실행기
├── *.sh                # 공통: 서버·Docker 수준 작업
├── postgres/           # PostgreSQL 안에서 하는 작업 (계정, 권한, 용량, 세션)
│   ├── _lib.sh         # 공통 함수 (_ 로 시작 → 목록에서 숨김)
│   ├── *.sh
│   └── sql/            # 스크립트로 만들기 애매한 SQL 메모 (복사해서 수정해 사용)
├── redmine/            # Docker Redmine 운영 (저장소 연동 등)
└── mysql/              # (예정)
```

### 공통

| 명령 | 설명 |
|---|---|
| `op mem-check` | 메모리 종합 점검 (free, 상위 프로세스, 컨테이너별, 메모리 압박, OOM 이력) |
| `op disk-check [경로]` | 디스크 용량, inode, 큰 디렉토리, Docker 디스크 사용량 |
| `op docker-status` | 컨테이너 상태, 재시작 횟수, OOM 여부, 리소스 사용량 |
| `op docker-logs <컨테이너> [줄수]` | 컨테이너 로그 (기본 200줄, 이후 실시간 추적) |

### postgres

Docker 로 띄운 PostgreSQL 컨테이너에 `docker exec` 로 들어가 실행한다.
서버에 psql 을 따로 설치할 필요 없고, 관리자 비밀번호도 필요 없다(컨테이너 내부 로컬 접속).

| 명령 | 설명 |
|---|---|
| `op postgres user-list` | 계정 목록 (로그인·슈퍼유저 여부), DB별 소유자 |
| `op postgres user-grants <계정> <DB>` | 계정이 DB 에서 가진 스키마·테이블 권한 |
| `op postgres user-create <계정>` | 로그인 계정만 생성 |
| `op postgres user-create <계정> <DB>` | 계정 생성 + DB 읽기/쓰기 (앱용) |
| `op postgres user-create <계정> <DB> --readonly` | 계정 생성 + DB 읽기 전용 |
| `op postgres user-passwd <계정>` | 비밀번호 변경 |
| `op postgres user-drop <계정>` | 계정 삭제 (이름 재입력 확인, 소유 객체 있으면 중단) |
| `op postgres db-create <DB> <계정>` | 새 DB + 소유 계정 생성 (새 서비스용), 다른 계정 접속 차단 |
| `op postgres db-drop <DB>` | DB 삭제 (삭제 전 백업 선택 — 기본 백업, 이름 재입력 확인, 접속 세션 강제 종료) |
| `op postgres db-list [DB]` | DB 목록·용량, DB 지정 시 큰 테이블 상위 10 |
| `op postgres conn` | 접속 수, 계정별 세션, 5초 넘게 실행 중인 쿼리 |
| `op postgres psql [DB]` | 관리자 권한으로 psql 대화형 접속 |

**대상 컨테이너**: postgres 이미지 컨테이너가 하나면 자동으로 찾는다.
여러 개면 `-c <컨테이너>` 를 붙이거나 `export PG_CONTAINER=<컨테이너>` 로 지정.

**권한 범위**: `user-create` 는 `public` 스키마에 대해, 기존 테이블 + **앞으로 DB 소유자가 만들 테이블**까지 권한을 준다
(`ALTER DEFAULT PRIVILEGES FOR ROLE <DB 소유자>`). 다른 스키마는 `postgres/sql/readonly-user.sql` 참고.

**비밀번호**: 실행 중에 입력받는다 (화면·shell history·ps 목록에 남지 않음).
계정·DB 이름은 소문자·숫자·`_` 만 허용한다.

**일반적인 흐름 (새 서비스)**

```bash
op postgres db-create shopdb shopuser            # DB + 소유 계정 (앱이 이 계정으로 접속, 마이그레이션 포함)
op postgres user-create report shopdb --readonly # 조회용 계정이 필요하면
op postgres user-grants report shopdb            # 확인
```

**서비스 정리 (DB 삭제)**

```bash
docker stop <앱 컨테이너>                         # DB 를 쓰는 앱 먼저 중지 (권장)
op postgres db-drop shopdb                       # 백업(현재 디렉토리에 shopdb_날짜.dump) → 이름 확인 → 삭제
op postgres user-drop report                     # 계정은 자동으로 지우지 않음 → 필요하면 따로
op postgres user-drop shopuser
```

백업 복원:

```bash
echo 'CREATE DATABASE shopdb;' | docker exec -i <컨테이너> sh -c 'psql -U "$POSTGRES_USER" -d postgres'
docker exec -i <컨테이너> sh -c 'pg_restore -U "$POSTGRES_USER" -d shopdb --no-owner' < shopdb_날짜.dump
```

### redmine

Docker 로 띄운 Redmine(공식 이미지)에서 GitHub 저장소를 연동한다.
Redmine 은 원격 저장소를 직접 읽지 못하므로, 서버에 **미러(bare) 저장소**를 두고 그 경로를 프로젝트에 등록한다.

| 명령 | 설명 |
|---|---|
| `op redmine repo-add <저장소>` | 미러 클론(`git clone --mirror`) + `chown 999:999` 만 |
| `op redmine repo-add <저장소> <프로젝트>` | + 프로젝트에 등록하고 커밋 바로 반영 (저장소 식별자 = 저장소 이름) |
| `op redmine repo-add <저장소> <프로젝트> <식별자> [--default]` | 식별자 지정, `--default` 는 주 저장소 |

- **Redmine 폴더**: 실행 중인 redmine 컨테이너의 compose 폴더를 자동으로 찾는다. 여러 개면 `-d <폴더>` 또는 `export REDMINE_DIR=<폴더>`.
- **GitHub 소유자**: 이미 받아 둔 미러의 origin 에서 읽는다. 첫 저장소이거나 다른 소유자면 `-o <소유자>` 또는 `<소유자>/<저장소>`.
- **전제**: compose 에 `./volumes/redmine/repos:/usr/src/redmine/repos` 마운트(`:ro` 가능), private 저장소면 서버 root 에 GitHub 인증(HTTPS 토큰 또는 SSH 키).
- **접속 방식**: 기존 미러와 같은 방식(HTTPS/SSH)을 따르고, 미러가 없으면 HTTPS. SSH 로 받으려면 `--ssh`. GitHub 연결이 안 되면 멈춰 있지 않고 30초 안에 실패한다.
- 저장소 등록은 REST API 에 기능이 없어서 컨테이너 안 `rails runner` 로 한다. 볼륨이 `:ro` 여도 DB 기록만 하므로 문제없다.
- 다시 실행해도 된다: 미러가 있으면 fetch 만, 이미 등록돼 있으면 건너뛴다. 같은 식별자가 다른 경로로 등록돼 있으면 멈춘다.

```bash
op redmine repo-add lions-api lions api --default   # 첫 저장소: 주 저장소로
op redmine repo-add lions-web lions web             # 같은 프로젝트에 하나 더
```

---

## 3. 업데이트

다른 곳에서 스크립트를 추가·수정해 push했다면, 각 서버에서:

```bash
cd ~/op && git pull
```

---

## 4. 새 스크립트 추가 규칙

1. 파일 이름은 **`대상-동작.sh`** (예: `nginx-reload.sh`, `backup-check.sh`)
   - 서버·Docker 수준 작업 → 최상위, DB 안에서 하는 작업 → `postgres/`, `mysql/` 등 하위 폴더
   - 하위 폴더는 소문자로, 그 안의 파일은 폴더 이름 접두사 없이 (`postgres/user-create.sh`)
   - 공통 함수 파일은 `_` 로 시작 (`_lib.sh`) → `op` 목록에서 숨겨짐
2. 2번째 줄에 **`# 설명: ...`** 을 반드시 적습니다. `op` 가 이 줄을 읽어 목록에 보여줍니다. 인자가 있으면 `— <인자>` 형식으로 끝에 붙입니다.
3. 출력에 **"어디를 보면 되는지"** 를 함께 적습니다. (결과 해석법도 잊어버리기 때문)
4. 서버마다 다른 값(컨테이너 이름, 경로 등)은 하드코딩하지 말고 **인자**로 받습니다.
5. 비밀번호·토큰·내부 IP는 커밋하지 않습니다. **이 저장소는 public** 입니다.
6. 삭제처럼 되돌릴 수 없는 작업은 대상 이름을 다시 입력받아 확인합니다.

템플릿:

```bash
#!/usr/bin/env bash
# 설명: 여기에 한 줄 설명
set -u

echo "=== 섹션 제목 (볼 곳: ...) ==="
명령어
```

작성 후:

```bash
chmod +x 새스크립트.sh
git add . && git commit -m "add: 새스크립트" && git push
```
