pragma Singleton

import QtQuick
import Quickshell

import "Calc.js" as Calc

// Gallery fixture for services/Calculator.qml: the real built-in parser
// (Calc.js), qalc's part from the world instead of a process.
//
// world.calculator: { qalc (usable), pending (qalc still working), answers:
// { <expression>: <qalc's answer> } (missing: qalc found no result) }
Singleton {
    id: root

    property string expression: ""

    readonly property var data: Fixture.world.calculator ?? {}
    readonly property var builtin: Calc.evaluate(expression)
    readonly property bool qalcUsable: Settings.launcher.qalc && (data.qalc ?? true)
    readonly property bool forQalc: !builtin.parsed && qalcUsable && safeForQalc(expression)

    readonly property string result: builtin.ok ? builtin.text : forQalc && !pending ? (data.answers ?? {})[expression] ?? "" : ""
    readonly property bool pending: forQalc && (data.pending ?? false)
    readonly property string error: result !== "" || pending ? "" : builtin.parsed || !forQalc ? builtin.error : "no result"

    function evaluate(text: string): var {
        return Calc.evaluate(text);
    }

    function looksLikeMath(text: string): bool {
        return Calc.looksLikeMath(text);
    }

    // Same as the real one
    function safeForQalc(text: string): bool {
        return text.trim() !== "" && !/["'\\]/.test(text) && !/(command|export|load|plot)/i.test(text);
    }
}
