# syntax=docker/dockerfile:1.6
#
# Two-stage build: compile with the Go toolchain, then drop the binary into a
# distroless image. The final image has no shell, no package manager, and runs
# as a non-root user. It communicates over stdio only — no ports are exposed.
#
# Both FROM lines are pinned to content-addressable digests so Scorecard's
# PinnedDependencies check passes and an upstream tag rewrite cannot silently
# change our base image. Dependabot will track digest updates.

FROM golang:1.27-alpine@sha256:116c17d8c68fa18fe4d06e6701246279c4640780f2b45d91282fa33b3bc8e3b1 AS build
WORKDIR /src
# No `apk add ca-certificates`: the golang:alpine base image already ships
# them for module downloads, and the distroless runtime stage below brings
# its own trust store.
COPY go.mod go.sum ./
RUN --mount=type=cache,target=/go/pkg/mod go mod download
COPY . .
ARG VERSION=dev
RUN --mount=type=cache,target=/root/.cache/go-build \
    --mount=type=cache,target=/go/pkg/mod \
    CGO_ENABLED=0 go build \
    -trimpath \
    -ldflags "-s -w -X main.Version=${VERSION}" \
    -o /out/mcp-ynab .

FROM gcr.io/distroless/static-debian12:nonroot@sha256:d093aa3e30dbadd3efe1310db061a14da60299baff8450a17fe0ccc514a16639
COPY --from=build /out/mcp-ynab /usr/local/bin/mcp-ynab
USER nonroot:nonroot
ENTRYPOINT ["/usr/local/bin/mcp-ynab"]
