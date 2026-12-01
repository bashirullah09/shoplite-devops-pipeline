FROM node:22.14.0-alpine3.21 AS builder
WORKDIR /app
COPY package.json ./
RUN npm install --omit=dev

FROM alpine:3.21.3
# hadolint ignore=DL3018
RUN apk add --no-cache nodejs && adduser -D -u 1000 appuser
WORKDIR /app
COPY --from=builder /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src
USER 1000
EXPOSE 3000
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD ["wget", "-qO-", "http://127.0.0.1:3000/health"]
CMD ["node", "src/index.js"]
