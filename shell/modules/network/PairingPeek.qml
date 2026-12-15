import QtQuick

import qs.island
import qs.lib
import qs.theme

import "PairKinds.js" as PairKinds

// The pairing peek's content (kind "pairing", Module.qml), live from Bluez:
// "Bluetooth · Pixel 8 wants to pair" for a code to confirm,
// else "Bluetooth · Pixel 8"; the code (digits typed on the device so far
// lit) or what the device wants; its answers (PairAnswers) in the right slot.
// Empty once the request ended while the peek fades out.
PeekContent {
    id: root

    // The open request (Bluez.requestKind)
    readonly property string request: Bluez.requestKind

    // A pairing code (PairKinds.code), the digits typed on the device in the
    // accent
    function code(text: string, lit: int): string {
        return PairKinds.code(text, lit, Theme.accentInk, Markup.escaped);
    }

    // The code to type on the device, the code to confirm, or what it wants
    function describe(): string {
        if (PairKinds.display.includes(request))
            return "Type " + code(Bluez.requestCode, request === "displayPasskey" ? Bluez.requestEntered : 0) + " on it";
        return request === "confirm" ? "Code " + code(Bluez.requestCode, 0) : request === "service" ? "Wants to use a service" : request === "authorize" ? "Wants to pair" : "";
    }

    present: request !== ""
    title: request === "" ? "" : "Bluetooth · " + Bluez.requestName + (request === "confirm" ? " wants to pair" : "")
    line: describe()
    richLine: true
    tabular: true
    leadApp: "Bluetooth"
    takesClicks: true
    // A new request or another device starts the wait again
    armKey: request !== "" ? request + "\n" + Bluez.requestName : ""
    // A click meant for what was there before (a notification's action
    // button in the same place) never lands on Pair or Allow (Allow on a
    // device pairing from its side also trusts it). Not a motion:
    // island.motion and island.speed don't change it.
    armDelay: 500

    PairAnswers {}
}
