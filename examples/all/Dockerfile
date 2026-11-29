# syntax=docker/dockerfile:1

ARG PLATFORMS="linux/386 linux/amd64 linux/arm64 linux/arm/v5 linux/arm/v6 linux/arm/v7 linux/mips linux/mipsle linux/mips64 linux/mips64le linux/ppc64le linux/riscv64 linux/s390x windows/386 windows/amd64"

FROM --platform=$BUILDPLATFORM crazymax/goxx:latest AS goxx

FROM goxx AS base
ARG PLATFORMS
RUN <<EOT
set -e
goxx-apt-get update
for p in $PLATFORMS; do
  case "$p" in
    linux/mips*)
      # goxx-apt-get skips MIPS. Ubuntu ships cross-compilers on amd64.
      if [ "$(dpkg --print-architecture)" = amd64 ]; then
        triple=$(TARGETPLATFORM=$p goxx-info triple)
        apt-get install -y "g++-$triple"
      fi
      ;;
    *) TARGETPLATFORM=$p goxx-apt-get install -y binutils gcc g++ ;;
  esac
done
EOT
