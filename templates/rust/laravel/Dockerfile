FROM node:24-trixie-slim AS node

FROM rust:1.99-trixie

# 画面側 (Vite) 用の Node
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

RUN rustup component add rustfmt clippy

# laravel コマンド (版を固定し、チェックサムを確認して入れる)
# 更新するときは https://github.com/laravel/cli-releases/releases の版と sha256 に合わせる
ARG LARAVEL_CLI_VERSION=0.3.0
ARG LARAVEL_CLI_SHA256_ARM64=005faf367ee41acd30b39bf7e86654fa37474c67ad662ec86392e48932840525
ARG LARAVEL_CLI_SHA256_AMD64=b9271c4f929a24875c915681fe0d004139e004d4d4ade95c743569066b98ce69
RUN set -eu; \
    case "$(uname -m)" in \
      aarch64) sum=$LARAVEL_CLI_SHA256_ARM64 ;; \
      x86_64)  sum=$LARAVEL_CLI_SHA256_AMD64 ;; \
      *) echo "unsupported: $(uname -m)" >&2; exit 1 ;; \
    esac; \
    f="laravel-cli-$(uname -m)-unknown-linux-gnu.tar.xz"; \
    curl -fsSL -o /tmp/cli.tar.xz "https://github.com/laravel/cli-releases/releases/download/v${LARAVEL_CLI_VERSION}/$f"; \
    echo "$sum  /tmp/cli.tar.xz" | sha256sum -c -; \
    mkdir /tmp/cli; tar -xJf /tmp/cli.tar.xz -C /tmp/cli; \
    install -m 755 "$(find /tmp/cli -type f -name laravel)" /usr/local/bin/laravel; \
    rm -rf /tmp/cli /tmp/cli.tar.xz

WORKDIR /opt/app
