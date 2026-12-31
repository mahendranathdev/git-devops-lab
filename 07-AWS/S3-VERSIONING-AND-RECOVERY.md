# S3 versioning and file recovery

[Back to AWS console practice](AWS-CONSOLE-PRACTICE.md) · [Repository index](../README.md#aws) · [Interview questions](#interview-questions)

**AWS Management Console only · 30–40 minutes · No EC2 instance required**

A deployment overwrites a working configuration. Later, someone deletes the file. Practice both recoveries in a private lab bucket. Your goal is to restore the working contents **and keep the evidence of what went wrong**.

## 1. Choose the right recovery

| Symptom | What to inspect | Recovery |
|---|---|---|
| The file opens but contains bad settings | Contents of earlier versions | Download a verified good version and upload it under the same key |
| The file disappeared from Objects | Latest entry in the version list | If it is a delete marker, remove only that marker |
| A specific version was permanently deleted | Independent backup or surviving copy | S3 versioning cannot undelete that version |

An **object key** is the entire path within a bucket. For this exercise, use `config.txt` at the bucket root. The keys `Config.txt`, `config (1).txt` and `lab/config.txt` each have their own history.

## 2. Enable versioning safely

1. Open the [Amazon S3 console](https://console.aws.amazon.com/s3/) with an authorized lab identity. Select **General purpose buckets** and open your private practice bucket. Check the account, bucket and Region before making changes.
2. In **Permissions**, confirm **Block all public access** is enabled. Leave it enabled throughout. In **Objects**, leave the earlier IAM lab's `test.txt` untouched. If `config.txt` already exists, choose a fresh name and use it consistently throughout this exercise.
3. Open **Properties → Bucket Versioning → Edit**. Select **Enable → Save changes**. If already enabled, leave the setting alone.
4. Confirm **Enabled**. After enabling for the first time, wait **15 minutes** before uploading or deleting objects. Prepare the sample files while you wait.
5. Under **Management**, check for lifecycle rules affecting your practice key. Use a different sandbox if an existing rule might expire the versions you need.

**Before enabling:** Versioning applies to the whole bucket. Once enabled, it can be suspended, but the bucket cannot return to its original unversioned state. Objects uploaded before enablement may have a `null` version ID. Each stored version uses space for a full object. Storage and request charges can apply.

## 3. Prepare three versions in Notepad

Create three **local** folders named `v1`, `v2` and `v3`. Save one file called `config.txt` in each. Use **Save as type → All files** and verify the filename extension. The word Production below is sample text. No live system uses these files.

### V1 · Working baseline

```text
Application=DevOps-Web-App
Environment=Production
Version=1.0
Database=MySQL
Port=8080
Status=Working
```

### V2 · Last known good release

```text
Application=DevOps-Web-App
Environment=Production
Version=2.0
Database=PostgreSQL
Port=9090
Status=Working
```

### V3 · Simulated bad deployment

```text
Application=DevOps-Web-App
Environment=Production
Version=3.0
Database=INVALID
Port=99999
Status=Failed
```

S3 stores the bytes even when the application settings are invalid. A successful upload does not validate the configuration.

## 4. Upload three times and inspect the history

1. Open **Objects** at the root of the practice bucket. Choose **Upload → Add files** and select the file inside the local `v1` folder. Upload the file alone. Do not upload its parent folder.
2. Check the destination and choose **Upload**. Wait for success, then choose **Close**.
3. Open **config.txt → Versions** and privately record the version ID and timestamp. V1, V2 and V3 are our labels. AWS generates its own IDs.
4. Repeat with the file from `v2`, then `v3`. Keep the same destination and name. Record each ID after uploading.
5. Return to **Objects** and turn on **Show versions** (also called **List versions**). Filter by `config.txt`. Expect three data versions under one key. With version display off, download the current file and confirm it contains `Version=3.0`.

| Local source | Content | Expected status after three uploads |
|---|---|---|
| v1/config.txt | MySQL, 8080 | Older |
| v2/config.txt | PostgreSQL, 9090 | Last known good |
| v3/config.txt | INVALID, 99999 | Current and broken |

## 5. Recover from an overwrite

```mermaid
flowchart TD
  A["Inspect config.txt history"] --> B["V3 current, invalid port"]
  A --> C["V2 previous, verified good"]
  A --> D["V1 baseline"]
  C --> E["Download and inspect V2"]
  E --> F["Upload as config.txt"]
  F --> G["V4 current, V2 contents"]
  B --> H["V3 retained for investigation"]
```

1. Open **Objects → config.txt → Versions**. Select the V2 row using your recorded ID. Choose **Actions → Download**. Save it to a separate local recovery folder.
2. Open the downloaded file. Confirm `Version=2.0`, `Database=PostgreSQL`, `Port=9090` and `Status=Working`. If any value differs, check the version selection.
3. Ensure the recovered file is named exactly `config.txt`. In **Objects** at the original location, choose **Upload → Add files**, select that recovered file and choose **Upload → Close**.
4. With version display off, download the current file again into a fresh local folder. Verify the V2 contents. Open **Versions** and check that the new current version has a different ID from V2 and all four data versions remain.

**Success:** V4 contains application version 2.0. V3 still exists for investigation. In a real deployment, independently verify that the application reloaded the recovered settings and its health checks pass.

## 6. Simulate an accidental delete

> **Safety check:** Proceed only with the disposable practice key, versioning **Enabled**, four confirmed data versions and a verified local recovery copy. Never use Empty bucket or Delete bucket.

1. Go to the bucket's **Objects** list. Turn **Show versions OFF**. Select only the practice `config.txt`.
2. Choose **Delete**. Confirm that only the intended key is listed. For this ordinary deletion, enter `delete` as prompted and choose **Delete objects**. If AWS asks for `permanently delete` here, cancel and recheck the selection and versioning state.
3. Confirm that `config.txt` disappears from the ordinary listing. Turn **Show versions ON**. Find the latest entry for that exact key. Its type should be **Delete marker**. The four data versions should remain.

## 7. Recover a deleted file

```mermaid
flowchart TD
  A["Key missing from Objects"] --> B{"Latest entry is a delete marker?"}
  B -->|No| C["Check bucket, key and access"]
  B -->|Yes| D{"Previous data version present?"}
  D -->|No| E["Look for another backup"]
  D -->|Yes| F["Remove only the latest marker"]
  F --> G["Verify current download and version ID"]
```

1. With versions visible, select **only the latest delete marker** for `config.txt`. Check the type and key again. Do not select any data version.
2. Choose **Delete**. This time you are permanently removing one marker. Confirm only if the selected entry is the intended marker. Type `permanently delete` when prompted and choose **Delete objects**.
3. Turn **Show versions OFF**. Download the visible file and verify that it contains the working PostgreSQL settings. Turn the version display back on and confirm the current ID is V4. Removing the marker did not create V5.

**If the file stays hidden**, check for another current marker. Review the history before taking further action. If the required data version is absent, investigate retention rules or independent backups.

## Troubleshooting and cleanup

| What you see | What to check |
|---|---|
| Three filenames instead of three versions | Look for browser-added suffixes, different case, doubled extensions or uploaded parent folders. |
| Only one version | Check the bucket's versioning status, first-enable wait and exact key. Earlier overwritten data cannot be recreated by enabling versioning later. |
| AccessDenied when viewing history | Check `s3:ListBucketVersions` on the bucket. A browser session uses its signed-in identity. The EC2 role from the earlier lab is separate. |
| Current download works but V2 fails | Check `s3:GetObjectVersion` on the practice object and applicable KMS decrypt access for SSE-KMS. |
| Restore upload fails | Check `s3:PutObject`, bucket policy conditions and encryption requirements. Keep public access blocked. |
| Unable to remove a marker | Check `s3:DeleteObjectVersion` and explicit denies with the lab administrator. This permission can also remove real data versions. |
| Storage remains after ordinary deletion | Inspect noncurrent versions. A marker alone does not release the storage they use. |

For cleanup, keep the local copy and your evidence. Review only versions you created for this disposable key. Removing a specific data version is irreversible. Leave unrelated keys and the bucket intact. For a production bucket, agree on retention and recovery requirements before proposing lifecycle expiration. Suspending versioning leaves old versions in place.

## Interview questions

**1. What is S3 Versioning?** It keeps multiple versions of an object under one key so an earlier state can be retrieved after an overwrite or ordinary deletion.

**2. What is a version ID?** It distinguishes one stored version of a key from another. The application text inside the file can say 2.0 in two different S3 versions.

**3. What is a delete marker?** It is an entry that can become current after an ordinary delete. When current, it hides the key from ordinary listings and reads. Earlier data versions can still exist.

**4. Can versioning be disabled after enablement?** You can suspend it. The bucket cannot return to the original unversioned state. Suspension does not remove old versions.

**5. Why does storage usage increase?** Each retained data version is a full object, even if you changed only one line. Storage class, retention and requests affect cost.

**6. If a 1 GB file is uploaded five times, how much data is stored?** Approximately 5 GB of object data if all five versions are retained at that size.

**7. What is your first action after a bad deployment?** Confirm the affected key and current ID. Locate a known good version, verify its contents, restore under the same key and test the consumer.

**8. Can I recover a version permanently deleted by ID?** S3 Versioning cannot restore that deleted version. Check for an independent backup or surviving copy. Object Lock may prevent particular deletions when configured in advance.

**9. How would you control cost without losing the recovery window?** Define how long rollback must remain possible. Scope a lifecycle rule to an intended prefix, review noncurrent transitions and expiration, and test recovery before expanding it.

**10. Is versioning a complete backup strategy?** It covers common mistakes. Separate recovery copies, restricted deletion, retention controls and tested restores may also be needed.

**11. Why was the old test.txt version ID null?** A file that existed before versioning was enabled keeps its original null ID. Later writes while enabled receive new IDs.

**12. Why did deleting the marker recover V4 without creating V5?** Removing the marker revealed the prior data version. Uploading recovered contents instead would create a new version.

**13. Can an EC2 role read every version with GetObject alone?** Reading a specific version by ID requires GetObjectVersion. Reading the current object without a version ID uses GetObject.

**14. Why might a rollback create a second file instead?** The destination key changed. Compare the entire path and filename including case and spaces.

**15. How would you prove a restore succeeded?** Download the current key, compare its contents against the known good copy, record the current ID and check the consuming application.

**16. Does versioning prevent a broken configuration from being uploaded?** No. Validate syntax and application settings in CI before deployment, then verify service health.

**17. Why preserve the broken version?** It helps identify the change that caused the incident and reproduce it in a controlled environment.

**18. How would you investigate who deleted the file?** Look for S3 object-level CloudTrail data events captured for that bucket at the time. Default management event history alone does not provide these object events.

**19. How would you reduce accidental permanent deletion?** Separate routine upload permissions from version deletion privileges. Restrict recovery administration and assess retention protections.

**20. How would you explain this drill in an interview?** Describe which symptom you observed, which ID you recovered and how you checked the latest file. For an overwrite, explain the new version. For a delete marker, explain why the existing version becomes current again.

## Practical checklist

Copy this checklist into your private lab log. Mark a task complete only after you observe its expected result.

- [ ] Private lab bucket confirmed and original test.txt preserved
- [ ] Versioning enabled and first-enable wait completed
- [ ] V1 baseline uploaded
- [ ] V2 working update verified
- [ ] V3 broken settings confirmed
- [ ] Three unique data version IDs recorded
- [ ] V2 restored as V4 and current download verified
- [ ] Ordinary delete created a marker
- [ ] Only the marker removed and V4 visible again
- [ ] Storage reviewed and retention decision recorded

**Next practical:** Design a lifecycle rule for a disposable prefix. Review which noncurrent versions would expire before enabling any automatic deletion.

## AWS references

- [How versioning works and storage is charged](https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html)
- [Enable versioning in the console](https://docs.aws.amazon.com/AmazonS3/latest/userguide/manage-versioning-examples.html)
- [Restore an earlier version](https://docs.aws.amazon.com/AmazonS3/latest/userguide/RestoringPreviousVersions.html)
- [Ordinary versus permanent deletion](https://docs.aws.amazon.com/AmazonS3/latest/userguide/delete-objects.html)
- [Remove a delete marker](https://docs.aws.amazon.com/AmazonS3/latest/userguide/ManagingDelMarkers.html)
- [Reading an object by version ID](https://docs.aws.amazon.com/AmazonS3/latest/API/API_GetObject.html)
