FROM node:24-trixie-slim AS node

FROM golang:1.27-trixie

# 画面側 (Vite) 用の Node
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

# laravel コマンド (最新版)
RUN apt-get update \
    && apt-get install -y --no-install-recommends xz-utils \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL https://laravel.com/install.sh -o /tmp/install.sh && sh /tmp/install.sh && rm /tmp/install.sh
ENV PATH="/root/.laravel/bin:${PATH}"

WORKDIR /opt/app
