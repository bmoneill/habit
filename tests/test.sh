#!/usr/bin/env bash

# Tests habit with a temporary home directory. Set HABIT to test another copy.

tests="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)" || exit 1
trap 'rm -rf "$tmp"' EXIT
total=0
failed=0
xdg=""

mkdir -p "$tmp/bin" "$tmp/files" "$tmp/home/.config" "$tmp/xdg"
cp "${HABIT:-$tests/../habit}" "$tmp/bin/habit" || exit 1
cat > "$tmp/bin/cmd" <<'END'
#!/bin/sh
printf '[%s]' "${0##*/}" "$@" > "$RAN"
exit "${CODE:-0}"
END
for name in cm cmdx c.d CMD 1 unlisted; do
    cp "$tmp/bin/cmd" "$tmp/bin/$name" 2> /dev/null
done
chmod 755 "$tmp/bin/"*
cd "$tmp/files" || exit 1

config() {
    printf '%s\n' "$@" > "$tmp/home/.config/habits.csv"
}

# run ANSWER ARGS...: run habit with ARGS and type ANSWER at its terminal
run() {
    local answer="$1"
    shift
    rm -f "$tmp/ran" "$tmp/screen"
    SCREEN="$tmp/screen" python3 "$tests/terminal.py" "$answer" \
        env HOME="$tmp/home" XDG_CONFIG_HOME="$xdg" PATH="$tmp/bin:$PATH" \
        RAN="$tmp/ran" \
        "$tmp/bin/habit" "$@" > "$tmp/out" 2> "$tmp/err"
    status=$?
    if [ "$status" -eq 124 ]; then
        check "habit $* finishes" "" "timed out"
    fi
    out="$(cat "$tmp/out")"
    err="$(cat "$tmp/err")"
    ran="$(cat "$tmp/ran" 2> /dev/null)"
    screen="$(cat "$tmp/screen" 2> /dev/null)"
    messages="$(cat "$tmp/screen" "$tmp/out" "$tmp/err" 2> /dev/null | grep '^ - ')"
}

# check NAME EXPECTED ACTUAL
check() {
    total=$((total + 1))
    if [ "$2" != "$3" ]; then
        failed=$((failed + 1))
        echo "FAIL: $1"
        echo "    expected: $2"
        echo "    actual:   $3"
    fi
}

# Quoting
config "cmd,Check" "rm,Check"
run y cmd "a b" "" "*"
check "arguments are passed unchanged" "[cmd][a b][][*]" "$ran"
run y cmd "x;echo INJECTED" "\$HOME" "\$(echo no)"
check "arguments are not run as code" \
    "[cmd][x;echo INJECTED][\$HOME][\$(echo no)]" "$ran"
touch "a b" a b
run y rm "a b"
check "rm removes only the named file" "[a][b]" "$(printf '[%s]' *)"

# Matching
config "COMMAND,MESSAGE" "cmd,Check cmd" "cmdx,Check cmdx" "other,cmd"
run y cmd
check "longer command names do not match" " - Check cmd" "$messages"
run y cm
check "shorter command names do not match" "" "$messages"
run y c.d
check "the command is not a regex" "" "$messages"
run y CMD
check "matching is case-sensitive" "" "$messages"
run y "$tmp/bin/cmd"
check "an unlisted path runs silently" "[cmd]" "$ran$out$err"
config "$tmp/bin/cmd,Check path"
run y "$tmp/bin/cmd"
check "a listed path matches" " - Check path" "$messages"
config "$(printf ' \tcmd\t ,Check spaces, kept ')" "c md,No"
run y cmd
check "spaces around the name are ignored" " - Check spaces
 -  kept " "$messages"
config "1.0,No"
run y 1
check "names are not compared as numbers" "" "$messages"
config "$(printf 'cmd,One,Two\r')" "$(printf 'cmd\r')"
run y cmd
check "Windows line endings are ignored" " - One
 - Two
 - cmd" "$messages"
config "$(printf '\357\273\277cmd,Check')"
run y cmd
check "a byte order mark is ignored" " - Check" "$messages"

# Output
config "COMMAND,MESSAGE" "cmd,One,Two" "other,No" "cmd,\"Three\""
run y cmd
check "messages and prompt go to the terminal" "habit:
 - One
 - Two
 - \"Three\"
Did you address these concerns? (y/n): " "$screen"
check "stdout and stderr are left to the command" "" "$out$err"
config "cmd,Check"
run y sh -c 'habit cmd 2> /dev/null'
check "messages and prompt do not need stderr" "[cmd] habit:
 - Check
Did you address these concerns? (y/n): " "$ran $screen"

# Missing commands
config "missing,Check" "if,Check"
for name in missing if; do
    run y "$name"
    check "missing command '$name' is reported without a prompt" \
        "127 habit: '$name' not found." "$status $out$err$screen"
done
run y eval "exit 3"
check "builtins are found" "3 " "$status $err"
touch "$tmp/bin/plain"
for name in plain "$tmp/bin/plain"; do
    run y "$name"
    check "a file that is not executable returns 126" "126" "$status"
done

# Config file
run y unlisted
check "an unlisted command runs silently" "[unlisted]" "$ran$out$err"
chmod 000 "$tmp/home/.config/habits.csv"
run y cmd
check "an unreadable config file stops the command" "1 " "$status $ran"
check "an unreadable config file is reported" "yes" \
    "$(grep -q "^habit: cannot read" "$tmp/err" && echo yes)"
run y unlisted
check "an unreadable config file stops unlisted commands" "1 " "$status $ran"
chmod 644 "$tmp/home/.config/habits.csv"
rm "$tmp/home/.config/habits.csv"
run y cmd
check "a missing config file is silent" "[cmd]" "$ran$out$err"
echo "cmd,Check XDG" > "$tmp/xdg/habits.csv"
xdg="$tmp/xdg"
run y cmd
check "XDG_CONFIG_HOME is used" " - Check XDG" "$messages"
xdg=""

# Prompt
config "cmd,Check" "cat,Check"
run y cmd
check "y runs the command" "0 [cmd]" "$status $ran"
for answer in n Y yes ""; do
    run "$answer" cmd
    check "answer '$answer' stops the command" "1 " "$status $ran"
done
INPUT="data" run y cat
check "stdin is left to the command" "data" "$out"
TERMINAL=no run y cmd
check "no terminal stops the command" "1 " "$status $ran"
check "no terminal hides the messages" "" "$messages"
check "no terminal is reported" "yes" \
    "$(grep -q "^habit:.*no terminal" "$tmp/err" && echo yes)"
TERMINAL=no run y unlisted
check "an unlisted command needs no terminal" "0 [unlisted]" "$status $ran"

# Environment
config "printenv,Check"
export msg=kept response=kept settings_file=kept
for name in msg response settings_file; do
    run y printenv "$name"
    check "exported $name reaches the command" "kept" "$(tail -n 1 "$tmp/out")"
done
unset msg response settings_file

# Exit status
config "cmd,Check"
CODE=7 run y cmd
check "a listed command's status is returned" "7 [cmd]" "$status $ran"
CODE=7 run y unlisted
check "an unlisted command's status is returned" "7 [unlisted]" "$status $ran"

# Options
for option in -h --help; do
    run y "$option"
    check "$option prints help to stdout" "0 yes " \
        "$status $(grep -q habits.csv "$tmp/out" && echo yes) $err"
done
run y cmd --help
check "options after the command are passed on" "[cmd][--help]" "$ran"
run y -- cmd a
check "-- runs the command after it" "[cmd][a]" "$ran"
check "-- still shows the messages" " - Check" "$messages"
run y
check "no command prints usage to stderr" "1 yes " \
    "$status $(grep -q Usage "$tmp/err" && echo yes) $out"
run y --
check "-- alone prints usage to stderr" "1 yes " \
    "$status $(grep -q Usage "$tmp/err" && echo yes) $out"

echo "$((total - failed)) of $total checks passed"
[ "$failed" -eq 0 ]
