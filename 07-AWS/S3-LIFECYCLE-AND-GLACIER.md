# S3 Lifecycle, storage classes and Glacier recovery

[Previous lab · Versioning and file recovery](S3-VERSIONING-AND-RECOVERY.md) | [AWS console practice](AWS-CONSOLE-PRACTICE.md) | [Interview practice](#20-interview-questions-and-answers)

**Goal** · Keep recent monitoring reports easy to open, reduce the storage cost of older reports and prove that an archived report can be recovered. Everything here uses the AWS Management Console. No EC2 instance or access key is needed.

**Time** · Allow 20–30 minutes for setup and cost comparison. A real archive restore takes additional time. The checkpoints below are expected results for you to verify.

> **Choose your practice mode.** To avoid creating resources or starting billable operations, inspect an existing sandbox and stop before uploading, saving rules or initiating restores. For hands-on practice, use only disposable data. Storage, requests, transitions, retrieval and transfer can incur charges. Deleting an archive early can still incur a minimum-duration charge.

## 1. Choose a class by recovery time

Imagine that a monitoring team opens daily reports often for a month, occasionally until day 90, then only for audits. After day 90, the team can wait overnight. A live dashboard with a five-second timeout needs a different policy.

```mermaid
flowchart TD
  A["When must the file open?"] -->|Immediately| B{"How often?"}
  A -->|Hours are OK| C{"How long can recovery take?"}
  B -->|Often| D["Standard"]
  B -->|Unknown| E["Intelligent-Tiering"]
  B -->|Occasionally| F["Standard-IA"]
  B -->|Rarely| G["Glacier Instant Retrieval"]
  C -->|Same day| H["Glacier Flexible Retrieval"]
  C -->|Up to two days| I["Glacier Deep Archive"]
```

| Storage class | Good example | How to read | Minimum billed duration |
|---|---|---|---|
| Standard | Current application reports | Direct | None |
| Intelligent-Tiering | Reports with unpredictable demand | Direct in its three automatic online tiers. Optional archive tiers require restore | None |
| Standard-IA | Monthly reports needed immediately | Direct, retrieval fee | 30 days |
| One Zone-IA | Rebuildable secondary exports | Direct, retrieval fee. A single Availability Zone loss can destroy the copy | 30 days |
| Glacier Instant Retrieval | Rarely viewed records needed in milliseconds | Direct, retrieval fee | 90 days |
| Glacier Flexible Retrieval | Audit files that can wait hours | Restore first | 90 days |
| Glacier Deep Archive | Long retention with a slow recovery target | Restore first | 180 days |

IA means infrequent access. A minimum duration is a billing condition. It does not prevent deletion. The clock for the destination class starts when the object enters it. Express One Zone is a specialized low-latency option for directory buckets, outside this general purpose bucket lab.

## 2. Prepare an isolated test

1. Sign in with an authorized lab identity. Open [Amazon S3](https://console.aws.amazon.com/s3/) and choose **General purpose buckets**. Confirm the AWS account and bucket Region.
2. Choose a private, disposable bucket with no overlapping rules. If needed, choose **Create bucket**, select **General purpose**, choose your Region such as **Asia Pacific (Mumbai)**, supply a unique name, keep ACLs disabled, Block Public Access on and default encryption enabled. Choose **Create bucket**.
3. Open **Management → Lifecycle rules**. Inspect every enabled rule, including bucket-wide rules. If this is a shared bucket or an older production configuration, use a separate sandbox. A new rule does not cancel earlier rules.
4. Open **Properties → Bucket Versioning** and record its state. The basic transition works with or without versioning. Keep your previous recovery exercise untouched.
5. Under **Objects → Create folder**, enter `lifecycle-lab` and create the folder. Open it. Choose **Upload → Add files** and select a harmless local file around 1 MiB, such as `report-demo.pdf`. Leave **Properties → Storage class** at **Standard**. Choose **Upload** and check the success message.
6. Open the object. Confirm the full key is `lifecycle-lab/report-demo.pdf` and record the last modified date and storage class. A prefix is simply the beginning of the key. The trailing slash prevents matching `lifecycle-lab-backup/report-demo.pdf`.

**Why a larger file?** New lifecycle configurations skip transitions for objects smaller than 128 KB by default. A tiny text file from a versioning lab can therefore give misleading results. Explicit size filters can override this default. Review legacy configurations created before September 2024 carefully because editing them can change the default behavior.

## 3. Configure two transitions without deletion

1. Return to the bucket. Choose **Management → Lifecycle rules → Create lifecycle rule**.
2. Enter `reports-ia30-glacier90` as the rule name.
3. Select **Limit the scope to specific prefixes or tags**. Enter exactly `lifecycle-lab/` in **Prefix**. Leave tags and size filters empty. Avoid a leading slash or wildcard.
4. Under **Lifecycle rule actions**, select only **Transition current versions of objects between storage classes**. Leave expiration, previous versions and cleanup unchecked.
5. In **Storage class transitions**, pick **Standard-IA** and enter **30** in **Days after object creation**.
6. Choose **Add transition**, pick **Glacier Flexible Retrieval** and enter **90**. Review any cost or small-object acknowledgement before accepting it.
7. Review the timeline. It should contain two transitions, with no expiration. For review-only practice, cancel here. In a dedicated lab choose **Create rule**.
8. Open the rule from **Management**. Check the status, prefix, both days and the absence of delete actions. Return to **Objects**. A fresh report should still say **Standard**. Saving the rule proves configuration only.
9. For a short lab, select the rule and choose **Disable** from the rule controls after recording your results. Verify **Disabled**. If you want to observe the real transitions, keep the rule enabled and schedule checks after the due dates.

| Age from upload | Expected class if enabled and eligible | Why |
|---|---|---|
| 0–29 days | Standard | Frequent reads |
| From day 30 | Standard-IA | Still online for the next 60 days |
| From day 90 | Glacier Flexible Retrieval | Retrieval can wait |
| Day 180 onward | Still Flexible Retrieval | No further action was configured |

Both numbers count from creation of the current version. Day 90 means 60 days after day 30. S3 rounds eligibility to a UTC midnight boundary and processes actions asynchronously. Existing matching objects can already be old enough when you enable a rule. Do not test timing by shortening the IA transition to one day.

## 4. Practice Glacier recovery today

This optional exercise uploads directly to the archive class, so it demonstrates retrieval independently of the 90-day rule. It does not prove the scheduled transition ran.

1. In the bucket root, create and open **restore-lab**. Keep it outside `lifecycle-lab/`.
2. Choose **Upload → Add files**. Select a small, disposable report you can recognize. Under **Properties → Storage class**, choose **Glacier Flexible Retrieval**. Review the 90-day minimum charge. Stop before **Upload** if you only want to inspect the form.
3. For the live exercise choose **Upload**. Verify the class in **Objects**. Select the file's checkbox and choose **Actions → Initiate restore**.
4. Set **Number of days that the restored copy is available** to **1**. Choose **Bulk retrieval** for an inexpensive, nonurgent exercise. Choose **Initiate restore** once. Avoid buying provisioned capacity for this lab.
5. Open the object's **Properties** and inspect the restore status. Record the request time. You can close the browser while S3 works. Return later and refresh until the restoration is complete. Check the availability end date.
6. Choose **Download** during the availability window. Open the report and compare its contents with the original. Record elapsed time and whether the report is usable.
7. If you need an ongoing online copy, upload the verified download under `recovered-lab/` with **Standard** selected. Check the new key and download it independently. The original remains archived. For production, preserve required metadata, tags and encryption and obtain approval before creating another copy.

```mermaid
flowchart TD
  A["Archived report"] --> B["Request restore"]
  B --> C["Restore in progress"]
  C --> D["Temporary readable copy"]
  D --> E["Download and verify"]
  D --> F["Restore window ends"]
  F --> G["Original archive remains"]
  E --> H{"Need ongoing access?"}
  H -->|Yes| I["Upload verified Standard copy"]
  H -->|No| J["Let temporary copy expire"]
```

| Archive class | Expedited | Standard retrieval | Bulk retrieval |
|---|---|---|---|
| Flexible Retrieval | Typically 1–5 minutes for eligible smaller objects, capacity dependent | Typically 3–5 hours | Typically 5–12 hours |
| Deep Archive | Unavailable | Typically within 12 hours | Typically within 48 hours |

These are typical individual restore times, not guarantees. **Standard retrieval** is a speed choice. **S3 Standard** is a storage class. Bulk retrieval from Flexible Retrieval is free, but temporary Standard storage, the original archive and applicable transfer costs still matter. A lifecycle expiration can remove an object before the requested restore window ends.

## 5. Compare costs in the browser

**Scenario** · Keep 1,000 reports of 1 MiB each for 360 days. Compare keeping them online against archiving after day 90. Assume one upload batch, no overwrites and no early deletion. Use 30-day months for this estimate.

1. Open the [AWS Pricing Calculator](https://calculator.aws/). Create an estimate, add **Amazon S3** and select the bucket Region. Use the same Region for both options.
2. For baseline A, enter approximately 0.977 GiB of Standard storage (1,000 ÷ 1,024). Record the monthly storage estimate and multiply by 12. Include the initial 1,000 uploads once.
3. For option B, estimate the same volume for one month of Standard, two months of Standard-IA and nine months of Flexible Retrieval. Add 1,000 transitions into IA and 1,000 into Flexible Retrieval. Check [regional pricing](https://aws.amazon.com/s3/pricing/) for any line item the calculator omits.
4. Compare two recovery patterns. First assume no restores. Then assume 100 reports restored once each using Standard retrieval for one day. Add 100 restore requests, 100 MiB retrieved, one day of temporary storage, downloads and applicable transfer fees. Include any IA reads separately.
5. Subtract option B from A. A positive result is estimated savings. If the difference is tiny, retaining simpler online access may be worth more than the savings. Reject any option that misses the recovery deadline.
6. In **Billing and Cost Management → Cost Explorer**, if already available, choose a recent date range, filter **Service** to Amazon Simple Storage Service and group by **Usage type**. Compare storage, requests, retrieval and transfer. Billing data can lag and the service total can include other buckets. Avoid treating it as an exact per-prefix bill.

| Cost driver | Practical check |
|---|---|
| Object count | Two transitions for 1,000 files mean 2,000 billable transition requests. A single bundled file needs two but may force a much larger restore. |
| Small objects | Standard-IA, One Zone-IA and Glacier Instant Retrieval have a 128 KB minimum billable size per object. This is separate from the default lifecycle filter. |
| Archive overhead | Flexible Retrieval and Deep Archive add 40 KB per object, 8 KB at Standard rates and 32 KB at archive rates. For 1,000 reports that is 40,000 KB of extra metadata. |
| Early deletion | A file entering Flexible Retrieval on day 90 and deleted on day 100 has used only 10 of 90 minimum days. Budget for the remaining 80. |
| Unpredictable reads | Compare Intelligent-Tiering monitoring fees against retrieval costs. Files under 128 KB stay in its Frequent Access tier without monitoring fees. |
| Hidden storage | Check old versions and unfinished multipart uploads. They can incur storage costs even if the normal object list looks empty. |

## 6. Review deletion rules without enabling them

Open **Management → Create lifecycle rule** and inspect these options one at a time with the test prefix. **Cancel** after inspection. A retention period must come from a business requirement.

- **Expire current versions** permanently removes an unversioned object. With versioning enabled, normal expiration of a current data version adds a delete marker and leaves the data as a noncurrent version.
- **Permanently delete noncurrent versions** removes historical data. If you replace a January 1 report on January 20, its noncurrent age starts on January 20. A newer-version retention count adds a second condition that must also be met.
- **Delete expired object delete markers** removes eligible leftover markers when no underlying versions remain. It does not recover a deleted file.
- **Delete incomplete multipart uploads** removes unfinished upload parts after the selected age from initiation. Consider seven days only if legitimate uploads finish sooner. Completed objects are unaffected.

**Production check** · Inspect matching keys and versions with **Show versions** or S3 Inventory. Check existing rules, retention obligations, Object Lock, replication and restore deadlines. Test a narrow prefix first. Disabling a rule cannot recover a permanently expired version or move a transitioned file back to Standard.

## 7. Troubleshoot and clean up

| Symptom | First checks and action |
|---|---|
| Rule saved but nothing moved | Check Enabled, exact case and slash, object age, size, version status and UTC timing. Allow for asynchronous processing. |
| Some old reports never transition | Look for noncurrent versions, pending replication or overlapping rules. A current-only rule skips previous versions. |
| Access denied when saving | Ask the lab administrator to check bucket permissions including `s3:GetLifecycleConfiguration` and `s3:PutLifecycleConfiguration`. Keep public access blocked. |
| Download fails with InvalidObjectState | Verify the class and restore status. Initiate a restore for the correct archived version or wait for the existing request. |
| Restore denied or download denied | Check `s3:RestoreObject`, read access for the selected version and applicable KMS decrypt permissions. Check explicit denies. |
| Restore complete but class unchanged | Expected for Flexible Retrieval and Deep Archive. Download while the temporary copy is available. |
| Bill rises after archiving | Compare transition count, small-object overhead, historical versions, retrieval frequency and early deletion charges. |

**Cleanup** · Go to **Management → Lifecycle rules**, select only `reports-ia30-glacier90`, disable it and remove it if finished. Under **Objects**, inspect only the three test prefixes. Remove disposable files when finished, taking account of minimum charges. In versioned buckets turn on **Show versions** and confirm each test key and version ID before permanently removing unwanted lab versions or markers. Never empty a shared bucket. Verify the original recovery exercise remains intact.

**Record your evidence** · Note the Region, rule status, matching key, expected transition dates, restore tier, actual elapsed time, file comparison and estimated savings. Mark unperformed steps as pending. Redact account information from screenshots.

## 20 interview questions and answers

1. **What is S3 Lifecycle?** A bucket configuration that automates transitions and expiration for matching objects. I use it to manage data by age and retention needs.
2. **How would you protect unrelated files?** Scope the rule to a precise prefix or tags, inspect matching keys and review overlapping rules before saving.
3. **Do rules affect existing files?** Yes. A matching 120-day-old report may already qualify for the day-90 action when the rule is enabled.
4. **Does a day-90 transition after day 30 happen on day 120?** No. Both current-version ages count from creation. The gap is 60 days.
5. **Can I move a new report to Standard-IA on day one with Lifecycle?** No. Lifecycle requires at least 30 days before moving a current object into Standard-IA or One Zone-IA.
6. **Why did my 5 KB test file stay in Standard?** New rules normally skip transitions below 128 KB. I check the size filter and test a larger file before changing the rule.
7. **When is Standard cheaper than Standard-IA?** Frequent reads, short retention or many small files can outweigh IA storage savings through retrieval fees and billing minimums.
8. **When would you choose One Zone-IA?** For a replaceable copy that can survive losing one Availability Zone through reconstruction from another source.
9. **What if access patterns are unpredictable?** I compare Intelligent-Tiering against fixed transitions. I enable optional asynchronous archive tiers only if recovery targets permit them.
10. **Which Glacier class serves an immediate download?** Glacier Instant Retrieval supports direct millisecond access. Flexible Retrieval and Deep Archive require a restore first.
11. **Can I promise five-minute recovery from Flexible Retrieval?** No. Expedited retrieval has size and capacity constraints. For a hard deadline I keep an immediately accessible copy.
12. **Which class suits records kept for years and rarely audited?** Deep Archive is a candidate if the team can accept the restore delay and 180-day minimum. I also verify retention controls.
13. **How do you recover a Flexible Retrieval object?** Select the object, initiate a restore, choose speed and availability days, wait for completion and validate a download.
14. **What happens after the restore window closes?** The temporary copy expires. The archive remains unless separately deleted or expired. Another read then requires another restore.
15. **How do you keep a restored file online?** While it is readable, create and verify a Standard copy outside the archive rule’s scope. Check metadata and encryption.
16. **Does expiration always reclaim storage in a versioned bucket?** No. With versioning enabled a delete marker can hide the key while earlier data remains billable.
17. **How does noncurrent expiration differ from current expiration?** Its clock starts when a version is superseded. Eligible old versions are permanently removed, so I check recovery requirements first.
18. **How do you reduce costs from failed uploads?** Configure a scoped abort rule with a period longer than legitimate multipart jobs. It clears incomplete parts.
19. **How do you roll back a bad transition rule?** Disable the rule, inventory affected keys and recover needed copies. Class changes already made require separate remediation.
20. **How do you prove a lifecycle policy was successful?** Verify actual class changes on eligible objects, test restoration against the recovery target and compare total costs against the baseline.

## AWS references

- [Console rule setup](https://docs.aws.amazon.com/AmazonS3/latest/userguide/how-to-set-lifecycle-configuration-intro.html) and [transition constraints](https://docs.aws.amazon.com/AmazonS3/latest/userguide/lifecycle-transition-general-considerations.html)
- [Storage class comparison](https://docs.aws.amazon.com/AmazonS3/latest/userguide/storage-class-intro.html) and [regional prices](https://aws.amazon.com/s3/pricing/)
- [Restore an archived object](https://docs.aws.amazon.com/AmazonS3/latest/userguide/restoring-objects.html) and [retrieval times](https://docs.aws.amazon.com/AmazonS3/latest/userguide/restoring-objects-retrieval-options.html)
