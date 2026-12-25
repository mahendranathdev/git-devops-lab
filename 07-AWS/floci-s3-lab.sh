#!/usr/bin/env bash
set -euo pipefail
# Local Floci only. Use a disposable study instance on this host.
command -v aws >/dev/null || { echo "Install AWS CLI v2 first"; exit 1; }
endpoint=http://127.0.0.1:4566
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
curl -fsS --max-time 5 "$endpoint/_floci/health" | python3 -c '
import json, sys
info = json.load(sys.stdin)
if str(info.get("cloud", "")).lower() != "aws":
    sys.exit("Expected a Floci AWS health response. Check the endpoint/version.")
print("Floci AWS:", info.get("status"), info.get("version"))
'
unset AWS_SESSION_TOKEN AWS_PROFILE AWS_DEFAULT_PROFILE AWS_SECURITY_TOKEN
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_EC2_METADATA_DISABLED=true AWS_PAGER=""
local_aws() {
  aws --endpoint-url "$endpoint" --region us-east-1 "$@"
}
local_aws sts get-caller-identity
work=$(mktemp -d)
trap 'rm -f "$work/source" "$work/result"; rmdir "$work"' EXIT
bucket="devops-study-$(python3 -c 'import uuid; print(uuid.uuid4().hex)')"
echo "Lab bucket: $bucket"
printf 'issue=101 status=open\n' > "$work/source"
local_aws s3api create-bucket --bucket "$bucket"
local_aws s3api put-object --bucket "$bucket" --key issues/101.txt \
  --body "$work/source"
local_aws s3api list-objects-v2 --bucket "$bucket" --prefix issues/ \
  --query 'Contents[].Key'
local_aws s3api get-object --bucket "$bucket" --key issues/101.txt \
  "$work/result"
cmp "$work/source" "$work/result"
echo "PASS: downloaded bytes match"
local_aws s3api delete-object --bucket "$bucket" --key issues/101.txt
local_aws s3api delete-bucket --bucket "$bucket"
echo "Removed lab object and bucket"
