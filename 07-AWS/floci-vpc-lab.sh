#!/usr/bin/env bash
set -euo pipefail
for tool in docker aws curl python3; do
  command -v "$tool" >/dev/null || { echo "Missing $tool"; exit 1; }
done
docker version >/dev/null
aws --version
cid=$(docker run --rm -d -p 127.0.0.1:14567:4566 floci/floci:latest)
echo "Temporary Floci container $cid"
trap 'docker stop "$cid" >/dev/null || echo "Inspect container $cid"' EXIT
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
unset AWS_PROFILE AWS_DEFAULT_PROFILE AWS_SESSION_TOKEN AWS_SECURITY_TOKEN
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_EC2_METADATA_DISABLED=true AWS_PAGER=""
endpoint=http://127.0.0.1:14567
for i in {1..30}; do
  if curl -fs --max-time 2 "$endpoint/_floci/health" >/dev/null; then break; fi
  sleep 1
done
curl -fsS --max-time 3 "$endpoint/_floci/health"
echo
ec() {
  aws --region us-east-1 --endpoint-url http://127.0.0.1:14567 ec2 "$@"
}
value() {
  local query=$1 result
  shift
  result=$(ec "$@" --query "$query" --output text) || return 1
  [[ -n "$result" && "$result" != None ]] || { echo "Missing $query" >&2; return 1; }
  printf '%s\n' "$result"
}

vpc=$(value Vpc.VpcId create-vpc --cidr-block 10.20.0.0/16)
echo "VPC $vpc"
subnet() {
  value Subnet.SubnetId create-subnet --vpc-id "$vpc" \
    --availability-zone "us-east-1$1" --cidr-block "10.20.$2.0/24"
}
pub_a=$(subnet a 1)
pub_b=$(subnet b 2)
app_a=$(subnet a 11)
app_b=$(subnet b 12)
db_a=$(subnet a 21)
db_b=$(subnet b 22)
ec describe-subnets --filters "Name=vpc-id,Values=$vpc" \
  --query 'Subnets[].[SubnetId,AvailabilityZone,CidrBlock]' --output table

igw=$(value InternetGateway.InternetGatewayId create-internet-gateway)
ec attach-internet-gateway --internet-gateway-id "$igw" --vpc-id "$vpc"
table_id() { value RouteTable.RouteTableId create-route-table --vpc-id "$vpc"; }
associate() {
  ec associate-route-table --route-table-id "$1" --subnet-id "$2" >/dev/null
}
public_rt=$(table_id)
ec create-route --route-table-id "$public_rt" --destination-cidr-block 0.0.0.0/0 --gateway-id "$igw"
associate "$public_rt" "$pub_a"
associate "$public_rt" "$pub_b"
db_rt=$(table_id)
associate "$db_rt" "$db_a"
associate "$db_rt" "$db_b"

new_nat() {
  local allocation nat state
  allocation=$(value AllocationId allocate-address --domain vpc) || return 1
  nat=$(value NatGateway.NatGatewayId create-nat-gateway --subnet-id "$1" \
    --allocation-id "$allocation") || return 1
  for i in {1..30}; do
    state=$(value 'NatGateways[0].State' describe-nat-gateways --nat-gateway-ids "$nat") || return 1
    if [[ "$state" == available ]]; then echo "$nat"; return 0; fi
    if [[ "$state" == failed ]]; then break; fi
    sleep 1
  done
  echo "NAT $nat state $state" >&2
  return 1
}
nat_a=$(new_nat "$pub_a")
nat_b=$(new_nat "$pub_b")
rt_a=$(table_id)
rt_b=$(table_id)
associate "$rt_a" "$app_a"
associate "$rt_b" "$app_b"
add_default() {
  ec create-route --route-table-id "$1" --destination-cidr-block 0.0.0.0/0 --nat-gateway-id "$2"
}
add_default "$rt_a" "$nat_a"
add_default "$rt_b" "$nat_b"

group_id() {
  value GroupId create-security-group --vpc-id "$vpc" --group-name "$1" --description "$1"
}
web=$(group_id lab-alb)
api=$(group_id lab-api)
db=$(group_id lab-db)
ec authorize-security-group-ingress --group-id "$web" --protocol tcp --port 443 --cidr 192.0.2.0/24
ec authorize-security-group-ingress --group-id "$api" --protocol tcp --port 8000 --source-group "$web"
ec authorize-security-group-ingress --group-id "$db" --protocol tcp --port 5432 --source-group "$api"
ec describe-security-groups --group-ids "$web" "$api" "$db" \
  --query 'SecurityGroups[].[GroupName,IpPermissions]' --output json

check_routes() {
  ec describe-route-tables --route-table-ids "$public_rt" "$rt_a" "$rt_b" "$db_rt" --output json |
  python3 -c '
import json, sys
rows = {r["RouteTableId"]: r for r in json.load(sys.stdin)["RouteTables"]}
for spec in sys.argv[1:]:
    table, target, *subnets = spec.split(",")
    row = rows[table]
    attached = {a.get("SubnetId") for a in row["Associations"]}
    if set(subnets) != attached:
        sys.exit("Wrong subnet association for " + table)
    defaults = [r for r in row["Routes"] if r.get("DestinationCidrBlock") == "0.0.0.0/0"]
    actual = [r.get("NatGatewayId") or r.get("GatewayId") for r in defaults]
    if actual != ([] if target == "none" else [target]) or any(r.get("State") == "blackhole" for r in defaults):
        sys.exit(f"Route mismatch {table}: expected {target}, found {actual}")
    print("PASS", table, target)
' "$public_rt,$igw,$pub_a,$pub_b" "$rt_a,$nat_a,$app_a" "$rt_b,$nat_b,$app_b" "$db_rt,none,$db_a,$db_b"
}
check_routes

# Remove only app B's default route in this disposable emulator.
ec delete-route --route-table-id "$rt_b" --destination-cidr-block 0.0.0.0/0
if report=$(check_routes 2>&1); then
  echo "Unexpected success after route deletion"; exit 1
elif [[ "$report" != *"Route mismatch $rt_b: expected $nat_b, found []"* ]]; then
  echo "$report"; exit 1
fi
echo "$report"
ec describe-route-tables --route-table-ids "$rt_b" --query 'RouteTables[0].Routes' --output table
add_default "$rt_b" "$nat_b"
check_routes
echo "PASS: app B route restored. No traffic was sent through the VPC."
