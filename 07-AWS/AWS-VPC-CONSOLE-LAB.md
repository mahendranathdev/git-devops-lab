# AWS VPC practical | Public and private subnets in Mumbai

**Goal:** Reach an Ubuntu server that has no public IP, then prove how a public NAT gateway changes its outbound connectivity. Allow 45–60 minutes plus cleanup.

Use a sandbox with a limited IAM role in Mumbai (ap-south-1). Leave existing instances, including Test.1, and the default VPC alone. Use two new lab instances. Tag resources Project=vpc-lab and record their IDs privately.

**Cost:** EC2, EBS, public IPv4 addresses and traffic can cost money. The optional zonal NAT gateway adds hourly and per-GB charges. A partial gateway hour is billed as a full hour. Check [VPC pricing](https://aws.amazon.com/vpc/pricing/) first. Skip step 6 to avoid NAT charges.

## 1. Trace both paths

```mermaid
flowchart TD
    PC["Your laptop"] -->|SSH via internet gateway| J
    subgraph V["Lab VPC 10.20.0.0/16"]
        subgraph PUB["Public subnet 10.20.1.0/24"]
            J["Jump host with public IPv4"]
            N["Zonal public NAT with Elastic IP"]
        end
        subgraph PRIV["Private subnet 10.20.2.0/24"]
            A["App server with private IPv4 only"]
        end
        J -->|SSH over local route| A
        A -.->|Outbound HTTPS after step 6| N
        N --> G["Internet gateway"]
    end
    G --> W["Public HTTPS service"]
```

Read the arrows as connection initiation. The jump host forwards your SSH connection to the app. The app sends internet traffic through NAT independently of the jump host. Replies travel back along the corresponding path.

## 2. Create the network

1. Open **VPC → Your VPCs → Create VPC → VPC only**. Name it vpc-lab, enter 10.20.0.0/16, select no IPv6 and default tenancy. Choose a different unused range if this conflicts with a connected network. Keep DNS resolution enabled.
2. Open **Subnets → Create subnet**. Select vpc-lab. Create lab-public (10.20.1.0/24) and lab-private (10.20.2.0/24) in the same available zone, for example ap-south-1b. Each /24 has 256 addresses, of which AWS reserves five.
3. Open **Internet gateways → Create internet gateway**. Name it lab-igw. Select **Actions → Attach to VPC** and choose vpc-lab.
4. In **Route tables**, create lab-public-rt and lab-private-rt in vpc-lab. For each, use **Subnet associations → Edit subnet associations** to select only the matching subnet. Leave the main table unchanged.
5. In lab-public-rt select **Routes → Edit routes → Add route**. Enter 0.0.0.0/0, select Internet Gateway and lab-igw, then save. Leave lab-private-rt local-only for now.

| Subnet | Automatic local route | Default route before NAT | Default route after NAT |
|---|---|---|---|
| lab-public | 10.20.0.0/16 → local | 0.0.0.0/0 → lab-igw | Unchanged |
| lab-private | 10.20.0.0/16 → local | None | 0.0.0.0/0 → lab-nat |

**Checkpoint:** Select each subnet and inspect its Route table tab. The direct internet gateway route makes the first subnet public. An EC2 instance there also needs a public IPv4 address and permitted traffic for direct IPv4 internet access. The more specific /16 local route wins over /0 for communication between these subnets.

## 3. Launch two Linux hosts

In **EC2 → Security Groups**, create these groups in vpc-lab. Create jump-sg first. Keep default outbound access for this short lab and leave the default network ACL unchanged.

| Group | Only inbound rule | Source |
|---|---|---|
| jump-sg | SSH TCP 22 | My IP, your current public IPv4 /32 |
| app-sg | SSH TCP 22 | Select the security group ID of jump-sg |

Do not open SSH to 0.0.0.0/0. The /0 in the routing table is a destination, not a firewall permission.

In **EC2 → Launch instance**, choose an official Ubuntu Server 24.04 LTS image and a small compatible instance type. Use the same lab key pair on both. In **Network settings → Edit**, explicitly select vpc-lab and the options below. Launch each separately and wait for status checks.

| Name | Subnet | Auto-assign public IP | Security group |
|---|---|---|---|
| lab-jump | lab-public | Enable | jump-sg |
| lab-app | lab-private | Disable | app-sg |

Record the jump host's public IPv4 and the app's private IPv4. Confirm the app has no public IP. Keep the private key on your laptop, outside Git.

## 4. Connect without copying the key

On your laptop, add the following to your OpenSSH config (~/.ssh/config on Linux or %USERPROFILE%\\.ssh\\config on Windows). Replace both address placeholders and set the key path to your actual file. On Linux, restrict the key with chmod 600 ~/.ssh/vpc-lab.pem.

```sshconfig
Host vpc-jump
    HostName JUMP_PUBLIC_IPV4
    User ubuntu
    IdentityFile ~/.ssh/vpc-lab.pem
    IdentitiesOnly yes

Host vpc-app
    HostName APP_PRIVATE_IPV4
    User ubuntu
    IdentityFile ~/.ssh/vpc-lab.pem
    IdentitiesOnly yes
    ProxyJump vpc-jump
```

Run these from your laptop. Verify host fingerprints against trusted EC2 console output before accepting them.

```bash
ssh vpc-jump 'hostname; curl -4fsS --max-time 8 https://checkip.amazonaws.com'
ssh vpc-app
```

The first command should show the jump host's public IP. The second opens an interactive shell on the private host. If the first test fails, resolve that issue before continuing.

## 5. Test the private host before NAT

Run inside **lab-app**. Keep this shell open for step 6.

```bash
hostname
ip -br -4 addr
ip route
getent ahostsv4 checkip.amazonaws.com
curl -4fsS --connect-timeout 5 --max-time 8 https://checkip.amazonaws.com
```

Expect a 10.20.2.x address and successful DNS resolution. The HTTPS request should fail or time out. Linux can show a default route to the VPC router even though the subnet route table lacks internet access. If curl is missing or DNS fails, the result is inconclusive. If HTTPS succeeds, check the actual subnet association, proxy settings and existing routes before proceeding.

## 6. Optional paid test | Add outbound access

1. Open **VPC → NAT gateways → Create NAT gateway**. Name it lab-nat. Choose **Zonal** if prompted, select lab-public, select **Public** connectivity and allocate a new Elastic IP. Record its allocation ID and public address.
2. Wait for **Available**. Open lab-private-rt → Routes → Edit routes. Add 0.0.0.0/0 targeting **NAT Gateway → lab-nat**. Save. Keep the public table pointing to the internet gateway.
3. Repeat the request on lab-app.

```bash
curl -4fsS --connect-timeout 5 --max-time 8 https://checkip.amazonaws.com
```

**Pass:** The result equals the NAT gateway's Elastic IP. Check that lab-app still has no public IP. No inbound SSH rule changed. The NAT gateway permits replies to outbound connections and does not accept unsolicited internet connections to the app.

**Prove the cause:** Remove only the lab-private-rt default route. Run the same curl again. It should fail while SSH remains usable because the local route is still present. Proceed immediately to cleanup.

## 7. Troubleshoot by symptom

| Symptom | First checks |
|---|---|
| Jump host SSH times out | Current laptop public IP, /32 rule, public IP assignment, public table association and attached IGW |
| Permission denied (publickey) | Ubuntu username, selected key pair and local key path |
| Jump works but app SSH fails | App private address, jump-sg source on app-sg, jump outbound rules and host firewall |
| DNS fails | VPC DNS resolution, DHCP options and resolvectl status |
| DNS works but HTTPS fails after NAT | NAT state, Elastic IP, both subnet associations, both default routes and outbound TCP 443 |
| Connections work only one way | Custom network ACL return ports. Security groups track connections, ACLs are stateless |

## 8. Clean up by recorded ID

- [ ] Remove the private NAT route if still present. Delete lab-nat, wait for deletion and release its unused Elastic IP separately.
- [ ] Exit SSH. Terminate only lab-jump and lab-app. Check for remaining lab EBS volumes and network interfaces.
- [ ] Remove the public default route. Delete app-sg before jump-sg to clear the reference.
- [ ] Delete the two lab subnets, then the custom route tables. Detach and delete lab-igw, then delete vpc-lab.
- [ ] Remove the two local SSH config entries. Check Mumbai for leftover NAT gateways, Elastic IPs, volumes and instances. Billing data can lag.

## 9. Interview practice

1. **What is a VPC?** A logically isolated regional network in AWS.
2. **Can one subnet span zones?** No. Each subnet belongs to one Availability Zone.
3. **Why use two route tables?** To give the subnets different internet paths.
4. **What makes a subnet public?** A direct route to an internet gateway.
5. **Does a public subnet guarantee internet access?** No. Check addressing, routes and traffic controls.
6. **What does /0 mean?** It matches every IPv4 destination unless a more specific route wins.
7. **Why does SSH work before NAT?** The jump host reaches the app through the VPC local route.
8. **Why reference a security group?** It permits the specified traffic from interfaces associated with that group using private addresses.
9. **Why use ProxyJump?** The local SSH client authenticates to both hosts without storing a private key on the jump host.
10. **What does an internet gateway do here?** It connects the VPC to the internet and handles public IPv4 address mapping.
11. **Where does the zonal public NAT go?** In a public subnet with an internet gateway route.
12. **Which address does the external site see?** The public NAT gateway's Elastic IP.
13. **Can NAT replace a jump host?** No. It does not forward new inbound SSH sessions.
14. **Can DNS work without NAT?** Yes. The VPC resolver can answer queries independently of internet routing.
15. **Why does ip route show a default gateway?** The guest and VPC router have separate routing decisions.
16. **Can a NAT gateway have a security group?** No. Apply groups to workloads and consider subnet ACLs.
17. **Why test HTTPS instead of ping alone?** The destination might block ICMP even when the application works.
18. **What is the weakness of one zone?** A zone failure can interrupt both workloads and egress.
19. **How would you improve resilience?** Use multiple zones with appropriate independent egress paths, such as a zonal NAT per zone.
20. **How could S3 traffic bypass NAT?** Associate an S3 gateway endpoint with the relevant route tables and configure permissions.

## AWS references

- [Internet gateway routes and addresses](https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Internet_Gateway.html)
- [Create and delete NAT gateways](https://docs.aws.amazon.com/vpc/latest/userguide/nat-gateway-working-with.html)
- [VPC pricing](https://aws.amazon.com/vpc/pricing/)
