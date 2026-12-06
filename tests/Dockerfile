ARG POSTGRES_IMAGE=postgres:18.7-bookworm@sha256:e742a2668255221388004f3a42b6150a2103f5054ab3a4a93ae9e4f01e551c35
FROM ${POSTGRES_IMAGE}
RUN apt-get update \
    && apt-get install -y --no-install-recommends postgresql-18-pgtap=1.3.4-2.pgdg12+1 \
    && rm -rf /var/lib/apt/lists/*
