# sshd_config for the OpenSSH package. @VAR@ is replaced at first start.
Port 22022
HostKey @VAR@/etc/ssh_host_ed25519_key
PidFile @VAR@/sshd.pid

# Post-quantum hybrid key exchange only. To allow older clients, append
# ",curve25519-sha256" to this list.
KexAlgorithms mlkem768x25519-sha256,sntrup761x25519-sha512

# Keys only: this build has no PAM, so DSM passwords/2FA/LDAP are not used.
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
PermitRootLogin no
AllowGroups administrators
AllowTcpForwarding no

# DSM home directories are group/world-writable by default, which StrictModes
# would reject. Set to "yes" after running: chmod go-w ~ ~/.ssh
StrictModes no
