# DroidVM

> **Your old Android phone is a 24/7 Linux server. One command, no root, zero cloud bill.**

[![CI](https://github.com/myselfshravan/droidvm/actions/workflows/ci.yml/badge.svg)](https://github.com/myselfshravan/droidvm/actions/workflows/ci.yml)
[![Live Demo](https://img.shields.io/badge/Live%20Demo-api.droidvm.dev-brightgreen)](https://api.droidvm.dev/status)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Platform](<https://img.shields.io/badge/Platform-Android%20(Termux)-blue>)](https://termux.dev)

---

## What is DroidVM?

DroidVM turns the phone in your drawer into a real, internet-facing server. One script sets up SSH, tmux, Python + uv, a full Ubuntu userland and a **public HTTPS endpoint through Cloudflare Tunnel**, all on a stock, unrooted Android phone running [Termux](https://termux.dev).

**Proof:** [`api.droidvm.dev/status`](https://api.droidvm.dev/status) is served from a phone sitting on a shelf at home: live memory, CPU and uptime, over HTTPS, through Cloudflare's edge.

## Why it's cool

- **An 8-core ARM64 box you already own.** Your old flagship beats a $5 VPS on cores and RAM, idles on a few watts, and has a built-in UPS (the battery).
- **Public HTTPS, no port forwarding, no static IP.** Cloudflare Tunnel dials *out* from the phone, so it works behind CGNAT, hostel Wi-Fi or mobile data.
- **No root, no flashing, no warranty void.** Stock Android plus Termux from F-Droid. Uninstall Termux and the phone is back to normal.
- **Private access from anywhere.** Tailscale puts the phone on your tailnet: `ssh -p 8022 you@100.x.x.x` from a café.
- **Real Linux.** `proot-distro` gives you a full Ubuntu for anything Termux doesn't package (cloudflared, apt tooling).

---

## Quick Start

```bash
# On your Android phone, inside Termux (F-Droid build):
curl -fsSL https://raw.githubusercontent.com/myselfshravan/droidvm/main/setup.sh | bash
```

Prompts read from your terminal, so the one-liner is fully interactive. Pick how far to go with `--level`:

```bash
curl -fsSL https://raw.githubusercontent.com/myselfshravan/droidvm/main/setup.sh | bash -s -- --level basic
```

| Level     | What you get                                                  |
| --------- | ------------------------------------------------------------- |
| `basic`   | base packages, SSH on :8022, tmux, Python + uv                |
| `private` | `basic` + Tailscale walkthrough (reach it from anywhere)      |
| `public`  | `basic` + Ubuntu (proot) + Cloudflare Tunnel (public HTTPS)   |
| `full`    | everything (default)                                          |

Or clone and run:

```bash
git clone https://github.com/myselfshravan/droidvm.git
cd droidvm
./setup.sh --help
./setup.sh --level full
```

The script is safe to re-run: it skips an existing Ubuntu install, an already-running `sshd`, existing aliases and an existing checkout. Logs go to `~/.droidvm/setup.log`.

### How the setup flows

```mermaid
flowchart LR
    A["curl | bash"] --> B[Pre-flight<br/>Termux, network, storage]
    B --> C[Base packages<br/>openssh, tmux, python, proot-distro]
    C --> D[SSH :8022 + tmux + uv]
    D -->|private / full| E[Tailscale<br/>private VPN]
    D -->|public / full| F[Ubuntu via proot]
    F --> G[cloudflared tunnel<br/>DNS route + tmux session]
    E --> H[Done: ssh / https]
    G --> H
```

### Run the tests

The installer's logic (level selection, argument parsing, pipe-safe prompts, storage check) is covered by an offline test suite that runs on any machine with bash:

```bash
bash tests/setup_test.sh
shellcheck -x setup.sh tests/setup_test.sh
```

CI runs both on every push and PR.

---

## What You Get

### Access Methods

| Method                | Use Case          | Example                        |
| --------------------- | ----------------- | ------------------------------ |
| **Local WiFi**        | Same network      | `ssh -p 8022 user@192.168.1.x` |
| **Tailscale VPN**     | Private, anywhere | `ssh -p 8022 user@100.x.x.x`   |
| **Cloudflare Tunnel** | Public internet   | `https://api.yourdomain.dev`   |

### Example: Status API

You can build a simple monitoring API:

```bash
curl https://api.droidvm.dev/status
```

Returns real-time info like memory usage, CPU cores, uptime, etc.

---

## Architecture

```mermaid
graph TD
    Internet[Internet]

    subgraph Cloudflare["Cloudflare Tunnel"]
        CF_API["api.droidvm.dev → localhost:8000"]
    end

    subgraph Proot["proot-distro (Ubuntu)"]
        Cloudflared["cloudflared"]
    end

    subgraph Termux["Termux Environment"]
        SSH["SSH<br/>Port 8022"]
        Python["Python<br/>FastAPI"]
        Tmux["tmux<br/>Sessions"]
    end

    subgraph Android["Android OS (Stock, No Root)"]
        Phone["Physical Device"]
    end

    Internet --> Cloudflare
    Cloudflare --> Proot
    Proot --> Termux
    Termux --> Android

    style Internet fill:#0d47a1,stroke:#1565c0,color:#ffffff
    style Cloudflare fill:#e65100,stroke:#ef6c00,color:#ffffff
    style Proot fill:#4a148c,stroke:#6a1b9a,color:#ffffff
    style Termux fill:#1b5e20,stroke:#2e7d32,color:#ffffff
    style Android fill:#b71c1c,stroke:#c62828,color:#ffffff
```

Traffic flows: Internet → Cloudflare Tunnel → cloudflared (running in Ubuntu proot) → Services in Termux → Android OS

---

## Requirements

### Hardware

- Android phone (Android 7+, tested on Android 14)
- ARM64 architecture (most modern phones)
- WiFi connection

### Software

- [Termux](https://f-droid.org/packages/com.termux/) (F-Droid version - Play Store version is outdated)
- Battery optimization **DISABLED** for Termux (important for keeping services running)
- (Optional) Cloudflare account for public domains
- (Optional) Tailscale account for private VPN

---

## Use Cases

- **Personal API server** - Host simple REST APIs
- **Webhook receiver** - GitHub, Stripe, Discord webhooks
- **Home automation** - Control IoT devices
- **Learning platform** - Practice Linux, networking, DevOps hands-on
- **File server** - Simple file sharing on your network

---

## Limitations

Due to Android/Termux sandboxing, some system info is unavailable:

**Not Available:**

- Battery info (can't access `/sys/class/power_supply`)
- CPU frequency (can't read kernel freq info)
- Network I/O counters (permission denied)
- Direct hardware sensor access (without Termux:API)

**Works Fine:**

- Memory usage (total, available, used)
- Process listing
- tmux session management
- Disk usage
- Network connectivity
- Running web servers

---

## Tech Stack

```yaml
Base: Android (stock, no root) + Termux
Linux: proot-distro with Ubuntu
Python: 3.12 with uv package manager
Server: Uvicorn (if running Python APIs)
Session: tmux
SSH: OpenSSH (port 8022)
VPN: Tailscale (optional)
Tunnel: Cloudflare Tunnel (optional)
```

**Note:** If using FastAPI, stick with Pydantic v1.x to avoid Rust compilation requirements on ARM.

---

## Documentation

- [Technical Context](docs/DROIDVM_CONTEXT.md) - Deep dive into the architecture
- [Open Source Plan](docs/OPEN_SOURCE_PLAN.md) - Project structure and plans
- [Project Summary](docs/PROJECT_SUMMARY.md) - High-level overview
- [Cloudflare Tunnel Guide](docs/context_cloudflare.md) - Setting up public domains
- [ngrok Setup Guide](docs/context_ngrok.md) - Alternative public access method

---

## Learn More About Termux

- [Termux Wiki](https://wiki.termux.com/wiki/Main_Page) - Official documentation
- [Termux:API](https://wiki.termux.com/wiki/Termux:API) - Access Android APIs from command line
- [What is Termux?](https://www.reddit.com/r/termux/comments/zi8j6p/what_is_termux_i_came_across_this_and_dont_know/) - Reddit discussion explaining Termux and all its potential.

---

## Contributing

Contributions welcome:

- Bug fixes
- Documentation improvements
- Testing on different devices
- Sharing your setup

Please open an issue or submit a PR.

---

## License

MIT License - See [LICENSE](LICENSE) file.

---

## Acknowledgments

- [Termux](https://termux.dev) - Terminal emulator for Android
- [Cloudflare](https://cloudflare.com) - Tunnel and DNS services
- [Tailscale](https://tailscale.com) - Zero-config VPN
- [FastAPI](https://fastapi.tiangolo.com) - Modern Python web framework
- [proot-distro](https://github.com/termux/proot-distro) - Linux distributions in Termux

---

## Why I Built This

Had an old phone lying around and wanted to see if I could actually run a web server on it and access it from the internet. Turns out you can.

The phone now sits at home, connected to WiFi and power, running a simple status API. It's not replacing a real server anytime soon, but it's satisfying to have built it. Learned a lot about SSH, tunneling, and working within Android's sandboxing limitations.

It was fun building this :)

---

_Built by [@myselfshravan](https://github.com/myselfshravan)_
