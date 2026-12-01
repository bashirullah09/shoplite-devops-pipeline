FROM maven:3.9.9-eclipse-temurin-21-alpine AS builder
WORKDIR /app
COPY pom.xml ./
RUN mvn dependency:go-offline -B
COPY src ./src
RUN mvn clean package -DskipTests -B \
    && jlink \
       --add-modules java.base,java.logging,java.xml,java.sql,java.naming,java.desktop,java.management,java.security.jgss,java.instrument,jdk.unsupported \
       --strip-debug \
       --no-man-pages \
       --no-header-files \
       --compress=zip-6 \
       --output /jre

FROM alpine:3.21.3
# hadolint ignore=DL3018
RUN apk add --no-cache wget && adduser -D -u 10001 appuser
ENV JAVA_HOME=/opt/jre
ENV PATH="${JAVA_HOME}/bin:${PATH}"
COPY --from=builder /jre /opt/jre
WORKDIR /app
COPY --from=builder /app/target/order-service-1.0.0.jar app.jar
USER 10001
EXPOSE 8082
HEALTHCHECK --interval=10s --timeout=3s --start-period=15s --retries=3 \
  CMD ["wget", "-qO-", "http://127.0.0.1:8082/health"]
CMD ["java", "-jar", "app.jar"]
