<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="system_files/usr/share/aculos/logo/aculos-logo.svg">
    <img src="system_files/usr/share/aculos/logo/aculos-logo-light.svg" alt="aculOs" width="360">
  </picture>
</p>

# aculOs

A personal, immutable Linux desktop built as a [bootc](https://bootc-dev.github.io/bootc/) image on top of
[Universal Blue](https://universal-blue.org/) `base-main` (Fedora). Made for a ThinkPad X1 Carbon Gen 11, with the
[niri](https://github.com/YaLTeR/niri) scrolling compositor and the [Noctalia](https://github.com/noctalia-dev/noctalia-shell) shell.

It is a personal project: choices follow one person's use and may change at any time.

## What's inside

- niri + Noctalia, with noctalia-greeter on greetd
- `aculos` command for everyday tasks; every command and keyboard shortcut in one list, shown in the aculOs
  panel (Mod+?), in the launcher (Mod+Space) and by `aculos commands`; `aculos theme` switches
  between three desktop themes (squared, rounded, blue-dos) across Noctalia, niri, kitty, GTK apps and Firefox
- Safe daily updates: not on a metered network or a low battery; the notification lists what changes, and if the
  graphical login does not come up after an update the previous image comes back by itself; the same signed image
  is on two registries, GHCR and Quay, and `aculos update source` switches between them
- `aculos doctor`: a health check (image and updates, local changes to /etc, failed services, journal errors, disks,
  battery); `aculos report` writes it to a file and sends it to one of your devices; `aculos firmware` for BIOS and
  device firmware through LVFS
- Screen tools (`aculos capture`): text by OCR, QR codes, colors, annotated screenshots; `aculos portal` signs in
  to Wi-Fi login pages even with a VPN exit node on; password manager, chats and notifications are hidden from
  screen sharing
- A drop-down terminal (`aculos dropdown`, Mod+Shift+Return) that slides down from the top and keeps its session,
  in the color of the window borders; it can start on a new note in micro, in a notes folder, and ask for its name
  when micro closes; with nirius, keys can go to an app's window if it is open instead
  of opening another one
- Laptop tuning: fingerprint login, battery charge thresholds, tuned power profiles, zram
- Tailscale, Syncthing, rootless Podman, snapshots of `/var/home` with snapper
- `aculos-agent`: coding agents (pi, Claude Code, Codex) in a sandboxed container, with OpenSnitch asking before
  every outbound connection
- `aculos-vm`: disposable VMs, Fedora Workstation or aculOs itself (to try changes from scratch), made, duplicated,
  renamed and deleted in a second from the "Virtual machines" panel (layers over one base installed unattended), with
  a shared folder and, for Fedora, a shared clipboard; closing the window shuts the VM down, all as your user (libvirt
  session mode)
- Open source apps only (Claude Code, if used, runs only inside the agent box)

## Install

From any bootc or Fedora Atomic system:

```bash
sudo bootc switch ghcr.io/olac-acul/aculos:latest
```

Images are built daily by GitHub Actions and signed with cosign; each one is also copied, with the same digest and
signed there too, to `quay.io/olac-acul/aculos`:

```bash
cosign verify --key cosign.pub ghcr.io/olac-acul/aculos:latest
cosign verify --key cosign.pub quay.io/olac-acul/aculos:latest
```

## Credits

- [Universal Blue image template](https://github.com/ublue-os/image-template), which this repository starts from
- [niri](https://github.com/YaLTeR/niri), [Noctalia](https://github.com/noctalia-dev/noctalia-shell) and
  [Terra](https://terra.fyralabs.com/) for packages not in Fedora
- The blue-dos theme is inspired by Hyprland-Desktop-Viola-Blu from
  [RiccardoPP/dotfiles](https://github.com/RiccardoPP/dotfiles) (MIT, Copyright (c) 2024 Riccardo Palombo)

## License

Apache-2.0, like the Universal Blue template.
