#!/bin/bash
#
# 🌀 macOS Tailscale + noVNC Setup Script
# Works on macOS 12+ (Intel or Apple Silicon)
# Author: ChatGPT (for bhai 💀🔥)
#

set -euo pipefail

USERNAME=$(whoami)
VNC_PASSWORD=${VNC_PASSWORD:-"runner"}
TAILSCALE_AUTHKEY=${TAILSCALE_AUTHKEY:-""}
TAILSCALE_HOSTNAME=${TAILSCALE_HOSTNAME:-"macos-novnc-$(date +%s)"}
NOVNC_PORT=6080

echo "=========================================="
echo "  macOS + Tailscale + noVNC Setup Script  "
echo "=========================================="
echo
echo "USERNAME: $USERNAME"
echo "VNC PASSWORD: $VNC_PASSWORD"
echo "TAILSCALE HOSTNAME: $TAILSCALE_HOSTNAME"
echo

# --- Step 1. Install Tailscale -------------------------------------------------
echo ">>> Installing Tailscale..."
PKG_URL="https://pkgs.tailscale.com/stable/Tailscale-latest-macos.pkg"
PKG_PATH="/tmp/Tailscale-latest-macos.pkg"
curl -fsSL "$PKG_URL" -o "$PKG_PATH"
sudo installer -pkg "$PKG_PATH" -target /

echo ">>> Starting Tailscale service..."
sudo launchctl bootstrap system /Library/LaunchDaemons/com.tailscale.tailscaled.plist || true
sleep 2

if [ -z "$TAILSCALE_AUTHKEY" ]; then
  echo "⚠️  No TAILSCALE_AUTHKEY set — please run manually:"
  echo "    sudo tailscale up --authkey <your-key>"
else
  sudo tailscale up --authkey "$TAILSCALE_AUTHKEY" --hostname "$TAILSCALE_HOSTNAME" --ssh
fi

# --- Step 2. Enable macOS Screen Sharing (VNC) --------------------------------
echo ">>> Enabling macOS VNC (Screen Sharing)..."
sudo /System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart \
  -activate -configure -access -on -restart -agent -privs -all

echo ">>> Setting VNC password..."
/System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart \
  -configure -clientopts -setvnclegacy -vnclegacy yes -setvncpw -vncpw "$VNC_PASSWORD"

# --- Step 3. Install noVNC + websockify ---------------------------------------
echo ">>> Installing Python + noVNC..."
if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew not found. Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

brew install python3 git || true
sudo -H pip3 install --upgrade websockify
sudo mkdir -p /opt/noVNC
sudo git clone https://github.com/novnc/noVNC.git /opt/noVNC || true
sudo ln -sf /opt/noVNC/vnc.html /opt/noVNC/index.html

# --- Step 4. Start noVNC proxy ------------------------------------------------
echo ">>> Starting noVNC websockify on port ${NOVNC_PORT}..."
sudo pkill -f websockify || true
nohup python3 -m websockify --web=/opt/noVNC ${NOVNC_PORT} localhost:5900 >/tmp/novnc.log 2>&1 &

# --- Step 5. Print connection info -------------------------------------------
echo
TAILSCALE_IP=$(tailscale ip -4 2>/dev/null | head -n1 || true)
if [ -z "$TAILSCALE_IP" ]; then
  TAILSCALE_IP=$(tailscale ip -6 2>/dev/null | head -n1 || echo "unknown")
fi

echo "=========================================="
echo "✅ SETUP COMPLETE"
echo
echo "➡️  Username: $USERNAME"
echo "➡️  VNC Password: $VNC_PASSWORD"
echo
echo "🌐 noVNC URL (via Tailscale):"
echo "    http://${TAILSCALE_IP}:${NOVNC_PORT}/vnc.html"
echo
echo "💡 Tip: Connect using any VNC client to ${TAILSCALE_IP}:5900"
echo "=========================================="
echo
echo "Logs: /tmp/novnc.log"
echo
echo ">>> Script done. Keeping alive process (Ctrl+C to stop)..."
while true; do sleep 600; done
