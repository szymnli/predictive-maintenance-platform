#!/usr/bin/env python3
"""Simulate machines: send AI4I 2020 rows to the API one by one."""

import argparse
import csv
import io
import json
import random
import ssl
import sys
import time
import urllib.error
import urllib.request
import zipfile
from collections import Counter
from pathlib import Path

DATASET_URL = (
    "https://archive.ics.uci.edu/static/public/601/"
    "ai4i+2020+predictive+maintenance+dataset.zip"
)
CACHE = Path("data/ai4i2020.csv")


def download() -> None:
    print("Downloading the AI4I 2020 dataset from UCI...")
    with urllib.request.urlopen(DATASET_URL, timeout=60) as response:
        archive = zipfile.ZipFile(io.BytesIO(response.read()))
    CACHE.parent.mkdir(exist_ok=True)
    CACHE.write_bytes(archive.read("ai4i2020.csv"))


def to_reading(row: dict[str, str]) -> dict:
    return {
        "product_id": row["Product ID"],
        "air_temp_k": float(row["Air temperature [K]"]),
        "process_temp_k": float(row["Process temperature [K]"]),
        "rotational_speed_rpm": int(row["Rotational speed [rpm]"]),
        "torque_nm": float(row["Torque [Nm]"]),
        "tool_wear_min": int(row["Tool wear [min]"]),
        "machine_failure": row["Machine failure"] == "1",
    }


def send(url: str, token: str, context: ssl.SSLContext, reading: dict) -> int:
    request = urllib.request.Request(
        f"{url}/readings",
        data=json.dumps(reading).encode(),
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(request, context=context, timeout=10) as response:
            return response.status
    except urllib.error.HTTPError as error:
        return error.code
    except urllib.error.URLError as error:
        sys.exit(f"Cannot reach {url}: {error.reason}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--url", default="https://localhost:8443")
    parser.add_argument("--token-file", default="secrets/replayer.token")
    parser.add_argument("--ca-file", default="nginx/certs/server.crt")
    parser.add_argument("--csv", type=Path, default=CACHE)
    parser.add_argument("--count", type=int, default=500, help="readings to send")
    parser.add_argument("--interval", type=float, default=0.5, help="seconds between")
    parser.add_argument(
        "--broken-sensor",
        type=float,
        default=0,
        metavar="SHARE",
        help="share of readings with an impossible temperature, e.g. 0.2",
    )
    args = parser.parse_args()

    if not args.csv.exists():
        if args.csv != CACHE:
            sys.exit(f"File not found: {args.csv}")
        download()

    token = Path(args.token_file).read_text().strip()
    context = ssl.create_default_context(cafile=args.ca_file)
    results: Counter[int] = Counter()

    try:
        with args.csv.open(encoding="utf-8-sig", newline="") as file:
            for number, row in enumerate(csv.DictReader(file)):
                if number >= args.count:
                    break
                reading = to_reading(row)
                if random.random() < args.broken_sensor:
                    reading["air_temp_k"] = 5000
                results[send(args.url, token, context, reading)] += 1
                time.sleep(args.interval)
    except KeyboardInterrupt:
        pass
    print("Responses by status code:", dict(results))


if __name__ == "__main__":
    main()
