// The network module's runtime, while it is on: the pairing request's peek
// source and the `bluetooth` IPC target
import Quickshell
import Quickshell.Io

Scope {
    // A Bluetooth pairing request (often from the device's side) shows up
    // where it can be answered: with the island closed a pairing peek with
    // its answers, else (and for a code to type) the network view on its
    // Bluetooth part (PairingSource.qml)
    PairingSource {}

    // myelin ipc call bluetooth accept
    // Answers the open pairing request, like the network view does.
    IpcHandler {
        target: "bluetooth"

        function accept(): void {
            Bluez.accept();
        }
        function reject(): void {
            Bluez.reject();
        }
        function submit(code: string): void {
            Bluez.submit(code);
        }
    }
}
