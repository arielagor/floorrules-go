# syntax=docker/dockerfile:1

# ---- build ----
# Pinned by digest so a re-tag upstream cannot change what we build with.
FROM golang:1.27.5@sha256:3e9fdd830830e9c6005d172aefd8a14aa1fd193c9975c6cb244b7810173f6d1a AS build
WORKDIR /src

# Dependencies first so this layer caches across source changes.
COPY go.mod go.sum ./
RUN go mod download && go mod verify

COPY cmd ./cmd
COPY internal ./internal
# Static, reproducible-ish binary: no cgo, no local paths, no symbol table.
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w -buildid=" -o /out/floorsvc ./cmd/floorsvc

# ---- runtime ----
# distroless/static: no shell, no package manager, CA certs + tzdata only.
# Pinned by digest like the builder: this is the image that ships. The tag
# is kept for readers; the digest is what resolves (static-debian12:nonroot,
# index digest from `docker pull` on 2026-10-04). Bump it deliberately.
FROM gcr.io/distroless/static-debian12:nonroot@sha256:afa5c872c891853ca7fcf1f12c3edb23f7eeef36189728842dd51042ff57f7ab
COPY --from=build /out/floorsvc /floorsvc
# Numeric UID so Kubernetes can verify runAsNonRoot without resolving names.
USER 65532:65532
# API on 8080, /metrics on 9090.
EXPOSE 8080 9090
ENTRYPOINT ["/floorsvc"]
