# Laravel for Rust (new-rust.sh から読み込まれる)
DB_NAME=${NAME//-/_}
DB_READY=0

fw_create() { rust_run laravel new "$NAME" --rust; }

fw_configure() {
  local vite_host="vite-$APP_HOST" f
  load_mysql_env

  # 標準の PostgreSQL を MySQL に変える
  f="$APP_DIR/Cargo.toml"
  sed -i.bak 's/"database-postgres"/"database-mysql"/' "$f"
  grep -q '"database-mysql"' "$f" || die "Cargo.toml を MySQL 用に変更できませんでした (ひな形が変わった可能性があります)"
  f="$APP_DIR/src/config/database.rs"
  sed -i.bak -e 's/"postgres"/"mysql"/' -e 's#postgres://postgres@127.0.0.1/laravel#mysql://root@my_database/laravel#' "$f"
  grep -q '"mysql"' "$f" || die "database.rs を MySQL 用に変更できませんでした (ひな形が変わった可能性があります)"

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
  rm -f "$APP_DIR"/{Cargo.toml,vite.config.ts,src/config/database.rs}.bak

  [[ -z "$LE_HOST" ]] || set_env LETSENCRYPT_HOST "$LE_HOST,$vite_host"
  set_env VITE_HOST     "$vite_host"
  set_env VITE_DEV_URL  "$SCHEME://$vite_host"
  set_env APP_NAME      "$NAME"
  set_env APP_URL       "$APP_URL"
  set_env DB_CONNECTION mysql
  set_env DATABASE_URL  "mysql://$(urlencode "$MYSQL_USER"):$(urlencode "$MYSQL_PASSWORD")@my_database:3306/$DB_NAME"
  set_env REDIS_URL     redis://my_redis:6379

  if create_app_database "$DB_NAME"; then DB_READY=1; fi
}

fw_prepare() {
  [[ "$DB_READY" == 1 ]] || return 0
  info "migrate"
  docker compose run --rm --no-deps -T app cargo run --quiet -- migrate --force </dev/null
}
