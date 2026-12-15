.pragma library

// Rules Media, the media view and the gallery's Media share. A player is
// an MPRIS player: Quickshell's MprisPlayer, or the gallery's plain objects
// of the same shape (identity, desktopEntry, dbusName, trackTitle,
// isPlaying, length, position, the can* flags).

// Its bus name's own part: "kdeconnect" in
// org.mpris.MediaPlayer2.kdeconnect.mpris_000001
function busName(p) {
    const prefix = "org.mpris.MediaPlayer2.";
    const name = p.dbusName ?? "";
    return (name.startsWith(prefix) ? name.slice(prefix.length) : name).split(".")[0];
}

// `ignore` (media.ignore) names it: its identity, desktop entry or bus
// name's own part, in any case
function ignored(p, ignore) {
    const names = [p.identity, p.desktopEntry, busName(p)].map(n => (n ?? "").toLowerCase()).filter(n => n !== "");
    return ignore.some(i => names.includes(String(i).toLowerCase()));
}

// Bus names of players that only stand for another one (playerctld
// forwards to the player it last saw active): never shown, the player they
// stand for is
const proxies = ["playerctld"];

// The players to show: all but the proxies and those `ignore` names
function shown(players, ignore) {
    return players.filter(p => !proxies.includes(busName(p)) && !ignored(p, ignore));
}

// One of them that plays (for Bus: idle.inhibitWhenPlaying), else null
function playing(players) {
    return players.find(p => p.isPlaying) ?? null;
}

// The current player: the one last used or started (the highest
// stampOf(p); 0: never); none stamped yet, the one playing, else the first;
// null without players
function current(players, stampOf) {
    let best = null;
    let top = 0;
    for (const p of players) {
        const s = stampOf(p);
        if (s > top) {
            best = p;
            top = s;
        }
    }
    return best ?? playing(players) ?? players[0] ?? null;
}

// The player `delta` steps after `cur` in `players`, round from the last to
// the first; null without players
function step(players, cur, delta) {
    const n = players.length;
    if (n === 0)
        return null;
    const i = players.indexOf(cur);
    return players[((i < 0 ? 0 : i + delta) % n + n) % n];
}

// The players as chips and the rest behind "+n": all of them while they
// are at most `max` (media.players), else the first `max`, the current one
// swapped into the last chip when it is not among them
function split(players, cur, max) {
    if (players.length <= max)
        return {
            chips: players,
            more: []
        };
    let chips = players.slice(0, max);
    if (cur !== null && !chips.includes(cur))
        chips = chips.slice(0, max - 1).concat([cur]);
    return {
        chips: chips,
        more: players.filter(p => !chips.includes(p))
    };
}

// It plays while another one is current: a dot on its chip
function background(p, cur) {
    return p.isPlaying && p !== cur;
}

// It says where it is in a track of known length
function timed(p) {
    return p !== null && p.positionSupported && p.lengthSupported && p.length > 0;
}

// Its window among `windows` (Wayland toplevels: appId, title): one whose
// app id is its desktop entry, or that with a suffix ("zen" runs as
// "zen-beta"), in any case; of several, the one whose title holds the
// track's title, else the first; null without one
function windowOf(p, windows) {
    const entry = (p?.desktopEntry ?? "").toLowerCase();
    if (entry === "")
        return null;
    const own = (windows ?? []).filter(w => {
        const id = (w.appId ?? "").toLowerCase();
        return id === entry || id.startsWith(entry + "-");
    });
    const title = p.trackTitle ?? "";
    return own.find(w => title !== "" && (w.title ?? "").includes(title)) ?? own[0] ?? null;
}

// What it can do now: play/pause, the previous and next track, seek (only
// in a track of known length) and bring its window up (it can raise itself,
// or it has a window among `windows`)
function can(p, windows) {
    return {
        toggle: p !== null && p.canTogglePlaying,
        previous: p !== null && p.canGoPrevious,
        next: p !== null && p.canGoNext,
        seek: timed(p) && p.canSeek,
        raise: p !== null && (p.canRaise || windowOf(p, windows) !== null)
    };
}

// What it is on, for its row in the Players list: the track while it plays,
// else "paused" or (`stopped`) "stopped"
function detail(p, stopped) {
    if (p.isPlaying)
        return p.trackTitle;
    return stopped ? "stopped" : "paused";
}
