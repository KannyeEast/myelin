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
#   primary <mime type> <temp dir>    what the clipboard holds now (as that
#                                     type) onto the PRIMARY selection too,
#                                     before a Shift+Insert paste; exit 1
#                                     when nothing came, 3 when wl-copy
#                                     --primary failed
#   pin <history db> <pinned db> <id> <temp dir>
#                                     prints the pinned copy's id; fails when
#                                     cliphist didn't store it
#   unpin <history db> <pinned db> <id> <temp dir> <max items> <max images>
#                                     takes the entry off the pinned list; when
#                                     the history no longer has it, it goes
#                                     back there, on top (and stays pinned
#                                     when the history can't take it)
#   delete <db> <id>
#   wipe <db>
#   thumb <db> <id> <file>            an image entry's bytes into <file>
#   exists <path>...                  prints the paths that exist, one per line
#   init <dir>...                     makes the folders (700) where missing
#   empty <dir>                       removes the files in <dir>
#   remove <file>...
#
# Clear rule (watch): a program "clears" the clipboard by offering text that
# is empty (0 bytes) or a single NUL byte (Chromium's Bitwarden extension
# writes "\u0000"). That removes the newest history entry, but only when it is
# the one the last event stored: after a password manager copy (`sensitive`,
# not stored) or a copy that wasn't stored (over the cap, only whitespace,
# images off), the state file says "skipped" and a clear removes nothing. Copying a
# blank line is not a clear. A selection that is gone (`nil`: its program
# exited, or it was cleared) leaves the state file as it is and deletes
# nothing itself: Firefox/Zen clear (Bitwarden's "Clear clipboard") as `nil`
# followed by empty text, and the empty text must still find the copy.
#
# What is stored (watch): text when a text/plain type is offered (wl-paste
# gives it on stdin), else the first of image/png, jpeg, gif, bmp, tiff (the
# ones cliphist previews), else a text/uri-list (a file manager's copy) as
# text. At most $cap bytes are read into memory: a bigger image is stored as
# a placeholder text (PLACEHOLDER in Clip.js, a row "Image too large"),
# bigger text is skipped. Copying what the history already has moves it to
# the top (cliphist deletes the old copy; the search covers the whole history).

set -u
umask 077

# The user's own cliphist settings (environment, ~/.config/cliphist/config)
# never change what the shell stores: every flag that matters is passed below
unset CLIPHIST_DB_PATH CLIPHIST_MAX_ITEMS CLIPHIST_MAX_DEDUPE_SEARCH \
    CLIPHIST_MIN_STORE_LENGTH CLIPHIST_PREVIEW_WIDTH CLIPHIST_CONFIG_PATH

tab=$(printf '\t')
# The biggest entry stored: cliphist's own limit (its store drops anything
# longer than 5*1e6 bytes without a word), so a bigger image becomes the
# placeholder row instead of vanishing
cap=5000000
# Image bytes the history keeps at most, 256 MiB: the session history lives
# in $XDG_RUNTIME_DIR, a tmpfs (RAM). The oldest images go first.
budget=268435456
# Pinned entries are never trimmed, and a pin of what is pinned already
# replaces it
pins=1000000000
# Seconds a copy's data may take to arrive: a source that never ends or
# stalls can't hold up the watcher (wl-paste waits for this script). Reading
# stops one byte past $cap too; closing the pipe early is what any paste
# does, the source gets EPIPE. A copy cut off before it ended is not stored.
wait=10
# Image entries prune() deleted, for the event line
pruned=

# cliphist <db> <flags and command>...
ch() {
    db=$1
    shift
    cliphist -config-path= -db-path "$db" -min-store-length 0 "$@"
}

# Stores stdin in <db>, which keeps at most <n> entries; a copy of the same
# bytes anywhere in it goes (the new one is on top)
store() {
    ch "$1" -max-dedupe-search "$2" -max-items "$2" store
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
    type=-
    action=skipped
    record=skipped
    note=
    case $ev in
    sensitive | nil)
        # The data is read (up to one byte past $cap, within $wait), never
        # kept
        bytes=$(timeout "$wait" head -c $((cap + 1)) | wc -c)
        ;;
    *)
        mktmp "$dir"
        # The data is read either way, at most $cap + 1 bytes (within
        # $wait); late: cut off by the time
        late=0
        timeout "$wait" head -c $((cap + 1)) >"$tmp" || late=1
        bytes=$(wc -c <"$tmp")
        # The offered types of the selection now (wl-paste gave text/plain
        # on stdin when it is offered, else the first type)
        types=$(wl-paste --list-types 2>/dev/null)
        if printf '%s\n' "$types" | grep -q '^text/plain'; then
            type=text
            nonnul=$(tr -d '\000' <"$tmp" | head -c 1 | wc -c)
            if [ "$late" = 1 ] && [ "$bytes" -le "$cap" ]; then
                # Cut off: what came is not the copy (nor a clear)
                note=" timeout"
            elif [ "$bytes" -eq 0 ] || { [ "$bytes" -eq 1 ] && [ "$nonnul" -eq 0 ]; }; then
                type=clear
                if [ "$honour" = 1 ]; then
                    last=$(cat "$state" 2>/dev/null)
                    top=$(newest "$db")
                    if [ -n "$top" ] && [ "$top" = "$last" ]; then
                        printf '%s\n' "$top" | ch "$db" delete && action=cleared
                    fi
                fi
            elif [ "$bytes" -gt "$cap" ]; then
                note=" too-large"
            elif [ "$nonnul" -eq 0 ]; then
                # Only NUL bytes: never stored
                :
            else
                keep "$db" "$max"
            fi
        else
            for t in image/png image/jpeg image/gif image/bmp image/tiff; do
                if printf '%s\n' "$types" | grep -qx "$t"; then
                    type=$t
                    break
                fi
            done
            if [ "$type" != - ]; then
                if [ "$images" = 1 ] && fetch "$type"; then
                    if [ "$bytes" -gt "$cap" ]; then
                        # The row says "Image too large"; Pin and Delete
                        # still work on it, a pick copies nothing
                        printf '\001myelin:too-large %s' "$type" >"$tmp"
                        note=" too-large"
                    fi
                    keep "$db" "$max"
                    [ "$action" = stored ] && prune "$db" "$maximages"
                fi
            elif printf '%s\n' "$types" | grep -qx 'text/uri-list'; then
                # Stored as text: it pastes as the list of URLs
                type=text/uri-list
                if fetch "$type"; then
                    if [ "$bytes" -gt "$cap" ]; then
                        note=" too-large"
                    else
                        keep "$db" "$max"
                    fi
                fi
            fi
        fi
        ;;
    esac
    [ "$ev" = nil ] || printf '%s\n' "$record" >"$state"
    printf '%s state=%s bytes=%s type=%s%s%s\n' "$action" "$ev" "$bytes" "$type" "$note" "${pruned:+ pruned=$pruned}"
}

# The selection's data of <type> into $tmp (at most one byte over $cap: the
# read stops there) and its size there into $bytes. Fails when nothing came
# or the data was cut off by the time before $cap (note " timeout").
fetch() {
    late=0
    timeout "$wait" sh -c 'wl-paste --no-newline --type "$1" | head -c "$2" >"$3"' sh "$1" $((cap + 1)) "$tmp" || late=1
    bytes=$(wc -c <"$tmp")
    if [ "$late" = 1 ] && [ "$bytes" -le "$cap" ]; then
        note=" timeout"
        return 1
    fi
    [ "$bytes" -gt 0 ]
}

# Stores $tmp in history <db> of at most <max> entries; sets action and
# record when the newest entry changed (cliphist skips whitespace only)
keep() {
    before=$(newest "$1")
    store "$1" "$2" <"$tmp"
    after=$(newest "$1")
    if [ -n "$after" ] && [ "$after" != "$before" ]; then
        action=stored
        record=$after
    fi
}

# Keeps the newest <n> image entries of <db> while their sizes (as cliphist's
# list rounds them) add up to at most $budget; deletes the older ones
prune() {
    old=$(ch "$1" -preview-width 1 list 2>/dev/null | grep -E "^[0-9]+$tab\\[\\[ binary data " | {
        n=0 total=0
        while IFS="$tab" read -r id preview; do
            # [[ binary data <size> <unit> <format> <w>x<h> ]]
            size=${preview#"[[ binary data "}
            unit=${size#* }
            unit=${unit%% *}
            size=${size%% *}
            case $unit in
            KiB) size=$((size * 1024)) ;;
            MiB) size=$((size * 1048576)) ;;
            esac
            n=$((n + 1))
            total=$((total + size))
            if [ "$n" -gt "$2" ] || [ "$total" -gt "$budget" ]; then
                printf '%s\n' "$id"
            fi
        done
    })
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

# Puts what the clipboard holds now (the picked entry, set by `copy`) on the
# PRIMARY selection as well, for a paste with Shift+Insert: terminals such as
# Alacritty, foot, kitty and wezterm paste PRIMARY on it, other programs the
# clipboard. Read from the clipboard, not decoded by id: the watcher stores
# the pick's own copy again, and cliphist's dedupe deletes the old id. Read
# like a fetch (at most $cap + 1 bytes, within $wait). Exit 1 when nothing
# whole came, 3 when wl-copy --primary failed (no PRIMARY support): the
# service then sends other keys, so a terminal never pastes an old PRIMARY.
primary() {
    # A password manager's offer that landed after the pick never goes to
    # PRIMARY (it would outlive the manager's own clearing); the paste then
    # uses the plain keys
    wl-paste --list-types 2>/dev/null | grep -qx x-kde-passwordManagerHint && exit 1
    mktmp "$2"
    fetch "$1" && [ "$bytes" -le "$cap" ] || exit 1
    wl-copy --primary --type "$1" <"$tmp" || exit 3
    # ... nor stays there when it landed between that check and the fetch
    if wl-paste --list-types 2>/dev/null | grep -qx x-kde-passwordManagerHint; then
        wl-copy --primary --clear
        exit 1
    fi
}

# Fails when <db> didn't take $tmp: its newest entry is the one from before
# (<id before>). cliphist drops what is over its limit (an entry kept by an
# earlier build with a higher one) or only whitespace without a word.
taken() {
    after=$(newest "$1")
    if [ -z "$after" ] || [ "$after" = "$2" ]; then
        echo "clipboard.sh: cliphist did not store the entry ($(wc -c <"$tmp") bytes)" >&2
        return 1
    fi
}

pin() {
    mktmp "$4"
    ch "$1" decode "$3" >"$tmp" || exit 1
    [ -s "$tmp" ] || exit 1
    before=$(newest "$2")
    store "$2" "$pins" <"$tmp" || exit 1
    taken "$2" "$before" || exit 1
    printf '%s\n' "$after"
}

unpin() {
    hdb=$1 pdb=$2 id=$3 max=$5 maximages=$6
    mktmp "$4"
    ch "$pdb" decode "$id" >"$tmp" || exit 1
    [ -s "$tmp" ] || exit 1
    if ! inhistory "$hdb" "$pdb" "$id"; then
        # Over the cap (kept by an earlier build): cliphist would drop it
        if [ "$(wc -c <"$tmp")" -gt "$cap" ]; then
            echo "clipboard.sh: the entry is over $cap bytes, too large for the history; it stays pinned" >&2
            exit 1
        fi
        before=$(newest "$hdb")
        store "$hdb" "$max" <"$tmp" || exit 1
        taken "$hdb" "$before" || exit 1
        prune "$hdb" "$maximages"
    fi
    printf '%s\n' "$id" | ch "$pdb" delete
}

# Whether history <db> holds the bytes of $tmp (pinned entry <id> of
# <pinned db>): an entry with the same preview and the same checksum
inhistory() {
    preview=$(ch "$2" -preview-width 400 list 2>/dev/null | grep "^$3$tab" | cut -f 2-)
    sum=$(cksum <"$tmp")
    found=$(ch "$1" -preview-width 400 list 2>/dev/null | while IFS="$tab" read -r hid hpreview; do
        if [ "$hpreview" = "$preview" ] && [ "$(ch "$1" decode "$hid" | cksum)" = "$sum" ]; then
            echo yes
            break
        fi
    done)
    [ -n "$found" ]
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case $cmd in
watch) watch "$@" ;;
list) ch "$1" -preview-width 400 list ;;
copy) copy "$@" ;;
primary) primary "$@" ;;
pin) pin "$@" ;;
unpin) unpin "$@" ;;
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
exists)
    for p in "$@"; do
        if [ -e "$p" ]; then printf '%s\n' "$p"; fi
    done
    ;;
*)
    echo "clipboard.sh: unknown command: $cmd" >&2
    exit 2
    ;;
esac
