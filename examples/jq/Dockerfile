# syntax=docker/dockerfile:1

FROM --platform=$BUILDPLATFORM crazymax/goxx:latest AS goxx
FROM --platform=$BUILDPLATFORM crazymax/osxcross:26.1 AS osxcross

FROM goxx AS base
COPY --from=osxcross /osxcross /osxcross
ENV GO111MODULE=auto
ENV CGO_ENABLED=1
WORKDIR /src

FROM base AS build
COPY --from=osxcross /osxcross /osxcross
ARG TARGETPLATFORM
RUN --mount=type=cache,sharing=private,target=/var/cache/apt \
  --mount=type=cache,sharing=private,target=/var/lib/apt/lists \
  goxx-apt-get install -y binutils gcc g++ libjq-dev libonig-dev
RUN goxx-macports --static install jq
RUN --mount=type=bind,source=.,rw \
  --mount=type=cache,target=/root/.cache \
  --mount=type=cache,target=/go/pkg/mod <<EOT
set -e
if [ "$(goxx-info os)" = darwin ]; then
  # Use osxcross to include the MacPorts headers and libraries.
  export XX_GO_PREFER_C_COMPILER=gcc OSXCROSS_MP_INC=1
  case "$(goxx-info arch)" in
    amd64) export CC=o64-clang ;;
    arm64) export CC=oa64-clang ;;
  esac
fi
goxx-go build -v -o /out/jq-xx .
EOT

FROM scratch AS artifact
COPY --from=build /out /

FROM scratch
COPY --from=build /out/jq-xx /jq-xx
ENTRYPOINT [ "/jq-xx" ]
