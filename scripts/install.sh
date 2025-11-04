#!/usr/bin/env bash
set -euo pipefail

# --- Prompt for passwords (or allow env overrides) ---
: "${BP_PASS_101:=}"
: "${BP_PASS_102:=}"
: "${BP_IGNOREIP:=192.168.1.0/24}"

if [[ -z "${BP_PASS_101}" ]]; then
  read -rsp "Enter password for extension 101: " BP_PASS_101; echo
fi
if [[ -z "${BP_PASS_102}" ]]; then
  read -rsp "Enter password for extension 102: " BP_PASS_102; echo
fi

echo "Using LAN ignore IP(s) for fail2ban: ${BP_IGNOREIP}"

# --- Install packages ---
sudo apt update
sudo apt install -y asterisk fail2ban

AST=/etc/asterisk
BK=$AST/backup_$(date -u +%Y%m%dT%H%M%SZ)
echo "[*] Backing up existing Asterisk conf to $BK"
sudo mkdir -p "$BK"
sudo cp -a $AST/*.conf "$BK"/ || true

# --- Render config files from templates ---
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

# pjsip.conf with passwords
awk -v p101="$BP_PASS_101" -v p102="$BP_PASS_102" '
  { gsub(/\$\{BP_PASS_101\}/, p101); gsub(/\$\{BP_PASS_102\}/, p102); print }
' "$(dirname "$0")/../etc-asterisk/pjsip.conf" > "$tmpdir/pjsip.conf"

# Copy other Asterisk files
install -m 0644 "$tmpdir/pjsip.conf"                   $AST/pjsip.conf
install -m 0644 "$(dirname "$0")/../etc-asterisk/extensions.conf" $AST/extensions.conf
install -m 0644 "$(dirname "$0")/../etc-asterisk/modules.conf"    $AST/modules.conf
install -m 0644 "$(dirname "$0")/../etc-asterisk/rtp.conf"        $AST/rtp.conf
install -m 0644 "$(dirname "$0")/../etc-asterisk/logger.conf"     $AST/logger.conf
install -m 0644 "$(dirname "$0")/../etc-asterisk/cdr.conf"        $AST/cdr.conf
install -m 0644 "$(dirname "$0")/../etc-asterisk/cdr_csv.conf"    $AST/cdr_csv.conf

sudo chown asterisk:asterisk $AST/*.conf || true

# --- Restart Asterisk and verify ---
sudo systemctl enable asterisk
sudo systemctl restart asterisk
sleep 2
sudo asterisk -rx "core show version" || true
sudo asterisk -rx "pjsip show endpoints" || true
sudo asterisk -rx "dialplan show batphone" || true
sudo asterisk -rx "logger reload" || true

# --- Fail2ban configs ---
echo "[*] Configuring fail2ban"
sudo install -m 0644 "$(dirname "$0")/../etc-fail2ban/jail.local"              /etc/fail2ban/jail.local
sudo install -m 0644 "$(dirname "$0")/../etc-fail2ban/jail.d/asterisk.conf"    /etc/fail2ban/jail.d/asterisk.conf
sudo install -m 0644 "$(dirname "$0")/../etc-fail2ban/filter.d/asterisk-pjsip.conf" /etc/fail2ban/filter.d/asterisk-pjsip.conf

# Patch ignoreip in jail.local
sudo sed -i "s|^ignoreip = .*|ignoreip = 127.0.0.1/8 ::1 ${BP_IGNOREIP}|" /etc/fail2ban/jail.local

sudo systemctl enable fail2ban
sudo systemctl restart fail2ban

echo
echo "=== Installation complete ==="
echo "Next steps:"
echo "1) Configure your ATAs:"
echo "   - Registrar/Proxy: <Pi IP>"
echo "   - User/Pass: 101 / (your password) and 102 / (your password)"
echo "2) On Phone A's ATA, set Off Hook Auto-Dial to 102 OR Dial Plan: (<:102>S0)"
echo
echo "Monitoring:"
echo "  sudo asterisk -rvvvvv"
echo "  sudo asterisk -rx 'pjsip show contacts'"
echo "  sudo tail -f /var/log/asterisk/security"
echo "  sudo fail2ban-client status asterisk-pjsip"
echo "  sudo tail -f /var/log/asterisk/cdr-csv/Master.csv"
echo
echo "Done."
