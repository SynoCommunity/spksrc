# sshd_config for the OpenSSH package. @VAR@ is replaced at first start.
Port @PORT@
HostKey @VAR@/etc/ssh_host_ed25519_key
PidFile @VAR@/etc/sshd.pid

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

# Optional: allow password login from this machine only (e.g. for WeTTY, which
# logs in to 127.0.0.1 with the user's password). Uncomment to enable. This
# build has no PAM: the password is checked against /etc/shadow, without 2FA,
# auto-block or LDAP, so keep it on loopback. KexAlgorithms cannot be set in a
# Match block, so the local client must support the post-quantum key exchange.
#Match Address 127.0.0.1,::1
#    PasswordAuthentication yes
