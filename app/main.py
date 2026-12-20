import os
import uuid

import psycopg
from fastapi import FastAPI
from pydantic import BaseModel, Field

app = FastAPI(title="Predictive Maintenance API")

DB_HOST = os.environ["DB_HOST"]
DB_NAME = os.environ["DB_NAME"]


def writer_conn():
    return psycopg.connect(
        host=DB_HOST,
        dbname=DB_NAME,
        user="pdm_writer",
        password=os.environ["DB_WRITER_PASSWORD"],
    )


class Reading(BaseModel):
    product_id: str = Field(pattern=r"^[LMH]\d{5}$")
    air_temp_k: float = Field(ge=250, le=350)
    process_temp_k: float = Field(ge=250, le=400)
    rotational_speed_rpm: int = Field(ge=0, le=5000)
    torque_nm: float = Field(ge=0, le=150)
    tool_wear_min: int = Field(ge=0, le=500)
    machine_failure: bool


@app.get("/health")
def health():
    return {"status": "healthy"}


@app.post("/readings", status_code=201)
def create_reading(reading: Reading):
    reading_id = uuid.uuid4()
    with writer_conn() as conn:
        conn.execute(
            """
            INSERT INTO readings (
                id, product_id, product_type, air_temp_k, process_temp_k,
                rotational_speed_rpm, torque_nm, tool_wear_min, machine_failure
            )
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)
            """,
            (
                reading_id,
                reading.product_id,
                reading.product_id[0],
                reading.air_temp_k,
                reading.process_temp_k,
                reading.rotational_speed_rpm,
                reading.torque_nm,
                reading.tool_wear_min,
                reading.machine_failure,
            ),
        )
    return {"id": str(reading_id)}
