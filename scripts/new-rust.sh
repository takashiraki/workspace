#!/usr/bin/env bash
# Rust アプリを apps/<NAME> に作成し、開発サーバー起動まで行う
#   usage: [FW=axum|laravel] scripts/new-rust.sh <NAME>
#
#   FW ごとの処理は templates/rust/<FW>/create.sh に以下の関数で書く
#     fw_create     プロジェクトを作る
#     fw_configure  設定ファイルや .env を書き換える
#     fw_prepare    起動前の処理 (DB のテーブル作成など)
set -euo pipefail

NAME=${1:-}
FW=${FW:-axum}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TEMPLATE="$ROOT/templates/rust/$FW"
APP_DIR="$ROOT/apps/$NAME"
IMAGE="workspace-rust-$FW"

# shellcheck source=lib.sh
source "$ROOT/scripts/lib.sh"

set_env() { env_set "$APP_DIR/.env" "$1" "$2"; }

# rust_run ARGS...: Rust のコンテナで apps/ を作業場所にしてコマンドを実行 (ホストに Rust 不要)
rust_run() {
  docker run --rm -v "$ROOT/apps":/work -w /work \
    -v workspace-cargo:/cargo -e CARGO_HOME=/cargo -e CI=1 \
    -e OWNER="$(id -u):$(id -g)" -e APP="$NAME" \
    "$IMAGE" sh -c '"$@"; rc=$?; [ ! -d "$APP" ] || chown -R "$OWNER" "$APP"; exit $rc' sh "$@" </dev/null
}

[[ -f "$TEMPLATE/create.sh" ]] || die "FW=$FW はありません (利用可能: $(ls "$ROOT/templates/rust" | tr '\n' ' '))"
validate_new_app "$NAME" "$APP_DIR" rust
TZ=${TZ:-Asia/Tokyo}
resolve_app_url "$NAME"
info "URL: $APP_URL  ($FW)"
# shellcheck source=/dev/null
source "$TEMPLATE/create.sh"

info "イメージを準備"
docker build -q -t "$IMAGE" "$TEMPLATE" >/dev/null
docker volume create workspace-cargo >/dev/null

info "プロジェクトを作成: apps/$NAME"
mkdir -p "$ROOT/apps"
fw_create
[[ -f "$APP_DIR/Cargo.toml" ]] || die "apps/$NAME/Cargo.toml ができていません"

info "Docker 関連ファイルと .env を設定"
cp -R "$TEMPLATE"/. "$APP_DIR"/
rm -rf "$APP_DIR/create.sh" "$APP_DIR/target"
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
info "ビルド (初回は数分かかります)"
docker compose run --rm --no-deps -T app cargo build </dev/null
fw_prepare
info "コンテナを起動"
docker compose up -d
info "完了: $APP_URL  (apps/$NAME)"
