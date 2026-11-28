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
chmod +x ~/op/op ~/op/*.sh
echo 'export PATH="$HOME/op:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

이제 어느 디렉토리에서든 `op`, `mem-check.sh` 등을 바로 실행할 수 있습니다.

---

## 2. 사용법

```bash
op                  # 스크립트 목록과 설명 보기
mem-check.sh        # 메모리 점검
```

| 스크립트 | 설명 |
|---|---|
| `op` | 스크립트 목록과 설명 출력 |
| `mem-check.sh` | 메모리 종합 점검 (free, 상위 프로세스, 컨테이너별, 메모리 압박, OOM 이력) |
| `disk-check.sh` | 디스크 용량, 큰 디렉토리, Docker 디스크 사용량 |
| `docker-status.sh` | 컨테이너 상태와 리소스 사용량 |
| `docker-logs.sh <컨테이너> [줄수]` | 컨테이너 로그 보기 (기본 200줄, 이후 실시간 추적) |

---

## 3. 업데이트

다른 곳에서 스크립트를 추가·수정해 push했다면, 각 서버에서:

```bash
cd ~/op && git pull
chmod +x ~/op/op ~/op/*.sh   # 새 스크립트가 생긴 경우
```

---

## 4. 새 스크립트 추가 규칙

1. 파일 이름은 **`대상-동작.sh`** (예: `nginx-reload.sh`, `backup-check.sh`)
2. 2번째 줄에 **`# 설명: ...`** 을 반드시 적습니다. `op` 가 이 줄을 읽어 목록에 보여줍니다.
3. 출력에 **"어디를 보면 되는지"** 를 함께 적습니다. (결과 해석법도 잊어버리기 때문)
4. 서버마다 다른 값(컨테이너 이름, 경로 등)은 하드코딩하지 말고 **인자**로 받습니다.
5. 비밀번호·토큰·내부 IP는 커밋하지 않습니다.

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
