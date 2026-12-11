# Clipboard helper for services/Clipboard.qml: every cliphist call of the
# shell goes through here, so all of them run under umask 077 (database files
# 600, folders 700) with the same fixed flags. Run with `sh`; paths and limits
# come as arguments, never inside a command string.
#
#   watch <db> <state file> <max items> <max images> <images 1|0> <honour clear 1|0> <temp dir>
#       One clipboard event, run by `wl-paste --watch` (CLIPBOARD_STATE set,
#       the offered data on stdin). Prints one line about it on stdout:
#       `<action> state=… bytes=… type=…`, never the content.
#   list <db>                         cliphist's list, previews up to 400 characters
#   copy <db> <id> <mime type> <temp dir>
#   pin <history db> <pinned db> <id> <temp dir>
#   delete <db> <id>
#   wipe <db>
#   thumb <db> <id> <file>            an image entry's bytes into <file>
#   init <dir>...                     makes the folders (700) where missing
#   empty <dir>                       removes the files in <dir>
#   remove <file>...
#
# Clear rule (watch): a program "clears" the clipboard by offering text that
# is empty (0 bytes) or a single NUL byte (Chromium's Bitwarden extension
# writes "\u0000"). That removes the newest history entry, but only when it is
# the one the last event stored: after a password manager copy (`sensitive`,
# not stored) or a store cliphist skipped (too big, only whitespace, images
# off), the state file says "skipped" and a clear removes nothing. Copying a
# blank line is not a clear. A selection that is gone (`nil`: its program
# exited, or it was cleared) leaves the state file as it is and deletes
# nothing itself: Firefox/Zen clear (Bitwarden's "Clear clipboard") as `nil`
# followed by empty text, and the empty text must still find the copy.

set -u
umask 077

# The user's own cliphist settings (environment, ~/.config/cliphist/config)
# never change what the shell stores: every flag that matters is passed below
unset CLIPHIST_DB_PATH CLIPHIST_MAX_ITEMS CLIPHIST_MAX_DEDUPE_SEARCH \
    CLIPHIST_MIN_STORE_LENGTH CLIPHIST_PREVIEW_WIDTH CLIPHIST_CONFIG_PATH

tab=$(printf '\t')
# Image entries prune() deleted, for the event line
pruned=

# cliphist <db> <flags and command>...
ch() {
    db=$1
    shift
    cliphist -config-path= -db-path "$db" -max-dedupe-search 100 -min-store-length 0 "$@"
}

# The newest entry's id, or nothing (empty or missing database).
# A preview width of 1 keeps the output short.
newest() {
    ch "$1" -preview-width 1 list 2>/dev/null | head -n 1 | cut -f 1
}

# A temp file in <dir>, removed when the script ends
mktmp() {
    tmp=$(mktemp "$1/clip.XXXXXX") || exit 1
    trap 'rm -f "$tmp"' EXIT
}

watch() {
    db=$1 state=$2 max=$3 maximages=$4 images=$5 honour=$6 dir=$7
    ev=${CLIPBOARD_STATE:-data}
    # cliphist store reads it too ("clear" would delete its newest entry)
    unset CLIPBOARD_STATE
    mktmp "$dir"
    # wl-paste waits for this script; the data must be read either way
    cat >"$tmp"
    bytes=$(wc -c <"$tmp")
    type=-
    action=skipped
    record=skipped
    case $ev in
    sensitive | nil) ;;
    *)
        # The offered types of the selection now (wl-paste gave text/plain
        # on stdin when it is offered, else the first type)
        types=$(wl-paste --list-types 2>/dev/null)
        if printf '%s\n' "$types" | grep -q '^text/plain'; then
            type=text
            nonnul=$(tr -d '\000' <"$tmp" | head -c 1 | wc -c)
            if [ "$bytes" -eq 0 ] || { [ "$bytes" -eq 1 ] && [ "$nonnul" -eq 0 ]; }; then
                type=clear
                if [ "$honour" = 1 ]; then
                    last=$(cat "$state" 2>/dev/null)
                    top=$(newest "$db")
                    if [ -n "$top" ] && [ "$top" = "$last" ]; then
                        printf '%s\n' "$top" | ch "$db" delete && action=cleared
                    fi
                fi
            elif [ "$nonnul" -eq 0 ]; then
                # Only NUL bytes: never stored
                :
            else
                before=$(newest "$db")
                ch "$db" -max-items "$max" store <"$tmp"
                after=$(newest "$db")
                if [ -n "$after" ] && [ "$after" != "$before" ]; then
                    action=stored
                    record=$after
                fi
            fi
        else
            for t in image/png image/jpeg image/gif image/bmp image/tiff; do
                if printf '%s\n' "$types" | grep -qx "$t"; then
                    type=$t
                    break
                fi
            done
            if [ "$type" != - ] && [ "$images" = 1 ]; then
                if wl-paste --no-newline --type "$type" >"$tmp"; then
                    bytes=$(wc -c <"$tmp")
                    before=$(newest "$db")
                    [ "$bytes" -gt 0 ] && ch "$db" -max-items "$max" store <"$tmp"
                    after=$(newest "$db")
                    if [ -n "$after" ] && [ "$after" != "$before" ]; then
                        action=stored
                        record=$after
                        prune "$db" "$maximages"
                    fi
                fi
            fi
        fi
        ;;
    esac
    [ "$ev" = nil ] || printf '%s\n' "$record" >"$state"
    printf '%s state=%s bytes=%s type=%s%s\n' "$action" "$ev" "$bytes" "$type" "${pruned:+ pruned=$pruned}"
}

# Keeps the newest <n> image entries of <db>, deletes the older ones
prune() {
    old=$(ch "$1" -preview-width 1 list 2>/dev/null | grep -E "^[0-9]+$tab\\[\\[ binary data " | tail -n +"$(($2 + 1))")
    if [ -n "$old" ]; then
        printf '%s\n' "$old" | ch "$1" delete && pruned=$(printf '%s\n' "$old" | wc -l)
    fi
}

# Puts entry <id> on the clipboard. Fails (and copies nothing) when the entry
# is gone or empty, so a failed decode never sets an empty clipboard, which
# the clear rule would take for a program clearing it.
copy() {
    db=$1 id=$2 type=$3
    mktmp "$4"
    ch "$db" decode "$id" >"$tmp" || exit 1
    [ -s "$tmp" ] || exit 1
    wl-copy --type "$type" <"$tmp"
}

pin() {
    mktmp "$4"
    ch "$1" decode "$3" >"$tmp" || exit 1
    [ -s "$tmp" ] || exit 1
    # Pins are never trimmed
    ch "$2" -max-items 1000000000 store <"$tmp"
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case $cmd in
watch) watch "$@" ;;
list) ch "$1" -preview-width 400 list ;;
copy) copy "$@" ;;
pin) pin "$@" ;;
delete) printf '%s\n' "$2" | ch "$1" delete ;;
wipe) ch "$1" wipe ;;
thumb)
    if ! ch "$1" decode "$2" >"$3.part"; then
        rm -f "$3.part"
        exit 1
    fi
    mv -f "$3.part" "$3"
    ;;
init) mkdir -p "$@" ;;
empty)
    for f in "$1"/*; do
        if [ -f "$f" ]; then rm -f -- "$f"; fi
    done
    ;;
remove) rm -f -- "$@" ;;
*)
    echo "clipboard.sh: unknown command: $cmd" >&2
    exit 2
    ;;
esac
