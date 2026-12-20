#!/bin/bash
set -euo pipefail

psql -v ON_ERROR_STOP=1 \
     --username "$POSTGRES_USER" \
     --dbname "$POSTGRES_DB" \
     -v dbname="$POSTGRES_DB" \
     -v writer_pw="$PDM_WRITER_PASSWORD" \
     -v reader_pw="$PDM_READER_PASSWORD" <<-'EOSQL'

    CREATE TABLE readings (
        id                   uuid PRIMARY KEY,
        received_at          timestamptz NOT NULL DEFAULT now(),
        product_id           text NOT NULL,
        product_type         char(1) NOT NULL CHECK (product_type IN ('L', 'M', 'H')),
        air_temp_k           real NOT NULL,
        process_temp_k       real NOT NULL,
        rotational_speed_rpm integer NOT NULL,
        torque_nm            real NOT NULL,
        tool_wear_min        integer NOT NULL,
        machine_failure      boolean NOT NULL
    );
    CREATE INDEX readings_received_at_idx ON readings (received_at);

    REVOKE ALL ON DATABASE :"dbname" FROM PUBLIC;

    CREATE ROLE pdm_writer LOGIN PASSWORD :'writer_pw';
    CREATE ROLE pdm_reader LOGIN PASSWORD :'reader_pw';

    GRANT CONNECT ON DATABASE :"dbname" TO pdm_writer, pdm_reader;
    GRANT USAGE ON SCHEMA public TO pdm_writer, pdm_reader;

    GRANT INSERT ON readings TO pdm_writer;
    GRANT SELECT ON readings TO pdm_reader;
EOSQL
