#!/bin/bash

# Enable lingering for current user (keep user services alive after logout)
sudo loginctl enable-linger "$USER"

# Detect Docker gateway (entrypoint of default bridge network)
docker_gateway=$(docker network inspect bridge --format '{{(index .IPAM.Config 0).Gateway}}')

# Detect audio server
server_name=$(pactl info | grep "Server Name:" | cut -d ':' -f2- | sed 's/^ *//')

if echo "$server_name" | grep -q "PipeWire"; then
  # PipeWire: Copy and configure pipewire-pulse.conf
  mkdir -p ~/.config/pipewire
  cp /usr/share/pipewire/pipewire-pulse.conf ~/.config/pipewire/
  config_file=~/.config/pipewire/pipewire-pulse.conf

  # Uncomment only the first line containing tcp:4713
  sed -i '0,/tcp:4713/ s/^\s*#\(.*tcp:4713.*\)/\1/' "$config_file"
  # Replace tcp:4713 with tcp:<gateway>:4713 on the same line
  sed -i "0,/tcp:4713/ s@tcp:4713@tcp:${docker_gateway}:4713@" "$config_file"


  # Restart PipeWire and pipewire-pulse
  systemctl --user restart pipewire pipewire-pulse

else
  # PulseAudio: Copy default.pa and configure TCP module
  mkdir -p ~/.config/pulse
  cp /etc/pulse/default.pa ~/.config/pulse/
  config_file=~/.config/pulse/default.pa

  if ! grep -q "module-native-protocol-tcp" "$config_file"; then
    # Append module line if not present
    echo "load-module module-native-protocol-tcp auth-anonymous=1 port=4713 listen=tcp:$docker_gateway:4713" >> "$config_file"
  else
    # Uncomment only the first matching line
    sed -i '0,/load-module module-native-protocol-tcp/s/^#\s*//' "$config_file"
    # Replace port and listen address only on the first match
    sed -i "0,/load-module module-native-protocol-tcp/s@port=4713.*@port=4713 listen=tcp:$docker_gateway:4713@" "$config_file"
  fi

  # Restart PulseAudio
  pulseaudio -k
  pulseaudio --start
fi
