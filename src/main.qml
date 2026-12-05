import QtQuick

// Ludo for reMarkable (AppLoad frontend-only app).
// 2-4 players, each Human or CPU, pass-and-play on one tablet.
Item {
    id: root

    // Required by AppLoad
    signal close
    function unloading() { cpuTimer.stop() }

    // ---------- constants ----------
    readonly property var names: ["Red", "Green", "Yellow", "Blue"]
    readonly property var fills: ["#d94b4b", "#3fa34d", "#f2c230", "#3d6fd6"]
    readonly property var tints: ["#f4c9c9", "#c9e8ce", "#fbebb0", "#c9d8f6"]
    readonly property var inks: ["white", "white", "black", "white"]
    readonly property var startIdx: [0, 13, 26, 39]
    readonly property var modeNames: ["Off", "Human", "CPU"]
    readonly property var yardX: [0, 9, 9, 0]
    readonly property var yardY: [0, 0, 9, 9]
    readonly property var track: buildTrack()
    readonly property var homeCol: buildHome()

    // ---------- state ----------
    property int screenMode: 0          // 0 = setup, 1 = game
    property var seatMode: [1, 0, 2, 0] // per colour: 0 off, 1 human, 2 CPU
    property string setupMsg: ""
    property var prog: [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    property var tokPos: []
    property int cur: 0
    property int dice: 0
    property bool rolled: false
    property bool passPending: false
    property int sixStreak: 0
    property var movable: []
    property int winner: -1
    property bool gameOn: false
    property string msg: ""
    readonly property bool isHumanTurn: gameOn && winner < 0 && seatMode[cur] === 1

    // ---------- layout ----------
    readonly property real m: Math.round(width * 0.03)
    readonly property real headerH: Math.round(width * 0.13)
    readonly property real panelH: Math.round(width * 0.40)
    readonly property real bs: Math.max(150, Math.floor(Math.min(width - 2 * m, height - headerH - panelH - m) / 15) * 15)
    readonly property real u: bs / 15
    readonly property real su: Math.min(width, height * 0.5625)

    // LOGIC-BEGIN
    function buildTrack() {
        var t = [], c, r;
        for (c = 1; c <= 5; c++) t.push([c, 6]);
        for (r = 5; r >= 0; r--) t.push([6, r]);
        t.push([7, 0]); t.push([8, 0]);
        for (r = 1; r <= 5; r++) t.push([8, r]);
        for (c = 9; c <= 14; c++) t.push([c, 6]);
        t.push([14, 7]); t.push([14, 8]);
        for (c = 13; c >= 9; c--) t.push([c, 8]);
        for (r = 9; r <= 14; r++) t.push([8, r]);
        t.push([7, 14]); t.push([6, 14]);
        for (r = 13; r >= 9; r--) t.push([6, r]);
        for (c = 5; c >= 0; c--) t.push([c, 8]);
        t.push([0, 7]); t.push([0, 6]);
        return t;
    }

    function buildHome() {
        return [
            [[1, 7], [2, 7], [3, 7], [4, 7], [5, 7]],
            [[7, 1], [7, 2], [7, 3], [7, 4], [7, 5]],
            [[13, 7], [12, 7], [11, 7], [10, 7], [9, 7]],
            [[7, 13], [7, 12], [7, 11], [7, 10], [7, 9]]
        ];
    }

    // progress: -1 in yard, 0..50 on the shared track (0 = own start square),
    // 51..55 in own home column, 56 = home.
    function trackIdx(p, pr) { return (startIdx[p] + pr) % 52; }
    function isSafeIdx(i) { return i % 13 === 0 || i % 13 === 8; }

    function cellOf(p, pr) {
        if (pr < 0 || pr > 55) return null;
        if (pr <= 50) return track[trackIdx(p, pr)];
        return homeCol[p][pr - 51];
    }

    function targetOf(id, d) { var pr = prog[id]; return pr < 0 ? 0 : pr + d; }

    function legalMoves(p, d) {
        var list = [];
        for (var k = 0; k < 4; k++) {
            var id = p * 4 + k, pr = prog[id];
            if (pr === 56) continue;
            if (pr < 0) { if (d === 6) list.push(id); }
            else if (pr + d <= 56) list.push(id);
        }
        return list;
    }

    // opponent tokens that would be sent home if player p lands on progress np
    function victimsOf(p, np, arr) {
        var out = [];
        if (np < 0 || np > 50) return out;
        var idx = trackIdx(p, np);
        if (isSafeIdx(idx)) return out;
        for (var q = 0; q < 4; q++) {
            if (q === p || seatMode[q] === 0) continue;
            for (var k = 0; k < 4; k++) {
                var oid = q * 4 + k, opr = arr[oid];
                if (opr >= 0 && opr <= 50 && trackIdx(q, opr) === idx) out.push(oid);
            }
        }
        return out;
    }

    function updatePos() {
        var out = [], groups = {}, id;
        for (id = 0; id < 16; id++) {
            var p = Math.floor(id / 4), k = id % 4, pr = prog[id], x, y, s = 0.72, key = "";
            if (pr < 0) {
                x = yardX[p] + (k % 2 === 0 ? 2 : 4);
                y = yardY[p] + (k < 2 ? 2 : 4);
            } else if (pr <= 55) {
                var c = cellOf(p, pr);
                x = c[0] + 0.5;
                y = c[1] + 0.5;
                key = x + "," + y;
            } else {
                var hc = [[6, 7], [7, 6], [8, 7], [7, 8]][p];
                x = hc[0] + 0.5 + (k % 2 === 0 ? -0.22 : 0.22);
                y = hc[1] + 0.5 + (k < 2 ? -0.22 : 0.22);
                s = 0.4;
            }
            out.push({ x: x, y: y, s: s, key: key });
            if (key !== "") {
                if (!groups[key]) groups[key] = [];
                groups[key].push(id);
            }
        }
        var offs = [[-0.17, -0.17], [0.17, 0.17], [0.17, -0.17], [-0.17, 0.17]];
        for (var g in groups) {
            var ids = groups[g];
            if (ids.length < 2) continue;
            for (var j = 0; j < ids.length; j++) {
                var t = out[ids[j]];
                t.x += offs[j % 4][0];
                t.y += offs[j % 4][1];
                t.s = 0.58;
            }
        }
        tokPos = out;
    }

    function applyMove(id, d) {
        var p = Math.floor(id / 4), np = targetOf(id, d);
        var arr = prog.slice();
        arr[id] = np;
        var v = victimsOf(p, np, arr);
        for (var i = 0; i < v.length; i++) arr[v[i]] = -1;
        prog = arr;
        updatePos();
        return { captured: v.length, home: np === 56 };
    }

    function activeCount() {
        var n = 0;
        for (var i = 0; i < 4; i++) if (seatMode[i] !== 0) n++;
        return n;
    }

    function cycleSeat(i) {
        var a = seatMode.slice();
        a[i] = (a[i] + 1) % 3;
        seatMode = a;
        setupMsg = "";
    }

    function maybeCpu() {
        if (gameOn && winner < 0 && screenMode === 1 && seatMode[cur] === 2) cpuTimer.restart();
        else cpuTimer.stop();
    }

    function startGame() {
        if (activeCount() < 2) { setupMsg = "Turn on at least two players."; return; }
        var a = [];
        for (var i = 0; i < 16; i++) a.push(-1);
        prog = a;
        winner = -1; dice = 0; rolled = false; passPending = false; sixStreak = 0; movable = [];
        cur = 0;
        while (seatMode[cur] === 0) cur++;
        gameOn = true;
        screenMode = 1;
        updatePos();
        msg = names[cur] + " starts." + (seatMode[cur] === 1 ? " Roll the dice." : "");
        maybeCpu();
    }

    function nextPlayer() {
        var n = 0;
        do { cur = (cur + 1) % 4; n++; } while (seatMode[cur] === 0 && n < 5);
        dice = 0; rolled = false; passPending = false; sixStreak = 0; movable = [];
        msg = names[cur] + "'s turn." + (seatMode[cur] === 1 ? " Roll the dice." : "");
        maybeCpu();
    }

    function rollDice() {
        if (!gameOn || winner >= 0 || rolled || passPending) return;
        dice = 1 + Math.floor(Math.random() * 6);
        rolled = true;
        sixStreak = (dice === 6) ? sixStreak + 1 : 0;
        if (sixStreak >= 3) {
            movable = [];
            passPending = true;
            msg = names[cur] + " rolled a third 6 and loses the turn.";
        } else {
            movable = legalMoves(cur, dice);
            if (movable.length === 0) {
                passPending = true;
                msg = names[cur] + " rolled " + dice + ": no moves.";
            } else {
                msg = names[cur] + " rolled " + dice + "." + (seatMode[cur] === 1 ? " Tap a ringed token." : "");
            }
        }
        maybeCpu();
    }

    function doMove(id) {
        if (!rolled || winner >= 0 || movable.indexOf(id) < 0) return;
        var p = cur;
        var res = applyMove(id, dice);
        var allHome = true;
        for (var k = 0; k < 4; k++) if (prog[p * 4 + k] !== 56) allHome = false;
        if (allHome) {
            winner = p;
            movable = [];
            passPending = false;
            msg = names[p] + " wins!";
            cpuTimer.stop();
            return;
        }
        if (dice === 6 || res.captured > 0 || res.home) {
            rolled = false; movable = [];
            msg = names[p] + " goes again" + (res.captured > 0 ? " (sent " + res.captured + " home)" : "") + ".";
            maybeCpu();
        } else {
            nextPlayer();
        }
    }

    function primaryAction() {
        if (winner >= 0) { startGame(); return; }
        if (!isHumanTurn) return;
        if (passPending) nextPlayer();
        else if (!rolled) rollDice();
    }

    function isThreatened(idx, p) {
        for (var q = 0; q < 4; q++) {
            if (q === p || seatMode[q] === 0) continue;
            for (var k = 0; k < 4; k++) {
                var opr = prog[q * 4 + k];
                if (opr < 0 || opr > 50) continue;
                var dist = (idx - trackIdx(q, opr) + 52) % 52;
                if (dist >= 1 && dist <= 6) return true;
            }
        }
        return false;
    }

    function cpuChoose() {
        var best = movable[0], bestScore = -1e9;
        for (var i = 0; i < movable.length; i++) {
            var id = movable[i], p = cur, pr = prog[id], np = targetOf(id, dice), s = 0;
            if (np === 56) s += 100;
            s += victimsOf(p, np, prog).length * 80;
            if (pr < 0) s += 60;
            if (np <= 50) {
                var ni = trackIdx(p, np);
                if (isSafeIdx(ni)) s += 15;
                else if (isThreatened(ni, p)) s -= 25;
            } else if (np <= 55) {
                s += 25;
            }
            if (pr >= 0 && pr <= 50 && !isSafeIdx(trackIdx(p, pr)) && isThreatened(trackIdx(p, pr), p)) s += 20;
            s += np * 0.5 + Math.random() * 3;
            if (s > bestScore) { bestScore = s; best = id; }
        }
        return best;
    }

    function cpuStep() {
        if (!(gameOn && winner < 0 && screenMode === 1 && seatMode[cur] === 2)) return;
        if (passPending) nextPlayer();
        else if (!rolled) rollDice();
        else if (movable.length > 0) doMove(cpuChoose());
    }

    function pipOn(v, i) {
        var t = [[], [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]];
        return v >= 1 && v <= 6 && t[v].indexOf(i) >= 0;
    }
    // LOGIC-END

    Component.onCompleted: updatePos()

    Timer {
        id: cpuTimer
        interval: 1000
        repeat: false
        onTriggered: root.cpuStep()
    }

    // ---------- reusable button ----------
    component Btn: Rectangle {
        id: btn
        property alias label: lbl.text
        property bool active: false
        property bool dim: false
        signal tapped
        radius: 14
        color: active ? "black" : "white"
        border.color: dim ? "#8a8a8a" : "black"
        border.width: 3
        Text {
            id: lbl
            anchors.fill: parent
            anchors.margins: 10
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: btn.active ? "white" : (btn.dim ? "#8a8a8a" : "black")
            font.pixelSize: Math.round(btn.height * 0.38)
            fontSizeMode: Text.Fit
            minimumPixelSize: 10
            wrapMode: Text.NoWrap
            font.bold: true
        }
        MouseArea {
            anchors.fill: parent
            onClicked: btn.tapped()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "white"
    }

    // ---------- header ----------
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.headerH

        Text {
            anchors.left: parent.left
            anchors.leftMargin: root.m
            anchors.verticalCenter: parent.verticalCenter
            text: "Ludo"
            font.pixelSize: Math.round(root.headerH * 0.6)
            font.bold: true
            color: "black"
        }
        Btn {
            id: closeBtn
            anchors.right: parent.right
            anchors.rightMargin: root.m
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(root.width * 0.22)
            height: Math.round(root.headerH * 0.78)
            label: "Close"
            onTapped: root.close()
        }
        Btn {
            anchors.right: closeBtn.left
            anchors.rightMargin: root.m
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(root.width * 0.22)
            height: Math.round(root.headerH * 0.78)
            label: "Menu"
            onTapped: { cpuTimer.stop(); root.screenMode = 0 }
        }
    }

    // ---------- board ----------
    Item {
        id: board
        width: root.bs
        height: root.bs
        x: Math.round((root.width - root.bs) / 2)
        y: root.headerH + Math.round(root.m / 2)

        // yards
        Repeater {
            model: 4
            delegate: Rectangle {
                x: root.yardX[index] * root.u
                y: root.yardY[index] * root.u
                width: 6 * root.u
                height: 6 * root.u
                color: root.seatMode[index] === 0 ? "#ececec" : root.tints[index]
                border.color: "black"
                border.width: 2
                Rectangle {
                    x: root.u
                    y: root.u
                    width: 4 * root.u
                    height: 4 * root.u
                    radius: root.u * 0.4
                    color: "white"
                    border.color: "black"
                    border.width: 2
                }
                Repeater {
                    model: 4
                    delegate: Rectangle {
                        width: root.u * 0.95
                        height: root.u * 0.95
                        radius: width / 2
                        x: ((index % 2 === 0 ? 2 : 4) - 0.475) * root.u
                        y: ((index < 2 ? 2 : 4) - 0.475) * root.u
                        color: "white"
                        border.color: "#8a8a8a"
                        border.width: 2
                    }
                }
            }
        }

        // shared track
        Repeater {
            model: 52
            delegate: Rectangle {
                x: root.track[index][0] * root.u
                y: root.track[index][1] * root.u
                width: root.u
                height: root.u
                color: index % 13 === 0 ? root.fills[Math.floor(index / 13)] : "white"
                border.color: "black"
                border.width: 2
                Rectangle {
                    visible: index % 13 === 8
                    anchors.centerIn: parent
                    width: root.u * 0.42
                    height: width
                    rotation: 45
                    color: "#9a9a9a"
                    border.color: "black"
                    border.width: 2
                }
                Rectangle {
                    visible: index % 13 === 0
                    anchors.centerIn: parent
                    width: root.u * 0.3
                    height: width
                    rotation: 45
                    color: "white"
                    border.color: "black"
                    border.width: 2
                }
            }
        }

        // home columns
        Repeater {
            model: 20
            delegate: Rectangle {
                x: root.homeCol[Math.floor(index / 5)][index % 5][0] * root.u
                y: root.homeCol[Math.floor(index / 5)][index % 5][1] * root.u
                width: root.u
                height: root.u
                color: root.fills[Math.floor(index / 5)]
                border.color: "black"
                border.width: 2
            }
        }

        // centre block
        Rectangle {
            x: 6 * root.u
            y: 6 * root.u
            width: 3 * root.u
            height: 3 * root.u
            color: "#d8d8d8"
            border.color: "black"
            border.width: 2
        }
        Repeater {
            model: 4
            delegate: Rectangle {
                property var hc: [[6, 7], [7, 6], [8, 7], [7, 8]][index]
                x: hc[0] * root.u
                y: hc[1] * root.u
                width: root.u
                height: root.u
                color: root.fills[index]
                border.color: "black"
                border.width: 2
            }
        }
        Rectangle {
            x: 7 * root.u
            y: 7 * root.u
            width: root.u
            height: root.u
            color: "white"
            border.color: "black"
            border.width: 2
            Rectangle {
                anchors.centerIn: parent
                width: root.u * 0.4
                height: width
                radius: width / 2
                color: "black"
            }
        }

        // outer frame
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.color: "black"
            border.width: 4
        }

        // tokens
        Repeater {
            model: 16
            delegate: Rectangle {
                id: tok
                property var tp: root.tokPos.length > index ? root.tokPos[index] : ({ x: 0, y: 0, s: 0.72 })
                property int owner: Math.floor(index / 4)
                property bool canMove: root.isHumanTurn && root.rolled && root.movable.indexOf(index) >= 0
                visible: root.seatMode[owner] !== 0
                width: tp.s * root.u
                height: width
                radius: width / 2
                x: tp.x * root.u - width / 2
                y: tp.y * root.u - height / 2
                z: canMove ? 20 : (root.prog[index] === 56 ? 1 : 10)
                color: root.fills[owner]
                border.color: "black"
                border.width: canMove ? 5 : 3
                Rectangle {
                    visible: tok.canMove
                    anchors.fill: parent
                    anchors.margins: -Math.round(root.u * 0.14)
                    radius: width / 2
                    color: "transparent"
                    border.color: "black"
                    border.width: 3
                }
                Text {
                    anchors.centerIn: parent
                    visible: tok.tp.s > 0.5
                    text: (index % 4) + 1
                    color: root.inks[tok.owner]
                    font.pixelSize: Math.round(tok.width * 0.5)
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -Math.round(root.u * 0.2)
                    enabled: tok.canMove
                    onClicked: root.doMove(index)
                }
            }
        }
    }

    // ---------- bottom panel ----------
    Item {
        id: panel
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: root.panelH
        visible: root.screenMode === 1

        Rectangle {
            id: diceBox
            x: root.m
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(root.panelH * 0.62)
            height: width
            radius: 22
            color: "white"
            border.width: 8
            border.color: root.fills[root.cur]

            Repeater {
                model: 9
                delegate: Rectangle {
                    width: diceBox.width * 0.2
                    height: width
                    radius: width / 2
                    color: "black"
                    x: diceBox.width * (0.1 + (index % 3) * 0.3)
                    y: diceBox.height * (0.1 + Math.floor(index / 3) * 0.3)
                    visible: root.pipOn(root.dice, index)
                }
            }
            Text {
                anchors.centerIn: parent
                visible: root.dice === 0
                text: "?"
                font.pixelSize: Math.round(diceBox.width * 0.5)
                font.bold: true
                color: "#8a8a8a"
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.primaryAction()
            }
        }

        Item {
            id: info
            x: diceBox.x + diceBox.width + root.m
            width: parent.width - x - root.m
            height: parent.height

            Rectangle {
                id: swatch
                x: 0
                y: Math.round(root.panelH * 0.07)
                width: Math.round(root.panelH * 0.14)
                height: width
                radius: width / 2
                color: root.winner >= 0 ? root.fills[root.winner] : root.fills[root.cur]
                border.color: "black"
                border.width: 3
            }
            Text {
                anchors.left: swatch.right
                anchors.leftMargin: root.m
                anchors.verticalCenter: swatch.verticalCenter
                text: root.winner >= 0 ? (root.names[root.winner] + " wins!")
                                       : (root.names[root.cur] + (root.seatMode[root.cur] === 2 ? " (CPU)" : ""))
                font.pixelSize: Math.round(root.panelH * 0.12)
                font.bold: true
                color: "black"
            }
            Text {
                x: 0
                y: swatch.y + swatch.height + 6
                width: parent.width
                height: Math.round(root.panelH * 0.36)
                text: root.msg
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
                font.pixelSize: Math.round(root.panelH * 0.095)
                color: "black"
            }
            Btn {
                x: 0
                width: parent.width
                height: Math.round(root.panelH * 0.26)
                y: root.panelH - height - Math.round(root.panelH * 0.07)
                label: root.winner >= 0 ? "New game"
                       : (root.seatMode[root.cur] === 2 ? "CPU is playing..."
                          : (root.passPending ? "Next player"
                             : (root.rolled ? "Choose a token" : "Roll dice")))
                dim: root.winner < 0 && (root.seatMode[root.cur] === 2 || (root.rolled && !root.passPending))
                active: root.winner >= 0 || (root.isHumanTurn && (root.passPending || !root.rolled))
                onTapped: root.primaryAction()
            }
        }
    }

    // ---------- setup screen ----------
    Rectangle {
        id: setup
        anchors.fill: parent
        visible: root.screenMode === 0
        color: "white"
        z: 100

        MouseArea { anchors.fill: parent }

        Item {
            id: sc
            width: root.su
            height: root.su / 0.5625
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property real rh: Math.round(width * 0.115)
            readonly property real mg: Math.round(width * 0.04)

            Text {
                id: ttl
                y: sc.mg
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Ludo"
                font.pixelSize: Math.round(sc.width * 0.14)
                font.bold: true
                color: "black"
            }
            Text {
                id: sub
                y: ttl.y + ttl.height
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "2 to 4 players. Tap a mode to change it."
                font.pixelSize: Math.round(sc.width * 0.04)
                color: "black"
            }

            Repeater {
                model: 4
                delegate: Item {
                    x: sc.mg
                    y: sub.y + sub.height + sc.mg + index * (sc.rh + Math.round(sc.mg * 0.4))
                    width: sc.width - 2 * sc.mg
                    height: sc.rh
                    Rectangle {
                        id: sw2
                        width: sc.rh * 0.7
                        height: width
                        radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.fills[index]
                        border.color: "black"
                        border.width: 3
                    }
                    Text {
                        anchors.left: sw2.right
                        anchors.leftMargin: sc.mg
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.names[index]
                        font.pixelSize: Math.round(sc.rh * 0.42)
                        font.bold: true
                        color: "black"
                    }
                    Btn {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(sc.width * 0.36)
                        height: Math.round(sc.rh * 0.86)
                        label: root.modeNames[root.seatMode[index]]
                        active: root.seatMode[index] !== 0
                        onTapped: root.cycleSeat(index)
                    }
                }
            }

            Text {
                id: setupNote
                y: sub.y + sub.height + sc.mg + 4 * (sc.rh + Math.round(sc.mg * 0.4)) + 4
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.setupMsg
                font.pixelSize: Math.round(sc.width * 0.04)
                font.bold: true
                color: "black"
                height: Math.round(sc.width * 0.06)
            }

            Btn {
                id: startBtn
                x: sc.mg
                y: setupNote.y + setupNote.height + 4
                width: sc.width - 2 * sc.mg
                height: sc.rh
                label: "Start new game"
                active: true
                onTapped: root.startGame()
            }
            Btn {
                id: resumeBtn
                x: sc.mg
                y: startBtn.y + startBtn.height + Math.round(sc.mg * 0.4)
                width: sc.width - 2 * sc.mg
                height: sc.rh
                visible: root.gameOn && root.winner < 0
                label: "Resume game"
                onTapped: { root.screenMode = 1; root.maybeCpu() }
            }
            Btn {
                x: sc.mg
                y: startBtn.y + startBtn.height + Math.round(sc.mg * 0.4) + (resumeBtn.visible ? sc.rh + Math.round(sc.mg * 0.4) : 0)
                width: sc.width - 2 * sc.mg
                height: sc.rh
                label: "Close"
                onTapped: root.close()
            }

            Text {
                x: sc.mg
                anchors.bottom: parent.bottom
                anchors.bottomMargin: sc.mg
                width: parent.width - 2 * sc.mg
                wrapMode: Text.WordWrap
                font.pixelSize: Math.round(sc.width * 0.032)
                color: "black"
                text: "Roll a 6 to bring a token out. Land on an opponent to send it back to its yard, except on start squares and grey diamonds, which are safe. A 6, a capture or reaching home gives another roll; three 6s in a row lose the turn. You need the exact roll to reach home. First to bring all four tokens home wins."
            }
        }
    }
}
