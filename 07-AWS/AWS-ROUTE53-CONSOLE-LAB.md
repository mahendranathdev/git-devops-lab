# Route 53 | From a Linux DNS query to a hosted zone

**Goal:** Distinguish a resolver cache from authoritative DNS, publish a test record and verify it without changing a live delegation. Allow 15 minutes for Linux and 20 minutes for the optional console lab.

## 1. Follow the query

```mermaid
flowchart TD
  L[Linux client] --> R[Recursive resolver]
  R -->|Cache hit| C[Cached answer]
  R -->|Cache miss| T[Root and TLD referrals]
  T -->|Identify delegated servers| A[Authoritative servers]
  R -->|Ask for record| A
  A -->|Answer with TTL| R
```

Think of your dnsmasq forwarder as the client-facing resolver. A Route 53 public hosted zone performs the authoritative role familiar from a BIND primary zone. The recursive resolver follows referrals itself or forwards to another resolver. A private hosted zone answers through the associated VPC resolver path. The registrar controls domain registration and parent delegation.

## 2. Linux exercise without AWS resources

Use your own Linux terminal. For a missing dig command, install dnsutils on Ubuntu or bind-utils on Rocky Linux using your normal package manager. The following exercise uses public example.com records and does not require an AWS account. It does not assume example.com is hosted on AWS.

```bash
dig example.com NS +short
dig example.com SOA +noall +answer
dig example.com A +noall +answer
sleep 5
dig example.com A +noall +answer
```

Read an answer from left to right: owner, remaining TTL in seconds, class, type and value. A lower TTL suggests a cached answer. A refreshed cache or different resolver can change the value. Record your own observations instead of expecting a fixed IP.

```bash
AUTH=$(dig example.com NS +short | head -n 1)
if [ -n "$AUTH" ]; then
  dig @"$AUTH" example.com A +norecurse +noall +comments +answer
  dig @"$AUTH" example.com SOA +norecurse +noall +comments +answer
fi
```

**Pass:** The direct response has the aa flag for an authoritative answer. The recursive response usually lacks it. If direct DNS is restricted on your network, use the permitted resolver and record the limitation. Do not change production resolver settings.

## 3. Choose the record

| Type | Example purpose | Common mistake |
|---|---|---|
| A / AAAA | IPv4 / IPv6 address | Pasting a URL into an A record |
| CNAME | Make www refer to another hostname | Using it at a zone apex |
| Route 53 alias A | Point the apex at an eligible ALB | Copying the ALB's temporary IPs |
| TXT | Publish a verification string | Publishing passwords or keys |
| MX | Name a mail exchanger with priority | Supplying an IP instead of a hostname |
| NS / SOA | Delegation and zone authority | Changing generated values casually |
| PTR | Map an address to a name | Adding a forward record and expecting reverse DNS |

## 4. Optional AWS console lab | Potential charges

[Route 53 pricing](https://aws.amazon.com/route53/pricing/) lists USD 0.50 per month for each of the first 25 standard hosted zones. AWS waives the standard zone fee when deleted within 12 hours of creation. Public queries can still cost money. Registration, health checks and advanced features have separate pricing. Skip this section for zero new AWS resources.

1. Use a sandbox IAM role. Pick an unused test subdomain under a domain you control. The examples use lab.example.com as a placeholder. If you lack a domain, complete the Linux exercise and the dry run below. No registrar changes are needed.
2. In Route 53 → Hosted zones → Create hosted zone, enter your unused test subdomain, choose Public hosted zone and create. Record its zone ID and assigned name servers. Keep the generated NS and SOA records intact.
3. Leave the parent zone untouched. Inside this new zone select Create record → Simple routing. Set name to web, type A, value 192.0.2.10 and TTL 60 seconds. This documentation IP is for DNS testing only. No website should respond.
4. Create a second record named www, type CNAME, pointing to the complete web hostname with a trailing dot. Use TTL 60. Wait until changes are INSYNC.
5. In Bash enter the real test zone and one assigned Route 53 name server, both without trailing dots.

```bash
read -rp 'Test zone: ' ZONE
read -rp 'Assigned authoritative server: ' NS
dig @"$NS" "web.$ZONE." A +norecurse +noall +comments +answer
dig @"$NS" "www.$ZONE." CNAME +norecurse +noall +comments +answer
dig "web.$ZONE." A +noall +comments +answer
```

**Expected:** The first answer contains 192.0.2.10 with aa. The second names web. The third uses normal delegation and might return NXDOMAIN or an existing parent wildcard. An undelegated test zone is not discoverable through the parent. Its records are still public to anyone querying the assigned servers directly.

6. Edit only the lab A record to 192.0.2.20. After INSYNC, repeat the direct query against each assigned server. Record the results. INSYNC concerns Route 53 servers. It cannot force cached recursive answers to expire.
7. **Cleanup:** Verify the lab zone ID. Delete www and web, leave the generated apex NS and SOA, then delete the disposable hosted zone. Confirm its removal. This exercise does not create a registered domain.

## 5. Dry run | Connect a name to an ALB

For a future deployment, choose A → Alias → Application Load Balancer, select Mumbai and the intended load balancer, then review without saving. For HTTPS, plan a matching certificate and listener. DNS alone cannot issue a certificate or make backend targets healthy. See the [ALB lab](AWS-ALB-CONSOLE-LAB.md).

| Requirement | Routing policy | Verification |
|---|---|---|
| One endpoint | Simple | Compare authoritative answer with expected destination |
| Canary rollout | Weighted | Sample many independent DNS answers, allowing for caches |
| Active and standby | Failover | Review health signals and expected secondary answer |
| Regional performance | Latency | Compare results from different client regions |

**Incident:** Users still see an old IP. Compare parent delegation, every assigned authoritative answer, then the affected resolver and remaining TTL. A wrong delegation needs correction at the parent. A stale positive cache needs time. A cached NXDOMAIN follows negative caching rules. Distinguish SERVFAIL from NXDOMAIN before changing records.

## Interview practice

1. What is Route 53? AWS DNS hosting with routing and related capabilities.
2. What is a hosted zone? A container for records under a DNS name.
3. What makes a zone private? Resolution through associated VPCs and configured resolver paths.
4. What is delegation? A parent identifies authoritative child servers through NS records.
5. What identifies an authoritative response? The aa flag.
6. What does TTL control? How long a response may be cached.
7. Does lowering TTL fix an already cached answer? The previous TTL can persist.
8. Why avoid apex CNAME? It conflicts with required apex records.
9. What is an alias? A Route 53 extension resolving supported targets.
10. Does dig show an ALIAS type? Typically it shows the resulting A or AAAA records.
11. Why avoid fixed ALB IPs? The underlying addresses can change.
12. What is NXDOMAIN? The requested name does not exist in that DNS view.
13. What is NODATA? The name exists without the requested type.
14. What is SERVFAIL? Resolution failed, for example due to DNSSEC or upstream issues.
15. Why test TCP 53? DNS can need TCP after truncated UDP responses.
16. Does weighted routing guarantee a request split? No, DNS caching affects distribution.
17. Can two zones with the same name give different answers? Yes, delegation or resolver context selects the zone.
18. Why check SOA? It helps identify authority and negative caching parameters.
19. Can DNS redirect to a URL path? Use HTTP routing for paths.
20. Why compare recursive and authoritative answers? To isolate caching from publication errors.

[AWS public zones](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/CreatingHostedZone.html) · [Alias versus CNAME](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resource-record-sets-choosing-alias-non-alias.html) · [Next: RDS PostgreSQL](AWS-RDS-CONSOLE-LAB.md)
