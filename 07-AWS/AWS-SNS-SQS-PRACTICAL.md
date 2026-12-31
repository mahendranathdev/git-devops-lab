# 4 · SNS fan-out and SQS queues

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Send one synthetic order to two independent queues, then prove receiving a message does not delete it. SNS distributes a publication. SQS buffers work for consumers.

```mermaid
flowchart TD
 P[Publisher] --> S[SNS Standard topic]
 S --> Q[SQS billing]
 S --> A[SQS audit]
 Q --> B[Billing worker]
 A --> W[Audit worker]
```

## First predict the result

With one queue and two workers, they compete for messages. With two queues subscribed to the topic, each queue gets its own copy. Consumers should tolerate duplicates. If a worker crashes after writing a result but before deleting the message, use order_id to avoid processing the same purchase twice.

## Console practical · requests, delivery and optional KMS charges possible

1. In Mumbai create two **Standard** SQS queues lab-billing and lab-audit. Use SQS managed encryption, a 30-second visibility timeout and one-day retention. Do not connect real applications.
2. Create SNS Standard topic lab-orders. In each SQS queue choose Subscribe to Amazon SNS topic and select lab-orders. Check SNS → Subscriptions for both confirmed queue endpoints. Verify each queue policy permits sns.amazonaws.com to perform sqs:SendMessage on this queue only when aws:SourceArn matches this topic. Avoid wildcard senders.
3. Leave raw delivery off. Publish once to the topic as identical message for all protocols. Use `{"order_id":"demo-001","amount":50}`. Do not enter a customer's details.
4. In each queue select Send and receive messages → Poll for messages. Inspect the SNS envelope and find the original JSON under Message. Record order_id. Polling counts as receiving. Stop polling and do not delete the billing message yet.
5. On billing, poll again immediately with a short wait, then again after visibility expires. Normally the message is hidden first, then appears with the same business ID. Delivery timing can vary. Delete the newly received copy using the current receipt. Verify audit still has its own message after its visibility window. Receive and delete that copy too.

## Optional CLI check instead of console polling

Use [the CLI guide](AWS-CLI-PRACTICAL.md) with sandbox credentials. Publish a fresh synthetic ID first. Read only your disposable queue. This receive changes visibility. Avoid running both consumers at once.

```bash
read -rp 'Disposable queue URL: ' QUEUE
aws sqs receive-message --region ap-south-1 --queue-url "$QUEUE" \
  --max-number-of-messages 1 --wait-time-seconds 10 \
  --visibility-timeout 30 --message-system-attribute-names ApproximateReceiveCount \
  --query 'Messages[].{Body:Body,Count:Attributes.ApproximateReceiveCount}'
```

**Failure exercise:** Create a third Standard queue lab-billing-dlq with longer retention. Edit lab-billing → Dead-letter queue, select it and set maxReceiveCount to 3. Publish demo-002. Receive billing repeatedly without deleting, waiting beyond visibility between attempts. Allow another receive cycle after the threshold. Verify the failed item arrives in the DLQ. A successful audit copy is independent.

**Diagnose:** Empty queue? Verify subscription, Region, filter policies, queue policy and hidden in-flight messages. For unexpected duplicates check processing time against visibility and the consumer's delete result.

**Cleanup:** Remove subscriptions, delete the topic, unlink the lab redrive policy and delete only the three test queues after checking their contents. Avoid purging shared queues.

## Interview practice

1. **What is fan-out?** One publication reaches multiple subscriptions.
2. **What is SQS?** Managed message buffering.
3. **What is SNS?** Managed publish and subscribe delivery.
4. **What is visibility timeout?** Time a received message is hidden.
5. **Does receive delete?** No, delete after processing.
6. **What authorizes deletion of a received copy?** The latest receipt handle plus IAM permissions.
7. **What is retention?** How long an unremoved message can remain.
8. **What is long polling?** Waiting for messages to reduce empty responses.
9. **What are in-flight messages?** Received but not yet deleted messages.
10. **What is a DLQ?** A queue for repeatedly failed items.
11. **What is redrive?** Routing failed messages or moving them back for retry.
12. **Why use an idempotency key?** To avoid duplicate business actions.
13. **Does Standard guarantee ordering?** No.
14. **What provides ordered processing?** FIFO with appropriate message groups.
15. **What does a filter policy do?** Selects matching publications.
16. **What is raw delivery?** Delivery without the usual SNS envelope.
17. **Why restrict SourceArn?** To allow the intended topic only.
18. **How do slow workers affect backlog?** Messages accumulate faster than processing.
19. **Which age metric helps?** ApproximateAgeOfOldestMessage.
20. **What proves independence?** Deleting billing leaves audit available.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/sns/latest/dg/subscribe-sqs-queue-to-sns-topic.html) · [AWS guide 2](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-visibility-timeout.html)

[Lab 3](AWS-LAMBDA-EVENTBRIDGE-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md) · [Lab 5](AWS-CLOUDTRAIL-CONFIG-PRACTICAL.md)
