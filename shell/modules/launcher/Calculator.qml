pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.services

import "Calc.js" as Calc

// The launcher's calculator. The built-in parser (Calc.js: numbers, + - * / ^
// %, parentheses; no eval) answers at once. What it can't read goes to qalc
// (libqalculate's CLI: units, functions, conversions) when launcher.qalc is on
// and qalc is on PATH: 150 ms after the last change, one process at a time,
// stopped on new input and after 2 s.
//
// qalc can run commands and read or write files (command(), load(), export(),
// plot()), and it reads escapes and quotes inside the text; anything with
// those names (in any case, anywhere: "2export(" is a call too) or with a
// quote or backslash never goes to qalc.
Singleton {
    id: root

    // What to calculate (the launcher sets it in its calculator mode)
    property string expression: ""

    readonly property var builtin: Calc.evaluate(expression)
    // qalc found by Tools' look-up at start (not before it ran)
    readonly property bool qalcUsable: Settings.launcher.qalc && Tools.path("qalc") !== ""
    // The built-in can't read it, qalc may
    readonly property bool forQalc: !builtin.parsed && qalcUsable && safeForQalc(expression)

    // qalc's last answer, for `qalcFor`
    property string qalcFor: ""
    property string qalcText: ""
    property bool qalcFailed: false

    // The result to show and copy, "" while there is none
    readonly property string result: builtin.ok ? builtin.text : forQalc && qalcFor === expression && !qalcFailed ? qalcText : ""
    // The result is qalc's (the launcher says "via qalc")
    readonly property bool viaQalc: !builtin.ok && result !== ""
    // Still waiting for qalc
    readonly property bool pending: forQalc && qalcFor !== expression
    // qalc is working on it (from 150 ms after the last change: the
    // launcher shows "…" only then, so typing doesn't flicker)
    readonly property bool waiting: pending && qalc.running
    // Why there is no result ("" while there is one or one is pending)
    readonly property string error: result !== "" || pending ? "" : builtin.parsed || !forQalc ? builtin.error : "no result"

    // The built-in's answer for any text (the launcher's "auto" mode)
    function evaluate(text: string): var {
        return Calc.evaluate(text);
    }

    function looksLikeMath(text: string): bool {
        return Calc.looksLikeMath(text);
    }

    function safeForQalc(text: string): bool {
        return text.trim() !== "" && !/["'\\]/.test(text) && !/(command|export|load|plot)/i.test(text);
    }

    // Puts `text` (the result) on the clipboard. Quickshell owns the
    // selection and keeps offering it while it runs. Called while the
    // island still has the keyboard: a Wayland compositor takes a new
    // selection only from a client with focus.
    function copy(text: string): void {
        Quickshell.clipboardText = text;
    }

    // forQalc may not have followed the new text yet here: the timer decides
    onExpressionChanged: {
        if (qalc.running)
            qalc.running = false;
        debounce.restart();
    }

    Timer {
        id: debounce

        interval: 150
        onTriggered: {
            // Checked again: the text may have changed since
            if (!root.forQalc)
                return;
            // `--`: a leading minus is no option
            qalc.exec({
                command: ["qalc", "-t", "--", root.expression]
            });
        }
    }

    Process {
        id: qalc

        // The text the running process calculates
        property string runningFor: ""

        stdout: StdioCollector {
            id: answer
        }

        onRunningChanged: {
            if (running) {
                runningFor = command[command.length - 1];
                deadline.restart();
            } else {
                deadline.stop();
            }
        }
        // Stopped ones (new input, the deadline) end with a signal (exit
        // status 1, QProcess::CrashExit): ignored
        onExited: (code, status) => {
            if (status !== 0)
                return;
            const text = answer.text.trim().split("\n")[0] ?? "";
            root.qalcFor = runningFor;
            root.qalcFailed = code !== 0 || text === "";
            // qalc writes a minus as U+2212; an ASCII one pastes anywhere
            root.qalcText = text.replace(/\u2212/g, "-");
        }
    }

    Timer {
        id: deadline

        interval: 2000
        // Too slow: no result for that text
        onTriggered: {
            root.qalcFor = qalc.runningFor;
            root.qalcFailed = true;
            qalc.running = false;
        }
    }
}
