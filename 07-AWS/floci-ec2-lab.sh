#!/usr/bin/env bash
set -euo pipefail
for t in docker aws curl; do
  command -v "$t" >/dev/null || { echo "Missing $t"; exit 1; }
done
docker version >/dev/null
aws --version
cid=$(docker run -d --rm -p 127.0.0.1:14568:4566 \
  -e FLOCI_SERVICES_EC2_MOCK=true floci/floci:latest)
echo "Temporary emulator $cid"
trap 'docker stop "$cid" >/dev/null || echo "Inspect $cid"' EXIT
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
for n in {1..30}; do
  if curl -fs --max-time 2 http://127.0.0.1:14568/_floci/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS --max-time 3 http://127.0.0.1:14568/_floci/health
echo

unset AWS_PROFILE AWS_DEFAULT_PROFILE AWS_SECURITY_TOKEN AWS_SESSION_TOKEN
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_EC2_METADATA_DISABLED=true AWS_PAGER=""
ec() {
  aws --region us-east-1 --endpoint-url http://127.0.0.1:14568 ec2 "$@"
}
field() {
  local query=$1 result
  shift
  result=$(ec "$@" --query "$query" --output text) || return 1
  [[ -n "$result" && "$result" != None ]] || { echo "Missing $query" >&2; return 1; }
  echo "$result"
}
vpc=$(field Vpc.VpcId create-vpc --cidr-block 10.20.0.0/16)
sub=$(field Subnet.SubnetId create-subnet --vpc-id "$vpc" \
  --availability-zone us-east-1a --cidr-block 10.20.11.0/24)
sg=$(field GroupId create-security-group --group-name ec2-study \
  --description "Day 3 private server" --vpc-id "$vpc")
echo "Network $vpc $sub $sg"

id=$(field 'Instances[0].InstanceId' run-instances \
  --image-id ami-0abcdef1234567891 --instance-type t3.micro \
  --subnet-id "$sub" --security-group-ids "$sg" --count 1)
[[ "$id" == i-* ]] || { echo "Unexpected instance ID"; exit 1; }
ec create-tags --resources "$id" --tags Key=Name,Value=day03-api Key=Environment,Value=lab
echo "Created $id"

expect_state() {
  local state attempt
  for attempt in {1..30}; do
    state=$(field 'Reservations[0].Instances[0].State.Name' describe-instances --instance-ids "$id") || return 1
    if [[ "$state" == "$1" ]]; then echo "PASS $id $state"; return 0; fi
    sleep 1
  done
  echo "Wanted $1, got $state" >&2
  return 1
}
expect_state running
ec describe-instances --instance-ids "$id" --output table \
  --query 'Reservations[].Instances[].{ID:InstanceId,Type:InstanceType,IP:PrivateIpAddress,Subnet:SubnetId,State:State.Name}'
ec describe-tags --filters "Name=resource-id,Values=$id" --output table

ec stop-instances --instance-ids "$id"
expect_state stopped
ec start-instances --instance-ids "$id"
expect_state running

ec terminate-instances --instance-ids "$id"
echo "Termination requested for $id. The EXIT trap removes the temporary emulator."
