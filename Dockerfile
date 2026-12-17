# immich-transcode with Debian's ffmpeg (libx265) and upstream exiftool.
#
#   docker build --build-arg VERSION=$(git describe --tags --always --dirty) -t immich-transcode .
#
# The Go binary is cross-compiled on the build platform; only the runtime
# stage runs under emulation for other architectures.

FROM --platform=$BUILDPLATFORM golang:1.27-trixie AS build
ARG TARGETOS TARGETARCH
ARG VERSION=dev
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH \
    go build -trimpath -ldflags "-s -w -X main.version=$VERSION" -o /out/immich-transcode .

FROM debian:trixie-slim AS runtime
RUN apt-get update \
    && apt-get install -y --no-install-recommends ffmpeg perl ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --uid 1000 --create-home app
# exiftool from CPAN, not Debian: trixie's 13.25 has CVE-2026-151084 (code
# execution via -TagsFromFile), fixed in 13.68. Return to the Debian package
# once trixie ships the fix.
ARG EXIFTOOL_VERSION=13.68
ADD --checksum=sha256:5924f8d1c12f1ac2327eaa0fc59516506d3ae14fdaf5e691b025a0946c2453ef \
    https://cpan.metacpan.org/authors/id/E/EX/EXIFTOOL/Image-ExifTool-${EXIFTOOL_VERSION}.tar.gz /tmp/exiftool.tar.gz
RUN mkdir /opt/exiftool \
    && tar -xzf /tmp/exiftool.tar.gz -C /opt/exiftool --strip-components=1 --no-same-owner \
    && rm /tmp/exiftool.tar.gz \
    && ln -s /opt/exiftool/exiftool /usr/local/bin/exiftool \
    && test "$(exiftool -ver)" = "$EXIFTOOL_VERSION"
COPY --from=build /out/immich-transcode /usr/local/bin/immich-transcode
COPY LICENSE /usr/share/doc/immich-transcode/LICENSE
# The config file is read from /config/immich-transcode/config.yaml.
ENV XDG_CONFIG_HOME=/config
USER app
ENTRYPOINT ["immich-transcode"]
CMD ["--help"]
