import QtQuick
pragma Singleton

QtObject {
    function isRtl(text) {
        const s = String(text || "");
        for (let i = 0; i < s.length; i++) {
            const code = s.charCodeAt(i);
            // Skip ASCII punctuation, digits, whitespace, and control chars
            if (code <= 0x40 || (code >= 0x5B && code <= 0x60) || (code >= 0x7B && code <= 0xBF))
                continue;
            // Arabic / Hebrew / Syriac / Thaana / Presentation Forms
            if (
                (code >= 0x0590 && code <= 0x05FF) ||
                (code >= 0x0600 && code <= 0x06FF) ||
                (code >= 0x0700 && code <= 0x077F) ||
                (code >= 0x08A0 && code <= 0x08FF) ||
                (code >= 0xFB50 && code <= 0xFDFF) ||
                (code >= 0xFE70 && code <= 0xFEFF)
            )
                return true;
            // Strong LTR letter encountered first
            if ((code >= 0x41 && code <= 0x5A) || (code >= 0x61 && code <= 0x7A))
                return false;
        }
        return false;
    }
}
