pragma Singleton

import QtQuick
import Quickshell

// Markup (the little HTML of notification bodies and tray tooltips) as plain
// text, and plain text made safe for a StyledText label. Every layer may use
// it; its imports follow the rule of shell/lib/ (README, "Controls and patterns").
Singleton {
    id: root

    // The entities decode() knows by name, in any case; &nbsp; becomes a
    // plain space
    readonly property var named: ({
            amp: "&",
            lt: "<",
            gt: ">",
            quot: "\"",
            apos: "'",
            nbsp: " "
        })

    // `text` with its entities decoded: the named ones above and numeric
    // ones (&#39;, &#x27;). Any other entity, and a code point out of
    // Unicode's range, stays as written.
    function decode(text: string): string {
        return text.replace(/&(#x[0-9a-f]+|#[0-9]+|[a-z]+);/gi, (m, c) => {
            if (c[0] !== "#") {
                const name = c.toLowerCase();
                return Object.prototype.hasOwnProperty.call(root.named, name) ? root.named[name] : m;
            }
            const code = c[1] === "x" || c[1] === "X" ? parseInt(c.substring(2), 16) : parseInt(c.substring(1), 10);
            return code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : m;
        });
    }

    // Markup as one line of plain text: tags out, entities decoded, every
    // run of white space one space
    function plain(markup: string): string {
        return decode(markup.replace(/<[^>]*>/g, "")).replace(/\s+/g, " ").trim();
    }

    // Markup's first line with text, as plain text: <br>, </p> and </div>
    // end a line, tags out, entities decoded, the line trimmed ("" when no
    // line has text)
    function firstLine(markup: string): string {
        const text = decode(markup.replace(/<br\s*\/?>|<\/p>|<\/div>/gi, "\n").replace(/<[^>]*>/g, ""));
        return text.split("\n").map(line => line.trim()).find(line => line !== "") ?? "";
    }

    // Plain text for a StyledText label: &, < and > escaped, so the text
    // itself never reads as markup
    function escaped(text: string): string {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }
}
