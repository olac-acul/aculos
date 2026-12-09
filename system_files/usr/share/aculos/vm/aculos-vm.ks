# Base disk of the disposable aculOs VMs (aculos-vm base aculos): the image the host runs, unattended. Filled in by
# aculos-vm: @TREE@ is the Fedora mirror it chose (only the installer comes from there), @IMAGE@ the host's image,
# @KEYMAP@ and @LAYOUT@ the host's keyboard.
text
lang en_US.UTF-8
keyboard --vckeymap=@KEYMAP@ --xlayouts=@LAYOUT@
timezone Europe/Rome --utc
network --bootproto=dhcp --hostname=aculos-vm
url --url=@TREE@
rootpw --lock
user --name=aculos --password=aculos --plaintext --groups=wheel
zerombr
clearpart --all --initlabel --disklabel=gpt
# The same layout as an installed aculOs: /boot apart, btrfs with root, var and home (no encryption in a VM)
reqpart --add-boot
part btrfs.aculos --size=1 --grow
btrfs none --label=aculos btrfs.aculos
btrfs / --subvol --name=root LABEL=aculos
btrfs /var --subvol --name=var LABEL=aculos
btrfs /home --subvol --name=home LABEL=aculos
bootloader --timeout=1
# The installer has no key to check the image with; the %post below switches to the signed reference
ostreecontainer --url=@IMAGE@ --transport=registry --no-signature-verification
xconfig --startxonboot   # a text-mode install would make the text console the default (greetd would not start)
poweroff

%post --log=/var/log/aculos-vm-ks-post.log
set -x
# Updates inside the VM are checked like on the host (the image's own rule in /etc/containers/policy.json)
bootc switch --mutate-in-place --enforce-container-sigpolicy --transport registry @IMAGE@
# In a bootc system / is composefs and is not remounted: its fstab line would make systemd-remount-fs fail
awk '$2 != "/"' /etc/fstab > /etc/fstab.new && mv /etc/fstab.new /etc/fstab
# zsh, as the image sets for new users (the installer may not read /etc/default/useradd)
usermod -s /usr/bin/zsh aculos
# Straight to the desktop: greetd starts niri for "aculos" once at boot, then the greeter as usual
cat >> /etc/greetd/config.toml <<'CONF'

# Disposable VM (aculos-vm): automatic login
[initial_session]
command = "niri-session"
user = "aculos"
CONF
# The keyring opens without a password: the automatic login cannot unlock it, and it would ask for one at every
# start (a plain keyring, as fits a throwaway VM)
install -d -m 700 -o aculos -g aculos /var/home/aculos/.local /var/home/aculos/.local/share \
    /var/home/aculos/.local/share/keyrings
printf 'login' > /var/home/aculos/.local/share/keyrings/default
printf '[keyring]\ndisplay-name=Login\nctime=0\nmtime=0\nlock-on-idle=false\nlock-after=false\n' \
    > /var/home/aculos/.local/share/keyrings/login.keyring
chown aculos:aculos /var/home/aculos/.local/share/keyrings/*
chmod 600 /var/home/aculos/.local/share/keyrings/*
ls -la /var/home/aculos/.local/share/keyrings
# A VM never suspends: Noctalia's idle rule would, and the virtual 3D screen stays dark after waking up
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
# The host's shared folder (virtiofs tag "host"), when the VM has one; systemd makes the mount point
echo 'host /var/home/aculos/Host virtiofs defaults,nofail,x-systemd.device-timeout=5s 0 0' >> /etc/fstab
# What the host gives an aculOs VM (aculos-vm, virtiofs tag "seed", read only): its dotfiles, its theme and the
# script that applies them at the first login (first-login, from aculos-vm: so it can change without a new base)
echo 'seed /run/aculos-vm-seed virtiofs ro,nofail,x-systemd.device-timeout=5s 0 0' >> /etc/fstab
mkdir -p /etc/systemd/user
cat > /etc/systemd/user/aculos-vm-dotfiles.service <<'UNIT'
[Unit]
Description=Disposable VM: the host's dotfiles, at the first login
ConditionPathExists=/run/aculos-vm-seed/first-login
Before=niri.service

[Service]
Type=oneshot
ExecStart=/bin/bash /run/aculos-vm-seed/first-login dotfiles
TimeoutStartSec=5min

[Install]
WantedBy=niri.service
UNIT
cat > /etc/systemd/user/aculos-vm-theme.service <<'UNIT'
[Unit]
Description=Disposable VM: the host's theme, once Noctalia is up
ConditionPathExists=/run/aculos-vm-seed/first-login
After=noctalia.service

[Service]
Type=oneshot
ExecStart=/bin/bash /run/aculos-vm-seed/first-login theme

[Install]
WantedBy=noctalia.service
UNIT
systemctl --global enable aculos-vm-dotfiles.service aculos-vm-theme.service
# Every VM made from this base gets its own machine id at its first boot
truncate -s 0 /etc/machine-id
%end
