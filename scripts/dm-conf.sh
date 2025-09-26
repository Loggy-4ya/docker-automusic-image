#!/usr/bin/env bash
#
# Auto grant sound permissions to current user based on detected login manager
#

set -e

# Colors for better output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Detect actual session user
USER_NAME=${SUDO_USER:-$USER}
echo -e "${GREEN}Session user:${NC} $USER_NAME"

# Detect which display manager is running
DM=$(basename "$(grep -E 'ExecStart=' /etc/systemd/system/display-manager.service 2>/dev/null | awk -F= '{print $2}' | awk '{print $1}')" || true)

# If that didn't work, fall back to process detection
if [[ -z "$DM" ]]; then
    DM=$(ps -eo comm | grep -E 'gdm|sddm|lightdm|lxdm|ly|xdm|tdm|entrance' | head -n 1)
fi

DM=$(basename "$DM" 2>/dev/null)
if [[ -z "$DM" ]]; then
    echo -e "${RED}Could not detect login manager automatically.${NC}"
    exit 1
fi

echo -e "${GREEN}Detected login manager:${NC} $DM"

# Map login manager to its user
case "$DM" in
    gdm|gdm3)       DM_USER="gdm" ;;
    sddm)           DM_USER="sddm" ;;
    lightdm)        DM_USER="lightdm" ;;
    lxdm)           DM_USER="lxdm" ;;
    ly)             DM_USER="ly" ;;
    xdm)            DM_USER="xdm" ;;
    tdm)            DM_USER="tdm" ;;
    entrance)       DM_USER="entrance" ;;
    *)
        echo -e "${YELLOW}Unknown or unsupported display manager: $DM${NC}"
        exit 1
        ;;
esac

echo -e "${GREEN}Login manager user:${NC} $DM_USER"

# Add the session user into the login manager's group if it exists
if id "$DM_USER" &>/dev/null; then
    echo -e "${YELLOW}Adding $USER_NAME to $DM_USER group...${NC}"
    sudo usermod -aG "$DM_USER" "$USER_NAME"
else
    echo -e "${RED}Login manager user $DM_USER not found. Skipping group add.${NC}"
fi

# Grant ACL permissions to sound devices if available
if [[ -d /dev/snd ]]; then
    echo -e "${YELLOW}Granting ACL permissions to $USER_NAME on /dev/snd/* ...${NC}"
    sudo setfacl -Rm u:"$USER_NAME":rwX /dev/snd/
else
    echo -e "${RED}/dev/snd not found — no sound devices detected.${NC}"
fi

echo -e "${GREEN}Done!${NC} Please log out and back in for changes to take effect."
