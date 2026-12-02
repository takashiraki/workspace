#!/usr/bin/env bash
# Go アプリを apps/<NAME> に作成し、開発サーバー起動まで行う
#   usage: [FW=std|laravel] scripts/new-go.sh [NAME]
#
#   FW=std (デフォルト) は NAME を省略できる。省略時は apps/go を使い、作成済みなら起動だけする
#
#   FW ごとの処理は templates/go/<FW>/create.sh に以下の関数で書く
#     fw_create     プロジェクトを作る
#     fw_configure  設定ファイルや .env を書き換える
#     fw_prepare    起動前の処理 (DB のテーブル作成など)
#   BUILD_OPTS に docker build の追加オプションを指定できる
set -euo pipefail

NAME=${1:-}
FW=${FW:-std}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TEMPLATE="$ROOT/templates/go/$FW"
IMAGE="workspace-go-$FW"
BUILD_OPTS=()

# shellcheck source=lib.sh
source "$ROOT/scripts/lib.sh"

[[ -f "$TEMPLATE/create.sh" ]] || die "FW=$FW はありません (利用可能: $(ls "$ROOT/templates/go" | tr '\n' ' '))"

# NAME を省略したとき: apps/go があれば作り直さずに起動だけする
if [[ -z "$NAME" && "$FW" == std ]]; then
  NAME=go
  if [[ -f "$ROOT/apps/go/go.mod" && -f "$ROOT/apps/go/compose.yaml" && -n "$(env_get "$ROOT/apps/go/.env" VIRTUAL_HOST)" ]]; then
    docker volume create workspace-go >/dev/null
    cd "$ROOT/apps/go"
    docker compose up -d
    if [[ -n "$(env_get .env LETSENCRYPT_HOST)" ]]; then SCHEME=https; else SCHEME=http; fi
    info "起動しました: $SCHEME://$(env_get .env VIRTUAL_HOST)  (apps/go)"
    exit 0
  fi
fi
APP_DIR="$ROOT/apps/$NAME"

set_env() { env_set "$APP_DIR/.env" "$1" "$2"; }

# go_run ARGS...: Go のコンテナで apps/ を作業場所にしてコマンドを実行 (ホストに Go 不要)
go_run() {
  docker run --rm -v "$ROOT/apps":/work -w /work \
    -v workspace-go:/go-cache -e GOMODCACHE=/go-cache/mod -e GOCACHE=/go-cache/build \
    -e GOFLAGS=-buildvcs=false -e CI=1 \
    -e OWNER="$(id -u):$(id -g)" -e APP="$NAME" \
    "$IMAGE" sh -c '"$@"; rc=$?; [ ! -d "$APP" ] || chown -R "$OWNER" "$APP"; exit $rc' sh "$@" </dev/null
}

validate_new_app "$NAME" "$APP_DIR" go
TZ=${TZ:-Asia/Tokyo}
resolve_app_url "$NAME"
info "URL: $APP_URL  ($FW)"
# shellcheck source=/dev/null
source "$TEMPLATE/create.sh"

info "イメージを準備"
docker build -q ${BUILD_OPTS[@]+"${BUILD_OPTS[@]}"} -t "$IMAGE" "$TEMPLATE" >/dev/null
docker volume create workspace-go >/dev/null

info "プロジェクトを作成: apps/$NAME"
mkdir -p "$ROOT/apps"
fw_create
[[ -f "$APP_DIR/go.mod" ]] || die "apps/$NAME/go.mod ができていません"

info "Docker 関連ファイルと .env を設定"
cp -R "$TEMPLATE"/. "$APP_DIR"/
rm -f "$APP_DIR/create.sh"
set_env CONTAINER_NAME    "$NAME"
set_env VIRTUAL_HOST      "$APP_HOST"
set_env LETSENCRYPT_HOST  "$LE_HOST"
set_env LETSENCRYPT_EMAIL "$LE_EMAIL"
set_env TZ                "$TZ"
touch "$APP_DIR/.gitignore"
grep -qxE '/?\.env' "$APP_DIR/.gitignore" || printf '\n.env\n' >> "$APP_DIR/.gitignore"
fw_configure

cd "$APP_DIR"
docker compose build -q
info "ビルド (初回は少し時間がかかります)"
docker compose run --rm --no-deps -T app go build -o /dev/null . </dev/null
fw_prepare
info "コンテナを起動"
docker compose up -d
info "完了: $APP_URL  (apps/$NAME)"
