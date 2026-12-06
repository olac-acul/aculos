# Base disk of the disposable VMs (aculos-vm base): Fedora Workstation, unattended. @RELEASE@ is the release of
# the host and @TREE@ the mirror it chose (one for the whole install), both filled in by aculos-vm.
text
lang it_IT.UTF-8
keyboard it
timezone Europe/Rome --utc
network --bootproto=dhcp --hostname=fedora-vm
url --url=@TREE@
repo --name=updates --mirrorlist=https://mirrors.fedoraproject.org/mirrorlist?repo=updates-released-f@RELEASE@&arch=x86_64
rootpw --lock
user --name=fedora --password=fedora --plaintext --groups=wheel
zerombr
clearpart --all --initlabel --disklabel=gpt
autopart --type=btrfs --noswap
bootloader --timeout=1
firstboot --disable
xconfig --startxonboot   # a text-mode install would make the text console the default
poweroff

%packages
@^workstation-product-environment
spice-vdagent
qemu-guest-agent
-gnome-initial-setup
-gnome-tour
%end

%post --erroronfail
# Straight to the desktop: automatic login, no lock, no blank screen
cat > /etc/gdm/custom.conf <<'CONF'
[daemon]
AutomaticLoginEnable=True
AutomaticLogin=fedora
CONF
mkdir -p /etc/dconf/db/local.d
cat > /etc/dconf/db/local.d/00-disposable-vm <<'CONF'
[org/gnome/desktop/session]
idle-delay=uint32 0
[org/gnome/desktop/screensaver]
lock-enabled=false
[org/gnome/desktop/input-sources]
sources=[('xkb', 'it')]
CONF
dconf update
# The host's shared folder (virtiofs tag "host"), when the VM has one
mkdir -p /home/fedora/Host
chown fedora:fedora /home/fedora/Host
echo 'host /home/fedora/Host virtiofs defaults,nofail,x-systemd.device-timeout=5s 0 0' >> /etc/fstab
# Every VM made from this base gets its own machine id at its first boot
truncate -s 0 /etc/machine-id
%end
