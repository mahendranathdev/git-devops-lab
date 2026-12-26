# Day 2 | AWS VPC from a Linux administrator's perspective

[Day 1 IAM](AWS-IAM.md) · [14-day workbook](AWS-14-DAY-WORKBOOK.md) · [Runnable Floci script](floci-vpc-lab.sh) · [Interviews](#20-interview-questions)

**Scenario** • Users can reach an HTTPS API, but half the servers cannot download updates. Build the network, reproduce a missing route and prove which subnet configuration changed.

## 1. What a VPC does

A Virtual Private Cloud is a logically isolated network in an AWS Region. You select address ranges, divide them into subnets, choose paths and control access. Linux has its own routing table inside the VM. A VPC route table makes another routing decision outside that VM. Correct output from `ip route` alone cannot prove the VPC path works.

| Building block | Job | Common mistake |
|---|---|---|
| CIDR | Specifies a range by prefix length | Choosing a range already used by an office VPN |
| Availability Zone | Failure domain within a Region | Putting both application replicas in one zone |
| Subnet | One AZ and a range for interfaces | Assuming its name determines reachability |
| ENI | Network interface with addresses and security groups | Checking a different interface from the one used by the service |
| Internet gateway (IGW) | Internet path for appropriately addressed resources | Attaching it without adding a route |
| Public NAT gateway | Lets private IPv4 clients initiate outbound sessions | Expecting inbound SSH through NAT |
| Elastic IP | Allocated public IPv4 address | Forgetting costs when the lab ends |
| Route table | Maps destination prefixes to targets | Editing the main table while a subnet uses a custom table |
| Security group (SG) | Stateful allow rules on supported resources | Opening an app port to the world instead of the ALB group |
| Network ACL | Ordered stateless subnet rules | Omitting response ports |
| VPC endpoint | Private service access | Assuming endpoint connectivity grants IAM permissions |

## 2. Plan the addresses

The example matches [the Terraform subnet calculation](network/main.tf). A /16 contains 65,536 IPv4 addresses. A /24 contains 256. AWS normally reserves the first four and last address of each IPv4 subnet. In 10.20.11.0/24 these are .0, .1, .2, .3 and .255. The normal assignable range is .4 through .254, giving 251. Allow capacity for load balancers, workload interfaces, endpoints and deployment surges.

| Subnet | AZ A | AZ B | IPv4 default |
|---|---|---|---|
| Public | 10.20.1.0/24 | 10.20.2.0/24 | IGW |
| Application | 10.20.11.0/24 | 10.20.12.0/24 | Matching zonal NAT |
| Database | 10.20.21.0/24 | 10.20.22.0/24 | None |

```bash
python3 - <<'PY'
from ipaddress import ip_network
from itertools import combinations
vpc = ip_network("10.20.0.0/16")
nets = [ip_network(f"10.20.{n}.0/24") for n in (1,2,11,12,21,22)]
assert all(n.subnet_of(vpc) for n in nets)
assert not any(a.overlaps(b) for a,b in combinations(nets,2))
for n in nets:
    print(n, n.num_addresses - 5, "normally assignable")
PY
```

### Incoming application traffic

```mermaid
flowchart TD
  U[Client] -->|HTTPS 443| L[Internet-facing ALB]
  subgraph A[Zone A]
    X[Private API A] -->|5432| D[Database writer]
  end
  subgraph B[Zone B]
    Y[Private API B] -->|5432| D
    S[Standby]
  end
  L -->|8000| X
  L -->|8000| Y
  D -. replication .-> S
```

An internet-facing ALB spans public subnets. It forwards requests using private connectivity. Both API replicas use the database endpoint. The writer location can change on failover. A public NAT gateway is not in this inbound path.

### Outgoing application traffic

```mermaid
flowchart TD
  A[App A] --> RA[App A route table] --> NA[Public NAT A]
  B[App B] --> RB[App B route table] --> NB[Public NAT B]
  NA --> G[Internet gateway]
  NB --> G
  G --> P[External package repository]
  RA -. optional S3 prefix .-> E[S3 gateway endpoint]
  RB -. optional S3 prefix .-> E
```

The app sends to an external IPv4 destination. Its matching default points to NAT. NAT translates the source and uses the public subnet's IGW route. Return traffic follows the translation state. A more specific S3 prefix list can route matching traffic to a gateway endpoint instead. The pictured S3 endpoint is an optional design extension.

### Read a route table like a Linux administrator

| Destination | App A target | Meaning |
|---|---|---|
| 10.20.0.0/16 | local | VPC-internal traffic, subject to controls |
| S3 managed prefix list, optional | gateway endpoint | Matching regional S3 destinations |
| 0.0.0.0/0 | NAT A | Other IPv4 destinations |

Longest matching prefix wins. A request to 10.20.21.15 follows the local route over the default. A subnet has one effective table. Without explicit association it uses the main table. IPv6 has separate routes. For outbound-only internet access from a private IPv6 subnet, consider an egress-only internet gateway and an appropriate ::/0 route.

## 3. Security and DNS

| Property | Security group | Network ACL |
|---|---|---|
| Scope | Resource network interface | Subnet boundary |
| Evaluation | Combined allow rules | First matching rule, lowest number first |
| Action | Allow | Allow or deny |
| Return traffic | Automatically allowed for tracked sessions | Explicit matching rules required |
| Typical starting point | New custom group has no inbound rules | Default ACL permits traffic, new custom ACL initially denies |

For a client using TCP source port 49160 to reach API port 8000, the reply goes to 49160. Check both directions at both subnet boundaries. Choose ephemeral ranges for the actual operating system and intermediaries. SG references identify permitted sources and do not create routes.

Enable VPC DNS support and DNS hostnames where required for private hosted zones and interface endpoint private DNS. Gateway endpoints for S3 and DynamoDB use route tables. Interface endpoints use private ENIs, security groups and usually DNS. Review endpoint policy and IAM separately.

## 4. Floci lab

**Prerequisites** • Bash, local Docker, AWS CLI v2, curl, Python 3, free loopback port 14567 and permission to pull the Floci image. Use a dedicated lab VM. No live AWS profile is required. Never remove the endpoint override to run these creation commands against real AWS.

**Automatic mode** • From the updated repository root run these commands.

```bash
cat 07-AWS/floci-vpc-lab.sh
bash 07-AWS/floci-vpc-lab.sh
```

**Manual mode** • Type `bash` to enter a fresh child shell first. Paste the following seven blocks in order. Strict error handling can terminate that child shell on failure. Do not source this in your normal session. Run one mode at a time.

### Step 1 · Launch a private emulator

Run this in a new Bash child shell. The local port differs from your existing 4566 and IAM lab 14566. The container ID limits cleanup to this instance. ec is a shortcut for the local EC2 API. value uses --query to capture an ID so you do not have to copy it. No Docker socket or persistent volume is mounted.

```bash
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
```

### Step 2 · Create the VPC and six subnets

The subnet helper takes the AZ suffix and the third octet. Expect six distinct rows. The subnet names are shell variables, not AWS tags. An ID names a resource, while the CIDR describes its address range.

```bash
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
```

### Step 3 · Attach the IGW and associate public and database tables

Attaching a gateway gives the VPC a target. Creating a route selects that target. Associating the table determines which subnets use it. Database subnets have no internet default. The VPC main table still exists.

```bash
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
```

### Step 4 · Build independent application egress paths

A public zonal NAT uses an Elastic IP and a public subnet. Wait for availability before pointing the matching private table to it. In real AWS this design incurs charges. This lab only uses local records.

```bash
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
```

### Step 5 · Define ingress for three tiers

192.0.2.0/24 is a documentation range. No real office is being allowed. Read the returned ingress rules. These groups are definitions only. There are no attached ALBs, instances or databases. Outbound defaults have not been hardened.

```bash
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
```

### Step 6 · Validate associations and default routes

The Python check reads EC2 JSON. It compares the actual associations and IPv4 default targets to the design. It rejects a blackhole default. Four PASS lines mean the configuration matches those checks. This does not test packets, DNS, local routes, ACLs or SG enforcement.

```bash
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
```

### Step 7 · Break and restore the app B route

Only the emulator loses a route. Read the Route mismatch message and the table before the repair. The script expects the specific missing route, rejects unrelated errors and restores the original NAT target. Expect four final PASS lines and a recovery message.

```bash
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
```

**Cleanup** • In manual mode type `exit`. The EXIT trap stops the container created by this run and Docker removes it. In automatic mode cleanup happens on script exit. Check `docker ps --filter publish=14567`. If the VM was interrupted, inspect the printed container ID before stopping anything. The image can remain cached.

**Local troubleshooting** • An occupied port means you should inspect its owner before starting another instance. A missing command means install the listed dependency. For an unsupported operation capture the image digest and API error. If needed review the pinned version of your own environment. This exercise uses the current latest image and its behavior can change. The real Docker and AWS CLI run has not been verified in the authoring environment.

## 5. Production troubleshooting

Start with the exact source, destination, protocol, port, timestamp, affected AZs and last known good release. Compare a working path with the failed path before changing access rules.

```mermaid
flowchart TD
  A[Client error] --> B{DNS resolves correctly?}
  B -->|No| C[Resolver and zone checks]
  B -->|Yes| D{TCP connects?}
  D -->|No| E[Routes, filters and listener]
  D -->|Yes| F{TLS succeeds?}
  F -->|No| G[Hostname, chain and expiry]
  F -->|Yes| H[HTTP status and application logs]
```

**Linux checks** • Use only an authorized service hostname. The example is a placeholder. Test from the affected environment.

```bash
host=api.example.com
getent ahostsv4 "$host"
dig +short "$host" A
ip route
ss -lnt
curl -sS --connect-timeout 3 --max-time 8 -o /dev/null \
  -w 'HTTP %{http_code} DNS %{time_namelookup} TCP %{time_connect} TLS %{time_appconnect} Total %{time_total}\n' \
  "https://$host/health"
```

Curl timings above are cumulative milestones. Run ss on the server to check the actual listening address. A process listening only on loopback cannot accept ALB traffic on its private IP.

**Optional real AWS inspection** • These commands are separate from Floci. Use an approved read-only profile. Replace the example Region, VPC and subnet. Keep infrastructure output private.

```bash
inspect_aws() { aws --profile ops-readonly --region ap-south-1 --no-cli-pager "$@"; }
inspect_aws sts get-caller-identity
vpc_id=vpc-REPLACE
subnet_id=subnet-REPLACE
inspect_aws ec2 describe-subnets --subnet-ids "$subnet_id" --query 'Subnets[].[VpcId,AvailabilityZone,CidrBlock,AvailableIpAddressCount]'
inspect_aws ec2 describe-route-tables --filters "Name=association.subnet-id,Values=$subnet_id"
# If no explicit association, inspect the VPC main table
inspect_aws ec2 describe-route-tables --filters "Name=vpc-id,Values=$vpc_id" Name=association.main,Values=true
inspect_aws ec2 describe-nat-gateways --filter "Name=vpc-id,Values=$vpc_id" --query 'NatGateways[].[NatGatewayId,SubnetId,State]'
inspect_aws ec2 describe-network-acls --filters "Name=association.subnet-id,Values=$subnet_id"
inspect_aws ec2 describe-network-interfaces --filters "Name=subnet-id,Values=$subnet_id" --query 'NetworkInterfaces[].[NetworkInterfaceId,PrivateIpAddress,Groups]'
inspect_aws ec2 describe-security-groups --filters "Name=vpc-id,Values=$vpc_id"
```

| Symptom | Evidence and response | Recovery test |
|---|---|---|
| Only app B cannot download patches | Compare effective A and B routes. Check NAT B state and its public subnet IGW route. Restore the reviewed route in infrastructure code. | Test the same repository from both AZs. |
| Public instance times out | Verify public IPv4, IGW attachment, route, intended SG source, ACL return ports and OS firewall. Prefer managed access over public SSH. | Recheck only the approved management path. |
| ALB reports unhealthy targets | Inspect target reason, port, bind address, health URL, status matcher and API SG source. | Confirm target recovery and read a synthetic record. |
| API cannot reach RDS | Resolve the endpoint, check TCP 5432, app SG egress, DB SG ingress and ACLs. Distinguish timeout from authentication failure. | Run an approved read-only test query. |
| Office DNS fails but VPC DNS works | Inspect conditional forwarding, inbound Resolver endpoint IPs, VPN return routes and TCP plus UDP 53. | Resolve from the office and compare answer and TTL. |
| S3 returns 403 | Confirm the response is from S3. Review object key, caller, bucket, endpoint and KMS policies. Opening all ports cannot fix an authorization failure. | Verify permitted and forbidden requests in a sandbox. |
| Pods remain pending during scaling | Compare free subnet addresses, CNI events, ENI limits and node capacity. Plan spare IPs for rollouts. | Schedule a controlled test workload and check available addresses. |
| Intermittent outbound timeouts | Compare destination patterns, NAT ErrorPortAllocation and packet drops, connection reuse and downstream limits. | Check successful requests and latency under representative load. |

Use VPC Flow Logs for available network metadata, including ACCEPT and REJECT. They do not contain packet payloads or identify every responsible rule. Reachability Analyzer examines supported configuration paths without sending a live application request. Confirm the final recovery with a real authorized request.

## 20 interview questions

1. **What is a VPC?** A regional logical network with address ranges, routing and security controls. It can contain subnets in multiple AZs.
2. **Can a subnet span AZs?** No. Use a separate subnet in each AZ for resilient placement.
3. **How many usable IPv4 addresses are in a normal AWS /24?** 256 total minus five reserved gives 251. Leave room for ENIs and scaling.
4. **What makes a subnet public?** A direct route to an IGW. An instance also needs public addressing and permitted traffic for direct IPv4 internet communication.
5. **What is an isolated subnet?** In this design it has no internet default. Local and explicitly routed private dependencies can still work.
6. **IGW versus public NAT gateway?** An IGW connects the VPC to the internet. Public NAT translates outbound sessions for private clients through an IGW.
7. **Why two NAT gateways here?** Each zonal NAT supports its own zone. It reduces a cross-zone dependency at additional cost. Endpoints may reduce NAT traffic.
8. **What if no route table is explicitly associated?** The subnet inherits the VPC main route table. Check it before concluding routing is missing.
9. **Which route wins between /16 and /0?** The /16 for matching addresses because it is more specific. Other destinations may use /0.
10. **What is a blackhole route?** A route with an unavailable target. Confirm target lifecycle and replace or restore it through change control.
11. **How are SGs and ACLs different?** SGs are stateful allow lists. ACLs evaluate ordered allow and deny rules without tracking connections.
12. **Can an SG block one IP with an explicit deny?** No. Narrow the allow list or use an appropriate filtering layer such as an ACL or WAF for supported web traffic.
13. **Why can TCP fail when the inbound port is allowed?** Return traffic can be blocked by a stateless ACL or a missing return route. Check the complete path and listener.
14. **How can a private instance reach S3 without NAT?** Use a regional S3 gateway endpoint associated with its route table and permit the required actions through applicable policies.
15. **Gateway versus interface endpoint?** Gateway endpoints use prefix-list routes. Interface endpoints use private ENIs and SGs. Verify service support, DNS and pricing.
16. **Is VPC peering transitive?** No. A-to-B and B-to-C peering do not create A-to-C reachability. Use a deliberate topology such as Transit Gateway.
17. **Why avoid overlapping CIDRs?** Overlap makes route selection ambiguous across connected networks and prevents standard VPC peering. Coordinate IP allocation early.
18. **Why can a VPN be up yet applications time out?** Tunnel state does not prove prefix advertisement, return routing, MTU compatibility or filter rules.
19. **How would you diagnose a single-AZ outage?** Compare working and failing subnets, route associations, NAT state, IP capacity and target health. Restore the smallest confirmed configuration difference.
20. **How do you prove a VPC fix worked?** Repeat the failing request from the original source, check both zones, verify permitted and prohibited paths, monitor error rate and record the change.

## Further reading

[Floci EC2 operations](https://floci.io/floci/services/ec2/) · [AWS two-zone VPC](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-example-private-subnets-nat.html) · [Subnet sizes](https://docs.aws.amazon.com/vpc/latest/userguide/subnet-sizing.html) · [Route tables](https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Route_Tables.html) · [VPC security](https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Security.html)
