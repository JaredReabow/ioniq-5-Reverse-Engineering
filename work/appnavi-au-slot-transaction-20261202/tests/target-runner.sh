#!/bin/sh
set -eu

BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
WRAPPER="$BASE/bin/au-slot-target-run-ssh.sh"
TMPROOT=$(mktemp -d "${TMPDIR:-/tmp}/au-slot-target-run-tests.XXXXXX")
trap 'rm -rf "$TMPROOT"' EXIT HUP INT TERM

PASS=0
WRAP_RC=0

ok() {
    PASS=$((PASS + 1))
    printf 'PASS %s\n' "$1"
}

fail() {
    printf 'FAIL %s\n' "$1" >&2
    exit 1
}

sha() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

mode_of() {
    if stat -c '%a' "$1" >/dev/null 2>&1; then
        stat -c '%a' "$1"
    else
        stat -f '%Lp' "$1"
    fi
}

mkdir -p "$TMPROOT/bin"
cat >"$TMPROOT/bin/ssh" <<'EOF'
#!/bin/sh
set -u
: >"${STUB_ARGV:?}"
printf 'argc=%s\n' "$#" >>"$STUB_ARGV"
i=0
for arg do
    i=$((i + 1))
    printf 'arg%s=<%s>\n' "$i" "$arg" >>"$STUB_ARGV"
done
cat >"${STUB_STDIN:?}"
printf 'stub stdout\n'
printf 'stub stderr\n' >&2
exit "${STUB_RC:-0}"
EOF
chmod 755 "$TMPROOT/bin/ssh"

new_case() {
    CASE=$1
    mkdir -p "$CASE"
    printf '10.42.0.1 ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFixture\n' \
        >"$CASE/known_hosts"
    printf 'fixture-private-key\n' >"$CASE/id_ed25519"
    chmod 600 "$CASE/known_hosts" "$CASE/id_ed25519"
    KNOWN="$CASE/known_hosts"
    IDENTITY="$CASE/id_ed25519"
    STUB_ARGV="$CASE/argv"
    STUB_STDIN="$CASE/stdin"
    STUB_RC=0
}

invoke() {
    _case=$1
    shift
    if AU_TARGET_KNOWN_HOSTS="${KNOWN:-}" \
        AU_TARGET_IDENTITY="${IDENTITY:-}" \
        STUB_ARGV="${STUB_ARGV:-}" \
        STUB_STDIN="${STUB_STDIN:-}" \
        STUB_RC="${STUB_RC:-0}" \
        PATH="$TMPROOT/bin:$PATH" \
        "$WRAPPER" "$@" >"$_case/stdout" 2>"$_case/stderr"; then
        WRAP_RC=0
    else
        WRAP_RC=$?
    fi
}

write_expected_argv() {
    _expected=$1
    _args=$2
    : >"$_args"
    {
        printf '<%s>\n' -F
        printf '<%s>\n' /dev/null
        printf '<%s>\n' -T
        printf '<%s>\n' -o
        printf '<%s>\n' BatchMode=yes
        printf '<%s>\n' -o
        printf '<%s>\n' IdentitiesOnly=yes
        printf '<%s>\n' -o
        printf '<%s>\n' IdentityAgent=none
        printf '<%s>\n' -o
        printf '<%s>\n' "IdentityFile=$IDENTITY"
        printf '<%s>\n' -o
        printf '<%s>\n' StrictHostKeyChecking=yes
        printf '<%s>\n' -o
        printf '<%s>\n' "UserKnownHostsFile=$KNOWN"
        printf '<%s>\n' -o
        printf '<%s>\n' GlobalKnownHostsFile=/dev/null
        printf '<%s>\n' -o
        printf '<%s>\n' UpdateHostKeys=no
        printf '<%s>\n' -o
        printf '<%s>\n' PasswordAuthentication=no
        printf '<%s>\n' -o
        printf '<%s>\n' KbdInteractiveAuthentication=no
        printf '<%s>\n' -o
        printf '<%s>\n' ChallengeResponseAuthentication=no
        printf '<%s>\n' -o
        printf '<%s>\n' PubkeyAuthentication=yes
        printf '<%s>\n' -o
        printf '<%s>\n' PreferredAuthentications=publickey
        printf '<%s>\n' -o
        printf '<%s>\n' ForwardAgent=no
        printf '<%s>\n' -o
        printf '<%s>\n' RequestTTY=no
        printf '<%s>\n' -o
        printf '<%s>\n' ConnectTimeout=10
        printf '<%s>\n' -o
        printf '<%s>\n' ServerAliveInterval=5
        printf '<%s>\n' -o
        printf '<%s>\n' ServerAliveCountMax=2
        printf '<%s>\n' -o
        printf '<%s>\n' ConnectionAttempts=1
        printf '<%s>\n' -o
        printf '<%s>\n' ControlMaster=no
        printf '<%s>\n' -o
        printf '<%s>\n' ControlPath=none
        printf '<%s>\n' -o
        printf '<%s>\n' ProxyCommand=none
        printf '<%s>\n' -o
        printf '<%s>\n' ProxyJump=none
        printf '<%s>\n' -o
        printf '<%s>\n' CanonicalizeHostname=no
        printf '<%s>\n' -o
        printf '<%s>\n' VerifyHostKeyDNS=no
        printf '<%s>\n' root@10.42.0.1
        printf '<%s>\n' '/bin/sh -s'
    } >"$_args"
    _count=$(wc -l <"$_args" | tr -d ' ')
    {
        printf 'argc=%s\n' "$_count"
        _i=0
        while IFS= read -r _line; do
            _i=$((_i + 1))
            printf 'arg%s=%s\n' "$_i" "$_line"
        done <"$_args"
    } >"$_expected"
}

# Exact argv, stdin, stdout/stderr and remote status.
new_case "$TMPROOT/success"
SNIPPET='printf "literal %s $HOME `uname` $(id)\n"
set -u'
STUB_RC=37
KNOWN_SHA=$(sha "$KNOWN")
IDENTITY_SHA=$(sha "$IDENTITY")
 invoke "$CASE" "$SNIPPET"
[ "$WRAP_RC" -eq 37 ] || fail "remote rc was not preserved"
[ "$(cat "$CASE/stdout")" = "stub stdout" ] || fail "stdout not preserved"
[ "$(cat "$CASE/stderr")" = "stub stderr" ] || fail "stderr not preserved"
printf '%s\n' "$SNIPPET" >"$CASE/snippet.expected"
cmp -s "$CASE/snippet.expected" "$STUB_STDIN" || fail "snippet stdin changed"
write_expected_argv "$CASE/argv.expected" "$CASE/argv.lines"
cmp -s "$CASE/argv.expected" "$STUB_ARGV" || fail "ssh argv mismatch"
[ "$(sha "$KNOWN")" = "$KNOWN_SHA" ] || fail "known_hosts was mutated"
[ "$(sha "$IDENTITY")" = "$IDENTITY_SHA" ] || fail "identity was mutated"
ok "exact SSH argv, raw stdin and remote output/status are preserved"

# Argument shape and empty snippets are refused before SSH.
new_case "$TMPROOT/noargs"
invoke "$CASE"
[ "$WRAP_RC" -eq 64 ] || fail "zero args exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "zero args invoked ssh"

new_case "$TMPROOT/twoargs"
invoke "$CASE" one two
[ "$WRAP_RC" -eq 64 ] || fail "two args exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "two args invoked ssh"

new_case "$TMPROOT/empty"
invoke "$CASE" ''
[ "$WRAP_RC" -eq 64 ] || fail "empty snippet exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "empty snippet invoked ssh"

new_case "$TMPROOT/option"
invoke "$CASE" --help
[ "$WRAP_RC" -eq 64 ] || fail "option-like arg exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "option-like arg invoked ssh"
ok "argument count and empty snippet are rejected without SSH"

# Missing and malformed configuration is rejected before SSH.
new_case "$TMPROOT/no-known-env"
KNOWN=
invoke "$CASE" true
[ "$WRAP_RC" -eq 64 ] || fail "missing known_hosts env exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "missing known_hosts env invoked ssh"

new_case "$TMPROOT/no-id-env"
IDENTITY=
invoke "$CASE" true
[ "$WRAP_RC" -eq 64 ] || fail "missing identity env exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "missing identity env invoked ssh"

new_case "$TMPROOT/relative-known"
KNOWN=relative-known-hosts
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "relative known_hosts exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "relative known_hosts invoked ssh"

new_case "$TMPROOT/relative-id"
IDENTITY=relative-id
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "relative identity exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "relative identity invoked ssh"
ok "missing and relative configuration paths are rejected"

# Symlinks, directories, empty files and insecure modes are rejected.
new_case "$TMPROOT/id-symlink"
mv "$IDENTITY" "$CASE/real-id"
ln -s "$CASE/real-id" "$IDENTITY"
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "identity symlink exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "identity symlink invoked ssh"

new_case "$TMPROOT/id-directory"
rm -f "$IDENTITY"
mkdir "$IDENTITY"
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "identity directory exit $WRAP_RC"

new_case "$TMPROOT/id-mode"
chmod 644 "$IDENTITY"
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "identity mode exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "insecure identity invoked ssh"

new_case "$TMPROOT/knowledge-symlink"
mv "$KNOWN" "$CASE/real-known"
ln -s "$CASE/real-known" "$KNOWN"
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "known_hosts symlink exit $WRAP_RC"

new_case "$TMPROOT/known-directory"
rm -f "$KNOWN"
mkdir "$KNOWN"
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "known_hosts directory exit $WRAP_RC"

new_case "$TMPROOT/knowledge-mode"
chmod 666 "$KNOWN"
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "known_hosts mode exit $WRAP_RC"
[ ! -e "$STUB_ARGV" ] || fail "insecure known_hosts invoked ssh"

new_case "$TMPROOT/empty-known"
: >"$KNOWN"
chmod 600 "$KNOWN"
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "empty known_hosts exit $WRAP_RC"

new_case "$TMPROOT/empty-file"
: >"$IDENTITY"
chmod 600 "$IDENTITY"
invoke "$CASE" true
[ "$WRAP_RC" -eq 65 ] || fail "empty identity exit $WRAP_RC"
ok "symlink, regular-file, emptiness and permission checks fail closed"

printf 'ALL TARGET-RUNNER TESTS PASSED (%s)\n' "$PASS"
