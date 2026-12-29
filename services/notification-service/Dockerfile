FROM node:24-trixie AS build

WORKDIR /app

COPY services/notification-service/package.json services/notification-service/package-lock.json ./

RUN npm ci --omit=dev --no-audit --no-fund

FROM node:24-trixie-slim AS runtime

WORKDIR /app

ENV NODE_ENV=production

COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/package.json /app/package-lock.json ./

COPY services/notification-service/src ./src
COPY --chmod=755 scripts/entrypoint.sh /usr/local/bin/entrypoint.sh

USER 1000:1000

EXPOSE 3004

ENTRYPOINT ["/usr/local/bin/entrypoint.sh", "notification-service"]

CMD ["node", "src/index.js"]