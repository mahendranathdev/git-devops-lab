# 3 · Lambda and EventBridge Scheduler

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Run a Python handler locally, test it in Lambda and trigger it once with EventBridge Scheduler. A schedule determines when to invoke. The function implements the work.

```mermaid
flowchart TD
 S[One-time schedule] -->|Execution role invokes| L[Lambda]
 T[Manual test] --> L
 L -->|Function role writes| G[CloudWatch Logs]
```

## Local exercise

Save as lambda_function.py. No packages or credentials required. The function logs only a synthetic marker. A real worker should store completed job IDs durably before repeating side effects.

```python
import json

def lambda_handler(event, context):
    job = event.get("job")
    if job not in ("manual", "scheduled"):
        raise ValueError("unknown job")
    result = {"job": job, "status": "ok"}
    print(json.dumps(result))
    return result

if __name__ == "__main__":
    assert lambda_handler({"job": "manual"}, None)["status"] == "ok"
    assert lambda_handler({"job": "scheduled"}, None)["job"] == "scheduled"
    try:
        lambda_handler({}, None)
    except ValueError:
        print("invalid input rejected")
    else:
        raise AssertionError("expected rejection")
```

Run `python3 lambda_function.py`. Expect two success messages and invalid input rejected. Try predicting the result if the same event arrives twice.

## Optional AWS exercise

Requests, execution duration, schedules, log retention and retries can generate costs. Use one invocation date, no recurring cron and no VPC networking.

1. Lambda → Create function → Author from scratch. Name lab-job. Choose a supported Python 3 runtime, 128 MB, 5 second timeout and a dedicated basic execution role for logging only. Paste the file, verify handler lambda_function.lambda_handler and Deploy.
2. Test with a private event `{"job":"manual"}`. Confirm the returned job and status. In Monitor → CloudWatch logs locate the marker and request ID. The local main block does not run on import.
3. EventBridge → Scheduler → Schedules → Create schedule. Name lab-once. Pick one-time, Asia/Kolkata, at least ten minutes ahead. Turn flexible window off. Record both IST and UTC. Set automatic deletion after completion if offered.
4. Target Lambda Invoke, select lab-job and supply `{"job":"scheduled"}`. Use a separate scheduler role trusted by scheduler.amazonaws.com with lambda:InvokeFunction only for this function. Disable retries for this controlled test. Review date and save.
5. After the scheduled minute, allow for log delivery. In the lab log group search for scheduled. Compare the two markers and timestamps. Scheduler invoking Lambda successfully does not guarantee the handler succeeded. Inspect Lambda Errors as well.

**Diagnose:** No invocation suggests timezone, disabled schedule or scheduler role. Invocation with errors suggests input or handler. Invocation with no logs suggests function role permissions or wrong Region. Never log credentials to diagnose.

**Cleanup:** Remove the schedule first if present, then the function, dedicated log group and unused lab roles. Deleting the function alone may leave log storage.

## Interview practice

1. **What is Lambda?** Managed event-driven compute.
2. **What is a handler?** The callable invoked for each event.
3. **What is the event?** Input passed to the handler.
4. **What is context?** Runtime information about the invocation.
5. **What is a cold start?** Initialization of a new execution environment.
6. **What is concurrency?** Simultaneous executions.
7. **What limits execution duration?** The configured timeout.
8. **What is a schedule?** A time-based invocation definition.
9. **What is a rate schedule?** A repeating interval.
10. **What is cron for?** Calendar-based schedules.
11. **Why choose a timezone?** To map a local time to the intended instant.
12. **What is a flexible window?** An allowed delivery time range.
13. **What does the scheduler role do?** Invokes the target.
14. **What does the Lambda role do?** Authorizes runtime access to resources.
15. **What is idempotency?** Repeated processing has the same intended effect.
16. **Why avoid relying on memory?** Runtime environments can disappear.
17. **What is a retry?** Another delivery or processing attempt.
18. **Where are logs?** Typically in CloudWatch Logs.
19. **Why inspect errors?** Accepted invocation can still fail in execution.
20. **What proves scheduling?** The scheduled marker with the intended time.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/scheduler/latest/UserGuide/getting-started.html) · [AWS guide 2](https://docs.aws.amazon.com/lambda/latest/dg/with-eventbridge-scheduler.html)

[Lab 2](AWS-CLOUDFRONT-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md) · [Lab 4](AWS-SNS-SQS-PRACTICAL.md)
