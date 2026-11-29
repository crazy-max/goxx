# syntax=docker/dockerfile:1

# renovate: datasource=docker depName=crazymax/osxcross versioning=docker
ARG OSXCROSS_VERSION="26.1"

FROM --platform=$BUILDPLATFORM crazymax/goxx:latest AS goxx
FROM --platform=$BUILDPLATFORM crazymax/osxcross:${OSXCROSS_VERSION} AS osxcross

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
  goxx-apt-get install -y binutils gcc g++ pkg-config libjq-dev libonig-dev
RUN goxx-macports --static install jq
ENV OSXCROSS_MP_INC=1
RUN --mount=type=bind,source=.,rw \
  --mount=type=cache,target=/root/.cache \
  --mount=type=cache,target=/go/pkg/mod \
  goxx-go env && goxx-go build -v -o /out/jq-xx .

FROM scratch AS artifact
COPY --from=build /out /

FROM scratch
COPY --from=build /out/jq-xx /jq-xx
ENTRYPOINT [ "/jq-xx" ]
