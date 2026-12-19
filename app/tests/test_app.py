from time import time
from unittest.mock import Mock
from uuid import uuid4

from botocore.exceptions import ClientError
from fastapi.testclient import TestClient
import pytest

import main


@pytest.fixture
def services(monkeypatch):
    for name, value in {
        "CHAT_HISTORY_TABLE": "history",
        "CHAT_SESSIONS_TABLE": "sessions",
        "SESSION_TTL_DAYS": "7",
        "NVIDIA_API_KEY_ARN": "secret-arn",
        "NVIDIA_MODEL": "nemotron",
    }.items():
        monkeypatch.setenv(name, value)

    ddb = Mock()
    ddb.get_item.return_value = {}
    secrets = Mock()
    secrets.get_secret_value.return_value = {"SecretString": "example-test-value"}
    model = Mock()
    model.return_value.invoke.return_value.content = "Hello!"
    monkeypatch.setattr(main, "aws_client", {"dynamodb": ddb, "secretsmanager": secrets}.__getitem__)
    monkeypatch.setattr(main, "ChatNVIDIA", model)
    return ddb, secrets, model


def invoke(session_id=None):
    return TestClient(main.app).post(
        "/invocations", json={"session_id": session_id or str(uuid4()), "message": "Hi"}
    )


def test_container_http_contract(services):
    assert TestClient(main.app).get("/ping").json()["status"] == "Healthy"
    assert invoke("not-a-uuid").status_code == 422
    ddb, secrets, model = services
    ddb.get_item.assert_not_called()
    model.assert_not_called()
    secrets.get_secret_value.assert_not_called()


def test_reads_secret_and_saves_both_tables_atomically(services):
    ddb, secrets, model = services
    session_id = str(uuid4())
    response = invoke(session_id)
    assert response.status_code == 200
    assert response.json() == {"session_id": session_id, "content": "Hello!"}
    secrets.get_secret_value.assert_called_once_with(SecretId="secret-arn")
    model.return_value.invoke.assert_called_once_with((("user", "Hi"),))
    operations = ddb.transact_write_items.call_args.kwargs["TransactItems"]
    assert operations[0]["Put"]["TableName"] == "history"
    assert operations[0]["Put"]["Item"]["session_id"] == {"S": session_id}
    assert operations[0]["Put"]["ConditionExpression"] == "attribute_not_exists(#version)"
    assert operations[1]["Update"]["TableName"] == "sessions"
    assert operations[1]["Update"]["ExpressionAttributeValues"][":expiry"] == operations[0]["Put"]["Item"]["expires_at"]


def test_expired_messages_are_not_sent_to_model_and_conflicts_return_409(services):
    ddb, _, model = services
    ddb.get_item.return_value = {
        "Item": {
            "expires_at": {"N": str(int(time()) - 1)},
            "version": {"S": "prior"},
            "messages": {"L": [{"M": {"role": {"S": "user"}, "content": {"S": "expired"}}}]},
        }
    }
    ddb.transact_write_items.side_effect = ClientError(
        {"Error": {"Code": "TransactionCanceledException"}, "CancellationReasons": [{"Code": "ConditionalCheckFailed"}]},
        "TransactWriteItems",
    )
    assert invoke().status_code == 409
    assert model.return_value.invoke.call_args.args[0][0] == ("user", "Hi")
    put = ddb.transact_write_items.call_args.kwargs["TransactItems"][0]["Put"]
    assert put["ExpressionAttributeValues"] == {":version": {"S": "prior"}}


def test_model_failure_does_not_persist_or_return_internal_error(services):
    ddb, _, model = services
    model.return_value.invoke.side_effect = RuntimeError("internal details")
    response = invoke()
    assert response.status_code == 502
    assert response.json() == {"detail": "Model is unavailable"}
    ddb.transact_write_items.assert_not_called()
