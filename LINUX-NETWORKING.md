# Topic 7 | Linux networking for DevOps

[Previous lesson · systemd and service management](LINUX-SYSTEMD-AND-SERVICE-MANAGEMENT.md) · Rocky Linux 9 · 75 minutes

**The monitoring dashboard works on the server but times out from a laptop.** Apache is active and the server responds to ping. What have you proved? Only that the manager considers Apache active and that ICMP echo worked from the test location. You still need to check the name, route, socket, policy and application response.

[Addresses](#addresses-and-subnets) · [Routing](#routing-and-neighbours) · [DNS](#dns) · [Sockets](#ports-and-sockets) · [Local lab](#local-lab) · [Incidents](#incident-practice) · [Interview questions](#interview-practice)

> These exercises use observation and a temporary loopback server. No interface restart, address change, DNS edit or firewall change is required. Sample networks are illustrative. Use your own lab for tests. Never restart NetworkManager or bring down your SSH interface just to inspect it.

## Follow one request

Suppose a user opens an HTTPS dashboard. Here is a simplified new connection over TCP. DNS answers may be cached and clients may reuse connections. HTTP/3 uses QUIC over UDP instead.

```mermaid
sequenceDiagram
    participant C as Client
    participant R as DNS resolver
    participant W as Web server
    participant A as Application
    C->>R: Request A and AAAA records
    R-->>C: Return available addresses
    C->>W: TCP SYN
    W-->>C: SYN and ACK
    C->>W: ACK
    C->>W: TLS ClientHello with server name
    W-->>C: TLS handshake and certificate
    C->>W: Encrypted HTTP request after validation
    W->>A: Request dashboard data
    A-->>W: Application result
    W-->>C: HTTP response over TLS
```

| Layer | What happens | Evidence |
| --- | --- | --- |
| Physical and link | An interface transmits frames on the local link. Ethernet uses MAC addresses. | `ip -br link`, `ip -s link` |
| Network | Linux selects a source IP, output interface and next hop. | `ip route get`, `ip neigh` |
| Transport | TCP creates a reliable ordered byte stream. UDP carries separate datagrams without built-in delivery guarantees. | `ss -lntp`, `ss -lunp` |
| Application | DNS supplies addresses, TLS authenticates and encrypts, HTTP carries the request and response. | `getent`, `dig`, `curl`, application logs |

### How to read failures

If a client never resolves the name, it may never contact the web server. An HTTP 404 means an HTTP component answered. A certificate mismatch means the connection reached a TLS endpoint but identity verification failed. Each result narrows the next question.

## Addresses and subnets

An interface is a network endpoint such as `ens192` on a VM, `enp1s0` on a physical host or `lo` for loopback. A Linux interface can have several addresses. A MAC address identifies a link-layer interface on the local segment. An IP address allows routing across networks.

| Address or prefix | Meaning |
| --- | --- |
| `127.0.0.1` and `::1` | IPv4 and IPv6 loopback in the current network namespace |
| `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16` | Private IPv4 ranges. The middle range ends at 172.31.255.255. |
| `169.254.0.0/16` | IPv4 link-local. On a DHCP-managed host, check lease acquisition if this is unexpected. |
| `fe80::/10` | IPv6 link-local. The interface matters when specifying a neighbour. |
| `0.0.0.0/0` and `::/0` | IPv4 and IPv6 default routes |

### Worked example: 192.168.10.70/26

IPv4 has 32 bits. A /26 prefix leaves six host bits, giving 2⁶ = 64 addresses. The mask is 255.255.255.192. The last-octet blocks begin at 0, 64, 128 and 192. The address 70 falls in the second block.

| Item | Answer |
| --- | --- |
| Network | 192.168.10.64 |
| Usual host range | 192.168.10.65 through 192.168.10.126 |
| Broadcast | 192.168.10.127 |
| Conventional usable addresses | 62 |
| Example gateway | 192.168.10.65 if configured on the router |

The gateway is a configuration choice. The usual subtract-two rule has exceptions such as /31 point-to-point links and /32 host routes. IPv6 uses multicast instead of broadcast.

### Lab 1. Verify the calculation offline

```bash
python3 - <<'PY'
from ipaddress import ip_interface, ip_address
host = ip_interface('192.168.10.70/26')
net = host.network
print(net, net.netmask, net.broadcast_address, net.num_addresses)
for peer in ('192.168.10.100', '192.168.10.130'):
    print(peer, ip_address(peer) in net)
PY
```

Predict the result before running. The first peer is inside the subnet. The second is outside, even though the first three octets match.

## Routing and neighbours

```mermaid
flowchart TD
    A["Host 192.168.10.70/26"] --> B{"Selected route"}
    B -->|Directly connected| C["Resolve the peer MAC"]
    C --> D["Peer 192.168.10.100"]
    B -->|Via gateway| E["Resolve gateway MAC"]
    E --> F["Router 192.168.10.65"]
    F --> G["Remote network"]
    B -->|No usable route| H["Local routing error"]
```

Linux evaluates routing policy and typically chooses the longest matching prefix within the selected table. A /26 route is more specific than /0. A lower metric can win between comparable routes. On Ethernet, IPv4 ARP resolves the next hop's MAC. IPv6 uses Neighbor Discovery. For a remote destination, the first Ethernet frame goes to the router while the IP packet still names the remote destination, assuming no address translation.

### Lab 2. Read your VM's actual configuration

```bash
ip -br link
ip -br addr
ip -s link
ip -4 route
ip -6 route
ip rule show
ip route get 192.0.2.10
ip neigh show
nmcli device status
nmcli connection show --active
nmcli device show
```

The documentation address in `ip route get` asks the kernel for a route decision without sending a test packet. A machine without a matching route may report an unreachable destination.

```text
default via 192.168.10.65 dev ens192 metric 100
192.168.10.64/26 dev ens192 proto kernel scope link src 192.168.10.70
```

- `via` identifies a next hop. `dev` identifies the interface. `src` is the preferred source address in this example.
- `UP` is administrative state. `LOWER_UP` indicates the driver reports a working lower layer. Neither guarantees end-to-end reachability.
- Check whether RX or TX errors increase between readings. Historical counters alone cannot date the fault.
- `REACHABLE` indicates recent confirmation. `STALE` is a usable cached entry pending reconfirmation. Repeated `FAILED` for an expected next hop warrants checking the local link, VLAN and neighbour.
- NetworkManager's **device** is the interface. A **connection profile** stores settings. The profile name need not match the interface name.

DHCP can supply an address, prefix, gateway, DNS servers and lease duration. For initial IPv4 assignment, remember Discover, Offer, Request and Acknowledge. With static addressing, confirm all these settings manually. A working address alone does not prove the gateway or DNS settings are correct.

## DNS

A resolver looks up records for a name. A recursive resolver may answer from cache, forward the query, or follow referrals. An authoritative server publishes data for a zone. BIND can serve different roles depending on configuration. dnsmasq is commonly used for local records, caching and forwarding.

```mermaid
flowchart TD
    A["Application using system resolver"] --> B["Name service lookup order"]
    B -->|Local match| C["Hosts file result"]
    B -->|DNS lookup| D["Configured resolver"]
    D -->|Cache hit| E["Cached answer"]
    D -->|Cache miss| F["Forwarder or recursive lookup"]
    F --> G["Authoritative data"]
    G --> D
    C --> H["Application selects address"]
    E --> H
    D -->|Fresh answer| H
```

| Record | Meaning | Example use |
| --- | --- | --- |
| A / AAAA | IPv4 / IPv6 address | A website may have both |
| CNAME | Alias for another DNS name | Dashboard alias |
| PTR | Reverse lookup from an address | Host identification |
| NS / SOA | Authoritative servers and zone metadata | Check delegation and zone serial |
| MX / TXT | Mail exchanger and text records | Mail routing and domain verification |

A TTL tells caches how long they may reuse an answer. A low remaining TTL on a cached answer is normal. A negative answer can also be cached.

### Lab 3. Compare application lookup and DNS

Use the configured resolver on a lab machine with permitted DNS access. `dig` comes from the Rocky Linux `bind-utils` package. The final two commands generate small DNS queries for a public example name.

```bash
grep '^hosts:' /etc/nsswitch.conf
cat /etc/resolv.conf
nmcli device show | grep -E 'IP[46]\.DNS'
getent ahosts example.com
dig example.com A +time=2 +tries=1
dig example.com A +tcp +time=2 +tries=1
```

`getent` follows the system's configured name-service sources. `dig` sends a DNS query. Some browsers and applications use their own resolvers. For a direct comparison, read the SERVER field and use the same approved resolver for each test. A local stub address may appear in resolv.conf.

| Result | Interpretation | Next check |
| --- | --- | --- |
| NOERROR with answer | A record was returned | Is it the right address for this client network? |
| NOERROR with empty answer | Often the requested type is absent | Check A and AAAA separately and examine authority data |
| NXDOMAIN | The queried name does not exist in that DNS view | Check spelling, zone and split DNS |
| SERVFAIL | The server could not complete resolution | Inspect upstream reachability, validation and resolver logs |
| REFUSED | The server declined the query | Check the permitted client ranges and recursion policy |
| Timeout | No useful reply arrived before the deadline | Compare protocols, paths, server load and logs |

Ordinary DNS uses both UDP and TCP port 53. A truncated UDP reply may cause a TCP retry. A single successful small UDP query does not prove that larger responses work. Avoid editing a NetworkManager-generated resolv.conf as a first diagnostic step.

## Ports and sockets

A port is a transport-layer number. A socket is a communication endpoint managed by the kernel. A TCP connection is identified by the protocol, source IP and port, and destination IP and port within the network context. Many clients can share a server's destination port because the other values differ.

| Service | Common transport and port |
| --- | --- |
| SSH | TCP 22 |
| Traditional DNS | UDP and TCP 53 |
| DHCPv4 | UDP 67 server, 68 client |
| HTTP / HTTPS | TCP 80 / 443, HTTP/3 commonly UDP 443 |
| NTP | UDP 123 |
| SNMP queries / traps | Commonly UDP 161 / 162 |
| Syslog | Commonly UDP 514, TLS often TCP 6514 |
| MySQL / PostgreSQL | TCP 3306 / 5432 |

Ports are conventions. Confirm the real listener. The following commands inspect the local host.

```bash
ss -s
sudo ss -lntp
sudo ss -lunp
sudo ss -lntp 'sport = :443'
sudo ss -lntup 'sport = :53'
ss -tan state established
```

`-l` selects listeners or bound UDP sockets, `-n` keeps values numeric, `-t` selects TCP, `-u` selects UDP and `-p` requests process information. Read **Local Address:Port**. The peer column of a listening socket does not tell you the bind address.

| Local address | What it means |
| --- | --- |
| `127.0.0.1:8080` | IPv4 loopback only in this namespace |
| `192.168.10.70:8080` | Bound to this particular IPv4 address |
| `0.0.0.0:8080` | Wildcard IPv4 listener. Routing and firewall rules still matter. |
| `[::]:8080` | IPv6 wildcard. IPv4 support depends on the socket's IPv6-only setting. |

### TCP states worth recognizing

| State | Interpretation |
| --- | --- |
| LISTEN | Waiting for new connections |
| SYN-SENT | Client sent an initial SYN and is waiting |
| SYN-RECV | Server received a SYN and is waiting for the final handshake ACK |
| ESTAB | Connection established. The application can still be unhealthy. |
| CLOSE-WAIT | Peer closed its sending side. The local application has yet to close. |
| TIME-WAIT | Normally follows an active close. It protects against delayed segments. |

Track trends before calling a state abnormal. A growing CLOSE-WAIT population tied to one application merits checking whether it closes sockets correctly.

## Local lab

### Lab 4. Prove the difference between success, HTTP failure and connection failure

Use two terminals on the same Linux VM. No root access, external network or firewall change is required. The server binds only to IPv4 loopback and serves one temporary directory. If port 18080 is already taken, choose another unused high port consistently.

**Step 1 · Terminal A.** Start the temporary server. Leave it running while you test.

```bash
(
  set -eu
  lab=$(mktemp -d)
  trap 'rm -- "$lab/health.txt" && rmdir -- "$lab"' EXIT
  printf 'monitor OK\n' > "$lab/health.txt"
  python3 -m http.server 18080 --bind 127.0.0.1 --directory "$lab"
)
```

**Step 2 · Terminal B.** Identify the process and request a file that exists.

```bash
ss -ltnp 'sport = :18080'
curl --noproxy '*' -i http://127.0.0.1:18080/health.txt
```

Expect a listener at `127.0.0.1:18080`, HTTP 200 and the body `monitor OK`. Here `--noproxy '*'` keeps these loopback requests local even when a proxy is configured.

**Step 3 · Terminal B.** Keep the address and port unchanged. Change only the path.

```bash
curl --noproxy '*' -sS -o /dev/null -w 'HTTP %{http_code}\n' http://127.0.0.1:18080/missing
```

Expect HTTP 404. Terminal A should log the request. HTTP reached the server, which could not find the requested file. By default, curl can exit successfully even after receiving HTTP 404. Use `-f` when an HTTP error must fail a script, or check the exact expected code and body.

**Step 4 · Terminal B.** Supply a temporary name mapping for this curl call only.

```bash
curl --noproxy '*' --resolve monitor.test:18080:127.0.0.1 -sS http://monitor.test:18080/health.txt
```

Expected output is `monitor OK`. This tests a chosen address while keeping the hostname in the URL. It does not test DNS or edit the hosts file. For HTTPS, retaining the hostname also preserves the expected TLS name and certificate check.

**Step 5 · Terminal A.** Press Ctrl+C to stop the server and allow the shell to remove the test directory. In Terminal B, repeat the original request.

```bash
ss -ltnp 'sport = :18080'
curl --noproxy '*' -sS --connect-timeout 2 http://127.0.0.1:18080/health.txt
echo "$?"
```

The previous listener should be gone. Expect curl exit code 7 on a refused local connection. No HTTP response exists this time. This is the practical difference between a missing file and a missing listener.

## Incident practice

### 1. Nagios dashboard works locally but fails remotely

```mermaid
flowchart TD
    A["Repeat the failing request from the client"] --> B{"Correct IP?"}
    B -->|No| C["Inspect DNS and local overrides"]
    B -->|Yes| D{"TCP connects?"}
    D -->|No| E["Inspect route, bind address and firewall"]
    D -->|Yes| F{"TLS validates?"}
    F -->|No| G["Check hostname, trust chain and clock"]
    F -->|Yes| H["Read HTTP status and response body"]
    H --> I["Compare virtual host, proxy and backend logs"]
```

1. Record the exact URL, timestamp, affected network, expected result and error. Compare a working client with the failing one. A test from the server can use a different DNS view and network path.
2. Check the server process and bind address. These examples assume Apache on HTTPS. Use the actual service and port for your deployment.

```bash
systemctl status httpd --no-pager -l
sudo journalctl -u httpd --since '15 minutes ago' --no-pager
sudo ss -lntp 'sport = :443'
ip -br addr
```

3. Determine whether the listener is on the expected interface. A loopback-only backend may be intentional if a reverse proxy handles external HTTPS. Inspect the proxy before changing any bind address.
4. On a firewalld host, identify the zone serving the incoming interface or matching source. Replace `public` below with the actual zone. Inspect the active and saved configuration separately.

```bash
sudo firewall-cmd --state
sudo firewall-cmd --get-active-zones
sudo firewall-cmd --zone=public --list-all
sudo firewall-cmd --permanent --zone=public --list-all
```

Runtime policy applies now. Permanent configuration is loaded on a reload or restart. A port may be covered by a named service or a more specific rule. Do not disable the firewall as a diagnostic shortcut. Also check upstream filtering, return routes and load balancer health where applicable.
5. Verify the original URL from the affected client, including the hostname and expected response. A generic web server page is insufficient proof that the monitoring dashboard works.

### 2. A DNS resolver intermittently times out

Compare the same name and record type against the same permitted resolver, once over ordinary DNS and once using TCP. Use the DNS lab commands, recording SERVER, status, flags and query time. If the default query retries over TCP after truncation, inspect that detail before calling it a UDP success.

```bash
sudo ss -lntup 'sport = :53'
systemctl status dnsmasq --no-pager
sudo journalctl -u dnsmasq --since '15 minutes ago' --no-pager
ip -s link
```

For BIND substitute `named`. Compare an affected client and a working client. If only one network fails, inspect its route, source address after translation and permitted resolver clients. If many names fail together, check upstream reachability, load and queue errors. A timeout alone cannot identify the failing component.

### 3. A website is slow even though ping is fast

In a lab with internet access, this request reports elapsed seconds from the beginning of a single curl transfer. Replace the example with your own approved application endpoint when diagnosing it.

```bash
curl -sS -o /dev/null --connect-timeout 3 --max-time 10 \
  -w 'code=%{http_code} dns=%{time_namelookup} connect=%{time_connect} tls=%{time_appconnect} first=%{time_starttransfer} total=%{time_total}\n' \
  https://example.com/
```

| Example cumulative reading | Approximate stage cost for one direct HTTPS connection |
| --- | --- |
| DNS 0.020 s | Name resolution took 20 ms |
| Connect 0.060 s | TCP added 40 ms |
| TLS 0.120 s | TLS added 60 ms |
| First byte 1.620 s | About 1.5 s elapsed after TLS before the first response byte |
| Total 1.700 s | The remainder took about 80 ms |

The largest gap is before the first byte. Compare proxy, application and database timings before blaming DNS. The gap also includes request transmission and network delay. Proxies, connection reuse and redirects can alter interpretation.

### Quick diagnosis table

| Symptom | What the result suggests | First follow-up |
| --- | --- | --- |
| Could not resolve host | Name lookup failed | Compare `getent` with `dig` |
| Connection refused | Active rejection or absent listener | Check the destination port and bind address |
| Connection timeout | Connection did not complete in time | Check selected route, return path, policy and server load |
| Certificate error | TLS identity or trust issue | Check hostname, chain and time. Keep validation enabled. |
| HTTP 403 | Server or proxy refused the request | Check intended authorization and virtual host |
| HTTP 404 | Path or routing rule did not match | Check hostname, URL and proxy mapping |
| HTTP 502 / 504 | Gateway had an upstream error or timeout | Check upstream service, logs and latency |

### From a VM to Docker and Kubernetes

Loopback belongs to a network namespace. Inside a normal container, `127.0.0.1` refers to that container's namespace. Containers in the same Kubernetes Pod usually share a namespace. A listener inside a container may also require a published host port or a Kubernetes Service. Compare the application's bind address with the target port, endpoint readiness and network policy. An application can pass a local check and still fail through a load balancer.

## Interview practice

Give each answer aloud before opening it. Aim to include a command and the result you would expect.

<details>
<summary><strong>1. What do you check first when a website is down?</strong></summary>

I reproduce the exact URL from the affected network and record the time and error. Then I isolate name resolution, routing, connection, TLS and HTTP in that order.

</details>

<details>
<summary><strong>2. What is the difference between an IP address and a MAC address?</strong></summary>

An IP address supports routing between networks. A MAC address identifies an interface on a local link. A router normally builds a new link-layer frame for the next hop.

</details>

<details>
<summary><strong>3. How many addresses are in an IPv4 /26?</strong></summary>

There are 64 total and usually 62 host addresses. A /26 leaves six host bits, giving 2 to the power of 6 addresses.

</details>

<details>
<summary><strong>4. What is a default gateway?</strong></summary>

It is the next-hop router used by a default route when no more specific route applies. I inspect `ip route` and verify a destination with `ip route get`.

</details>

<details>
<summary><strong>5. What happens if a /24 route and a /16 route both match?</strong></summary>

With ordinary matching routes in the same selected table, the longer /24 prefix wins. Policy routing can first influence which table is used.

</details>

<details>
<summary><strong>6. What does ARP resolve?</strong></summary>

It resolves the IPv4 next hop to a local MAC address. For an off-subnet destination, that is generally the router. IPv6 uses Neighbor Discovery.

</details>

<details>
<summary><strong>7. How does TCP differ from UDP?</strong></summary>

TCP provides ordered, reliable byte delivery while the connection is viable. UDP preserves datagram boundaries and leaves retries and ordering to the application.

</details>

<details>
<summary><strong>8. Explain the TCP three-way handshake.</strong></summary>

The client sends SYN, the server returns SYN-ACK and the client sends ACK. This establishes transport state and synchronizes initial sequence numbers.

</details>

<details>
<summary><strong>9. Why can ping work while HTTPS fails?</strong></summary>

Ping uses ICMP echo. HTTPS over TCP also needs a reachable TCP listener, successful TLS negotiation and a healthy application. I test the specific URL.

</details>

<details>
<summary><strong>10. Which process owns port 443?</strong></summary>

On the server I run `sudo ss -lntp 'sport = :443'`. I check the PID, process and local address. For QUIC I check UDP separately.

</details>

<details>
<summary><strong>11. What is the difference between 127.0.0.1 and 0.0.0.0 in a listener?</strong></summary>

The former accepts IPv4 loopback traffic in the current namespace. A wildcard IPv4 bind accepts connections to local IPv4 addresses subject to network policy.

</details>

<details>
<summary><strong>12. Why does DNS use UDP and TCP?</strong></summary>

Many ordinary queries use UDP. A truncated response can require a TCP retry. Both transports need to work for a conventional resolver.

</details>

<details>
<summary><strong>13. What is the difference between getent and dig?</strong></summary>

getent follows the operating system name-service configuration. dig queries DNS directly. A hosts file entry can make the answers differ.

</details>

<details>
<summary><strong>14. What do NXDOMAIN and SERVFAIL mean?</strong></summary>

NXDOMAIN reports that a name does not exist in the queried view. SERVFAIL means the resolver could not complete the lookup. A timeout means no usable reply arrived in time.

</details>

<details>
<summary><strong>15. What is a DNS TTL?</strong></summary>

It limits how long a cached answer can normally be reused. Different cache ages can explain why clients see changes at different times.

</details>

<details>
<summary><strong>16. How do you distinguish a refused connection from a timeout?</strong></summary>

A refusal commonly means an immediate rejection or no listener. A timeout means the attempt exceeded its deadline. I check both directions of the network path before attributing it to a firewall.

</details>

<details>
<summary><strong>17. What does a growing CLOSE-WAIT count suggest?</strong></summary>

The remote side has closed its sending direction and the local application has yet to close. I correlate sustained growth with process ownership and application logs.

</details>

<details>
<summary><strong>18. How do you check a firewalld rule without changing it?</strong></summary>

I inspect active zones, identify the applicable interface or source, and compare the zone’s runtime and permanent settings, including services and rich rules.

</details>

<details>
<summary><strong>19. Why can a container reach its own application but the host cannot?</strong></summary>

I compare network namespaces, the bind address, port publishing or Service mapping and network policy. A loopback-only listener can explain the difference.

</details>

<details>
<summary><strong>20. A monitoring page is slow. Which evidence do you collect?</strong></summary>

I record the client network, time, URL and status. I compare DNS, connect, TLS, first-byte and total timings with server and upstream logs. I retest the same request after the fix.

</details>

## Study plan

| Time | Task | Finish when you can… |
| --- | --- | --- |
| 10 min | Packet flow and subnet calculation | Explain why .70 and .130 are in different /26 networks. |
| 15 min | Interfaces and routing | Identify the selected interface, source IP and next hop. |
| 15 min | DNS | Explain the difference between a negative answer and a timeout. |
| 15 min | Local HTTP lab | Show 200, 404 and a failed connection. |
| 10 min | Incident practice | Decide what to check when local access works and remote access fails. |
| 10 min | Interview practice | Give five answers without reading. |

**Next topic** is Linux performance troubleshooting. You will compare CPU, memory, disk I/O and network evidence during a slow application incident.

## References

- [Linux routing](https://man7.org/linux/man-pages/man8/ip-route.8.html) and [socket inspection with ss](https://man7.org/linux/man-pages/man8/ss.8.html)
- [BIND 9 utilities including dig](https://bind9.readthedocs.io/en/stable/manpages.html)
- [curl command manual](https://curl.se/docs/manpage.html) and [firewall-cmd reference](https://firewalld.org/documentation/man-pages/firewall-cmd.html)
