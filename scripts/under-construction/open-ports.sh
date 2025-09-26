#!/usr/bin/env bash
# Open TCP ports for multiple IPs and subnets across distros
# Usage: ./open_ports.sh 4713 8080 -i 172.17.0.1 172.17.0.0/16 192.168.50.5 192.168.50.0/24

PORTS=()
ADDRESSES=()
READ_ADDRESSES=false

# Parse arguments
for arg in "$@"; do
    if [ "$arg" == "-a" || "$arg" == "--address" ]; then
        READ_ADDRESSES=true
        continue
    fi
    if [ "$READ_ADDRESSES" = true ]; then
        ADDRESSES+=("$arg")
    else
        PORTS+=("$arg")
    fi
done

# Default port if none specified
[ ${#PORTS[@]} -eq 0 ] && PORTS=(4713)
# Default address if none specified
[ ${#ADDRESSES[@]} -eq 0 ] && ADDRESSES=("172.17.0.0/16")

# Detect distro
if [ -f /etc/os-release ]; then
    . /etc/os-release
    DISTRO=$ID
else
    echo "Cannot detect OS. Exiting."
    exit 1
fi

echo "Detected distro: $DISTRO"
echo "Ports: ${PORTS[*]}"
echo "Allowed addresses/subnets: ${ADDRESSES[*]}"

# Track if iptables/ip6tables is used
IPTABLES_USED=false
IP6TABLES_USED=false

for PORT in "${PORTS[@]}"; do
    for ADDR in "${ADDRESSES[@]}"; do
        case "$DISTRO" in
            ubuntu|debian|linuxmint)
                if command -v ufw &>/dev/null; then
                    sudo ufw allow from $ADDR to any port $PORT proto tcp
                    echo "Port $PORT opened for $ADDR via ufw"
                else
                    if ! sudo iptables -C INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null; then
                        sudo iptables -A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT
                        IPTABLES_USED=true
                        echo "Port $PORT opened for $ADDR via iptables (IPv4)"
                    else
                        echo "Port $PORT for $ADDR already exists in iptables (IPv4), skipping"
                    fi
                    if ! sudo ip6tables -C INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null; then
                        sudo ip6tables -A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null || true
                        IP6TABLES_USED=true
                        echo "Port $PORT opened for $ADDR via ip6tables (IPv6)"
                    else
                        echo "Port $PORT for $ADDR already exists in ip6tables (IPv6), skipping"
                    fi
                fi
                ;;
            fedora|centos|rhel|alma|rocky|arch|manjaro|artix)
                if command -v firewall-cmd &>/dev/null; then
                    sudo firewall-cmd --permanent --add-rich-rule="rule family='ipv4' source address='$ADDR' port protocol='tcp' port='$PORT' accept"
                    sudo firewall-cmd --permanent --add-rich-rule="rule family='ipv6' source address='$ADDR' port protocol='tcp' port='$PORT' accept" 2>/dev/null || true
                    echo "Port $PORT opened for $ADDR via firewalld (IPv4/IPv6)"
                else
                    if ! sudo iptables -C INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null; then
                        sudo iptables -A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT
                        IPTABLES_USED=true
                        echo "Port $PORT opened for $ADDR via iptables (IPv4)"
                    else
                        echo "Port $PORT for $ADDR already exists in iptables (IPv4), skipping"
                    fi
                    if ! sudo ip6tables -C INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null; then
                        sudo ip6tables -A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null || true
                        IP6TABLES_USED=true
                        echo "Port $PORT opened for $ADDR via ip6tables (IPv6)"
                    else
                        echo "Port $PORT for $ADDR already exists in ip6tables (IPv6), skipping"
                    fi
                fi
                ;;
            opensuse*|suse)
                if command -v firewall-cmd &>/dev/null; then
                    sudo firewall-cmd --permanent --add-rich-rule="rule family='ipv4' source address='$ADDR' port protocol='tcp' port='$PORT' accept"
                    sudo firewall-cmd --permanent --add-rich-rule="rule family='ipv6' source address='$ADDR' port protocol='tcp' port='$PORT' accept" 2>/dev/null || true
                    echo "Port $PORT opened for $ADDR via firewalld (IPv4/IPv6)"
                elif command -v SuSEfirewall2 &>/dev/null; then
                    sudo SuSEfirewall2 open EXT TCP $PORT "$ADDR"
                    echo "Port $PORT opened for $ADDR via SuSEfirewall2"
                else
                    if ! sudo iptables -C INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null; then
                        sudo iptables -A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT
                        IPTABLES_USED=true
                        echo "Port $PORT opened for $ADDR via iptables (IPv4)"
                    else
                        echo "Port $PORT for $ADDR already exists in iptables (IPv4), skipping"
                    fi
                    if ! sudo ip6tables -C INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null; then
                        sudo ip6tables -A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null || true
                        IP6TABLES_USED=true
                        echo "Port $PORT opened for $ADDR via ip6tables (IPv6)"
                    else
                        echo "Port $PORT for $ADDR already exists in ip6tables (IPv6), skipping"
                    fi
                fi
                ;;
            gentoo|slackware|*)
                if ! sudo iptables -C INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null; then
                    sudo iptables -A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT
                    IPTABLES_USED=true
                    echo "Port $PORT opened for $ADDR via iptables (IPv4)"
                else
                    echo "Port $PORT for $ADDR already exists in iptables (IPv4), skipping"
                fi
                if ! sudo ip6tables -C INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null; then
                    sudo ip6tables -A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT 2>/dev/null || true
                    IP6TABLES_USED=true
                    echo "Port $PORT opened for $ADDR via ip6tables (IPv6)"
                else
                    echo "Port $PORT for $ADDR already exists in ip6tables (IPv6), skipping"
                fi
                ;;
        esac
    done
done

# Reload firewalls and save iptables/ip6tables rules if used
if command -v ufw &>/dev/null; then
    sudo ufw reload
    echo "UFW reloaded"
elif command -v firewall-cmd &>/dev/null; then
    sudo firewall-cmd --reload
    echo "Firewalld reloaded"
fi

# Check saved iptables rules before saving
if [ "$IPTABLES_USED" = true ]; then
    ALL_RULES_EXIST=true
    for PORT in "${PORTS[@]}"; do
        for ADDR in "${ADDRESSES[@]}"; do
            if [ -f /etc/iptables/rules.v4 ]; then
                if ! grep -q -- "-A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT" /etc/iptables/rules.v4; then
                    ALL_RULES_EXIST=false
                    break
                fi
            else
                ALL_RULES_EXIST=false
                break
            fi
        done
        [ "$ALL_RULES_EXIST" = false ] && break
    done
    if [ "$ALL_RULES_EXIST" = false ]; then
        sudo mkdir -p /etc/iptables
        sudo iptables-save > /etc/iptables/rules.v4
        echo "iptables rules saved to /etc/iptables/rules.v4"
    else
        echo "All iptables rules already exist in /etc/iptables/rules.v4, skipping save"
    fi
fi

# Check saved ip6tables rules before saving
if [ "$IP6TABLES_USED" = true ]; then
    ALL_RULES_EXIST=true
    for PORT in "${PORTS[@]}"; do
        for ADDR in "${ADDRESSES[@]}"; do
            if [ -f /etc/iptables/rules.v6 ]; then
                if ! grep -q -- "-A INPUT -p tcp -s $ADDR --dport $PORT -j ACCEPT" /etc/iptables/rules.v6; then
                    ALL_RULES_EXIST=false
                    break
                fi
            else
                ALL_RULES_EXIST=false
                break
            fi
        done
        [ "$ALL_RULES_EXIST" = false ] && break
    done
    if [ "$ALL_RULES_EXIST" = false ]; then
        sudo mkdir -p /etc/iptables
        sudo ip6tables-save > /etc/iptables/rules.v6
        echo "ip6tables rules saved to /etc/iptables/rules.v6"
    else
        echo "All ip6tables rules already exist in /etc/iptables/rules.v6, skipping save"
    fi
fi