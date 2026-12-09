#!/usr/bin/env bash
# 설명: GitHub 저장소를 미러로 받아 Redmine에 등록 — <저장소> [프로젝트 [저장소식별자]] [--default] [-o 소유자] [-d Redmine폴더]
#
# 사용법
#   op redmine repo-add <저장소>                         미러 클론 + chown 만
#   op redmine repo-add <저장소> <프로젝트>              + 프로젝트에 등록 (저장소 식별자 = 저장소 이름)
#   op redmine repo-add <저장소> <프로젝트> <식별자>     + 식별자 지정
#   ... --default                                         주 저장소로 등록
#
# 옵션
#   -o <소유자>      GitHub 소유자. 생략하면 이미 받아 둔 미러의 origin 에서 읽는다
#                    (<소유자>/<저장소> 형식으로 줘도 된다)
#   --ssh            SSH(git@github.com)로 받는다. 기본은 기존 미러와 같은 방식, 없으면 HTTPS
#   -d <폴더>        Redmine compose 폴더. 생략하면 실행 중인 redmine 컨테이너에서 찾는다
#
# 전제
#   - compose 에 ./volumes/redmine/repos:/usr/src/redmine/repos 마운트 (:ro 가능)
#   - 컨테이너 사용자 uid 999 (공식 redmine 이미지)
#   - private 저장소면 이 서버 root 에 GitHub 인증 (HTTPS 토큰 또는 SSH 키)
#   - GitHub 연결이 안 되면 멈춰 있지 않고 30초 안에 실패한다
#
# 같은 명령을 다시 실행해도 된다: 이미 있으면 fetch 만, 이미 등록돼 있으면 건너뛴다.
set -u

die() { echo "오류: $*" >&2; exit 1; }
usage() { sed -n '4,22p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

OWNER="${GH_OWNER:-}"
APP="${REDMINE_DIR:-}"
DEFAULT=false
SCHEME=""
ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    -o) OWNER="${2:-}"; shift 2 ;;
    -d) APP="${2:-}"; shift 2 ;;
    --default) DEFAULT=true; shift ;;
    --ssh) SCHEME=ssh; shift ;;
    -h|--help) usage ;;
    *) ARGS+=("$1"); shift ;;
  esac
done
set -- "${ARGS[@]+"${ARGS[@]}"}"
[ $# -ge 1 ] || usage
[ "$(id -u)" -eq 0 ] || die "root 로 실행하세요 (sudo)"

REPO="${1%.git}"
case "$REPO" in */*) OWNER="${REPO%%/*}"; REPO="${REPO#*/}" ;; esac
PROJECT="${2:-}"
IDENT="${3:-$REPO}"

# 이름 검사 (경로 조작·따옴표 주입 방지)
[[ $REPO =~ ^[A-Za-z0-9._-]+$ ]] || die "저장소 이름이 올바르지 않습니다: $REPO"
[[ -z $OWNER || $OWNER =~ ^[A-Za-z0-9-]+$ ]] || die "소유자 이름이 올바르지 않습니다: $OWNER"
[[ -z $PROJECT || $PROJECT =~ ^[a-z0-9_-]+$ ]] || die "프로젝트 식별자가 올바르지 않습니다: $PROJECT"
[[ -z $PROJECT || $IDENT =~ ^[a-z0-9_-]+$ ]] \
  || die "저장소 식별자는 소문자·숫자·-·_ 만 됩니다: $IDENT (세 번째 인자로 지정)"

# Redmine 폴더: -d > REDMINE_DIR > 실행 중인 redmine 컨테이너의 compose 폴더
if [ -z "$APP" ]; then
  docker info >/dev/null 2>&1 || die "docker 에 접근할 수 없습니다"
  found="$(docker ps --format '{{.Label "com.docker.compose.project.working_dir"}} {{.Image}}' \
           | awk '$2 ~ /redmine/ && $1 != "" {print $1}' | sort -u)"
  [ -n "$found" ] || die "실행 중인 redmine 컨테이너를 찾지 못했습니다 (-d <폴더> 로 지정)"
  [ "$(echo "$found" | wc -l)" -eq 1 ] || die "redmine 이 여러 개입니다 (-d 로 지정):
$found"
  APP="$found"
fi
REPOS="$APP/volumes/redmine/repos"
[ -d "$REPOS" ] || die "저장소 폴더가 없습니다: $REPOS"
DIR="$REPOS/$REPO.git"

# 소유자·접속 방식: 지정이 없으면 기존 미러의 origin 을 따른다
for m in "$REPOS"/*.git; do
  [ -d "$m" ] || continue
  url="$(git -c safe.directory="$m" -C "$m" config --get remote.origin.url 2>/dev/null)" || continue
  o="$(echo "$url" | sed -nE 's#.*github\.com[:/]([^/]+)/.*#\1#p')"
  [ -n "$o" ] || continue
  [ -n "$OWNER" ] || OWNER="$o"
  if [ -z "$SCHEME" ]; then
    case "$url" in https://*) SCHEME=https ;; *) SCHEME=ssh ;; esac
  fi
  break
done
[ -n "$OWNER" ] || die "GitHub 소유자를 알 수 없습니다 (-o <소유자> 로 지정)"
SCHEME="${SCHEME:-https}"
if [ "$SCHEME" = ssh ]; then
  REMOTE="git@github.com:$OWNER/$REPO.git"
else
  REMOTE="https://github.com/$OWNER/$REPO.git"
fi

# GitHub 연결이 막혀도 멈춰 있지 않게: 입력 대기 금지, 연결·전송 지연 시 실패
export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND="ssh -o ConnectTimeout=15 -o BatchMode=yes"
GITNET=(-c http.lowSpeedLimit=1000 -c http.lowSpeedTime=30)

echo "=== 1. 미러 준비 ($DIR) ==="
if [ -d "$DIR" ]; then
  git -c safe.directory="$DIR" -C "$DIR" rev-parse --git-dir >/dev/null 2>&1 \
    || die "덜 받아진 폴더가 남아 있습니다. 지우고 다시 실행하세요: rm -rf $DIR"
  echo "이미 있음 → fetch 만 합니다"
  git "${GITNET[@]}" -c safe.directory="$DIR" -C "$DIR" fetch --prune \
    || die "fetch 실패 (GitHub 연결·인증 확인)"
else
  echo "받는 곳: $REMOTE"
  if ! git "${GITNET[@]}" clone --mirror "$REMOTE" "$DIR"; then
    rm -rf "$DIR"
    die "클론 실패: $REMOTE (저장소 이름, GitHub 연결·인증 확인)"
  fi
fi
chown -R 999:999 "$DIR"
echo "완료: 소유자 999:999"

URL="/usr/src/redmine/repos/$REPO.git"
if [ -z "$PROJECT" ]; then
  echo
  echo "Redmine 프로젝트 → 설정 → 저장소 → 새 저장소 에서 아래 값으로 등록하세요."
  echo "  SCM: Git    저장소 경로: $URL"
  echo "(또는: op redmine repo-add $REPO <프로젝트식별자>)"
  exit 0
fi

echo
echo "=== 2. Redmine 등록 ($PROJECT / $IDENT) ==="
cd "$APP" || die "폴더로 이동 실패: $APP"
docker compose exec -T -e P="$PROJECT" -e I="$IDENT" -e U="$URL" -e D="$DEFAULT" \
  redmine bundle exec rails runner -e production '
p = Project.find_by(identifier: ENV["P"]) or abort("프로젝트가 없습니다: #{ENV["P"]}")
r = p.repositories.find_by(identifier: ENV["I"])
if r
  abort("식별자 #{ENV["I"]} 가 다른 경로로 등록돼 있습니다: #{r.url}") if r.url != ENV["U"]
  puts "이미 등록돼 있음"
else
  r = Repository::Git.new(project: p, identifier: ENV["I"], url: ENV["U"],
                          is_default: ENV["D"] == "true")
  r.save or abort("등록 실패: #{r.errors.full_messages.join(", ")}")
  puts "등록함"
end
r.fetch_changesets
puts "커밋 #{r.changesets.count}개 반영"
' 2>&1 | grep -v ' WARN '
[ "${PIPESTATUS[0]}" -eq 0 ] || die "Redmine 등록 오류 (위 메시지 확인)"

echo
echo "볼 곳: Redmine $PROJECT 프로젝트 → 저장소 탭 ($IDENT)"
echo "이후 새 커밋은 sync-repos cron 이 반영합니다."
