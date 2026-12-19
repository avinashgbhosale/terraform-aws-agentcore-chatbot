import os
import time
import uuid
from functools import lru_cache

import boto3
from botocore.exceptions import ClientError
from fastapi import FastAPI, HTTPException
from langchain_nvidia_ai_endpoints import ChatNVIDIA
from pydantic import BaseModel, Field, UUID4

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
MAX_HISTORY = 8
MAX_MESSAGE = 4000


class Turn(BaseModel):
    session_id: UUID4
    message: str = Field(min_length=1, max_length=MAX_MESSAGE)


@lru_cache
def aws_client(service: str):
    return boto3.client(service)


@app.get("/ping")
def ping():
    return {"status": "Healthy", "time_of_last_update": int(time.time())}


def model_response(messages):
    # Read AWSCURRENT on every turn so a rotated key is used without redeploying.
    secret = aws_client("secretsmanager").get_secret_value(
        SecretId=os.environ["NVIDIA_API_KEY_ARN"]
    )
    model = ChatNVIDIA(
        model=os.environ["NVIDIA_MODEL"],
        api_key=secret["SecretString"],
        max_completion_tokens=1024,
    )
    content = model.invoke(messages).content
    if not isinstance(content, str):
        raise ValueError("Expected a text response")
    return content


def save_turn(ddb, key, item, messages, expires_at):
    version = item.get("version")
    condition = {"ConditionExpression": "attribute_not_exists(#version)"}
    if version is not None:
        condition = {
            "ConditionExpression": "#version = :version",
            "ExpressionAttributeValues": {":version": version},
        }

    ddb.transact_write_items(
        TransactItems=[
            {
                "Put": {
                    "TableName": os.environ["CHAT_HISTORY_TABLE"],
                    "Item": {
                        **key,
                        "version": {"S": str(uuid.uuid4())},
                        "expires_at": expires_at,
                        "messages": {
                            "L": [
                                {"M": {"role": {"S": role}, "content": {"S": text}}}
                                for role, text in messages[-MAX_HISTORY:]
                            ]
                        },
                    },
                    "ExpressionAttributeNames": {"#version": "version"},
                    **condition,
                }
            },
            {
                "Update": {
                    "TableName": os.environ["CHAT_SESSIONS_TABLE"],
                    "Key": key,
                    "UpdateExpression": "SET expires_at = :expiry",
                    "ExpressionAttributeValues": {":expiry": expires_at},
                }
            },
        ]
    )


@app.post("/invocations")
def invoke(turn: Turn):
    session_id = str(turn.session_id)
    key = {"session_id": {"S": session_id}}
    now = int(time.time())

    try:
        ddb = aws_client("dynamodb")
        item = ddb.get_item(
            TableName=os.environ["CHAT_HISTORY_TABLE"], Key=key, ConsistentRead=True
        ).get("Item", {})
        messages = []
        if int(item.get("expires_at", {}).get("N", 0)) > now:
            messages = [
                (entry["M"]["role"]["S"], entry["M"]["content"]["S"])
                for entry in item["messages"]["L"]
            ]
    except Exception:
        raise HTTPException(503, "Chat history is unavailable") from None

    messages.append(("user", turn.message))
    try:
        content = model_response(tuple(messages))
    except Exception:
        raise HTTPException(502, "Model is unavailable") from None

    messages.append(("assistant", content[:MAX_MESSAGE]))
    expires_at = {"N": str(now + int(os.environ["SESSION_TTL_DAYS"]) * 86400)}
    try:
        save_turn(ddb, key, item, messages, expires_at)
    except ClientError as error:
        if any(
            reason.get("Code") == "ConditionalCheckFailed"
            for reason in error.response.get("CancellationReasons", [])
        ):
            raise HTTPException(409, "Session changed; retry the turn") from None
        raise HTTPException(503, "Could not save chat history") from None
    except Exception:
        raise HTTPException(503, "Could not save chat history") from None

    return {"session_id": session_id, "content": content}
