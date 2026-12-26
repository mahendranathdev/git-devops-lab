# Day 6 · Route 53, ACM and RDS

[Previous day](DAY-05-LOAD-BALANCING.md) · [Course index](AWS-14-DAY-WORKBOOK.md) · [Next day](DAY-07-TERRAFORM.md) · [Interview practice](#20-interview-questions)

## Architecture and operating principles

```mermaid
flowchart TD
C[Client] -->|Resolve| D[Route 53]
C -->|TLS| L[ALB and ACM]
L --> A[Application]
A --> W[RDS writer]
W -. replication .-> R[Standby]
```

Route 53 hosts DNS records. An alias can point a domain to an ALB or CloudFront. ACM manages certificates for supported integrations. CloudFront caches eligible content near clients. The cache key determines which requests share a response. Keep personalized responses out of a shared cache unless securely partitioned.

Use a relational database for joins, constraints and transactions such as issue ownership. Aurora provides MySQL-compatible or PostgreSQL-compatible clusters. DynamoDB models known access patterns with partition and optional sort keys. A badly distributed partition key can concentrate traffic.

## Guided lab

Run from the repository root in a dedicated lab. Stop if prerequisites fail. Use a read-only sandbox profile only for sections explicitly marked as live AWS. Local exercises do not prove cloud availability.

### 1. Resolve an example domain

```bash
dig +short example.com A
dig example.com A +noall +answer
```

Compare the record type, address and remaining TTL. A missing dig command means your lab needs DNS utilities.

### 2. Inspect TLS without sending credentials

```bash
openssl s_client -connect example.com:443 -servername example.com </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates
curl -IsS --max-time 10 https://example.com/
```

Read the certificate dates and HTTP status. Certificate display alone does not validate trust. Curl normally performs verification.

### 3. Budget database connections

```bash
python3 - <<'PY'
for replicas in (4,12):
    print(replicas, "replicas demand", replicas*20, "connections, available budget", 200-20)
PY
```

With a 200-connection limit and 20 reserved, 240 exceeds the budget by 60. Twelve replicas can use at most 15 each under these assumptions.

## Production troubleshooting

**New domain gives the wrong certificate** · Inspect SNI, certificate names, listener attachment and destination DNS. ACM validation alone does not attach the certificate.

**Database connections are refused** · Separate DNS and TCP reachability from login failure. Review max connections, pool wait and active queries before restarting a database.

## Applied scenario

DNS resolves the service name. TLS verifies the hostname and protects the connection. The application connects to its database endpoint separately. Use private database subnets and restrict access to application identities and network paths.

- [ ] **Practical task** • Try `dig +short example.com A` and `curl -IsS --max-time 10 https://example.com/`. Draw an alias to an ALB and a PostgreSQL endpoint behind the app. Calculate the effect of scaling 4 replicas to 12 at 20 database connections each.



**Incident practice** • After failover, the application keeps using an old database IP. Check resolver caching, pool lifetime, endpoint use and reconnection behavior. Restore a healthy pool and confirm a synthetic read and write in a sandbox.

## 20 interview questions

1. **Alias versus CNAME?** Route 53 aliases can target supported AWS resources at a zone apex. A CNAME cannot occupy the apex.

2. **What does TTL control?** How long a recursive resolver can normally cache an answer.

3. **Why can DNS work while HTTPS fails?** Check hostname coverage, certificate chain, expiry and listener configuration.

4. **Where should an ALB certificate be?** In the Region of the ALB. CloudFront viewer certificates in ACM use us-east-1.

5. **Why keep ACM DNS validation records?** They support continued domain validation for eligible managed renewal.

6. **How many connections in this exercise?** Potential demand rises from 80 to 240. Compare against the DB limit and reserve administrative capacity.

7. **Multi-AZ or read replica?** Traditional Multi-AZ DB instance standby supports failover. A read replica serves reads. Multi-AZ DB clusters also have readable instances.

8. **Why might reads appear stale?** Replica lag or application caching. Read from the writer when consistency requires it.

9. **What does point-in-time restore produce?** A separate restored database resource. Validate it before changing the application endpoint.

10. **Why is database TCP success insufficient?** Credentials, TLS policy, database privileges and query health are separate checks.

11. **Public versus private hosted zone?** Public records use public DNS delegation. Private records resolve in associated VPC contexts.

12. **What is weighted routing?** It distributes DNS answers by configured weights. Caching means request ratios can differ.

13. **What does NXDOMAIN mean?** The queried name does not exist according to the responding DNS view. Check the zone and negative cache.

14. **What is SNI?** The client indicates a hostname during TLS negotiation so the server can select a certificate.

15. **Why keep RDS private?** Only the application and controlled administration paths need database connectivity.

16. **Why use a connection pool?** Reuse connections while bounding simultaneous demand on the database.

17. **Why does a new password break only some replicas?** Cached credentials or existing sessions differ. Verify refresh behavior and pool recycling.

18. **How do you investigate a slow query?** Correlate execution plans, waits, locks, indexes and data volume.

19. **When choose DynamoDB?** For predictable key-driven access patterns where partition design suits the workload.

20. **How do you verify failover?** Measure reconnection, data correctness and recovery time from the application's perspective.
