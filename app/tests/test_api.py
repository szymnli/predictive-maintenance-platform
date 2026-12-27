import hashlib
import os

WRITER = "test-writer-token"
READER = "test-reader-token"


def sha256(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


os.environ["DB_HOST"] = "unused"
os.environ["DB_NAME"] = "unused"
os.environ["API_TOKENS"] = (
    f"machine:writer:{sha256(WRITER)},analyst:reader:{sha256(READER)}"
)

from fastapi.testclient import TestClient

from main import app

client = TestClient(app)

READING = {
    "product_id": "M14860",
    "air_temp_k": 298.1,
    "process_temp_k": 308.6,
    "rotational_speed_rpm": 1551,
    "torque_nm": 42.8,
    "tool_wear_min": 0,
    "machine_failure": False,
}


def auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "healthy"}


def test_missing_token_is_rejected():
    assert client.get("/readings").status_code == 401


def test_unknown_token_is_rejected():
    assert client.get("/readings", headers=auth("wrong")).status_code == 401


def test_writer_cannot_read():
    assert client.get("/readings", headers=auth(WRITER)).status_code == 403


def test_reader_cannot_write():
    response = client.post("/readings", headers=auth(READER), json=READING)
    assert response.status_code == 403


def test_impossible_temperature_is_rejected():
    bad = READING | {"air_temp_k": 5000}
    response = client.post("/readings", headers=auth(WRITER), json=bad)
    assert response.status_code == 422


def test_metrics_count_rejected_requests():
    client.get("/readings")
    body = client.get("/metrics").text
    assert (
        'pdm_http_requests_total{method="GET",route="/readings",status="401"}' in body
    )


def test_unknown_paths_share_one_label():
    client.get("/random-scanner-path")
    body = client.get("/metrics").text
    assert 'route="unmatched",status="404"' in body
    assert "random-scanner-path" not in body
