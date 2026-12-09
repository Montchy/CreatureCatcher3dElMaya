FROM debian:bookworm-slim AS godot-download

ARG GODOT_VERSION=4.7.2-stable
ARG TARGETARCH
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip \
    && rm -rf /var/lib/apt/lists/*
RUN set -eu; \
    case "$TARGETARCH" in \
      amd64) godot_arch=x86_64 ;; \
      arm64) godot_arch=arm64 ;; \
      *) echo "Unsupported architecture: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    asset="Godot_v${GODOT_VERSION}_linux.${godot_arch}"; \
    curl --fail --silent --show-error --location \
      "https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/${asset}.zip" \
      --output /tmp/godot.zip; \
    unzip -q /tmp/godot.zip -d /tmp/godot; \
    install -m 755 "/tmp/godot/${asset}" /usr/local/bin/godot

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
      libasound2 libfontconfig1 libgl1 libpulse0 libudev1 \
      libx11-6 libxcursor1 libxi6 libxinerama1 libxrandr2 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home godot
COPY --from=godot-download /usr/local/bin/godot /usr/local/bin/godot
RUN install -d -o godot -g godot /app
WORKDIR /app
COPY --chown=godot:godot . .
USER godot
RUN godot --headless --path /app --editor --import && test -d /app/.godot/imported

EXPOSE 7000/udp
ENTRYPOINT ["godot", "--headless", "--path", "/app"]
CMD ["--", "--dedicated-server"]
