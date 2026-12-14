
import json
import sqlite3
import uuid

from decimal import Decimal, InvalidOperation
from pathlib import Path
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote

DB = Path(__file__).with_name("provider.db")


def initialize_database():
    with sqlite3.connect(DB) as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS transactions (
                idempotency_key TEXT PRIMARY KEY,
                operation TEXT NOT NULL,
                request TEXT NOT NULL,
                response TEXT NOT NULL
            )
        """)


class PaymentHandler(BaseHTTPRequestHandler):

    def respond(self, status, data):
        body = json.dumps(data).encode("utf-8")

        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def read_body(self):
        length = int(self.headers.get("Content-Length", 0))

        if length <= 0 or length > 65536:
            raise ValueError("Invalid request size")

        return json.loads(self.rfile.read(length))

    def do_GET(self):

        if self.path == "/health":
            self.respond(200, {
                "status": "UP",
                "service": "mock-payment-provider"
            })
            return

        if self.path.startswith("/payments/"):

            key = unquote(self.path[len("/payments/"):])

            with sqlite3.connect(DB) as conn:
                row = conn.execute("""
                    SELECT response
                    FROM transactions
                    WHERE idempotency_key = ?
                      AND operation = 'PAYMENT'
                """, (key,)).fetchone()

            if row is None:
                self.respond(404, {
                    "outcome": "UNKNOWN",
                    "providerReference": None,
                    "reason": "Payment not found"
                })
            else:
                self.respond(200, json.loads(row[0]))

            return

        self.respond(404, {"error": "Not found"})

    def do_POST(self):

        if self.path not in ("/payments", "/refunds"):
            self.respond(404, {"error": "Not found"})
            return

        try:
            data = self.read_body()

            if not isinstance(data, dict):
                raise ValueError("Invalid request")

            key = data.get("idempotencyKey")
            amount = Decimal(str(data.get("amount", 0)))

            if not isinstance(key, str) or not key.strip():
                raise ValueError("Idempotency key required")

            if not amount.is_finite() or amount <= 0:
                raise ValueError("Invalid amount")

            if amount != amount.quantize(Decimal("0.01")):
                raise ValueError("Invalid monetary precision")

            data["amount"] = format(amount, ".2f")

            operation = (
                "PAYMENT"
                if self.path == "/payments"
                else "REFUND"
            )

            request = json.dumps(data, sort_keys=True)

            with sqlite3.connect(DB, timeout=10) as conn:

                conn.execute("BEGIN IMMEDIATE")

                existing = conn.execute("""
                    SELECT operation, request, response
                    FROM transactions
                    WHERE idempotency_key = ?
                """, (key,)).fetchone()

                if existing:
                    if (existing[0] != operation
                            or existing[1] != request):

                        self.respond(409, {
                            "error": "Conflicting idempotency key"
                        })
                        return

                    self.respond(200, json.loads(existing[2]))
                    return

                if operation == "PAYMENT":

                    if data.get("currency") != "MAD":
                        raise ValueError("Unsupported currency")

                    scenario = data.get("scenario", "SUCCESS")

                    if scenario == "FAILURE":
                        result = {
                            "outcome": "FAILED",
                            "providerReference": None,
                            "reason": "Payment declined"
                        }

                    elif scenario == "UNKNOWN":
                        result = {
                            "outcome": "UNKNOWN",
                            "providerReference": None,
                            "reason": "Payment outcome uncertain"
                        }

                    elif scenario == "SUCCESS":
                        result = {
                            "outcome": "SUCCEEDED",
                            "providerReference":
                                "PAY-" + str(uuid.uuid4()),
                            "reason": None
                        }

                    else:
                        raise ValueError("Invalid scenario")

                else:

                    reference = data.get("providerReference")

                    rows = conn.execute("""
                        SELECT request, response
                        FROM transactions
                        WHERE operation = 'PAYMENT'
                    """).fetchall()

                    original = next(
                        (
                            json.loads(req)
                            for req, res in rows
                            if json.loads(res).get(
                                "providerReference"
                            ) == reference
                            and json.loads(res).get(
                                "outcome"
                            ) == "SUCCEEDED"
                        ),
                        None
                    )

                    if original is None:
                        raise ValueError("Successful payment not found")

                    if Decimal(original["amount"]) != amount:
                        raise ValueError("Only full refunds supported")

                    refunds = conn.execute("""
                        SELECT request
                        FROM transactions
                        WHERE operation = 'REFUND'
                    """).fetchall()

                    if any(
                        json.loads(row[0]).get(
                            "providerReference"
                        ) == reference
                        for row in refunds
                    ):
                        self.respond(409, {
                            "error": "Payment already refunded"
                        })
                        return

                    result = {
                        "outcome": "SUCCEEDED",
                        "providerReference":
                            "REF-" + str(uuid.uuid4()),
                        "reason": None
                    }

                conn.execute("""
                    INSERT INTO transactions (
                        idempotency_key,
                        operation,
                        request,
                        response
                    )
                    VALUES (?, ?, ?, ?)
                """, (
                    key,
                    operation,
                    request,
                    json.dumps(result)
                ))

                conn.commit()

            self.respond(200, result)

        except (ValueError, InvalidOperation, TypeError) as exc:
            self.respond(400, {"error": str(exc)})


if __name__ == "__main__":

    initialize_database()

    server = ThreadingHTTPServer(
        ("127.0.0.1", 8090),
        PaymentHandler
    )

    print("Mock Payment Provider running on port 8090")

    server.serve_forever()
