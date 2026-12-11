pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pam

import Myelin.Logind

// The lock screen's logic; shell/lock/ draws it. Locks on lock() (IPC, the
// power view, the idle stage), on logind's Lock (loginctl lock-session),
// before the system sleeps and at start when logind's LockedHint says the
// session was locked (the locker crashed or restarted). Unlocks only when PAM
// accepts the password or logind sends Unlock (lock.logindUnlock), and only
// once the compositor confirmed the lock (an unlock before that is a protocol
// error that kills the shell's connection). Fails closed: nothing here unlocks
// on an error.
//
// The wish (`wanted`) and the real lock are kept apart. LockScreen binds the
// session lock to the wish, keeps the wish across a hot reload and reports the
// real state back (`active`: the shell holds the session lock; `secure`: the
// compositor covered every output). When the real lock ends while the wish
// is still on (the compositor ended it, another locker holds the session, a
// lock surface failed), the wish follows reality and one retry runs a second
// later. Uses the plugin's Logind (Myelin.Logind); nothing else does.
//
// The password lives only in `buffer` (shared by every monitor's surface,
// each of which mirrors it in its hidden TextInput) and, between Enter and
// PAM's prompt, in `answer`; it is never logged.
Singleton {
    id: root

    // The session should be locked (LockScreen realizes it)
    property bool wanted: false
    // Reported by LockScreen
    property bool active: false
    property bool secure: false

    // What is typed; cleared on Enter, Escape and when the lock ends
    property string buffer: ""
    // "idle" (nothing typed), "typing", "verifying" (PAM is checking),
    // "wrong" (rejected, for a moment), "cleared" (Escape, for a moment)
    property string state: "idle"
    // Changes of the buffer, so the ring moves its highlight on each, and
    // whether the last one removed a character
    property int strokes: 0
    property bool lastBackspace: false
    // PAM's own text (an info or error message, a prompt it asks next)
    property string message: ""
    property bool messageIsError: false

    // The submitted password until PAM prompts for it
    property string answer: ""
    // PAM's current prompt got its response (respond() leaves
    // responseRequired set)
    property bool answered: false
    // PAM accepted (or logind asked) before the lock was secure
    property bool unlockPending: false
    // The one retry after a lost lock is used up
    property bool retried: false
    // Sleep waits for the lock: release the delay once it is secure
    property bool releaseOnSecure: false
    // PAM services that were missing, warned about once each
    property var missingPam: ({})
    property bool started: false

    readonly property bool beforeSleep: Settings.lock.beforeSleep

    // Locks the session; nothing when it is locked already
    function lock(): void {
        retried = false;
        acquire();
    }

    function acquire(): void {
        unlockPending = false;
        if (active)
            return;
        resetInput();
        // LockScreen takes the session lock right away and reports back
        wanted = true;
        if (!active)
            lost("could not take the session lock");
    }

    // The real lock is gone (or never came) while it was wanted
    function lost(why: string): void {
        console.warn("lock:", why);
        wanted = false;
        if (!retried) {
            retried = true;
            retry.restart();
        } else {
            console.warn("lock: gave up; the session is not locked");
        }
    }

    // A hot reload found the session locked by the previous generation
    // (if the new lock didn't keep it, e.g. a surface failed to build, the
    // usual warning and retry follow at once)
    function adopt(): void {
        wanted = true;
        if (!active)
            lost("the reload did not keep the session lock");
    }

    // From LockScreen: the session lock's real state
    function report(isActive: bool, isSecure: bool): void {
        active = isActive;
        secure = isActive && isSecure;
    }

    // Only for PAM's success and logind's Unlock: never on a failure
    function unlock(): void {
        if (!active)
            return;
        if (!secure) {
            unlockPending = true;
            return;
        }
        unlockPending = false;
        wanted = false;
    }

    onActiveChanged: {
        if (active)
            return;
        if (wanted) {
            lost("the session lock ended without an unlock");
            return;
        }
        // Unlocked
        unlockPending = false;
        releaseOnSecure = false;
        pam.abort();
        resetInput();
        logind.setLockedHint(false);
    }

    onSecureChanged: {
        if (!secure)
            return;
        retried = false;
        logind.setLockedHint(true);
        if (releaseOnSecure) {
            releaseOnSecure = false;
            logind.releaseSleepDelay();
        }
        if (unlockPending)
            unlock();
    }

    function resetInput(): void {
        buffer = "";
        answer = "";
        state = "idle";
        message = "";
        messageIsError = false;
        stateTimer.stop();
    }

    // From a surface's text field: the whole text after a change
    function input(text: string): void {
        if (text === buffer)
            return;
        lastBackspace = text.length < buffer.length;
        buffer = text;
        strokes++;
        if (state !== "verifying") {
            state = text === "" ? "idle" : "typing";
            stateTimer.stop();
        }
    }

    // Escape; while PAM checks, it also gives up that check (a PAM module
    // that hangs would otherwise leave no way to try again)
    function clear(): void {
        buffer = "";
        if (state === "verifying") {
            pam.abort();
            answer = "";
            answered = false;
            unlockPending = false;
        }
        state = "cleared";
        stateTimer.restart();
    }

    // Enter: checks the typed password, or answers the prompt PAM waits on
    function submit(): void {
        if (!active || buffer === "")
            return;
        if (pam.active) {
            // Still checking the last answer
            if (!pam.responseRequired || answered)
                return;
            const text = buffer;
            buffer = "";
            answered = true;
            state = "verifying";
            pam.respond(text);
            return;
        }
        answer = buffer;
        buffer = "";
        message = "";
        messageIsError = false;
        state = "verifying";
        stateTimer.stop();
        if (!startPam()) {
            answer = "";
            showWrong();
        }
    }

    // lock.pam's service, else /etc/pam.d's (the NixOS module's), else the
    // package's own pam/myelin. PamContext checks the file before PAM sees
    // it, so a missing service never falls through to PAM's "other".
    function pamServices(): var {
        const c = Settings.lock.pam;
        const list = [];
        if (c.directory !== "")
            list.push([c.directory, c.service]);
        list.push(["/etc/pam.d", c.service]);
        list.push([Quickshell.shellDir + "/pam", "myelin"]);
        return list;
    }

    function startPam(): bool {
        const list = pamServices();
        for (let i = 0; i < list.length; i++) {
            const [dir, service] = list[i];
            // Known missing: skip it (Quickshell logs each failed start)
            if (missingPam[dir + "/" + service] && i + 1 < list.length)
                continue;
            pam.configDirectory = dir;
            pam.config = service;
            if (pam.start())
                return true;
            const path = dir + "/" + service;
            if (!missingPam[path] && i + 1 < list.length) {
                missingPam[path] = true;
                console.warn(`lock: PAM service ${path} is missing; using ${list[i + 1].join("/")}`);
            }
        }
        console.warn("lock: no PAM service could start; the password can't be checked");
        return false;
    }

    function pamAsked(): void {
        answered = false;
        if (pam.responseRequired) {
            // The password prompt: answered with what was typed
            if (!pam.responseVisible && answer !== "") {
                const text = answer;
                answer = "";
                answered = true;
                pam.respond(text);
                return;
            }
            // A further prompt (a second factor): shown, the next Enter
            // answers it
            answer = "";
            message = pam.message;
            messageIsError = false;
            state = buffer === "" ? "idle" : "typing";
            return;
        }
        message = pam.message;
        messageIsError = pam.messageIsError;
    }

    function pamDone(result: int): void {
        answer = "";
        answered = false;
        if (result === PamResult.Success) {
            unlock();
            return;
        }
        if (result === PamResult.Error)
            console.warn("lock: PAM could not check the password");
        showWrong();
    }

    function showWrong(): void {
        state = "wrong";
        stateTimer.restart();
    }

    // Before the system sleeps: lock, and let the sleep go ahead once the
    // lock is secure (logind waits at most InhibitDelayMaxSec, 5 s by
    // default). After the wake-up the delay is taken again.
    function sleeping(start: bool): void {
        if (!beforeSleep)
            return;
        if (!start) {
            releaseOnSecure = false;
            logind.takeSleepDelay();
            return;
        }
        if (secure) {
            logind.releaseSleepDelay();
            return;
        }
        releaseOnSecure = true;
        lock();
    }

    onBeforeSleepChanged: {
        if (!started)
            return;
        if (beforeSleep)
            logind.takeSleepDelay();
        else
            logind.releaseSleepDelay();
    }

    PamContext {
        id: pam

        onPamMessage: root.pamAsked()
        onError: error => console.warn("lock: PAM error:", PamError.toString(error))
        onCompleted: result => root.pamDone(result)
    }

    Logind {
        id: logind

        onLockRequested: root.lock()
        onUnlockRequested: {
            if (Settings.lock.logindUnlock)
                root.unlock();
        }
        onPrepareForSleep: start => root.sleeping(start)
        // Locked before this start: the previous run crashed or was
        // restarted while locked (niri then shows its red screen until a new
        // lock replaces the dead one)
        onAvailableChanged: {
            if (available && lockedHint && !root.active) {
                console.info("lock: logind says the session is locked; locking again");
                root.lock();
            }
        }
    }

    Timer {
        id: retry

        interval: 1000
        onTriggered: {
            if (!root.active)
                root.acquire();
        }
    }

    // How long "wrong" and "cleared" show
    Timer {
        id: stateTimer

        interval: 1500
        onTriggered: {
            if (root.state === "wrong" || root.state === "cleared")
                root.state = root.buffer === "" ? "idle" : "typing";
        }
    }

    Component.onCompleted: Qt.callLater(() => {
        started = true;
        if (beforeSleep)
            logind.takeSleepDelay();
    })
}
