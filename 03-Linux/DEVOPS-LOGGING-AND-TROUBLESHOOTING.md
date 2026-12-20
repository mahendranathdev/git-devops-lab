# DevOps logging and troubleshooting

**Incident** • A deployment finishes at 10:00. A minute later, clients receive HTTP 502 responses. Did the proxy fail, did the application fail to start, or is the proxy pointing to the wrong port? Start with timing and evidence.

### 1. Find the right log source

```mermaid
flowchart TD
 A["Service output"] --> B["systemd journal"]
 B --> C["journalctl"]
 B -->|Configured| D["rsyslog"]
 D --> E["Text files"]
 D --> F["Remote collector"]
 E --> G["logrotate"]
```

A service can write to the journal, a file or a separate logging system. The diagram shows one common configuration. Routing depends on the host. Use the service name, deployment version, timestamps and request ID to connect the events.

### 2. Query a systemd service with journalctl

```bash
date -Is
unit=issue-api.service
systemctl status "$unit" --no-pager -l
sudo journalctl -u "$unit" -b -n 50 --no-pager
sudo journalctl -u "$unit" --since "30 minutes ago" -o short-iso --no-pager
sudo journalctl -u "$unit" -p warning --since "30 minutes ago" --no-pager
sudo journalctl -k -b -p err --no-pager
```

**Substitute a real unit.** The example assumes a lab deployment. Running Uvicorn in a terminal does not install a service. On Rocky Linux you can practice with sshd.service. On Linux Mint check for ssh.service. Read the unfiltered time window first. A Python traceback may arrive at an informational priority.

**Read the flags** • -u selects a unit, -b selects a boot, -n limits recent records and -k selects kernel messages. A single priority such as warning includes more severe levels. Use -f to follow live events and Ctrl+C to stop viewing.

### 3. Check retention before assuming nothing happened

```bash
journalctl --list-boots
journalctl --disk-usage
sudo journalctl -b -1 -u "$unit" --no-pager -n 30
```

The previous boot is available only if retained and readable. Persistent journal data normally lives under /var/log/journal. Volatile data under /run/log/journal disappears after reboot. Journal retention is managed separately from text file rotation.

## Route messages with rsyslog

### How rules work

**Input** receives a message from a local socket, the journal or a configured network source. **Filter** decides whether a rule matches. **Action** writes a file or sends the message to another destination. A message may match several rules.

| Item | Example | What it means |
|---|---|---|
| Facility | authpriv | Category often used for sensitive authentication messages |
| Severity | err | Error level, numeric priority 3. Lower numbers are more severe. |
| Selector | authpriv.* | All priorities for this facility |
| Threshold | *.warning | Warnings and more severe events from all facilities |
| Exact severity | *.=warning | Only warning messages |
| Destination | /var/log/secure | A common Rocky Linux authentication log when configured |

### Read the configuration before changing anything

```bash
systemctl is-active rsyslog
sudo journalctl -u rsyslog -b -n 40 --no-pager
sudo grep -nE 'authpriv|omfile|omfwd|imjournal|imuxsock|include' \
    /etc/rsyslog.conf /etc/rsyslog.d/*.conf
sudo rsyslogd -N1
```

The last command validates configuration without starting another normal daemon. A successful parse cannot prove delivery, permissions or network reachability. Some hosts have no matching drop-in files or use only journald. Linux Mint commonly uses /var/log/auth.log when traditional syslog routing is installed.

### Optional lab VM exercise

```bash
logger -p user.notice -t devops-lab "test event release=lab-01"
journalctl -t devops-lab --since "5 minutes ago" --no-pager
```

The logger command **creates one event**. Use a practice VM because forwarding rules may send it to a collector. Look up the configured user.notice destination and check for the same tag. If the journal sees the event but the file does not, inspect input modules, filter order, permissions, free space and rsyslog errors.

**DevOps check** • When investigating duplicates, follow one event from source to destination. Check whether two inputs read the same event or two rules forward it. Keep credentials and real customer details out of sample logs.

## Manage text logs with logrotate

**Problem** • An application log grows every day. Rotation archives old records while the application continues logging. You need a policy, a schedule and a way for the writer to reopen the new file.

### Inspect the current policy

```bash
df -h /var/log
df -i /var/log
systemctl list-timers --all | grep -i logrotate
sudo journalctl -u logrotate.service -n 30 --no-pager
sudo logrotate --debug /etc/logrotate.conf
```

Debug mode previews decisions without rotating files or updating the state file. A timer might be absent on a host that uses cron. Check the actual schedule. A daily check cannot enforce a size limit minute by minute.

### Example policy for a lab application

The following is a configuration example, not a shell command. It assumes an existing directory, an issueapi account and group, and an application that can reopen its file after rotation. Do not apply it to a real service without checking those assumptions.

```text
/var/log/issue-api/app.log {
    daily
    rotate 7
    maxsize 50M
    missingok
    notifempty
    compress
    delaycompress
    create 0640 issueapi issueapi
}
```

**When and how much** • daily sets the normal interval. maxsize allows earlier rotation when a scheduled check sees an oversized log. rotate 7 retains seven rotated files. The retained time span varies with rotation frequency.

**File handling** • missingok tolerates an absent file. notifempty skips empty files. compress saves space. delaycompress leaves the newest archive uncompressed until the next cycle. create sets the new file's mode, owner and group.

### Why disk usage may stay high

A writer can keep an old file descriptor open after a rename or deletion. Check the service's documented reopen procedure. If installed, sudo lsof +L1 helps find deleted files still held open. It does not list every renamed archive. Avoid forced rotations or truncation during diagnosis. The copytruncate option can lose writes during the copy and truncate interval.

## Practice awk and sed on a failed release

**Local exercise** • Use Bash in one terminal. The sample is fictional. These commands keep the dataset in a shell variable and leave real logs untouched. Each line uses time, component, release, event and detail in that order.

```bash
events=$(cat <<'LOG'
09:59:50 proxy v1 response 200
10:00:00 deploy v2 started -
10:00:02 api v2 bind_failed port_in_use
10:00:04 proxy v2 response 502
10:00:05 proxy v2 response 502
10:00:06 proxy v2 response 200
LOG
)
printf '%s\n' "$events" | sed -n '2,5p'
printf '%s\n' "$events" | sed -n '/bind_failed/p'
printf '%s\n' "$events" | sed 's/port_in_use/address_busy/'
```

**sed reads a stream.** The first command prints lines two through five. The second selects the bind error. The third changes the displayed wording only. The original variable is unchanged. Avoid in-place editing on incident evidence.

### Count responses by release and HTTP status

```bash
printf '%s\n' "$events" | awk '$2=="proxy" && $4=="response" {print $3,$5}' |
    sort | uniq -c | sort -nr
printf '%s\n' "$events" | awk '
  $2=="proxy" && $3=="v2" && $4=="response" {
    total++
    if ($5 ~ /^5[0-9][0-9]$/) errors++
  }
  END {
    if (total) printf "v2 errors: %d/%d (%.1f%%)\n", errors, total, 100*errors/total
    else print "No matching requests"
  }'
```

**Expected result** • Two v2 responses have status 502, one v2 response has status 200 and one v1 response has status 200. The v2 error rate is 2/3, or 66.7%. The denominator excludes deployment messages and v1 requests.

**Why this works** • awk uses $0 for the entire record and $1 for its first field. NF is the field count and NR is the record number. sort groups identical values before uniq -c counts adjacent matches. Use a JSON parser such as jq for structured JSON logs.

## Diagnose the release and verify recovery

### Build the timeline before acting

The first application error appeared at 10:00:02, two seconds before the first 502. A port conflict is plausible. The later 200 could come from an older replica. One successful request does not establish recovery.

```bash
sudo ss -lntp 'sport = :8000'
curl -sS --max-time 5 -o /dev/null -w '%{http_code}\n' \
    http://127.0.0.1:8000/api/v1/issues
```

Run on a lab host serving the example API. Check the listener PID and release against the expected service. Compare the direct result with the proxy route and its upstream error log. Curl prints the HTTP status here. A connection failure can produce 000 and a nonzero exit code.

### Follow the workload across environments

```bash
docker logs --since 15m --timestamps issue-api
kubectl config current-context
kubectl -n lab get pods
kubectl -n lab logs POD_NAME -c api --since=15m --timestamps
kubectl -n lab logs POD_NAME -c api --previous --tail=80
```

Use only the commands for your environment. Check the Kubernetes context, then replace the namespace, pod and container names. The previous instance may no longer exist. Docker log availability depends on the logging driver. File-only application output may need a separate collection path.

### A second awk exercise for Rocky Linux

```bash
sudo awk '/sshd/ && /Failed password/ {
  for (i=1; i<NF; i++) if ($i=="from") {print $(i+1); break}
}' /var/log/secure | sort | uniq -c | sort -nr | head
```

Use an authorized host with this log format. Finding the word from handles common differences in username fields. Confirm the format first. Counts describe matching log lines in the current file. Rotated files and other authentication methods are outside this count.

**Recovery check** • Follow the deployment runbook for any rollback. Verify the intended version, repeated successful requests, stable error rate and normal latency over a representative period. Record the cause, evidence and a prevention step such as a pre-deployment port check.

## Interview practice • Logging fundamentals

1. **How do journald and journalctl differ?** The daemon collects journal entries. The command reads and filters them.
2. **How do you view messages for one service?** Run journalctl -u UNIT -b -n 50 and replace UNIT with the actual service name.
3. **How do you follow new entries?** Use journalctl -fu UNIT. Ctrl+C stops the viewer without stopping the service.
4. **How do you inspect the previous boot?** Check journalctl --list-boots and then use journalctl -b -1 if that boot is available.
5. **Why might old logs be missing?** Check boot history, storage mode, retention, permissions and the time range.
6. **What does -p err include?** Errors and more severe priorities, including critical, alert and emergency.
7. **What does rsyslog do?** It accepts events, filters or transforms them and routes them to configured destinations.
8. **How do you validate rsyslog rules?** Use rsyslogd -N1. Verify actual event delivery separately in a controlled lab.
9. **What is a facility?** A category such as authpriv or mail that routing rules can match independently of severity.
10. **Why might one message appear twice?** Two inputs may collect the event, or overlapping actions may deliver it to the same destination twice.

### Explain it aloud

“In a failed deployment I first check the release time and affected service. I collect the full time window, then narrow by unit, request ID and severity. I compare application messages with the proxy and check the active listener.”

## Interview practice • Incident response

11. **What does logrotate manage?** Rotation, compression, retention and related actions for configured files.
12. **How do you preview a rotation?** Use logrotate --debug with the intended configuration and inspect its decisions.
13. **What is a risk of copytruncate?** Writes made during the gap between copying and truncating can be lost.
14. **Why is df still high after a log was deleted?** A process may hold it open. Check unlinked files and use the service's supported reopen procedure.
15. **When do you use awk instead of sed?** Use awk to calculate rates or group fields. Use sed to select lines or substitute text in a stream.
16. **Why sort before uniq -c?** uniq counts consecutive matching lines. Sorting puts equal keys together.
17. **What is a common 502 cause?** A proxy may receive no valid response from an upstream. Check routing, connectivity and application startup.
18. **Where do you find a restarted container's logs?** Use kubectl logs --previous for the selected pod and container if that instance is retained.
19. **How do you use AI for log analysis?** Share only permitted, sanitized examples. Request a timeline and competing explanations. Verify each claim against raw evidence in the approved environment.
20. **What proves a deployment recovered?** The intended release serves repeated requests with acceptable latency and error rates, and its dependencies remain healthy.

### Reference manuals

- [journalctl options](https://man7.org/linux/man-pages/man1/journalctl.1.html)
- [Journal storage settings](https://man7.org/linux/man-pages/man5/journald.conf.5.html)
- [rsyslog filters](https://docs.rsyslog.com/doc/configuration/filters.html)
- [logrotate manual](https://github.com/logrotate/logrotate/blob/main/logrotate.8.in)
- [GNU awk guide](https://www.gnu.org/software/gawk/manual/)
- [GNU sed guide](https://www.gnu.org/software/sed/manual/)
