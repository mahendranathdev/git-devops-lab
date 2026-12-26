# AWS DevOps practice log

[Open the handbook](AWS-HANDBOOK.md)

Copy this file into your private notes. Use one row per day. Record only sanitized results. Mark each task complete when you can repeat it without copying the answer. Score the 20 interview questions out of 40. Award one point for explaining the concept and another for an example or verification step.

| Day | Topic | Lab date | Score /40 | Next review |
|---|---|---|---|---|
| 1 | [IAM and STS](AWS-HANDBOOK.md#day-1) | | | |
| 2 | [VPC networking](AWS-HANDBOOK.md#day-2) | | | |
| 3 | [EC2 and Linux](AWS-HANDBOOK.md#day-3) | | | |
| 4 | [EBS, S3 and EFS](AWS-HANDBOOK.md#day-4) | | | |
| 5 | [Load balancing and Auto Scaling](AWS-HANDBOOK.md#day-5) | | | |
| 6 | [DNS, ACM and RDS](AWS-HANDBOOK.md#day-6) | | | |
| 7 | [Terraform foundations](AWS-HANDBOOK.md#day-7) | | | |
| 8 | [Terraform state](AWS-HANDBOOK.md#day-8) | | | |
| 9 | [Jenkins and CI](AWS-HANDBOOK.md#day-9) | | | |
| 10 | [CI/CD, ECR and ECS](AWS-HANDBOOK.md#day-10) | | | |
| 11 | [Kubernetes and EKS](AWS-HANDBOOK.md#day-11) | | | |
| 12 | [Monitoring and SRE](AWS-HANDBOOK.md#day-12) | | | |
| 13 | [Security and disaster recovery](AWS-HANDBOOK.md#day-13) | | | |
| 14 | [System design](AWS-HANDBOOK.md#day-14) | | | |

## Example entry for a simulated incident

A release returned 200 at the homepage and 503 at the issue endpoint. I checked the known issue record and saw the dependency error. After the simulator restored the earlier version, the record returned 200 with the expected ID. I would add a business transaction to the release gate. This evidence comes from a local Python simulation.

## Day 1 · IAM and STS

- [ ] Read one report without granting access to other records.
- [ ] Record the two caller identities in redacted form and explain the three denied requests.
- [ ] Practise answering aloud. STS succeeded but GetObject failed. Which decision succeeded and which failed?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-1) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 2 · VPC networking

- [ ] Draw six subnets and trace traffic through the correct route table.
- [ ] Capture the missing default route and the four successful checks after recovery.
- [ ] Practise answering aloud. Why did only zone B lose internet access?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-2) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 3 · EC2 and Linux

- [ ] Launch a mock instance, tag it, stop it, start it and request termination.
- [ ] Record the three state checks and separately verify a real Linux listener on your VM.
- [ ] Practise answering aloud. A server is running, but the API is down. What do you check first?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-3) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 4 · EBS, S3 and EFS

- [ ] Locate the filesystem hosting /var and verify an object round trip.
- [ ] Draw the disk-to-mount mapping and save the byte comparison result.
- [ ] Practise answering aloud. Your disk grew but /var did not. What could explain it?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-4) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 5 · Load balancing and Auto Scaling

- [ ] Calculate capacity after losing one zone and test the business endpoint.
- [ ] Record surviving capacity and explain the false green homepage check.
- [ ] Practise answering aloud. Why can scaling increase latency?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-5) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 6 · DNS, ACM and RDS

- [ ] Separate DNS, certificate, HTTP and database failures.
- [ ] Write down the DNS TTL, certificate expiry and safe pool size for twelve replicas.
- [ ] Practise answering aloud. The hostname resolves but the browser reports a certificate error. Why?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-6) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 7 · Terraform foundations

- [ ] Calculate six subnet CIDRs and reject a duplicate input.
- [ ] Keep the valid output and the validation message for the invalid plan.
- [ ] Practise answering aloud. How do you prove this exercise creates no cloud resources?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-7) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 8 · Terraform state

- [ ] Compare recorded outputs with a proposed change.
- [ ] Record the old index, proposed index and unchanged output before applying anything further.
- [ ] Practise answering aloud. A plan wants to destroy a database. What do you do?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-8) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 9 · Jenkins and CI

- [ ] Make a failed test block publication.
- [ ] Save the commit identifier, failed stage and successful rerun.
- [ ] Practise answering aloud. Why does the same test fail only in Jenkins?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-9) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 10 · CI/CD, ECR and ECS

- [ ] Identify the image that is running and plan a rollback.
- [ ] Explain the relationship between the build revision, image digest and task revision.
- [ ] Practise answering aloud. The image pulls but report reads fail. Which role do you inspect?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-10) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 11 · Kubernetes and EKS

- [ ] Trace a Service to ready Pods.
- [ ] Save the namespace, matching labels and ready endpoint count before cleanup.
- [ ] Practise answering aloud. A Pod says Running but gets no traffic. Why?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-11) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 12 · Monitoring and SRE

- [ ] Identify a failing business request and calculate an error budget.
- [ ] Record the failing route and remaining budget after 40 of 100 allowed failures.
- [ ] Practise answering aloud. Which alert would have caught this before a customer called?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-12) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 13 · Security and disaster recovery

- [ ] Measure data loss and service recovery separately.
- [ ] Record the 18-minute loss, 35-minute recovery and byte comparison.
- [ ] Practise answering aloud. Which target failed if the RPO is 15 minutes and RTO is one hour?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-13) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |

## Day 14 · System design

- [ ] Design an API that survives a zone failure at peak traffic.
- [ ] Draw the request and release paths, calculate capacity and describe rollback.
- [ ] Practise answering aloud. Why would you choose eight tasks when six can handle the load?
- [ ] Review all [20 interview questions](AWS-HANDBOOK.md#interview-14) and note which ones to repeat.

| Field | My notes |
|---|---|
| Environment and command | |
| Expected and actual results | |
| Failure, evidence and cause | |
| Recovery check and cleanup | |
| Questions to repeat | |
| One sentence I can say in an interview | |
