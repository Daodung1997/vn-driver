# ==============================================================================
# Multi-Stage Production Dockerfile for VnDriveZ Rust API (Render / Koyeb / VPS)
# ==============================================================================
FROM rust:1-bookworm AS builder
WORKDIR /usr/src/app

COPY Cargo.toml Cargo.lock ./
COPY src ./src
COPY migrations ./migrations

RUN cargo build --release --locked

# Runtime Stage (~95MB slim image with TLS roots + SQL migrations/seed data)
FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates tzdata \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY --from=builder /usr/src/app/target/release/vndrivez-api /app/vndrivez-api
COPY migrations /app/migrations

ENV TZ=Asia/Ho_Chi_Minh
ENV API_HOST=0.0.0.0
ENV AUTO_MIGRATE_SEED=true
ENV RUST_LOG=vndrivez_api=info,tower_http=info

EXPOSE 8088
CMD ["/app/vndrivez-api"]
