# syntax=docker/dockerfile:1.6
#
# Two-stage build: compile with the Go toolchain, then drop the binary into a
# distroless image. The final image has no shell, no package manager, and runs
# as a non-root user. It communicates over stdio only — no ports are exposed.
#
# Both FROM lines are pinned to content-addressable digests so Scorecard's
# PinnedDependencies check passes and an upstream tag rewrite cannot silently
# change our base image. Dependabot will track digest updates.

FROM golang:1.26-alpine@sha256:ecb67f987aa1a57794c91d19ade7ae0209f2f0f5496aaef9e6ae85ddf92d02ab AS build
WORKDIR /src
# ca-certificates were installed here in an earlier iteration to let the
# build stage fetch modules over HTTPS, but the golang:alpine base image
# already ships them — the extra `apk add` was dead weight. The distroless
# runtime stage below brings its own trust store. Review finding on dead
# apk add.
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
