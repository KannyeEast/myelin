import QtQuick
import Quickshell

import "Glances.js" as Glances
import "Kuma.js" as Kuma
import "NodeMetrics.js" as NodeMetrics
import "Prometheus.js" as Prometheus

// The Server panel's HTTP sources (prometheus, node, glances, kuma): a read
// sends the
// kind's requests at once through ServerHttp and, once all answered, hands
// the answers to the kind's parse() (with what it kept from the read
// before, the memo), then emits `read` with the result. The first request
// that failed decides the result instead ({ state, note }), unless the
// kind's retry() turns it into another try at once (Glances 5 -> 4).
Scope {
    id: root

    required property var src
    readonly property var kind: ({
            prometheus: Prometheus,
            node: NodeMetrics,
            glances: Glances,
            kuma: Kuma
        })[src.kind]
    property var memo: null
    property int waiting: 0
    property var answers: ({})
    property var failure: null

    signal read(result: var)

    function poll(): void {
        if (waiting > 0)
            return;
        const list = kind.requests(src, memo);
        answers = {};
        failure = null;
        waiting = list.length;
        for (const r of list)
            http.get(r.path, a => root.take(r.key, a));
    }

    function take(key: string, a: var): void {
        if (a.state !== undefined)
            failure = failure ?? a;
        else
            answers[key] = a.text;
        waiting--;
        if (waiting > 0)
            return;
        const again = failure !== null && typeof kind.retry === "function" ? kind.retry(failure, memo) : null;
        if (again !== null) {
            memo = again;
            poll();
            return;
        }
        if (failure !== null) {
            read({
                name: src.name,
                state: failure.state,
                note: failure.note
            });
            return;
        }
        const p = kind.parse(src, answers, memo);
        memo = p.memo;
        read(Object.assign({
            name: src.name
        }, p.result));
    }

    function abortAll(): void {
        http.abortAll();
        waiting = 0;
    }

    ServerHttp {
        id: http

        src: root.src
        timeout: Math.min(10000, 1000 * root.src.interval)
    }
}
