# syntax=docker/dockerfile:1

ARG UBUNTU_VERSION="24.04"
# renovate: go-matrix=0
ARG GO_VERSION="1.27.3"
# renovate: datasource=docker depName=tonistiigi/xx
ARG XX_VERSION="1.10.0"

FROM tonistiigi/xx:${XX_VERSION} AS xx

FROM ubuntu:${UBUNTU_VERSION} AS base
RUN export DEBIAN_FRONTEND="noninteractive" \
  && apt-get update \
  && apt-get install --no-install-recommends -y \
    bash \
    binutils \
    bzip2 \
    ca-certificates \
    clang \
    curl \
    g++ \
    gcc \
    git \
    libc6-dev \
    libssl-dev \
    lld \
    llvm \
    make \
    pkg-config \
    tzdata \
    uuid \
  && apt-get -y autoremove \
  && apt-get clean -y \
  && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* \
  && ln -sf /usr/include/asm-generic /usr/include/asm

FROM base AS golang
RUN export DEBIAN_FRONTEND="noninteractive" && apt-get update && apt-get install --no-install-recommends -y curl jq
WORKDIR /golang
RUN curl -m30 --retry 5 --retry-connrefused --retry-delay 5 -sSL "https://go.dev/dl/?mode=json&include=all" -o "godist.json"
ARG GO_VERSION
ARG TARGETOS
ARG TARGETARCH
ENV PATH="/usr/local/go/bin:$PATH"
RUN <<EOT
  set -ex
  curl --head --silent --fail --location "https://go.dev/dl/go${GO_VERSION}.${TARGETOS}-${TARGETARCH}.tar.gz" 1>/dev/null 2>&1 || GO_VERSION=${GO_VERSION%.0}
  GO_DIST_FILE=go${GO_VERSION}.${TARGETOS}-${TARGETARCH}.tar.gz
  GO_DIST_URL=https://go.dev/dl/${GO_DIST_FILE}
  SHA256=$(cat godist.json | jq -r ".[] | select(.version==\"go${GO_VERSION}\") | .files[] | select(.filename==\"$GO_DIST_FILE\").sha256")
  curl -sSL "$GO_DIST_URL.asc" -o "go.tgz.asc"
  curl -sSL "$GO_DIST_URL" -o "go.tgz"
  echo "$SHA256 *go.tgz" | sha256sum -c -
  tar -C /usr/local -xzf go.tgz
  go version
EOT

FROM base
COPY --from=xx / /
COPY --from=golang /usr/local/go /usr/local/go

ENV GOROOT="/usr/local/go"
ENV GOPATH="/go"
ARG GO_VERSION
ENV GO_VERSION=${GO_VERSION}

ENV PATH="$GOPATH/bin:/usr/local/go/bin:/osxcross/bin:$PATH"
ENV LD_LIBRARY_PATH="/osxcross/lib"
# Some xx tools dispatch on their invocation name (for example, xx-apt-get).
RUN <<EOT
  set -eu
  cd /usr/bin
  for tool in xx-*; do
    printf '#!/bin/sh\nexec /usr/bin/%s "$@"\n' "$tool" > "go$tool"
    chmod +x "go$tool"
  done
EOT
COPY rootfs /
RUN ln -s /osxcross/SDK /xx-sdk && mkdir -p "$GOPATH/src" "$GOPATH/bin" && chmod -R 777 "$GOPATH"
