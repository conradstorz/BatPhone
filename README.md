# Bat Phone MVP (Vanilla Asterisk + Fail2ban)

**Goal:** Two phones on your LAN. Picking up Phone A immediately calls Phone B.  
**Stack:** Asterisk (vanilla PJSIP), Linksys/Cisco ATA(s), Fail2ban hardening.  
**Scope:** *Internal network only.* Next version will consider safe Internet exposure.

---

## 1) Hardware & Network
- Raspberry Pi / Debian/Ubuntu host on LAN with static DHCP lease
- Two analog phones connected via ATAs (PAP2T / SPA112 / SPA122 / SPA2102 or one dual-port)
- Router with **SIP ALG disabled**

## 2) Install
```bash
sudo apt update
sudo apt install -y unzip
unzip batphone-asterisk.zip -d batphone-asterisk
cd batphone-asterisk/scripts
# Optionally provide passwords via env vars:
# BP_PASS_101=... BP_PASS_102=... BP_IGNOREIP=192.168.1.0/24 ./install.sh
./install.sh
```

The installer:
- Installs `asterisk` and `fail2ban`
- Backs up `/etc/asterisk/*.conf`
- Deploys minimal `pjsip.conf`, `extensions.conf`, `modules.conf`, `rtp.conf`, `logger.conf`, and CDR configs
- Configures Fail2ban with an Asterisk PJSIP jail on `/var/log/asterisk/security`
- Restarts services and prints quick status info

## 3) Configure the ATAs
For each ATA line:

- **Proxy/Registrar:** `PI_LAN_IP` (e.g., `192.168.1.50`)
- **User ID:** `101` on Phone A, `102` on Phone B
- **Password:** the values you entered during install
- **Register:** yes
- **Preferred codec:** G.711u (PCMU) or G.711a (PCMA)
- **NAT Mapping Enable:** yes
- **NAT Keep Alive Enable:** yes
- **Outbound Proxy:** *(blank)*

**Make Phone A auto-call Phone B** (choose one):
- *Off Hook Auto-Dial* = `102`
- or **Dial Plan** = `(<:102>S0)`

(Mirror to `(<:101>S0)` on Phone B if you want B→A.)

## 4) Verify Operation
Asterisk CLI & status:
```bash
sudo asterisk -rvvvvv
*CLI> pjsip show endpoints
*CLI> pjsip show contacts
*CLI> dialplan show batphone
```

Expected:
- Endpoints `101-endpoint` and `102-endpoint` listed
- Each has 1 contact and shows as reachable
- Dialplan `batphone` present

Test:
1. Pick up **Phone A** → **Phone B** rings immediately.
2. Answer and confirm two-way audio.
3. Hang up.

## 5) Monitoring & Logs
- Call detail records:
  ```bash
  sudo tail -f /var/log/asterisk/cdr-csv/Master.csv
  ```
- Asterisk security events (Fail2ban watches this):
  ```bash
  sudo tail -f /var/log/asterisk/security
  ```
- Fail2ban:
  ```bash
  sudo fail2ban-client status
  sudo fail2ban-client status asterisk-pjsip
  sudo tail -f /var/log/fail2ban.log
  ```
- General Asterisk CLI:
  ```bash
  sudo asterisk -rvvvvv
  ```

## 6) LAN-only Hardening (Recommended)
- **Do not** port-forward 5060/UDP or RTP ports from the internet.
- Keep Pi on a **static IP**.
- Optionally enable UFW and allow only LAN traffic:
  ```bash
  sudo apt install -y ufw
  sudo ufw default deny incoming
  sudo ufw default allow outgoing
  sudo ufw allow 22/tcp
  sudo ufw allow 5060/udp
  sudo ufw allow 10000:20000/udp
  sudo ufw enable
  ```

## 7) Troubleshooting
- **One-way audio:** ensure router’s SIP ALG is **disabled**; confirm ATAs have NAT Mapping + Keep Alive enabled.
- **No registration:** double-check passwords, `pjsip show contacts` for status.
- **Instant hangup:** check `extensions.conf` is loaded: `dialplan show batphone`.
- **Fail2ban false positives:** whitelist IP(s) in `/etc/fail2ban/jail.local` → `ignoreip` list, then `sudo systemctl restart fail2ban`.

## 8) Uninstall (manual)
- Restore from backup folder created at `/etc/asterisk/backup_YYYYMMDDTHHMMSSZ`
- Or purge packages:
  ```bash
  sudo apt purge -y asterisk fail2ban
  sudo apt autoremove -y
  ```

---

### Roadmap
- **Next version (optional Internet exposure):**
  - Randomized high SIP port, SRTP, TLS (5061), auth hardening, geo/IP firewalling
  - Optional TURN server for NAT edge-cases
  - Additional Fail2ban patterns and WAF on any public APIs

---

© Bat Phone MVP - vanilla-asterisk
