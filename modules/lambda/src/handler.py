"""Processa mensagens da fila: grava o bruto no S3 e o resultado no DynamoDB."""
import json
import os
import time
from datetime import datetime, timezone

import boto3

s3 = boto3.client("s3")
table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])
BUCKET = os.environ["BUCKET_NAME"]


def handler(event, context):
    for record in event["Records"]:
        body = json.loads(record["body"])
        now = datetime.now(timezone.utc)
        source = str(body.get("source", "desconhecida"))

        key = f"raw/{now:%Y/%m/%d}/{record['messageId']}.json"
        s3.put_object(Bucket=BUCKET, Key=key, Body=record["body"].encode(), ContentType="application/json")

        table.put_item(
            Item={
                "pk": f"SOURCE#{source}",
                "sk": now.isoformat(),
                "s3_key": key,
                "payload": json.dumps(body.get("payload", {})),
                "ttl": int(time.time()) + 90 * 24 * 3600,
            }
        )
    return {"processed": len(event["Records"])}
