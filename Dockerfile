# Builds ptrack with the pinned Blood compiler, then copies the binary into a small image.
FROM debian:trixie-slim AS source
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates clang curl git lld
WORKDIR /src
COPY package.blood package.lock ./
# The version is the toolchain in package.blood, so an upgrade only has to change that.
RUN BLOOD_VERSION="$(sed -n 's/^ *toolchain: "\([0-9.]*\)".*/\1/p' package.blood)" \
 && test -n "$BLOOD_VERSION" \
 && curl -fsSL --proto '=https' -o /tmp/install.sh "https://raw.githubusercontent.com/anomalyco/blood/v${BLOOD_VERSION}/tools/install/install.sh" \
 && sh /tmp/install.sh --version "$BLOOD_VERSION"
ENV PATH="/root/.blood/bin:${PATH}"
COPY *.blood ./
# Runs on any 64-bit CPU of the architecture, not only ones like the build machine's.
ENV BLOOD_CPU=generic
RUN blood pkg fetch

# These two stages run side by side. The final image takes a file from each, so a failing test
# stops the build.
FROM source AS test
RUN blood test && touch /tested

FROM source AS build
RUN mkdir -p bin && blood build ptrack.main -o bin/ptrack

FROM debian:trixie-slim
# ptrack uses curl to import from Linear.
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --uid 1000 --no-create-home --shell /usr/sbin/nologin ptrack \
 && install -d -o ptrack -g ptrack /data
COPY --from=build /src/bin/ptrack /usr/local/bin/ptrack
COPY --from=test /tested /usr/local/share/ptrack-tested
ENV PTRACK_DB=/data/ptrack.db PTRACK_LISTEN=0.0.0.0 PTRACK_PORT=7878
USER ptrack
VOLUME /data
EXPOSE 7878
STOPSIGNAL SIGTERM
ENTRYPOINT ["ptrack"]
CMD ["serve"]
