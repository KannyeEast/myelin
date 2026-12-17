import QtQuick
import Quickshell

import "Prometheus.js" as Prometheus
import "NodeMetrics.js" as NodeMetrics

// The Server panel's HTTP sources (prometheus, node): a read sends the
// kind's requests at once through ServerHttp and, once all answered, hands
// the answers to the kind's parse() (with what it kept from the read
// before, the memo), then emits `read` with the result. The first request
// that failed decides the result instead ({ state, note }).
Scope {
    id: root

    required property var src
    readonly property var kind: src.kind === "prometheus" ? Prometheus : NodeMetrics
    property var memo: null
    property int waiting: 0
    property var answers: ({})
    property var failure: null

    signal read(result: var)

    function poll(): void {
        if (waiting > 0)
            return;
        const list = kind.requests(src);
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
