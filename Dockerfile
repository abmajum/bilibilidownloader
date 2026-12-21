FROM ubuntu:24.04 AS build

ARG DEBIAN_FRONTEND=noninteractive
ENV PATH="/root/.cargo/bin:${PATH}"

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    file \
    libappindicator3-dev \
    libdbus-1-dev \
    librsvg2-dev \
    libssl-dev \
    libwebkit2gtk-4.1-dev \
    libxdo-dev \
    patchelf \
    pkg-config \
    wget \
  && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://deb.nodesource.com/setup_24.x -o /tmp/nodesource_setup.sh \
  && bash /tmp/nodesource_setup.sh \
  && apt-get update \
  && apt-get install -y --no-install-recommends nodejs \
  && rm -rf /var/lib/apt/lists/* /tmp/nodesource_setup.sh

RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
  | sh -s -- -y --profile minimal

WORKDIR /app
COPY . .

RUN npm ci \
  && npm run tauri build -- --bundles deb --config docker/tauri.conf.json

FROM ubuntu:24.04 AS runtime

ARG DEBIAN_FRONTEND=noninteractive
ARG APP_UID=1000
ARG APP_GID=1000

ENV HOME=/home/ubuntu \
    DISPLAY=:0 \
    GDK_BACKEND=x11 \
    LIBGL_ALWAYS_SOFTWARE=1 \
    WEBKIT_DISABLE_COMPOSITING_MODE=1 \
    XDG_DOWNLOAD_DIR=/home/ubuntu/Downloads

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    dbus-x11 \
    novnc \
    websockify \
    x11-utils \
    x11vnc \
    xvfb \
  && rm -rf /var/lib/apt/lists/*

COPY --from=build /app/src-tauri/target/release/bundle/deb/*.deb /tmp/app.deb

RUN apt-get update \
  && apt-get install -y --no-install-recommends /tmp/app.deb \
  && rm -rf /var/lib/apt/lists/* /tmp/app.deb

RUN if [ "${APP_GID}" != "$(id -g ubuntu)" ]; then \
      groupmod --gid "${APP_GID}" ubuntu; \
    fi \
  && usermod --uid "${APP_UID}" --gid "${APP_GID}" ubuntu \
  && mkdir -p /home/ubuntu/Downloads \
       /home/ubuntu/.local/share/com.bilibili-downloader-gui.app \
  && chown -R "${APP_UID}:${APP_GID}" /home/ubuntu

COPY docker/entrypoint.sh /usr/local/bin/docker-entrypoint.sh

EXPOSE 6080
USER ubuntu
ENTRYPOINT ["bash", "/usr/local/bin/docker-entrypoint.sh"]
