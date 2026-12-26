#!/usr/bin/env bash
# STEP 1
set -euo pipefail
set +x
for tool in docker aws curl python3 cmp grep; do
  command -v "$tool" >/dev/null || { echo "Missing $tool"; exit 1; }
done
docker version >/dev/null
aws --version
work=$(mktemp -d)
cid=""
cleanup() {
  if [[ -n "$cid" ]]; then docker stop "$cid" >/dev/null || echo "Check container $cid"; fi
  rm -f "$work"/{trust.json,read.json,source,result,error}
  rmdir "$work"
}
trap cleanup EXIT
cid=$(docker run -d --rm -p 127.0.0.1:14566:4566 \
  -e FLOCI_SERVICES_IAM_ENFORCEMENT_ENABLED=true floci/floci:latest)
echo "Temporary container $cid"
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
endpoint=http://127.0.0.1:14566
for i in {1..30}; do
  if curl -fs --max-time 2 "$endpoint/_floci/health" >/dev/null; then break; fi
  sleep 1
done
curl -fsS --max-time 3 "$endpoint/_floci/health"
echo
docker logs "$cid" 2>&1 | grep -i 'policy enforcement enabled' ||
  { echo "Cannot confirm enforcement. Check Floci version and startup logs."; exit 1; }
# STEP 2
unset AWS_SESSION_TOKEN AWS_SECURITY_TOKEN AWS_PROFILE AWS_DEFAULT_PROFILE
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_DEFAULT_OUTPUT=json AWS_EC2_METADATA_DISABLED=true AWS_PAGER=""
floci() {
  aws --region us-east-1 --endpoint-url "$endpoint" "$@"
}
floci sts get-caller-identity
bucket=iam-study-$(python3 -c 'import uuid; print(uuid.uuid4().hex)')
printf 'issue=101 status=open\n' > "$work/source"
floci s3api create-bucket --bucket "$bucket"
for key in reports/101.txt private/101.txt; do
  floci s3api put-object --bucket "$bucket" --key "$key" --body "$work/source"
done
floci s3api list-objects-v2 --bucket "$bucket" --query 'Contents[].Key'
# STEP 3
user_arn=$(floci iam create-user --user-name ReaderLab --query User.Arn --output text)
floci iam create-group --group-name Analysts
floci iam add-user-to-group --user-name ReaderLab --group-name Analysts
floci iam get-group --group-name Analysts --query 'Users[].UserName'
cat > "$work/trust.json" <<JSON
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {"AWS": "$user_arn"},
    "Action": "sts:AssumeRole"
  }]
}
JSON
role_arn=$(floci iam create-role --role-name ReportReader \
  --assume-role-policy-document "file://$work/trust.json" --query Role.Arn --output text)
floci iam put-group-policy --group-name Analysts --policy-name AssumeReader \
  --policy-document "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sts:AssumeRole\",\"Resource\":\"$role_arn\"}]}"
# STEP 4
cat > "$work/read.json" <<JSON
{
  "Version": "2012-10-17",
  "Statement": [
    {"Sid":"ReadReports","Effect":"Allow","Action":"s3:GetObject",
     "Resource":"arn:aws:s3:::$bucket/reports/*"},
    {"Sid":"BlockUploads","Effect":"Deny","Action":"s3:PutObject",
     "Resource":"arn:aws:s3:::$bucket/*"}
  ]
}
JSON
floci iam put-role-policy --role-name ReportReader --policy-name ReadReports \
  --policy-document "file://$work/read.json"
floci iam get-role-policy --role-name ReportReader --policy-name ReadReports
# STEP 5
keys=$(floci iam create-access-key --user-name ReaderLab \
  --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text)
(
  read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY <<< "$keys"
  export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
  floci sts get-caller-identity --query Arn
  session=$(floci sts assume-role --role-arn "$role_arn" --role-session-name practice \
    --duration-seconds 900 --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text)
  read -r AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN <<< "$session"
  export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
  caller=$(floci sts get-caller-identity --query Arn --output text)
  echo "$caller"
  [[ "$caller" == */assumed-role/ReportReader/practice || "$caller" == *:assumed-role/ReportReader/practice ]] ||
    { echo "Wrong role session"; exit 1; }
  # Check the role permissions
  floci s3api get-object --bucket "$bucket" --key reports/101.txt "$work/result"
  cmp "$work/source" "$work/result"
  echo "PASS: report content matches"
  expect_denied() {
    if floci "$@" > /dev/null 2>"$work/error"; then
      echo "FAIL: unexpected success for $2"; exit 1
    fi
    grep -Eq '\(AccessDenied(Exception)?\)' "$work/error" ||
      { cat "$work/error"; echo "Unexpected error"; exit 1; }
    echo "PASS: denied $2"
  }
  expect_denied s3api get-object --bucket "$bucket" --key private/101.txt "$work/result"
  expect_denied s3api put-object --bucket "$bucket" --key reports/new.txt --body "$work/source"
  expect_denied s3api list-objects-v2 --bucket "$bucket"
)
# STEP 6
unset keys
floci s3api list-objects-v2 --bucket "$bucket" --query 'Contents[].Key'
echo "Finished. The EXIT trap stops the disposable emulator."
