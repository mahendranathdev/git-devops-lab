# 2 · CloudFront with a private S3 origin

[Study index](AWS-PRACTICAL-TRACK.md) · Mumbai where regional · Use a disposable sandbox and a limited role. Never commit real IDs, tokens or private logs.

**Goal:** Serve one harmless text object through CloudFront while keeping the S3 bucket private. A private origin does not make viewer access private. Anyone with the viewer URL could read the sample.

```mermaid
flowchart TD
 C[HTTPS viewer] --> E[CloudFront edge]
 E -->|Hit| R[Cached response]
 E -->|Miss via signed OAC request| B[Private S3 bucket]
 B --> E
```

## Predict before deploying

A user asks for /proof.txt at 10:00:00. Assume a fresh 60-second TTL and the same cache key at one edge. A second request at 10:00:15 can hit cache. Updating S3 at 10:00:20 need not change a cached copy. A new filename avoids that delay.

## Optional live exercise

Review the selected CloudFront pricing plan, transfer, requests, S3 storage, logging, invalidations and optional security features before creation. Skip if the estimate or commitment is unsuitable.

1. In S3 create a unique disposable bucket in Mumbai. Keep Block Public Access enabled and object ownership bucket-owner enforced. Use SSE-S3. Upload proof.txt containing lab-v1 with Content-Type text/plain and Cache-Control max-age=60. Record the object's HTTPS URL.
2. CloudFront → Create distribution. Choose an individual distribution with the regular S3 bucket origin, not the static website endpoint. Use the default CloudFront hostname and certificate. Choose origin access control (OAC) with signed requests. Set viewers to redirect HTTP to HTTPS. Allow GET and HEAD and choose a caching policy such as CachingOptimized.
3. If the console offers to update the dedicated bucket policy, inspect it. Otherwise copy its generated policy into S3 → Permissions → Bucket policy. Allow cloudfront.amazonaws.com to read objects with s3:GetObject limited to this distribution's AWS:SourceArn and this lab bucket's object ARN. Preserve all existing protections. Never grant anonymous access.
4. Wait for deployment. Copy only the distribution hostname. From Bash:

```bash
read -rp 'S3 HTTPS object URL without signature: ' OBJ
read -rp 'CloudFront hostname: ' CDN
curl -sS -o /dev/null -w '%{http_code}\n' "$OBJ"
for attempt in 1 2 3; do
  curl -fsS -i "https://$CDN/proof.txt" | grep -Ei '^(HTTP/|x-cache:|age:|x-amz-cf-pop:|lab-v)'
  sleep 2
done
```

**Pass:** Anonymous direct S3 access is denied, typically 403. CloudFront returns 200 and lab-v1. A later hit or increasing Age supports caching. Different edge locations or cache keys can cause additional misses. If direct access is 200, stop and check the URL, public policy and permissions.
5. Upload proof-v2.txt with lab-v2. Fetch it using `curl -fsS "https://$CDN/proof-v2.txt"`. Compare with the original path. Versioned filenames support rollback by switching the link back. For an urgent correction preview an invalidation of /proof.txt only. Avoid submitting unnecessary invalidations.

**Troubleshoot:** A CloudFront 403 can mean a wrong key, missing OAC permission, a mismatched distribution ARN or cached error. Verify exact spelling and origin path. An origin 200 with an old viewer response points toward TTL or cache key. The CloudFront DNS name needs no Route 53 purchase.

**Cleanup:** Disable the disposable distribution, wait for deployment, then delete it. Remove unused OAC, bucket policy grant and test objects including versions before deleting the dedicated bucket. Check any linked plan, log bucket and WAF resources.

## Interview practice

1. **What is a CDN?** A network of edge locations serving content closer to viewers.
2. **What is an origin?** The authoritative backend for content.
3. **What is an edge hit?** A response served from cache.
4. **What is a miss?** The edge must fetch content upstream.
5. **What is a cache key?** The request attributes that select a cache entry.
6. **How can query strings reduce hits?** Extra key variants fragment the cache.
7. **What controls freshness?** TTL, cache policy and origin headers.
8. **Why use OAC?** It authenticates supported origin requests.
9. **Can OAC protect an S3 website endpoint?** No, use a regular S3 origin.
10. **Why constrain SourceArn?** To limit the grant to the intended distribution.
11. **Does OAC restrict viewers?** No, use viewer controls such as signed URLs.
12. **Why redirect HTTP?** To move viewers to HTTPS.
13. **Why use versioned paths?** A new key can bypass an old cached object.
14. **What is invalidation?** Eviction of selected cached paths.
15. **What does Age show?** Approximate response age in cache.
16. **Why compare edge IDs?** Different locations have different caches.
17. **What can cause a 403?** A missing permission or unavailable object.
18. **Does CloudFront replace DNS?** No, DNS directs viewers to it.
19. **Can the default hostname use HTTPS?** Yes, with the CloudFront certificate.
20. **What proves private origin delivery?** Anonymous S3 fails while CloudFront serves the correct body.

## Further reading

[AWS guide 1](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html)

[Lab 1](AWS-EFS-PRACTICAL.md) · [Index](AWS-PRACTICAL-TRACK.md) · [Lab 3](AWS-LAMBDA-EVENTBRIDGE-PRACTICAL.md)
