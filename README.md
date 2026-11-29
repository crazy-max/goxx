[![GitHub release](https://img.shields.io/github/release/crazy-max/goxx.svg?style=flat-square)](https://github.com/crazy-max/goxx/releases/latest)
[![Build Status](https://img.shields.io/github/actions/workflow/status/crazy-max/goxx/build.yml?branch=main&label=build&logo=github&style=flat-square)](https://github.com/crazy-max/goxx/actions?query=workflow%3Abuild)
[![Test Status](https://img.shields.io/github/actions/workflow/status/crazy-max/goxx/test.yml?branch=main&label=test&logo=github&style=flat-square)](https://github.com/crazy-max/goxx/actions?query=workflow%3Atest)
[![Docker Stars](https://img.shields.io/docker/stars/crazymax/goxx?style=flat-square&logo=docker)](https://hub.docker.com/r/crazymax/goxx/)
[![Docker Pulls](https://img.shields.io/docker/pulls/crazymax/goxx?style=flat-square&logo=docker)](https://hub.docker.com/r/crazymax/goxx/)

[![Become a sponsor](https://img.shields.io/badge/sponsor-crazy--max-181717.svg?logo=github&style=flat-square)](https://github.com/sponsors/crazy-max)
[![Donate Paypal](https://img.shields.io/badge/donate-paypal-00457c.svg?logo=paypal&style=flat-square)](https://www.paypal.me/crazyws)

___

* [About](#about)
* [Projects using goxx](#projects-using-goxx)
* [Docker image](#docker-image)
* [Supported platforms](#supported-platforms)
* [Usage](#usage)
* [Build](#build)
* [Notes](#notes)
  * [MacOSX cross toolchain](#macosx-cross-toolchain)
  * [Wrappers](#wrappers)
  * [CGO](#cgo)
  * [Install cross-compilers for all platforms](#install-cross-compilers-for-all-platforms)
* [Contributing](#contributing)
* [License](#license)

## About

This repo contains a Dockerfile for building an image which can be used as a
base for building your Go project using CGO. All the necessary Go tool-chains,
C/C++ cross-compilers and platform headers/libraries can be installed with the
specially crafted [wrappers](#wrappers). This project is heavily inspired by
[`xx` project](https://github.com/tonistiigi/xx/).

## Projects using goxx

* [goreleaser-xx](https://github.com/crazy-max/goreleaser-xx)
* [xgo](https://github.com/crazy-max/xgo)

## Docker image

| Registry                                                                                        | Image                        |
|-------------------------------------------------------------------------------------------------|------------------------------|
| [Docker Hub](https://hub.docker.com/r/crazymax/goxx/)                                           | `crazymax/goxx`              |
| [GitHub Container Registry](https://github.com/users/crazy-max/packages/container/package/goxx) | `ghcr.io/crazy-max/goxx`     |

```
$ docker run --rm mplatform/mquery crazymax/goxx:latest
Image: crazymax/goxx:latest
 * Manifest List: Yes
 * Supported platforms:
   - linux/amd64
   - linux/arm64
```

## Supported platforms

The examples target Linux, Windows, and Darwin. With CGO enabled, `goxx-go`
selects the cross-compiler for the target. Darwin builds also require the
[macOS SDK](#macosx-cross-toolchain). Run `goxx-go env GOOS GOARCH CC CXX` in
the build stage to inspect the selected toolchain.

## Usage

In order to use this image effectively, we will use the `docker buildx` command.
[Buildx](https://github.com/docker/buildx) is a Docker component that enables
many powerful build features. All builds executed via buildx run with
[Moby BuildKit](https://github.com/moby/buildkit) builder engine.

```dockerfile
# syntax=docker/dockerfile:1

FROM --platform=$BUILDPLATFORM crazymax/goxx:latest AS base
ENV GO111MODULE=auto
ENV CGO_ENABLED=1
WORKDIR /go/src/hello

FROM base AS build
ARG TARGETPLATFORM
RUN --mount=type=cache,sharing=private,target=/var/cache/apt \
  --mount=type=cache,sharing=private,target=/var/lib/apt/lists \
  goxx-apt-get install -y binutils gcc g++
RUN --mount=type=bind,source=. \
  --mount=type=cache,target=/root/.cache \
  --mount=type=cache,target=/go/pkg/mod \
  goxx-go build -o /out/hello ./hello.go

FROM scratch AS artifact
COPY --from=build /out /

FROM scratch
COPY --from=build /out/hello /hello
ENTRYPOINT [ "/hello" ]
```

* `FROM --platform=$BUILDPLATFORM ...` command will pull an image that will
  always match the native platform of your machine (e.g., `linux/amd64`).
  `BUILDPLATFORM` is part of the [ARGs in the global scope](https://docs.docker.com/engine/reference/builder/#automatic-platform-args-in-the-global-scope).
* `ARG TARGETPLATFORM` is also an ARG in the global scope that will be set
  to the platform of the target that will default to your current platform or
  can be defined via the [`--platform` flag](https://docs.docker.com/engine/reference/commandline/buildx_build/#platform)
  of buildx so [`goxx-*` wrappers](#wrappers) will be able to automatically
  build against the right platform.

> [!TIP]
> More details about multi-platform builds in [docker docs](https://docs.docker.com/build/building/multi-platform/).

Let's run a simple build against the `artifact` target in our Dockerfile:

```shell
# build and output content of the artifact stage that contains the binaries in ./dist
docker buildx build \
  --platform "linux/amd64,linux/arm64,linux/arm/v7,darwin/amd64" \
  --output "./dist" \
  --target "artifact" .

$ tree ./dist
./dist
├── darwin_amd64
│ ├── hello
├── linux_amd64
│ ├── hello
├── linux_arm64
│ ├── hello
├── linux_arm_v7
│ ├── hello
```

You can also create a multi-platform image in addition to the artifacts:

```shell
docker buildx build \
  --platform "linux/amd64,linux/arm64,linux/arm/v7" \
  --tag "hello:latest" \
  --push .
```

More examples can be found in the [`examples` folder](examples).

## Build

Build goxx yourself using Docker [`buildx bake`](https://github.com/docker/buildx/blob/master/docs/reference/buildx_bake.md):

```shell
git clone https://github.com/crazy-max/goxx.git goxx
cd goxx

# create docker container builder
docker buildx create --name goxx --use

# build goxx image and output to docker with goxx:local tag (default)
docker buildx bake image-local

# examples
(cd ./examples/c ; docker buildx bake artifact-all)
(cd ./examples/cpp ; docker buildx bake artifact-all)
(cd ./examples/echo ; docker buildx bake artifact-all)
(cd ./examples/gorm ; docker buildx bake artifact-all)
(cd ./examples/jq ; docker buildx bake artifact-all)
```

## Notes

### MacOSX cross toolchain

You can use the MacOSX cross toolchain provided by [`crazymax/osxcross`](https://github.com/crazy-max/docker-osxcross)
image to build against the `darwin` platform with CGO.

Using the `COPY` command:

```dockerfile
FROM --platform=$BUILDPLATFORM crazymax/osxcross:26.1 AS osxcross
FROM base AS build
COPY --from=osxcross /osxcross /osxcross
ARG TARGETPLATFORM
RUN --mount=type=bind,source=. \
  --mount=type=cache,target=/root/.cache \
  --mount=type=cache,target=/go/pkg/mod \
  goxx-go build -o /out/hello ./hello.go
```

Or a `RUN` mount:

```dockerfile
FROM --platform=$BUILDPLATFORM crazymax/osxcross:26.1 AS osxcross
FROM base AS build
ARG TARGETPLATFORM
RUN --mount=type=bind,source=. \
  --mount=from=osxcross,target=/osxcross,src=/osxcross,rw \
  --mount=type=cache,target=/root/.cache \
  --mount=type=cache,target=/go/pkg/mod \
  goxx-go build -o /out/hello ./hello.go
```

### Wrappers

The image includes [xx](https://github.com/tonistiigi/xx). Use `goxx-go` to
build for `TARGETPLATFORM`, `goxx-info` to inspect the target, and
`goxx-apt-get` to install its build dependencies.

Use `goxx-info os` and `goxx-info arch` to read the target OS and
architecture. Use `goxx-go env CC` to get the C compiler selected for the Go
build.

Use `goxx-macports` to install Darwin dependencies with osxcross.

### CGO

By default, CGO is enabled in Go when compiling for native architecture and
disabled when cross-compiling. It's therefore recommended to always set
`CGO_ENABLED=0` or `CGO_ENABLED=1` when cross-compiling depending on whether
you need to use CGO or not.

### Install cross-compilers for all platforms

The [all-compilers example](examples/all/Dockerfile) installs cross-compilers
for multiple targets in one image. Set its `PLATFORMS` build argument to
choose the targets you need.

> [!CAUTION]
> This is not recommended for production use.

## Contributing

Want to contribute? Awesome! The most basic way to show your support is to star
the project, or to raise issues. You can also support this project by
[**becoming a sponsor on GitHub**](https://github.com/sponsors/crazy-max) or by
making a [Paypal donation](https://www.paypal.me/crazyws) to ensure this journey
continues indefinitely!

Thanks again for your support, it is much appreciated! :pray:

## License

MIT. See `LICENSE` for more details.
