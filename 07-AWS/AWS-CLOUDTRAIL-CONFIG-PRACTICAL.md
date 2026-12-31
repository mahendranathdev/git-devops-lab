# 5 · CloudTrail and AWS Config

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Answer two different incident questions. CloudTrail shows recorded API activity and identity. AWS Config shows recorded resource state over time and optional rule evaluations.

```mermaid
flowchart TD
 A[Recorded resource change] --> T[CloudTrail API event]
 A --> C[Config configuration item]
 T --> I[Compare resource ID and UTC time]
 C --> I
```

## Read-only investigation

1. Select Mumbai. CloudTrail → Event history. Choose a recent window within 90 days. Filter by one event name, for example CreateSecurityGroup from a prior lab. Event history covers management events in that Region. Do not create a paid trail for this exercise.
2. Open an event. Privately record eventTime, eventName, awsRegion, userIdentity type, session issuer, resource reference and any errorCode. A role session alone may not identify the human. Inspect the originating identity session if permitted.
3. Compare the console with this optional read-only AWS CLI v2 query after [sandbox login](AWS-CLI-PRACTICAL.md). Keep identifiers private.

```bash
aws cloudtrail lookup-events --region ap-south-1 \
  --lookup-attributes AttributeKey=EventName,AttributeValue=CreateSecurityGroup \
  --max-items 5 --query 'Events[].{When:EventTime,Action:EventName,Id:EventId}' \
  --output table
```

4. Open AWS Config → Resources. If recording is already enabled for security groups, find the same group and open its resource timeline. Compare a recorded ingress change with the corresponding AuthorizeSecurityGroupIngress event using group ID and UTC time. A capture timestamp may lag the request.
5. If Config is disabled, **leave it disabled** for this read-only lab. Recording, rule evaluations, delivery storage and long-term trails may incur costs. Use the fixture below instead. Missing historical configuration cannot be recreated just by enabling a recorder now.

## Offline incident exercise

| UTC | Source | Synthetic evidence |
|---|---|---|
| 09:00 | Config | Lab group allows port 443 only |
| 09:04 | CloudTrail | Session deploy-7 successfully authorizes SSH from a test /32 |
| 09:07 | Config | Same group now includes the /32 on port 22 |
| 09:10 | CloudTrail | Another session fails to revoke the rule with AccessDenied |

**Write your finding:** Which operation explains the change? Did the rollback work? What evidence is missing?

**Answer:** The successful 09:04 request matches the 09:07 state. The failed revoke does not remove the rule. Verify the current group and associated interfaces, identify the session owner and change ticket, then request an authorized rollback if appropriate. A rule alone does not establish end-to-end reachability.

**Pass:** Produce a redacted timeline with evidence, inference and uncertainty separated. No changes are required. If no events appear, check Region, time, event category and filters. S3 object reads are data events and are outside ordinary Event history. No cleanup is needed for read-only views.

## Interview practice

1. **What does CloudTrail capture?** API activity and related identity data.
2. **What does Config capture?** Supported resource configuration over time.
3. **What is Event history retention?** 90 days for regional management events.
4. **What is a trail?** A configured stream of selected events to storage.
5. **What is a management event?** An administrative control-plane operation.
6. **What is a data event?** A resource-level operation such as S3 GetObject.
7. **Does an API event prove success?** Check response and error fields.
8. **What is an assumed role?** Temporary credentials for a role session.
9. **What links two evidence sources?** Resource ID, Region and timestamps.
10. **Why normalize time?** To avoid timezone errors.
11. **What is a configuration item?** A recorded resource state.
12. **What is a Config rule?** A compliance evaluation against criteria.
13. **Does noncompliance fix itself?** Only if appropriate remediation is configured.
14. **What if recording was off?** History may be unavailable.
15. **Why check current state?** Later changes can supersede the event.
16. **Does CloudTrail show shell commands by default?** No, use appropriate host or session audit logs.
17. **Can event timestamps differ?** Recording and delivery can lag.
18. **Why redact source IPs?** They can disclose sensitive network details.
19. **Where to investigate missing access?** IAM permissions and service scope.
20. **What is a defensible conclusion?** A claim backed by matching evidence with limits stated.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/view-cloudtrail-events.html) · [AWS guide 2](https://docs.aws.amazon.com/config/latest/developerguide/view-manage-resource-console.html) · [AWS guide 3](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/view-cloudtrail-events-cli.html)

[Lab 4](AWS-SNS-SQS-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md) · [Lab 6](AWS-SSM-SECRETS-PRACTICAL.md)
