import hashlib
import hmac
import os
import uuid
from dataclasses import dataclass
from typing import Annotated

import psycopg
from fastapi import Depends, FastAPI, HTTPException, Query, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from psycopg.rows import dict_row
from pydantic import BaseModel, Field

app = FastAPI(title="Predictive Maintenance API")

DB_HOST = os.environ["DB_HOST"]
DB_NAME = os.environ["DB_NAME"]


# --- Połączenia z bazą: osobne konto do zapisu i do odczytu ---


def writer_conn():
    return psycopg.connect(
        host=DB_HOST,
        dbname=DB_NAME,
        user="pdm_writer",
        password=os.environ["DB_WRITER_PASSWORD"],
    )


def reader_conn():
    return psycopg.connect(
        host=DB_HOST,
        dbname=DB_NAME,
        user="pdm_reader",
        password=os.environ["DB_READER_PASSWORD"],
    )


# --- Uwierzytelnianie i autoryzacja ---


@dataclass(frozen=True)
class Client:
    name: str
    role: str


def load_clients() -> dict[str, Client]:
    clients = {}
    for entry in os.environ["API_TOKENS"].split(","):
        name, role, token_hash = entry.strip().split(":")
        clients[token_hash] = Client(name=name, role=role)
    return clients


CLIENTS = load_clients()
bearer = HTTPBearer(auto_error=False)


def authenticate(
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)],
) -> Client:
    if creds is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing token",
            headers={"WWW-Authenticate": "Bearer"},
        )
    presented = hashlib.sha256(creds.credentials.encode()).hexdigest()
    for token_hash, client in CLIENTS.items():
        if hmac.compare_digest(presented, token_hash):
            return client
    raise HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Invalid token",
        headers={"WWW-Authenticate": "Bearer"},
    )


def require_role(role: str):
    def checker(client: Annotated[Client, Depends(authenticate)]) -> Client:
        if client.role != role:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Insufficient permissions",
            )
        return client

    return checker


WriterClient = Annotated[Client, Depends(require_role("writer"))]
ReaderClient = Annotated[Client, Depends(require_role("reader"))]
# --- Model danych ---


class Reading(BaseModel):
    product_id: str = Field(pattern=r"^[LMH]\d{5}$")
    air_temp_k: float = Field(ge=250, le=350)
    process_temp_k: float = Field(ge=250, le=400)
    rotational_speed_rpm: int = Field(ge=0, le=5000)
    torque_nm: float = Field(ge=0, le=150)
    tool_wear_min: int = Field(ge=0, le=500)
    machine_failure: bool


# --- Endpointy ---


@app.get("/health")
def health():
    return {"status": "healthy"}


@app.post("/readings", status_code=status.HTTP_201_CREATED)
def create_reading(reading: Reading, client: WriterClient):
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


@app.get("/readings")
def list_readings(
    client: ReaderClient,
    limit: Annotated[int, Query(ge=1, le=500)] = 50,
):
    with reader_conn() as conn, conn.cursor(row_factory=dict_row) as cur:
        cur.execute(
            """
            SELECT id, received_at, product_id, air_temp_k, process_temp_k,
                   rotational_speed_rpm, torque_nm, tool_wear_min, machine_failure
            FROM readings
            ORDER BY received_at DESC
            LIMIT %s
            """,
            (limit,),
        )
        return cur.fetchall()
