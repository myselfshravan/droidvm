# Launch post drafts

## X / Twitter

My old Android phone is now a public web server.

No root. No port forwarding. No cloud bill.

`curl ... | bash` in Termux and you get SSH, tmux, Python, a full Ubuntu, and a public HTTPS URL through Cloudflare Tunnel.

Live, served from a phone on my shelf: https://api.droidvm.dev/status

Open source: https://github.com/myselfshravan/droidvm

## LinkedIn

**I turned the phone in my drawer into a 24/7 internet-facing server. One command, no root.**

Old flagships are 8-core ARM64 machines with gigabytes of RAM, a built-in battery backup and a power draw of a few watts. That's more than a $5 VPS, and we throw them in drawers.

DroidVM is one script that turns that phone into a home server:

- SSH on :8022, tmux sessions that survive disconnects, Python with uv
- Full Ubuntu userland via proot-distro, still no root
- Public HTTPS through Cloudflare Tunnel: no static IP, no port forwarding, works behind CGNAT
- Private access from anywhere over Tailscale
- `--level basic|private|public|full`, so you go as far as you want

It's live right now: https://api.droidvm.dev/status serves real memory, CPU and uptime stats straight off the phone.

Along the way I learned how Android sandboxes Termux, why `curl | bash` installers must read prompts from `/dev/tty`, and how outbound tunnels make "home server" possible on any network.

Code (MIT): https://github.com/myselfshravan/droidvm

#Android #Linux #SelfHosting #Cloudflare #HomeLab #OpenSource
