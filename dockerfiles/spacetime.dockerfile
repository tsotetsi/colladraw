# syntax=docker/dockerfile:1.7

# Stage 1: Builder
FROM rust:1.81-bullseye AS builder

ARG VERSION=1.1.0
WORKDIR /build

# Install build deps, including security updates for installed packages
RUN apt-get update && apt-get upgrade -y && apt-get install -y \
    pkg-config \
    perl \
    git \
    && rm -rf /var/lib/apt/lists/*

# Fetch SpacetimeDB source
RUN git clone --depth 1 --branch v${VERSION} https://github.com/clockworklabs/SpacetimeDB.git .

# Build both standalone and CLI
RUN cargo build --release -p spacetimedb-standalone -p spacetimedb-cli

# Rename the CLI binary for consistency with Nix derivation
RUN mv target/release/spacetimedb-cli target/release/spacetime

# ----------------------------------------------------
# Stage 2: Runtime Image
FROM debian:bullseye-slim

# Install minimal runtime deps, including security updates for installed packages
RUN apt-get update && apt-get upgrade -y && apt-get install -y \
    ca-certificates \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Create app directory and user
WORKDIR /app
# Combined user creation and directory setup for fewer layers
RUN useradd -m -u 1000 spacetime \
    && mkdir -p /app/spacetime_data \
    && chown -R spacetime:spacetime /app

# Copy binaries
COPY --from=builder /build/target/release/spacetimedb-standalone /usr/local/bin/
COPY --from=builder /build/target/release/spacetime /usr/local/bin/

# Copy entrypoint
COPY dockerfiles/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Switch to non-root user
USER spacetime

VOLUME ["/app/spacetime_data"]
EXPOSE 3000

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]