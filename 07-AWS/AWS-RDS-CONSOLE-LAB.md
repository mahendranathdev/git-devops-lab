# Amazon RDS for PostgreSQL | Private access and verified recovery

**Goal:** Connect from Linux over verified TLS, insert a test row, take a snapshot, insert another row and prove that the restored database contains only the first row. Allow 45–90 minutes including provisioning. Never run these exercises against production.

**Cost boundary:** [Check Mumbai pricing](https://aws.amazon.com/rds/postgresql/pricing/) and account credits. Database compute, storage, snapshots, optional monitoring, client EC2 and networking can cost money. Restoring a snapshot creates a second billable database. Stopping an instance leaves storage charges and it can restart automatically. Set a cleanup reminder before creating anything.

## 1. Architecture

```mermaid
flowchart TD
  L[Linux client on lab EC2] -->|Resolve RDS hostname| D[VPC DNS]
  L -->|TLS on TCP 5432| P[Private PostgreSQL instance]
  P -->|Manual snapshot| S[Recovery point]
  S -->|Restore| R[New private instance]
  L -->|Verify new endpoint| R
```

RDS manages the host, storage infrastructure and backup mechanisms. You choose network access, engine version, users, SQL permissions, backup retention and the recovery procedure. A DB instance can contain multiple PostgreSQL databases. This exercise uses a dedicated schema in the postgres database.

## 2. No AWS charges | Local alternative

If Docker and Bash are available on your own laptop, use this optional exercise to learn the SQL and recovery logic. It uses a logical dump instead of an RDS storage snapshot. Skip it if you want only the AWS path. Docker may download the official image. No host port is published.

```bash
LAB="pg-practice-$$"
docker run --name "$LAB" --network none -d \
  -e POSTGRES_PASSWORD="$(openssl rand -hex 24)" postgres:16
docker exec "$LAB" pg_isready -U postgres
```

Wait until the last command says accepting connections. If creation failed, stop here. Keep this shell open. Use the following commands only with your newly created disposable container.

```bash
docker exec "$LAB" psql -U postgres -d postgres -v ON_ERROR_STOP=1 \
  -c "CREATE TABLE proof(id int PRIMARY KEY, note text);" \
  -c "INSERT INTO proof VALUES (1,'before');"
docker exec "$LAB" pg_dump -U postgres -d postgres -Fc -f /tmp/proof.dump
docker exec "$LAB" psql -U postgres -d postgres \
  -c "INSERT INTO proof VALUES (2,'after');"
docker exec "$LAB" createdb -U postgres recovered
docker exec "$LAB" pg_restore -U postgres -d recovered -e /tmp/proof.dump
for db in postgres recovered; do
  docker exec "$LAB" psql -U postgres -d "$db" \
    -c "SELECT current_database(), count(*) FROM proof;"
done
```

Expected counts are 2 and 1. Stop on any error and inspect the preceding command. When finished, remove only the disposable container and its anonymous volume.

```bash
docker rm -fv "$LAB"
```

## 3. AWS lab | Network preparation

1. Use a sandbox IAM role in Mumbai. Open the [VPC lab](AWS-VPC-CONSOLE-LAB.md). Its original public and private subnets are in one zone. Keep lab-private and add a second private subnet in a different available zone, for example 10.20.4.0/24 if unused. Associate both with the private route table. The local VPC route is enough for EC2-to-RDS traffic. Do not create a NAT gateway solely for database connectivity.
2. Enable VPC DNS resolution and DNS hostnames. Use an authorized Linux EC2 client in this VPC. An existing lab client with the tools already installed is enough. A new instance can incur charges.
3. Give the client a dedicated lab-client-sg. Create lab-db-sg with one inbound PostgreSQL TCP 5432 rule whose source is the **ID of lab-client-sg**. Allow client egress to the database on 5432. Do not expose PostgreSQL to the internet. Keep authorized administrative access to the client unchanged.
4. RDS → Subnet groups → Create DB subnet group. Name it lab-pg-subnets. Select the VPC and the two private subnets in distinct zones. This is required even for the standard Single-AZ lab configuration.

## 4. Create one disposable PostgreSQL instance

Open RDS → Databases → Create database → Standard create. Review the console estimate before submission.

| Setting | Lab choice |
|---|---|
| Engine | PostgreSQL, supported major version under standard support |
| Availability | Single DB instance, Single-AZ |
| Identifier / master user | lab-pg-source / labadmin |
| Credentials | Unique random password in a password manager. Never put it in Git or commands |
| Instance and storage | Small compatible burstable type, minimum suitable general purpose storage, encryption enabled |
| Network | Lab VPC, lab-pg-subnets, public access No, lab-db-sg only |
| Database | Connect to the default postgres database on 5432 |
| Backups | One day of automated backup retention for this lab, plus a manual snapshot |
| Extras | Review monitoring, storage autoscaling and optional paid features before accepting |

Wait for Available. Under Connectivity & security verify the VPC, public access, groups and port. Copy only the endpoint hostname. Use the endpoint instead of a hard-coded address because the IP may change.

## 5. Verify the TLS connection

From the lab Ubuntu client, install tools if necessary. The package repository and CA download require outbound access. If the client is isolated, stage the client tools and official AWS CA bundle through an approved path before starting.

```bash
sudo apt-get update
sudo apt-get install -y postgresql-client curl ca-certificates
curl -fsS https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem \
  -o "$HOME/rds-global-bundle.pem"
```

Stop if the download fails. In the same Bash session, set the following non-secret connection parameters. Enter the original RDS endpoint without a URL scheme or port. Type the password only at the psql prompt.

```bash
read -rp 'Source RDS hostname: ' SOURCE_DB
export PGUSER=labadmin PGDATABASE=postgres PGPORT=5432
export PGSSLMODE=verify-full PGSSLROOTCERT="$HOME/rds-global-bundle.pem"
export PGCONNECT_TIMEOUT=8
getent ahostsv4 "$SOURCE_DB"
psql -X -W -h "$SOURCE_DB" -v ON_ERROR_STOP=1
```

Use the RDS endpoint for certificate hostname verification. A custom CNAME can cause a mismatch. Inside psql run the following. Stop if the host is wrong or SSL is false. The master account is for this isolated setup exercise only. Use a restricted application role for real workloads.

```sql
SELECT current_database(), current_user, inet_server_addr();
SELECT ssl, version, cipher FROM pg_stat_ssl WHERE pid = pg_backend_pid();
```

## 6. Establish the recovery point

In the source psql session, use normal autocommit. If the schema already exists, stop and check that this is the correct disposable database.

```sql
CREATE SCHEMA lab_recovery;
CREATE TABLE lab_recovery.proof (
  id integer PRIMARY KEY,
  note text NOT NULL,
  created_at timestamptz DEFAULT now()
);
INSERT INTO lab_recovery.proof (id, note) VALUES (1, 'before snapshot');
SELECT * FROM lab_recovery.proof ORDER BY id;
```

1. Expect exactly one row. In RDS → Databases select lab-pg-source → Actions → Take snapshot. Name it lab-pg-before and record the UTC time.
2. Under Snapshots → Manual, wait until Available. Only then run the next SQL against the **source**, reconnecting if needed.

```sql
INSERT INTO lab_recovery.proof (id, note) VALUES (2, 'after snapshot');
SELECT id, note FROM lab_recovery.proof ORDER BY id;
```

Expect two rows. Exit psql with **\q**. Do not delete the source to simulate a failure.

## 7. Restore and compare | Additional charges begin

1. Select lab-pg-before → Actions → Restore snapshot. Create lab-pg-restore. Recheck Single-AZ, compatible class, same private subnet group, lab-db-sg, port 5432 and public access No. Verify encryption key access. Avoid default network settings that differ from the source.
2. Record the start time. Wait for Available and copy the **new endpoint**. Use the credentials valid at the snapshot time. In the same shell run:

```bash
read -rp 'Restored RDS hostname: ' RESTORED_DB
if [[ -n "$SOURCE_DB" && -n "$RESTORED_DB" && "$SOURCE_DB" != "$RESTORED_DB" ]]; then
  for host in "$SOURCE_DB" "$RESTORED_DB"; do
    printf 'Checking %s\n' "$host"
    psql -X -W -h "$host" -v ON_ERROR_STOP=1 \
      -c 'SELECT id, note FROM lab_recovery.proof ORDER BY id;' || break
  done
else
  echo 'Stop and verify both endpoint names.'
fi
```

| Endpoint | Expected rows | Interpretation |
|---|---|---|
| Source | 1 and 2 | Later writes survived on the original |
| Restore | 1 only | Snapshot preserved the earlier state |

**Pass:** Both queries succeed and the row sets match the table. Record elapsed time until the restored query succeeds. This measures a lab recovery duration. Production validation also needs application checks, performance tests and a cutover plan. Do not redirect live clients in this exercise.

## 8. Diagnose and clean up

| Symptom | Check first |
|---|---|
| No hostname resolution | Exact endpoint, VPC DNS, resolver configuration |
| Connection timeout | Available status, source group, client egress, local routes and ACLs |
| Password authentication failed | User, endpoint and password valid for that instance |
| Certificate verification failed | Official CA bundle, endpoint hostname and client clock. Keep verification enabled |
| Table missing | Correct database, schema, committed insert and snapshot time |
| Both show two rows | Compare endpoint names and selected snapshot ID |

Open CloudWatch → RDS metrics for each DB identifier. Compare CPUUtilization, DatabaseConnections, FreeStorageSpace and ReadLatency. A few tiny queries may not visibly change the graph.

- Verify the recorded resource IDs and confirm all data is disposable. Delete the restored lab instance first and the source second. If deletion protection is enabled, change it only for these verified lab instances.
- For disposable data only, skip additional final snapshots and retained backups if unnecessary. Keep any required backups. Check Manual snapshots and retained automated backups separately. Remove only unwanted lab copies.
- Remove unused lab subnet and security groups only after dependent resources are gone. Clean up dedicated client resources. Check billing later for residual charges.
- Record the test outcome without passwords, connection strings or private endpoints.

## Interview practice

1. What is RDS? Managed relational database infrastructure.
2. What is a DB subnet group? A selection of VPC subnets eligible for database placement.
3. Why two zones for this Single-AZ group? RDS requires placement options across zones in a standard Region.
4. Does that make the database Multi-AZ? No, the deployment setting determines redundancy.
5. Why private access? It restricts network reachability to intended private paths.
6. Does a security group grant SQL privileges? No. Database authorization is separate.
7. What does verify-full check? The certificate chain and server hostname.
8. Why use the endpoint? Its address can change during maintenance or failover.
9. What is a manual snapshot? A retained recovery point you create explicitly.
10. What is point-in-time recovery? Restoring to a supported time within retained backup history.
11. Does restore overwrite the source? It creates another instance.
12. What is RPO? The acceptable amount of data loss measured in time.
13. What is RTO? The target time to restore service.
14. Is a standby a backup? No. Incorrect writes can replicate.
15. Why use a read replica? To offload suitable reads while accounting for possible lag.
16. Does a traditional Multi-AZ DB instance standby serve reads? No. Multi-AZ DB clusters differ.
17. What does pg_dump capture? A logical export of a PostgreSQL database.
18. Why monitor free storage? Exhaustion can disrupt writes and availability.
19. What proves recovery? Successful checks against the independent restored endpoint.
20. What costs can survive instance deletion? Manual snapshots, retained backups and separate infrastructure.

[Network setup](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_VPC.WorkingWithRDSInstanceinaVPC.html) · [PostgreSQL TLS](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/PostgreSQL.Concepts.General.SSL.html) · [CA bundles](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/UsingWithRDS.SSL.html) · [Snapshot restore](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_RestoreFromSnapshot.html) · [Previous: Route 53](AWS-ROUTE53-CONSOLE-LAB.md)
