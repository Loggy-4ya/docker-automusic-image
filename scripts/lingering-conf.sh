#!/bin/bash
# setup-audio-daemon.sh
# Universal script to setup PipeWire (with Pulse layer) or PulseAudio
# as user systemd services that start before login, survive logout,
# and have a one-shot restart after 1 second.

set -e

USER_NAME=$(whoami)
echo "Setting up audio daemons for user: $USER_NAME"

# 1️⃣ Enable lingering so user services run before login
echo "Enabling lingering for $USER_NAME..."
sudo loginctl enable-linger "$USER_NAME"

# 2️⃣ Create systemd user service directory if missing
mkdir -p "$HOME/.config/systemd/user"

# 3️⃣ Detect installed audio server
if command -v pipewire &>/dev/null; then
    AUDIO_SERVER="pipewire"
    PULSE_LAYER=$(command -v pipewire-pulse)
elif command -v pulseaudio &>/dev/null; then
    AUDIO_SERVER="pulseaudio"
else
    echo "No supported audio server found (PipeWire or PulseAudio). Exiting."
    exit 1
fi

echo "Detected audio server: $AUDIO_SERVER"

# 4️⃣ Create main user service(s)
if [ "$AUDIO_SERVER" = "pipewire" ]; then
    # PipeWire service
    PIPEWIRE_SERVICE="$HOME/.config/systemd/user/pipewire.service"
    cat > "$PIPEWIRE_SERVICE" <<EOF
[Unit]
Description=PipeWire Audio Daemon
After=network.target dbus.service
Requires=dbus.service

[Service]
Type=simple
Environment=XDG_RUNTIME_DIR=/run/user/%U
ExecStart=sh -c "sleep 1; /usr/bin/pipewire"
Restart=on-failure
RestartSec=1

[Install]
WantedBy=default.target
EOF

    # PipeWire-Pulse service
    PIPEWIRE_PULSE_SERVICE="$HOME/.config/systemd/user/pipewire-pulse.service"
    cat > "$PIPEWIRE_PULSE_SERVICE" <<EOF
[Unit]
Description=PipeWire PulseAudio Layer
After=pipewire.service
Requires=pipewire.service

[Service]
Type=simple
Environment=XDG_RUNTIME_DIR=/run/user/%U
ExecStart=sh -c "sleep 1; /usr/bin/pipewire-pulse"
Restart=on-failure
RestartSec=1

[Install]
WantedBy=default.target
EOF

    # One-shot restart service for PipeWire
    AUDIO_RESTART="$HOME/.config/systemd/user/audio-restart.service"
    cat > "$AUDIO_RESTART" <<EOF
[Unit]
Description=Restart PipeWire and PipeWire-Pulse once after 1s delay
After=default.target

[Service]
Type=oneshot
ExecStart=/bin/bash -c 'sleep 1; systemctl --user restart pipewire.service pipewire-pulse.service'

[Install]
WantedBy=default.target
EOF

elif [ "$AUDIO_SERVER" = "pulseaudio" ]; then
    # PulseAudio service
    PULSEAUDIO_PATH=$(command -v pulseaudio)
    PULSEAUDIO_SERVICE="$HOME/.config/systemd/user/pulseaudio.service"
    cat > "$PULSEAUDIO_SERVICE" <<EOF
[Unit]
Description=PulseAudio Sound System
After=network.target dbus.service
Requires=dbus.service

[Service]
Type=simple
Environment=XDG_RUNTIME_DIR=/run/user/%U
ExecStart=$PULSEAUDIO_PATH --daemonize=no --log-target=journal
Restart=on-failure
RestartSec=1

[Install]
WantedBy=default.target
EOF

    # One-shot restart service for PulseAudio
    AUDIO_RESTART="$HOME/.config/systemd/user/pulseaudio-restart.service"
    cat > "$AUDIO_RESTART" <<EOF
[Unit]
Description=Restart PulseAudio once after 1s delay
After=default.target

[Service]
Type=oneshot
ExecStart=/bin/bash -c 'sleep 1; systemctl --user restart pulseaudio.service'

[Install]
WantedBy=default.target
EOF
fi

# 5️⃣ Reload, enable, and start services
systemctl --user daemon-reload

if [ "$AUDIO_SERVER" = "pipewire" ]; then
    systemctl --user enable --now pipewire.service pipewire-pulse.service audio-restart.service
elif [ "$AUDIO_SERVER" = "pulseaudio" ]; then
    systemctl --user enable --now pulseaudio.service pulseaudio-restart.service
fi

# 6️⃣ Show status
echo "Audio services status:"
for svc in pipewire pipewire-pulse pulseaudio audio-restart pulseaudio-restart; do
    if systemctl --user list-unit-files | grep -q "^$svc.service"; then
        systemctl --user status --no-pager "$svc.service" || true
    fi
done

#Running the script that giving permission from display manager to your user, to use sound system 
sudo chmod +x dm-conf.sh
./dm-conf.sh


echo "✅ Setup complete! Audio daemons will start automatically, with a one-second delayed restart."
