#!/usr/bin/env bash
# Offline tests for setup.sh helpers. Runs on any bash (Linux/macOS), no Termux needed.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/setup.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0
check() {
    local name=$1 expected=$2 actual=$3
    if [[ "$expected" == "$actual" ]]; then
        pass=$((pass + 1)); echo "ok   - $name"
    else
        fail=$((fail + 1)); echo "FAIL - $name"; echo "       expected: $expected"; echo "       actual:   $actual"
    fi
}

# Sourcing must not run the installer.
out=$(bash -c "source '$SCRIPT'; echo sourced-only" 2>&1)
check "sourcing does not run main" "sourced-only" "$out"

# shellcheck source=setup.sh
source "$SCRIPT"
set +e

check "basic level steps" \
    "setup_base_packages setup_ssh setup_tmux setup_python setup_droidvm_tools" \
    "$(steps_for_level basic)"
check "private level adds tailscale" \
    "setup_base_packages setup_ssh setup_tmux setup_python setup_tailscale_guide setup_droidvm_tools" \
    "$(steps_for_level private)"
check "public level adds ubuntu + tunnel" \
    "setup_base_packages setup_ssh setup_tmux setup_python setup_proot_ubuntu setup_cloudflared setup_droidvm_tools" \
    "$(steps_for_level public)"
check "full level runs all 8 steps" "8" "$(steps_for_level full | wc -w | tr -d ' ')"

check "--level public parses" "public" "$(parse_args --level public; echo "$LEVEL")"
check "--level=private parses" "private" "$(parse_args --level=private; echo "$LEVEL")"
check "default level is full" "full" "$(parse_args; echo "$LEVEL")"
(parse_args --level bogus) > /dev/null 2>&1
check "invalid level exits 2" "2" "$?"
(parse_args --wat) > /dev/null 2>&1
check "unknown flag exits 2" "2" "$?"

bash "$SCRIPT" --help > "$TMP/help" 2>&1
check "--help exits 0" "0" "$?"
check "--help prints usage" "1" "$(grep -c '^Usage: ./setup.sh' "$TMP/help")"

# curl | bash path: script arrives on stdin, BASH_SOURCE is empty -> main runs.
bash -s -- --help < "$SCRIPT" > "$TMP/piped" 2>&1
check "piped (curl | bash) mode reaches main" "1" "$(grep -c '^Usage: ./setup.sh' "$TMP/piped")"

gb=$(free_gb)
[[ "$gb" =~ ^[0-9]+$ ]] && is_int=yes || is_int=no
check "free_gb prints an integer" "yes" "$is_int"

# Regression: prompts read from the terminal, never from stdin (which is the
# script itself under curl | bash).
printf 'my-tunnel\n' > "$TMP/tty"
result=$(printf 'next-script-line\n' | {
    # shellcheck disable=SC2034  # read by ask() in setup.sh
    TTY="$TMP/tty"
    answer=""
    ask answer "Tunnel name: " 2> /dev/null
    IFS= read -r rest
    echo "$answer|$rest"
})
check "ask reads the tty and leaves stdin untouched" "my-tunnel|next-script-line" "$result"

echo
echo "$pass passed, $fail failed"
[[ $fail -eq 0 ]]
