import QtQuick
import qs.Core
import qs.Core.Components
import qs.Core.Utils

Item {
    id: rootItem

    property string text: ""
    property int customSize: Constants.sizeSm
    property font font: Qt.font({
        "family": Constants.fontFamily
    })
    property color color: Theme.fg
    property int elide: Text.ElideRight
    property int wrapMode: Text.NoWrap
    property int horizontalAlignment: Text.AlignLeft
    property real lineHeight: 1
    property int typeInterval: 30
    property int maximumLineCount: 2147483647
    property bool animate: true
    property var restartKey: null
    property int maxTypedSteps: 0

    readonly property bool _isRtl: TextUtils.isRtl(rootItem.text)
    readonly property string _bidiPrefix: _isRtl ? "\u200F" : ""
    readonly property var _graphemes: segmentGraphemes(rootItem.text)
    property int _step: 0
    property bool _completed: false

    function segmentGraphemes(str) {
        if (!str || str.length === 0)
            return [];

        if (typeof Intl !== "undefined" && typeof Intl.Segmenter === "function") {
            const segmenter = new Intl.Segmenter(undefined, {
                "granularity": "grapheme"
            });
            const out = [];
            for (const part of segmenter.segment(str))
                out.push(part.segment);
            return out;
        }

        function readCp(s, pos) {
            const hi = s.charCodeAt(pos);
            if (hi >= 0xD800 && hi <= 0xDBFF && pos + 1 < s.length) {
                const lo = s.charCodeAt(pos + 1);
                if (lo >= 0xDC00 && lo <= 0xDFFF)
                    return {
                        "cp": ((hi - 0xD800) << 10) + (lo - 0xDC00) + 0x10000,
                        "len": 2
                    };
            }
            return {
                "cp": hi,
                "len": 1
            };
        }

        function isRegionalIndicator(cp) {
            return cp >= 0x1F1E6 && cp <= 0x1F1FF;
        }

        function isExtend(cp) {
            return (cp >= 0xFE00 && cp <= 0xFE0F)
                || (cp >= 0xE0100 && cp <= 0xE01EF)
                || (cp >= 0x1F3FB && cp <= 0x1F3FF)
                || cp === 0x20E3
                || (cp >= 0x0300 && cp <= 0x036F)
                || (cp >= 0x1AB0 && cp <= 0x1AFF)
                || (cp >= 0x1DC0 && cp <= 0x1DFF)
                || (cp >= 0x20D0 && cp <= 0x20FF)
                || (cp >= 0xFE20 && cp <= 0xFE2F)
                || (cp >= 0x0610 && cp <= 0x061A)
                || (cp >= 0x064B && cp <= 0x065F)
                || cp === 0x0670
                || (cp >= 0x06D6 && cp <= 0x06DC)
                || (cp >= 0x06DF && cp <= 0x06E4)
                || (cp >= 0x06E7 && cp <= 0x06E8)
                || (cp >= 0x06EA && cp <= 0x06ED)
                || (cp >= 0x08D3 && cp <= 0x08E1)
                || (cp >= 0x08E3 && cp <= 0x08FF)
                || (cp >= 0x0591 && cp <= 0x05BD)
                || cp === 0x05BF
                || (cp >= 0x05C1 && cp <= 0x05C2)
                || (cp >= 0x05C4 && cp <= 0x05C5)
                || cp === 0x05C7
                || (cp >= 0xE0020 && cp <= 0xE007F);
        }

        const clusters = [];
        let i = 0;
        while (i < str.length) {
            const cur = readCp(str, i);
            let cluster = str.slice(i, i + cur.len);
            i += cur.len;

            if (cur.cp === 0x0D && i < str.length && str.charCodeAt(i) === 0x0A) {
                cluster += "\n";
                i++;
                clusters.push(cluster);
                continue;
            }

            if (isRegionalIndicator(cur.cp) && i < str.length) {
                const riNext = readCp(str, i);
                if (isRegionalIndicator(riNext.cp)) {
                    cluster += str.slice(i, i + riNext.len);
                    i += riNext.len;
                }
            }

            while (i < str.length) {
                const next = readCp(str, i);
                if (next.cp === 0x200D) {
                    cluster += str.slice(i, i + next.len);
                    i += next.len;
                    if (i < str.length) {
                        const joined = readCp(str, i);
                        cluster += str.slice(i, i + joined.len);
                        i += joined.len;
                    }
                    continue;
                }
                if (isExtend(next.cp)) {
                    cluster += str.slice(i, i + next.len);
                    i += next.len;
                    continue;
                }
                break;
            }
            clusters.push(cluster);
        }
        return clusters;
    }

    function _resetTyping() {
        typeTimer.stop();
        if (!rootItem.animate || rootItem._graphemes.length === 0) {
            rootItem._step = rootItem._graphemes.length;
        } else {
            rootItem._step = 0;
            typeTimer.restart();
        }
    }

    implicitWidth: hiddenText.implicitWidth
    implicitHeight: hiddenText.implicitHeight

    Component.onCompleted: {
        _completed = true;
        _resetTyping();
    }
    onTextChanged: {
        if (_completed)
            _resetTyping();
    }
    onRestartKeyChanged: {
        if (_completed)
            _resetTyping();
    }
    onAnimateChanged: {
        if (_completed)
            _resetTyping();
    }

    Timer {
        id: typeTimer

        interval: rootItem.typeInterval
        repeat: true
        running: rootItem.animate && rootItem._step < rootItem._graphemes.length
        onTriggered: {
            rootItem._step++;
            if (rootItem.maxTypedSteps > 0 && rootItem._step >= rootItem.maxTypedSteps)
                rootItem._step = rootItem._graphemes.length;
        }
    }

    ThemedText {
        id: hiddenText

        width: rootItem.width
        text: rootItem.text.length > 0 ? (rootItem._bidiPrefix + rootItem.text) : ""
        textFormat: Text.PlainText
        customSize: rootItem.customSize
        font.weight: rootItem.font.weight
        font.bold: rootItem.font.bold
        font.italic: rootItem.font.italic
        font.family: rootItem.font.family
        maximumLineCount: rootItem.maximumLineCount
        elide: rootItem.wrapMode === Text.NoWrap ? Text.ElideNone : rootItem.elide
        wrapMode: rootItem.wrapMode
        horizontalAlignment: rootItem.horizontalAlignment
        lineHeight: rootItem.lineHeight
        visible: false
    }

    ThemedText {
        id: mainText

        anchors.fill: parent
        text: rootItem._step > 0 ? (rootItem._bidiPrefix + rootItem._graphemes.slice(0, rootItem._step).join("")) : ""
        textFormat: Text.PlainText
        customSize: rootItem.customSize
        font.weight: rootItem.font.weight
        font.bold: rootItem.font.bold
        font.italic: rootItem.font.italic
        font.family: rootItem.font.family
        color: rootItem.color
        maximumLineCount: rootItem.maximumLineCount
        elide: rootItem.elide
        wrapMode: rootItem.wrapMode
        horizontalAlignment: rootItem.horizontalAlignment
        lineHeight: rootItem.lineHeight
    }

}
