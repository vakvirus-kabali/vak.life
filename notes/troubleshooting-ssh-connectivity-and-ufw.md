# Troubleshooting Handbook: SSH Connectivity Between Kabali and Kaala

**Project:** VAK.life  
**Environment:** Local Development and Production Server  
**Client:** Kabali (Windows)  
**Server:** Kaala (Ubuntu Linux)  
**Router:** Airtel Broadband  
**Network:** `192.168.1.0/24`

## 1. Identify the SSH Connectivity Problem

**Symptoms:**

- Kabali could successfully ping Kaala.
- SSH connections from Kabali to Kaala timed out.
- TCP port 22 connectivity test failed.

**Command on Kabali (PowerShell):**

```powershell
ping 192.168.1.7
Test-NetConnection 192.168.1.7 -Port 22
```

**Purpose:**

- `ping` checks basic IP connectivity using ICMP.
- `Test-NetConnection` checks whether TCP port 22 is reachable.

**Finding:** Network reachability did not guarantee SSH connectivity.

## 2. Verify the SSH Service on Kaala

**Command:**

```bash
sudo systemctl is-active ssh
```

**Purpose:** Checks whether the SSH service is running.

Expected output:

```text
active
```

Check whether SSH is listening:

```bash
sudo ss -lnt
```

Alternative command:

```bash
sudo lsof -iTCP:22 -sTCP:LISTEN
```

**Finding:** SSH was active and listening on port 22 over IPv4 and IPv6.

Additional diagnostic command attempted:

```bash
sudo netstat -lnt
```

This returned `command not found` because netstat was not installed. Installing it was unnecessary.

## 3. Inspect Kaala's Firewall

**Command:**

```bash
sudo ufw status
```

**Purpose:** Displays the firewall status and configured access rules.

Initial firewall configuration:

| Port   | Allowed source   |
| ------ | ---------------- |
| 22/tcp | `192.168.1.9`    |
| 80/tcp | `192.168.1.0/24` |

**Finding:** SSH was restricted to the old Kabali IP address, `192.168.1.9`.

## 4. Identify Kabali's Current IP Address

**Command on Kabali (PowerShell):**

```powershell
ipconfig
```

Find the IPv4 address under the active Ethernet adapter.

To identify its MAC address:

```powershell
getmac /v
```

**Observed configuration:**

| Property        | Value               |
| --------------- | ------------------- |
| Device          | Kabali              |
| IPv4 address    | `192.168.1.6`       |
| Ethernet MAC    | `30-56-0F-7E-FF-74` |
| Default gateway | `192.168.1.1`       |

**Finding:** Kabali's IP had changed from `192.168.1.9` to `192.168.1.6`, causing the existing firewall rule not to match.

## 5. Inspect Kaala's Network Configuration

**Commands on Kaala:**

```bash
ip link
```

```bash
hostname -I
```

**Purpose:**

- `ip link` displays network interfaces and their MAC addresses.
- `hostname -I` displays assigned IP addresses.

**Observed configuration:**

| Property                  | Value               |
| ------------------------- | ------------------- |
| Device                    | Kaala               |
| Active Ethernet interface | `eno8303`           |
| Ethernet MAC              | `6C:3C:8C:8A:D9:5E` |
| LAN IPv4                  | `192.168.1.7`       |

## 6. Configure Stable IP Addresses Using DHCP Reservations

Access the Airtel router administration interface:

```text
http://192.168.1.1
```

Navigate to:

**Network → LAN → Static DHCP Entry → ADD**

Configure the following reservations:

| Device | MAC address         | Reserved IP   |
| ------ | ------------------- | ------------- |
| Kabali | `30:56:0F:7E:FF:74` | `192.168.1.6` |
| Kaala  | `6C:3C:8C:8A:D9:5E` | `192.168.1.7` |

**Purpose:** DHCP reservations allow the router to consistently assign the same IP address to each device.

Note: Kabali's reservation was added during this session. Kaala's reservation still requires confirmation.

## 7. Restore SSH Access and Clean Up Firewall Rules

**Add the correct SSH allowance on Kaala:**

```bash
sudo ufw allow from 192.168.1.6 to any port 22 proto tcp
```

Verify:

```bash
sudo ufw status
```

An incorrect rule was also added during troubleshooting:

```text
192.168.31.6
```

Display numbered firewall rules:

```bash
sudo ufw status numbered
```

Remove the incorrect rule first:

```bash
sudo ufw delete 3
```

Then remove the obsolete IP rule:

```bash
sudo ufw delete 1
```

Confirm each deletion when prompted.

**Important:** Delete the higher-numbered rule first because UFW renumbers rules after deletion.

Verify the final configuration:

```bash
sudo ufw status numbered
```

Expected firewall rules:

| Port   | Action | Source           |
| ------ | ------ | ---------------- |
| 22/tcp | ALLOW  | `192.168.1.6`    |
| 80/tcp | ALLOW  | `192.168.1.0/24` |

## 8. Verify SSH Connectivity from Kabali

**Command on Kabali (PowerShell):**

```powershell
ssh vakadmin@192.168.1.7
```

**Expected result:** Successful SSH authentication and access to Kaala's terminal.

**Outcome:** SSH connectivity was restored successfully after adding the correct firewall allowance. The obsolete and incorrectly entered firewall rules were removed.

---

## Troubleshooting Lessons

1. Successful ping does not guarantee TCP port connectivity.
2. An active SSH service does not guarantee that firewall rules permit access.
3. DHCP-assigned IP addresses can change, invalidating IP-specific firewall rules.
4. DHCP reservations provide predictable device addresses.
5. Restrict SSH access to trusted devices rather than allowing access from the entire internet.
6. Verify firewall rules using numbered output before deleting anything.

**Reusable Engineering Classification:** Reusable.

This troubleshooting procedure applies to other Linux servers and Windows development workstations using SSH over a private LAN.

**Documentation Status:** Draft — verify Kaala's DHCP reservation and final firewall output before marking the network configuration fully verified.
