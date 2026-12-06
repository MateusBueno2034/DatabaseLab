ARG POSTGRES_IMAGE=postgres:18.7-trixie@sha256:64c8b0d31e4ab6ea665e8426ea406a94bf52de3c05b3a4a8bf713704eefa9328
FROM ${POSTGRES_IMAGE}
RUN apt-get update \
    && apt-get install -y --no-install-recommends postgresql-18-pgtap=1.3.4-2.pgdg13+1 \
    && rm -rf /var/lib/apt/lists/*
