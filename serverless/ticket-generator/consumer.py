import json
import os
import time
import logging
from pathlib import Path

import pika
import requests
from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parents[2]
load_dotenv(ROOT / ".env")

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)

logger = logging.getLogger("ticket-generator")

HOST = os.getenv("RABBITMQ_HOST", "localhost")
PORT = int(os.getenv("RABBITMQ_PORT", "5672"))

USER = (
    os.getenv("RABBITMQ_USER")
    or os.getenv("RABBITMQ_USERNAME")
    or os.getenv("RABBITMQ_DEFAULT_USER")
)

PASSWORD = (
    os.getenv("RABBITMQ_PASSWORD")
    or os.getenv("RABBITMQ_DEFAULT_PASS")
)

SUPABASE_URL = os.environ["SUPABASE_URL"].rstrip("/")
SECRET = os.environ["TICKET_GENERATOR_SECRET"]

FUNCTION_URL = (
    SUPABASE_URL + "/functions/v1/generate-ticket"
)

QUEUE = "ticket-generator.queue"
EXCHANGE = "eventhub.events"
ROUTING_KEY = "order.confirmed"

if not USER or not PASSWORD or not SECRET:
    raise RuntimeError("Missing RabbitMQ credentials or secret")


def generate_ticket(payload):

    body = {
        "orderId": payload["orderId"],
        "attendeeId": payload["attendeeId"],
        "eventId": payload["eventId"],
        "status": payload["status"]
    }

    response = requests.post(
        FUNCTION_URL,
        json=body,
        headers={
            "x-ticket-secret": SECRET,
            "Content-Type": "application/json"
        },
        timeout=15
    )

    response.raise_for_status()

    result = response.json()

    if result.get("status") not in (
        "GENERATED",
        "ALREADY_GENERATED"
    ):
        raise RuntimeError("Unexpected function response")

    return result


def on_message(channel, method, properties, body):

    try:
        if method.routing_key != ROUTING_KEY:
            channel.basic_ack(
                delivery_tag=method.delivery_tag
            )
            return

        message = json.loads(body)
        payload = message.get("payload", message)

        if payload.get("status") != "CONFIRMED":
            raise ValueError("Order is not confirmed")

        order_id = payload["orderId"]

        logger.info("Processing order: %s", order_id)

        for attempt in range(3):

            try:
                result = generate_ticket(payload)
                break

            except requests.RequestException:

                if attempt == 2:
                    raise

                logger.warning(
                    "Retry %s for order %s",
                    attempt + 1,
                    order_id
                )

                time.sleep(2 ** attempt)

        logger.info(
            "Ticket result: %s | %s",
            result["status"],
            result["path"]
        )

        channel.basic_ack(
            delivery_tag=method.delivery_tag
        )

    except Exception as error:

        logger.error("Ticket generation failed: %s", error)

        channel.basic_nack(
            delivery_tag=method.delivery_tag,
            requeue=False
        )


def main():

    credentials = pika.PlainCredentials(
        USER,
        PASSWORD
    )

    parameters = pika.ConnectionParameters(
        host=HOST,
        port=PORT,
        credentials=credentials,
        heartbeat=120,
        blocked_connection_timeout=60
    )

    while True:

        connection = None

        try:
            connection = pika.BlockingConnection(
                parameters
            )

            channel = connection.channel()

            channel.queue_declare(
                queue=QUEUE,
                passive=True
            )

            channel.queue_bind(
                exchange=EXCHANGE,
                queue=QUEUE,
                routing_key=ROUTING_KEY
            )

            channel.basic_qos(prefetch_count=1)

            channel.basic_consume(
                queue=QUEUE,
                on_message_callback=on_message,
                auto_ack=False
            )

            logger.info("Connected to RabbitMQ")
            logger.info("Listening on %s", QUEUE)
            logger.info("Waiting for order.confirmed")

            channel.start_consuming()

        except KeyboardInterrupt:
            logger.info("Consumer stopped")
            break

        except pika.exceptions.AMQPError as error:
            logger.error("RabbitMQ error: %s", error)
            time.sleep(5)

        finally:
            if connection and connection.is_open:
                connection.close()


if __name__ == "__main__":
    main()
