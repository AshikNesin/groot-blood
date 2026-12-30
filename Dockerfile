# Three stages: the UI with Node, the app with Blood, then a small image with only the results.
#
#   docker build -t app .
#   docker run -p 3000:3000 -v app-data:/data -e ADMIN_AUTH_KEY=.. -e ORIGIN=https://app.example.com app

FROM node:22-bookworm-slim AS ui
WORKDIR /src/web
COPY web/package.json web/pnpm-lock.yaml web/pnpm-workspace.yaml ./
# The pnpm version is the one package.json names; pnpm needn't check that itself.
ENV pnpm_config_pm_on_fail=ignore
RUN npm install -g "$(node -p 'require("./package.json").packageManager.split("+")[0]')" && pnpm install --frozen-lockfile
COPY web/ ./
RUN pnpm build

FROM debian:bookworm-slim AS build
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates clang-16 curl git lld-16 \
 && ln -s clang-16 /usr/bin/clang \
 && rm -rf /var/lib/apt/lists/*
# The compiler, from its release. Take a new version's checksums from its SHA256SUMS.txt, and
# change `toolchain` in workspace.blood with it.
ARG BLOOD_VERSION=0.0.27
ARG BLOOD_SHA256_AMD64=cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a
ARG BLOOD_SHA256_ARM64=ad4bcbe4fe12e65ca046b0d20f3ee0da6071c7149c9a466cf1626da9133971a8
RUN set -eu; \
    case "$(dpkg --print-architecture)" in \
      amd64) host=linux-x86_64 sum=$BLOOD_SHA256_AMD64 ;; \
      arm64) host=linux-arm64 sum=$BLOOD_SHA256_ARM64 ;; \
      *) echo "Blood has no release for this machine" >&2; exit 1 ;; \
    esac; \
    curl -fsSL -o /tmp/blood.tar.gz "https://github.com/anomalyco/blood/releases/download/v$BLOOD_VERSION/blood-$BLOOD_VERSION-$host.tar.gz"; \
    echo "$sum  /tmp/blood.tar.gz" | sha256sum -c -; \
    mkdir /opt/blood; \
    tar -xzf /tmp/blood.tar.gz -C /opt/blood; \
    rm /tmp/blood.tar.gz
# `generic`: a program for any machine of this kind, not just one like the builder.
ENV PATH=/opt/blood:$PATH BLOOD_CPU=generic
WORKDIR /src
# The packages first, so that a change to the code doesn't fetch them again.
COPY workspace.blood package.lock ./
COPY groot/package.blood groot/
COPY app/package.blood app/
RUN blood pkg fetch
COPY groot groot
COPY app app
RUN mkdir -p /out/data && blood build app.main --release -o /out/app

FROM debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates tzdata \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin app
WORKDIR /app
COPY --from=build /out/app bin/app
COPY --from=ui /src/web/dist web/dist
# Owned by the app's user, so a new volume mounted here can be written.
COPY --from=build --chown=app:app /out/data /data
ENV APP_ENV=production PORT=3000 DATABASE_URL=/data/prod.db UPLOADS_DIR=/data/uploads
USER app
VOLUME /data
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s \
  CMD ["bash", "-c", "exec 3<>/dev/tcp/127.0.0.1/$PORT && printf 'GET /health HTTP/1.0\\r\\n\\r\\n' >&3 && head -1 <&3 | grep -q ' 200 '"]
CMD ["bin/app"]
