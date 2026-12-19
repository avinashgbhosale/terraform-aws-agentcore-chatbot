# Terraform modules for an AgentCore chatbot

Deploy an AWS Bedrock AgentCore Runtime for an NVIDIA Nemotron chatbot and an authenticated AgentCore MCP Gateway for tools. The example uses a small FastAPI container adapted to the AgentCore HTTP contract. It calls the NVIDIA API through ChatNVIDIA, like the [existing Streamlit chatbot](https://github.com/avinashgbhosale/nvidia-streamlit-chatbot), but does not deploy a Streamlit UI or implement its streaming or reasoning panel. A trusted frontend backend can call the runtime and adapt its response for the UI.

```text
Trusted backend --SigV4--> AgentCore Runtime (named endpoint) --> NVIDIA Nemotron
                             |-- Secrets Manager (NVIDIA key)
                             |-- DynamoDB (sessions and recent messages)

Trusted tool client --SigV4--> AgentCore Gateway (MCP) --> Lambda (word count)
```

| Module | Responsibility |
| --- | --- |
| [iam-role](modules/iam-role) | Service trust with optional conditions, inline policy, optional boundary |
| [dynamodb-table](modules/dynamodb-table) | On-demand tables, keys and GSIs, TTL, PITR, encryption, deletion protection |
| [agentcore-runtime](modules/agentcore-runtime) | ECR bootstrap, Runtime and named endpoint, IAM/JWT, PUBLIC/VPC networking |
| [agentcore-gateway](modules/agentcore-gateway) | MCP Gateway, IAM/JWT, exact Lambda targets and inline tool schemas |

## Deploy the example

Requirements: Terraform 1.11 or later, recent AWS CLI v2 with AgentCore commands, AWS credentials for a supported Region (example: `us-east-1`), and Docker Buildx with a Linux ARM64 builder. Use a dedicated Terraform deployment role with `iam:PassRole` limited to the roles you provision and the intended services. The [example](examples/chatbot) is configured for AWS provider 6.75.x. Review the plan and costs before applying. Use encrypted remote Terraform state with locking and restricted access for a team deployment.

From the repository root:

```sh
cp examples/chatbot/terraform.tfvars.example examples/chatbot/terraform.tfvars
terraform -chdir=examples/chatbot init
terraform -chdir=examples/chatbot apply
```

Set the NVIDIA secret using the Secrets Manager console (plain text, raw key) or an interactive Bash terminal without shell tracing. This never supplies the key to Terraform or puts it on a command line. For the custom KMS key, the secret operator also needs the applicable KMS permissions.

```bash
region=us-east-1 # Match aws_region in terraform.tfvars.
secret=$(terraform -chdir=examples/chatbot output -raw nvidia_secret_arn)
(
  set +x
  read -rsp 'NVIDIA API key: ' key
  printf '\n' >&2
  test -n "$key" || exit 1
  printf '%s' "$key" | aws secretsmanager put-secret-value --region "$region" --secret-id "$secret" \
    --secret-string file:///dev/stdin --query VersionId --output text
)
```

Build and upload the image. Match `region` to `aws_region`; use a new tag for each upload and pin the ECR digest in Terraform.

```sh
repo=$(terraform -chdir=examples/chatbot output -raw repository_url)
aws ecr get-login-password --region "$region" |
  docker login --username AWS --password-stdin "${repo%%/*}"
docker buildx build --platform linux/arm64 --provenance=false --sbom=false \
  --tag "$repo:v1" --push app/
digest=$(aws ecr describe-images --region "$region" --repository-name "${repo#*/}" \
  --image-ids imageTag=v1 --query 'imageDetails[0].imageDigest' --output text)
printf 'Set image_reference = "@%s" in examples/chatbot/terraform.tfvars\n' "$digest"
```

Set that value in `terraform.tfvars` before the second `terraform -chdir=examples/chatbot apply`. Keep it set on subsequent runs; removing it removes the runtime and endpoint. Change `nvidia_model` if your NVIDIA account supports a different model.

### Invoke the chatbot

Use a trusted IAM principal with the relevant statements from `terraform -chdir=examples/chatbot output -raw client_policy_json`. For example, with recent AWS CLI v2 and `jq`:

```sh
runtime=$(terraform -chdir=examples/chatbot output -raw runtime_arn)
endpoint=$(terraform -chdir=examples/chatbot output -raw endpoint_name)
session=$(python3 -c 'import uuid; print(uuid.uuid4())')
body=$(jq -nc --arg session "$session" '{session_id:$session,message:"Hello!"}')
(umask 077; aws bedrock-agentcore invoke-agent-runtime --region "$region" \
  --agent-runtime-arn "$runtime" --qualifier "$endpoint" \
  --runtime-session-id "$session" --content-type application/json --accept application/json \
  --cli-binary-format raw-in-base64-out --payload "$body" response.json)
```

Reuse the UUID for the next turn. The app stores a bounded recent transcript and session expiry, not model reasoning. DynamoDB TTL deletion is asynchronous; the app ignores expired items when rebuilding the conversation. Concurrent updates return HTTP 409 when a version condition fails. The example expects a **trusted backend**: before exposing it to multiple users, authenticate users and authorize ownership of each conversation server-side. A UUID alone is not an authorization check. Chat messages go to NVIDIA; review data-handling and retention requirements, including DynamoDB PITR, before processing sensitive data.

The separate `gateway_url` accepts SigV4-signed MCP requests. Start with `tools/list`, then call its advertised word-count tool with `{"text":"hello world"}`. See [AWS Gateway access documentation](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/gateway-inbound-auth.html). Runtime requests do not call this sample Gateway automatically.

### Permissions and design decisions

- Runtime and Gateway have separate roles constrained by `aws:SourceAccount` and name-scoped `aws:SourceArn` patterns. AgentCore appends a generated ID, so the generated suffix cannot be specified before creation.
- Runtime pulls only its own repository; `ecr:GetAuthorizationToken` requires a wildcard resource. Runtime log writes are scoped to its generated log group prefix; the service needs account-level log-group listing. Metrics are restricted to the `bedrock-agentcore` namespace. X-Ray access is off by default.
- The history table grants only `GetItem` and `PutItem`; the session table grants only `UpdateItem`. DynamoDB authorizes the transaction against the constituent operations. No scans, table management, or access to other tables is granted.
- The runtime reads one Secrets Manager ARN and can decrypt only through regional Secrets Manager for that secret's encryption context. No ciphertext or API key value is stored in Terraform configuration or state. Rotate the third-party key by updating `AWSCURRENT`; the app reads it on each turn.
- The Gateway role can only invoke configured targets. The example Lambda can write only its own log streams and uses a function-level concurrency limit; it has no runtime, DynamoDB or secret access. The example Gateway's tool is synchronous, so an asynchronous Lambda dead-letter queue is not used.
- AWS provider 6.75.0 includes standalone workload identity, AgentCore Memory and API-key credential-provider resources. This example relies on the runtime's native workload identity, uses DynamoDB for its transcript, and reads the external NVIDIA key directly from Secrets Manager. It does not provision unused AgentCore Memory or an outbound credential provider.

References: [Runtime execution permissions](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/runtime-permissions.html), [Gateway execution permissions](https://docs.aws.amazon.com/bedrock-agentcore/latest/devguide/gateway-prerequisites-permissions.html), [DynamoDB transaction IAM](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/transaction-apis-iam.html), and the [AWS provider schema](https://registry.terraform.io/providers/hashicorp/aws/6.75.0/docs).

### Cleanup

Confirm retention requirements. Apply with `deletion_protection_enabled = false`, then remove the image(s) from ECR and run `terraform -chdir=examples/chatbot destroy`. The secret and KMS key use 30-day recovery/deletion windows. Review AgentCore-managed log groups and other externally managed resources separately.

## Development

```sh
terraform fmt -check -recursive
tflint --init
for dir in modules/* examples/chatbot; do
  terraform -chdir="$dir" init -backend=false
  terraform -chdir="$dir" validate
  tflint --chdir="$dir" --config="$PWD/.tflint.hcl"
done
terraform -chdir=examples/chatbot test
checkov -d . --framework terraform dockerfile --quiet --skip-download
(cd app && python -m pytest -q)
```

Install `app/requirements-dev.txt` and Checkov in separate virtual environments. The Terraform tests mock AWS and the archive provider; the application tests mock the AWS and NVIDIA APIs. Use an AWS sandbox to verify a live deployment.
