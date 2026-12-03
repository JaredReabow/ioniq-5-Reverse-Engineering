#!/bin/sh
#
# Radxa target wrapper for au-slot-ctl.sh.
# Accepts one POSIX shell snippet, sends it on stdin to root@10.42.0.1, and
# runs /bin/sh -s there over a strict public-key-only SSH connection.
#

set -u

TARGET=root@10.42.0.1
REMOTE_COMMAND='/bin/sh -s'

usage() {
    cat <<'EOF'
Usage:
  au-slot-target-run-ssh.sh 'POSIX shell snippet'

Required environment:
  AU_TARGET_KNOWN_HOSTS  Dedicated known_hosts file for 10.42.0.1
  AU_TARGET_IDENTITY     Dedicated private key, mode 0400 or 0600

The target is fixed at root@10.42.0.1. No password, interactive, alternate
host, or local-shell fallback is available.
EOF
}

die() {
    _die_rc=$1
    shift
    printf 'au-slot-target-run-ssh: %s\n' "$*" >&2
    exit "$_die_rc"
}

require_regular_readable() {
    _rr_label=$1
    _rr_path=$2
    case "$_rr_path" in
        /*) ;;
        *) die 65 "$_rr_label must be an absolute path" ;;
    esac
    case "$_rr_path" in
        *'
'*) die 65 "$_rr_label contains a newline" ;;
    esac
    [ ! -L "$_rr_path" ] || die 65 "$_rr_label must not be a symlink"
    [ -f "$_rr_path" ] || die 65 "$_rr_label must be a regular file"
    [ -r "$_rr_path" ] || die 65 "$_rr_label is not readable"
    [ -s "$_rr_path" ] || die 65 "$_rr_label is empty"
}

mode_of() {
    if _mode=$(stat -c '%a' "$1" 2>/dev/null); then
        printf '%s\n' "$_mode"
    elif _mode=$(stat -f '%Lp' "$1" 2>/dev/null); then
        printf '%s\n' "$_mode"
    else
        return 1
    fi
}

[ "$#" -eq 1 ] || {
    usage >&2
    exit 64
}
[ -n "$1" ] || die 64 "shell snippet must not be empty"
case "$1" in
    -*) die 64 "options are not supported; pass one shell snippet" ;;
esac

KNOWN_HOSTS=${AU_TARGET_KNOWN_HOSTS:-}
IDENTITY=${AU_TARGET_IDENTITY:-}
[ -n "$KNOWN_HOSTS" ] || die 64 "AU_TARGET_KNOWN_HOSTS is required"
[ -n "$IDENTITY" ] || die 64 "AU_TARGET_IDENTITY is required"

require_regular_readable "AU_TARGET_KNOWN_HOSTS" "$KNOWN_HOSTS"
require_regular_readable "AU_TARGET_IDENTITY" "$IDENTITY"

KNOWN_MODE=$(mode_of "$KNOWN_HOSTS") ||
    die 65 "cannot read known_hosts mode"
IDENTITY_MODE=$(mode_of "$IDENTITY") ||
    die 65 "cannot read identity mode"

KNOWN_BITS=$((0$KNOWN_MODE))
[ $((KNOWN_BITS & 022)) -eq 0 ] ||
    die 65 "known_hosts must not be group- or world-writable"

case "$IDENTITY_MODE" in
    400|600|0400|0600) ;;
    *) die 65 "identity mode must be 0400 or 0600" ;;
esac

SSH_BIN=$(command -v ssh 2>/dev/null) ||
    die 66 "ssh executable is unavailable"

printf '%s\n' "$1" |
    "$SSH_BIN" \
        -F /dev/null \
        -T \
        -o BatchMode=yes \
        -o IdentitiesOnly=yes \
        -o IdentityAgent=none \
        -o "IdentityFile=$IDENTITY" \
        -o StrictHostKeyChecking=yes \
        -o "UserKnownHostsFile=$KNOWN_HOSTS" \
        -o GlobalKnownHostsFile=/dev/null \
        -o UpdateHostKeys=no \
        -o PasswordAuthentication=no \
        -o KbdInteractiveAuthentication=no \
        -o ChallengeResponseAuthentication=no \
        -o PubkeyAuthentication=yes \
        -o PreferredAuthentications=publickey \
        -o ForwardAgent=no \
        -o RequestTTY=no \
        -o ConnectTimeout=10 \
        -o ServerAliveInterval=5 \
        -o ServerAliveCountMax=2 \
        -o ConnectionAttempts=1 \
        -o ControlMaster=no \
        -o ControlPath=none \
        -o ProxyCommand=none \
        -o ProxyJump=none \
        -o CanonicalizeHostname=no \
        -o VerifyHostKeyDNS=no \
        "$TARGET" "$REMOTE_COMMAND"
exit $?
