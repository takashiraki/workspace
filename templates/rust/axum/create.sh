# Axum (new-rust.sh から読み込まれる)
fw_create() {
  rust_run sh -c 'cargo new --vcs none "$APP" && cd "$APP" && cargo add axum && cargo add tokio --features macros,rt-multi-thread,net'
}
fw_configure() {
  cat > "$APP_DIR/src/main.rs" <<'RS'
use axum::{Router, routing::get};

#[tokio::main]
async fn main() {
    let app = Router::new().route("/", get(|| async { "Hello from Rust!" }));
    let listener = tokio::net::TcpListener::bind("0.0.0.0:8000").await.unwrap();
    axum::serve(listener, app).await.unwrap();
}
RS
  printf '/target\n' >> "$APP_DIR/.gitignore"
}
fw_prepare() { :; }
