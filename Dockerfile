#Basic image for crontab
FROM alpine

#Creating the reminder for mandatory time variables
ENV MINUTE=0 HOUR=9 DAYSOFMONTH=* MONTH=* DAYSOFWEEK=*

#Going into our directory(it's automatically creates it)
WORKDIR /home/files/

#Creating working directory
COPY anthem.mp3 /home/files/

#Copying volumed file inside container
COPY history.log /var/log/history.log

#Creating volume with history inside container
VOLUME /var/log/history.log

#Setting the proper config for alsa inside the container
RUN cat <<EOF > /etc/asound.conf
pcm.!default {
    type pipewire
    hint {
        show on
        description "PipeWire Sound Server"
    }
}

ctl.!default {
    type pipewire
}
EOF

#Installing the player and audio server client and creating the crontab records
RUN apk update && \
    apk add --no-cache pulseaudio-utils tzdata && \
    cp /usr/share/zoneinfo/Europe/Kyiv /etc/localtime && \
    echo "Europe/Kyiv" > /etc/timezone && \
    echo "${MINUTE} ${HOUR} ${DAYSOFMONTH} ${MONTH} ${DAYSOFWEEK} sh -c 'echo \"[$(date)] Cron started\" >> /var/log/anthem.log && paplay /home/files/anthem.mp3 >> /var/log/history.log 2>&1 && echo \"[$(date)] Cron finished\" >> /var/log/anthem.log'" | crontab -




#Running the default command
CMD ["crond", "-f", "-L", "/var/log/history.log"]