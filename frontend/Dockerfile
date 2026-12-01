FROM node:22.14.0-alpine3.21 AS builder
WORKDIR /app
COPY package.json ./
RUN npm install
COPY index.html vite.config.js ./
COPY src ./src
RUN npm run build

FROM alpine:3.21.3
# hadolint ignore=DL3018
RUN apk add --no-cache nginx gettext-envsubst \
    && mkdir -p /etc/nginx/templates /var/lib/nginx/tmp /run/nginx \
    && chown -R 100:101 /usr/share/nginx /etc/nginx /var/lib/nginx /var/log/nginx /run/nginx
COPY --from=builder /app/dist /usr/share/nginx/html
COPY nginx.conf /etc/nginx/templates/default.conf.template
USER 100
EXPOSE 80
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD ["sh", "-c", "wget -qO- --header=\"Host: ${SERVER_NAME}\" http://127.0.0.1:8080/ || exit 1"]
CMD ["sh", "-c", "envsubst '${SERVER_NAME}' < /etc/nginx/templates/default.conf.template > /etc/nginx/http.d/default.conf && exec nginx -g 'daemon off;'"]
