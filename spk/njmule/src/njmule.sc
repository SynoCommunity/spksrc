[njmule_webui]
title="njMule Web UI"
desc="njMule web interface"
port_forward="no"
dst.ports="4711/tcp"

[njmule_tcp]
title="njMule eD2K (TCP)"
desc="njMule eD2K client port"
port_forward="yes"
dst.ports="4662/tcp"

[njmule_udp]
title="njMule eD2K and Kad (UDP)"
desc="njMule eD2K and Kad UDP port"
port_forward="yes"
dst.ports="4672/udp"
