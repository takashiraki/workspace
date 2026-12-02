# 標準ライブラリだけの Go (new-go.sh から読み込まれる)
# モジュール名は NAME によらず app (go や net など、標準ライブラリと重なる名前は使えないため)
fw_create() { go_run sh -c 'mkdir "$APP" && cd "$APP" && go mod init app'; }
fw_configure() {
  cat > "$APP_DIR/main.go" <<'GO'
package main

import (
	"fmt"
	"log"
	"net/http"
)

func main() {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /{$}", func(w http.ResponseWriter, r *http.Request) {
		fmt.Fprint(w, "Hello from Go!")
	})
	log.Fatal(http.ListenAndServe(":8000", mux))
}
GO
}
fw_prepare() { :; }
