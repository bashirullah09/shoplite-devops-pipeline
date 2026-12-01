FROM golang:1.24.1-alpine3.21 AS builder
WORKDIR /app
COPY go.mod main.go ./
RUN go mod tidy && CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o inventory main.go

FROM alpine:3.21.3
RUN adduser -D -u 10001 appuser
WORKDIR /app
COPY --from=builder /app/inventory .
USER 10001
EXPOSE 8081
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD ["wget", "-qO-", "http://127.0.0.1:8081/health"]
CMD ["./inventory"]
