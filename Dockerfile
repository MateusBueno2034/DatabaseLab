FROM postgres:18.7-alpine3.24@sha256:0115267ab5a509022df9319c77be365cef335adb71556c75f60f5360ee247e71 AS runtime

# Keep PostgreSQL from the official image and apply signed Alpine updates.
RUN apk upgrade --no-cache \
    && apk add --no-cache su-exec \
    && grep -q 'exec gosu postgres ' /usr/local/bin/docker-entrypoint.sh \
    && sed -i 's/exec gosu postgres /exec su-exec postgres /' /usr/local/bin/docker-entrypoint.sh \
    && rm /usr/local/bin/gosu

FROM postgres:18.7-trixie@sha256:64c8b0d31e4ab6ea665e8426ea406a94bf52de3c05b3a4a8bf713704eefa9328 AS pgtap
RUN apt-get update \
    && apt-get download postgresql-18-pgtap=1.3.4-2.pgdg13+1 \
    && dpkg-deb --extract postgresql-18-pgtap_*.deb /pgtap

FROM runtime AS test
# pgTAP is an architecture-independent SQL extension. TAP::Harness supplies prove.
RUN apk add --no-cache perl-test-harness-utils
COPY --from=pgtap /pgtap/usr/share/postgresql/18/extension/pgtap* /usr/local/share/postgresql/extension/
COPY --from=pgtap /pgtap/usr/share/doc/postgresql-18-pgtap/copyright /usr/share/doc/postgresql-18-pgtap/copyright
