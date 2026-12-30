FROM node:26-trixie-slim AS build

WORKDIR /app
COPY services/gateway/package.json services/gateway/package-lock.json ./
RUN npm ci --omit=dev --no-audit --no-fund

FROM debian:trixie-slim AS runtime

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates libstdc++6 libatomic1 \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 1000 node \
    && useradd --uid 1000 --gid 1000 --create-home --shell /usr/sbin/nologin node

WORKDIR /app

ENV NODE_ENV=production
ENV FRONTEND_DIR=/app/frontend

COPY --from=build /usr/local/bin/node /usr/local/bin/node
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/package.json /app/package-lock.json ./

COPY services/gateway/src ./src
COPY frontend ./frontend
COPY --chmod=755 scripts/entrypoint.sh /usr/local/bin/entrypoint.sh

USER 1000:1000

EXPOSE 8080

ENTRYPOINT ["/usr/local/bin/entrypoint.sh", "gateway"]

CMD ["node", "src/index.js"]