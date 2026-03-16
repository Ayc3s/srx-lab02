FROM ubuntu:jammy

RUN apt update 
RUN apt install -y ldnsutils bind9-dnsutils net-tools nftables \
    iptables iputils-ping iproute2 curl netcat-openbsd nginx ssh \
    nano traceroute vim lynx tcpdump --fix-missing

RUN ssh-keygen -t ed25519 -f /root/.ssh/id_ed25519 -N "" -q
RUN cp /root/.ssh/id_ed25519.pub /root/.ssh/authorized_keys

# Wait forever
CMD tail -f /dev/null
