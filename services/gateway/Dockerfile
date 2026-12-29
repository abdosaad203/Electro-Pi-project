FROM node:24-trixie AS build

WORKDIR /app
COPY services/gateway/package.json services/gateway/package-lock.json ./
RUN npm ci --omit=dev --no-audit --no-fund

FROM node:24-trixie-slim AS runtime

WORKDIR /app

ENV NODE_ENV=production
ENV FRONTEND_DIR=/app/frontend

COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/package.json /app/package-lock.json ./

COPY services/gateway/src ./src
COPY frontend ./frontend
COPY --chmod=755 scripts/entrypoint.sh /usr/local/bin/entrypoint.sh

USER 1000:1000

EXPOSE 8080

ENTRYPOINT ["/usr/local/bin/entrypoint.sh", "gateway"]

CMD ["node", "src/index.js"]