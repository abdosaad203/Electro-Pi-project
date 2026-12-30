FROM node:26-trixie-slim

WORKDIR /app/tests

COPY tests/package.json tests/package-lock.json ./

RUN npm ci --no-audit --no-fund && npm cache clean --force

COPY tests/e2e.test.js tests/ui.test.js ./
COPY scripts/test.sh /app/scripts/test.sh
COPY --chmod=755 scripts/entrypoint.sh /usr/local/bin/entrypoint.sh

USER 1000:1000

ENTRYPOINT ["/usr/local/bin/entrypoint.sh", "tests"]

CMD ["bash", "/app/scripts/test.sh"]