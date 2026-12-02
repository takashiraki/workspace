# Laravel for Go (new-go.sh から読み込まれる)
DB_NAME=${NAME//-/_}
DB_READY=0
# laravel コマンドを最新版にするため、毎回イメージを作り直す
BUILD_OPTS=(--pull --no-cache)

fw_create() { go_run laravel new "$NAME" --go; }

fw_configure() {
  local vite_host="vite-$APP_HOST" f
  load_mysql_env

  # 標準の PostgreSQL を MySQL に変える
  f="$APP_DIR/bootstrap/app.go"
  sed -i.bak -e 's#"go.laravel.com/db/postgres"#"go.laravel.com/db/mysql"#' -e 's/postgres\.Driver/mysql.Driver/' "$f"
  grep -q 'mysql\.Driver' "$f" && grep -q 'db/mysql"' "$f" \
    || die "bootstrap/app.go を MySQL 用に変更できませんでした (ひな形が変わった可能性があります)"
  go_run sh -c 'cd "$APP" && go mod tidy'

  # Vite をコンテナの外から使えるようにする
  f="$APP_DIR/vite.config.ts"
  sed -i.bak "s#^\( *\)host: 'localhost',#\1...devServer,#" "$f"
  grep -q '\.\.\.devServer' "$f" || die "vite.config.ts を変更できませんでした (ひな形が変わった可能性があります)"
  cat >> "$f" <<'TS'

// 開発用: nginx-proxy 経由で使うための設定 (値は compose.yaml から渡す)
function devServerConfig() {
    const url = process.env.VITE_DEV_URL;
    if (!url) return { host: 'localhost' };
    const { hostname, protocol } = new URL(url);
    const secure = protocol === 'https:';
    return {
        host: '0.0.0.0',
        port: 5173,
        strictPort: true,
        origin: url,
        allowedHosts: [hostname],
        cors: { origin: process.env.APP_URL },
        hmr: { host: hostname, protocol: secure ? 'wss' : 'ws', clientPort: secure ? 443 : 80 },
    };
}
TS
  sed -i.bak 's/^export default defineConfig/const devServer = devServerConfig();\
\
export default defineConfig/' "$f"
  rm -f "$APP_DIR"/{bootstrap/app.go,vite.config.ts}.bak

  [[ -z "$LE_HOST" ]] || set_env LETSENCRYPT_HOST "$LE_HOST,$vite_host"
  set_env VITE_HOST     "$vite_host"
  set_env VITE_DEV_URL  "$SCHEME://$vite_host"
  set_env APP_NAME      "$NAME"
  set_env APP_URL       "$APP_URL"
  set_env DATABASE_URL  "mysql://$(urlencode "$MYSQL_USER"):$(urlencode "$MYSQL_PASSWORD")@my_database:3306/$DB_NAME"
  set_env REDIS_URL     redis://my_redis:6379

  if create_app_database "$DB_NAME"; then DB_READY=1; fi
}

fw_prepare() {
  [[ "$DB_READY" == 1 ]] || return 0
  info "migrate"
  docker compose run --rm --no-deps -T app go run . migrate --force </dev/null
}
