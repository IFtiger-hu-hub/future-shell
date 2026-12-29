.pragma library

// Pure-JS ISO/IEC 18004 Byte-mode QR Code Matrix Encoder (Versions 1..6, zero fork, 0ms synchronous).
// Uses Error Correction Level M up to 106 UTF-8 bytes, falling back to Level L up to 134 UTF-8 bytes.

var _EXP = new Array(512);
var _LOG = new Array(256);
(function initGf() {
    var x = 1;
    for (var i = 0; i < 255; i++) {
        _EXP[i] = x;
        _LOG[x] = i;
        x <<= 1;
        if (x & 0x100)
            x ^= 0x11D;
    }
    for (var j = 255; j < 512; j++)
        _EXP[j] = _EXP[j - 255];
})();

function _gfMul(a, b) {
    if (a === 0 || b === 0)
        return 0;
    return _EXP[_LOG[a] + _LOG[b]];
}

function _rsGeneratorPoly(degree) {
    var poly = [1];
    for (var i = 0; i < degree; i++) {
        var next = new Array(poly.length + 1);
        for (var k = 0; k < next.length; k++)
            next[k] = 0;
        var root = _EXP[i];
        for (var j = 0; j < poly.length; j++) {
            next[j] ^= poly[j];
            next[j + 1] ^= _gfMul(poly[j], root);
        }
        poly = next;
    }
    return poly;
}

function _rsEncode(data, ecLen) {
    var gen = _rsGeneratorPoly(ecLen);
    var rem = new Array(ecLen);
    for (var i = 0; i < ecLen; i++)
        rem[i] = 0;
    for (var d = 0; d < data.length; d++) {
        var factor = data[d] ^ rem[0];
        for (var k = 0; k < ecLen - 1; k++)
            rem[k] = rem[k + 1];
        rem[ecLen - 1] = 0;
        if (factor !== 0) {
            for (var m = 0; m < ecLen; m++)
                rem[m] ^= _gfMul(gen[m + 1], factor);
        }
    }
    return rem;
}

function _utf8Bytes(str) {
    var s = String(str || "");
    var out = [];
    for (var i = 0; i < s.length; i++) {
        var c = s.charCodeAt(i);
        if (c < 0x80) {
            out.push(c);
        } else if (c < 0x800) {
            out.push(0xC0 | (c >> 6));
            out.push(0x80 | (c & 0x3F));
        } else if (c >= 0xD800 && c <= 0xDBFF && i + 1 < s.length) {
            var c2 = s.charCodeAt(++i);
            var cp = 0x10000 + (((c & 0x3FF) << 10) | (c2 & 0x3FF));
            out.push(0xF0 | (cp >> 18));
            out.push(0x80 | ((cp >> 12) & 0x3F));
            out.push(0x80 | ((cp >> 6) & 0x3F));
            out.push(0x80 | (cp & 0x3F));
        } else {
            out.push(0xE0 | (c >> 12));
            out.push(0x80 | ((c >> 6) & 0x3F));
            out.push(0x80 | (c & 0x3F));
        }
    }
    return out;
}

// Spec entries for Versions 1..6: [version, ecLevelBits (M=0, L=1), totalDataCw, numBlocks, ecPerBlock, alignCenter]
var _SPECS = [
    { v: 1, ecBits: 0, dataCw: 16,  blocks: 1, ecCw: 10, align: [] },
    { v: 2, ecBits: 0, dataCw: 28,  blocks: 1, ecCw: 16, align: [6, 18] },
    { v: 3, ecBits: 0, dataCw: 44,  blocks: 1, ecCw: 26, align: [6, 22] },
    { v: 4, ecBits: 0, dataCw: 64,  blocks: 2, ecCw: 18, align: [6, 26] },
    { v: 5, ecBits: 0, dataCw: 86,  blocks: 2, ecCw: 24, align: [6, 30] },
    { v: 6, ecBits: 0, dataCw: 108, blocks: 4, ecCw: 16, align: [6, 34] },
    { v: 6, ecBits: 1, dataCw: 136, blocks: 2, ecCw: 18, align: [6, 34] }
];

function _pickSpec(byteLen) {
    for (var i = 0; i < _SPECS.length; i++) {
        // 4-bit mode + 8-bit length = 12 bits = 1.5 bytes -> max bytes = dataCw - 2
        if (byteLen <= _SPECS[i].dataCw - 2)
            return _SPECS[i];
    }
    return _SPECS[_SPECS.length - 1];
}

function _formatBits(ecBits, mask) {
    var data = (ecBits << 3) | mask;
    var rem = data << 10;
    for (var i = 14; i >= 10; i--) {
        if ((rem >> i) & 1)
            rem ^= (0x537 << (i - 10));
    }
    return ((data << 10) | rem) ^ 0x5412;
}

function _maskBit(mask, r, c) {
    if (mask === 0) return ((r + c) % 2) === 0;
    if (mask === 1) return (r % 2) === 0;
    if (mask === 2) return (c % 3) === 0;
    if (mask === 3) return ((r + c) % 3) === 0;
    if (mask === 4) return ((Math.floor(r / 2) + Math.floor(c / 3)) % 2) === 0;
    if (mask === 5) return ((r * c) % 2 + (r * c) % 3) === 0;
    if (mask === 6) return (((r * c) % 2 + (r * c) % 3) % 2) === 0;
    return (((r + c) % 2 + (r * c) % 3) % 2) === 0;
}

function _placeFormat(grid, size, ecBits, mask) {
    var bits = _formatBits(ecBits, mask);
    // Around top-left finder: bit 0 (LSB) at (8,0)? No: ISO places bit 14 at (8,0) or bit 0 at (8,0)?
    // ISO/IEC 18004 Fig 25: bit 14 (MSB) is at (8,0) & (size-1, 8); bit 0 (LSB) is at (0,8) & (8, size-1).
    var tlCoords = [
        [8, 0], [8, 1], [8, 2], [8, 3], [8, 4], [8, 5], [8, 7], [8, 8],
        [7, 8], [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8]
    ];
    for (var i = 0; i < 15; i++) {
        var dark = ((bits >> (14 - i)) & 1) === 1;
        grid[tlCoords[i][0]][tlCoords[i][1]] = dark ? 1 : 0;
    }
    // Bottom-left (bits 14..8 going up col 8) & Top-right (bits 7..0 going right on row 8)
    for (var j = 0; j < 7; j++) {
        var d1 = ((bits >> (14 - j)) & 1) === 1;
        grid[size - 1 - j][8] = d1 ? 1 : 0;
    }
    for (var k = 0; k < 8; k++) {
        var d2 = ((bits >> (7 - k)) & 1) === 1;
        grid[8][size - 8 + k] = d2 ? 1 : 0;
    }
}

function _penaltyScore(grid, size) {
    var score = 0;
    var r, c;
    // Rule 1: runs of >= 5 same-color modules
    for (r = 0; r < size; r++) {
        var runR = 1;
        for (c = 1; c < size; c++) {
            if (grid[r][c] === grid[r][c - 1]) {
                runR++;
                if (runR === 5) score += 3;
                else if (runR > 5) score += 1;
            } else {
                runR = 1;
            }
        }
    }
    for (c = 0; c < size; c++) {
        var runC = 1;
        for (r = 1; r < size; r++) {
            if (grid[r][c] === grid[r - 1][c]) {
                runC++;
                if (runC === 5) score += 3;
                else if (runC > 5) score += 1;
            } else {
                runC = 1;
            }
        }
    }
    // Rule 2: 2x2 blocks
    for (r = 0; r < size - 1; r++) {
        for (c = 0; c < size - 1; c++) {
            var v = grid[r][c];
            if (v === grid[r][c + 1] && v === grid[r + 1][c] && v === grid[r + 1][c + 1])
                score += 3;
        }
    }
    return score;
}

function encode(text) {
    var bytes = _utf8Bytes(text || "FutureShell");
    var spec = _pickSpec(bytes.length);
    if (bytes.length > spec.dataCw - 2) {
        var cut = spec.dataCw - 2;
        // Back off past trailing UTF-8 continuation bytes (10xxxxxx) and any incomplete lead byte
        while (cut > 0 && (bytes[cut] & 0xC0) === 0x80)
            cut--;
        bytes = bytes.slice(0, cut);
    }

    // 1. Build bit stream: Byte mode (0100) + 8-bit length + bytes + terminator + pad bytes
    var bits = [];
    function pushBits(val, count) {
        for (var b = count - 1; b >= 0; b--)
            bits.push((val >> b) & 1);
    }
    pushBits(0x4, 4);
    pushBits(bytes.length, 8);
    for (var i = 0; i < bytes.length; i++)
        pushBits(bytes[i], 8);

    var maxBits = spec.dataCw * 8;
    var term = Math.min(4, maxBits - bits.length);
    pushBits(0, term);
    while ((bits.length % 8) !== 0)
        bits.push(0);

    var dataCw = [];
    for (var p = 0; p < bits.length; p += 8) {
        var byteVal = 0;
        for (var q = 0; q < 8; q++)
            byteVal = (byteVal << 1) | bits[p + q];
        dataCw.push(byteVal);
    }
    var padToggle = 0;
    while (dataCw.length < spec.dataCw) {
        dataCw.push(padToggle === 0 ? 0xEC : 0x11);
        padToggle ^= 1;
    }

    // 2. Split into equal blocks & compute RS error correction
    var blockDataLen = Math.floor(spec.dataCw / spec.blocks);
    var dataBlocks = [];
    var ecBlocks = [];
    for (var blk = 0; blk < spec.blocks; blk++) {
        var slice = dataCw.slice(blk * blockDataLen, (blk + 1) * blockDataLen);
        dataBlocks.push(slice);
        ecBlocks.push(_rsEncode(slice, spec.ecCw));
    }

    var finalBytes = [];
    for (var ci = 0; ci < blockDataLen; ci++) {
        for (var bi = 0; bi < spec.blocks; bi++)
            finalBytes.push(dataBlocks[bi][ci]);
    }
    for (var ei = 0; ei < spec.ecCw; ei++) {
        for (var bj = 0; bj < spec.blocks; bj++)
            finalBytes.push(ecBlocks[bj][ei]);
    }

    var streamBits = [];
    for (var fb = 0; fb < finalBytes.length; fb++) {
        for (var sh = 7; sh >= 0; sh--)
            streamBits.push((finalBytes[fb] >> sh) & 1);
    }
    // Remainder bits (7 for V2..6)
    if (spec.v >= 2) {
        for (var rb = 0; rb < 7; rb++)
            streamBits.push(0);
    }

    // 3. Allocate matrix & reserve function patterns
    var size = spec.v * 4 + 17;
    var base = new Array(size);
    var reserved = new Array(size);
    for (var r = 0; r < size; r++) {
        base[r] = new Array(size);
        reserved[r] = new Array(size);
        for (var c = 0; c < size; c++) {
            base[r][c] = 0;
            reserved[r][c] = false;
        }
    }

    function setFunc(rr, cc, dark) {
        if (rr < 0 || rr >= size || cc < 0 || cc >= size)
            return;
        base[rr][cc] = dark ? 1 : 0;
        reserved[rr][cc] = true;
    }

    function placeFinder(topR, leftC) {
        for (var dr = -1; dr <= 7; dr++) {
            for (var dc = -1; dc <= 7; dc++) {
                var rr = topR + dr;
                var cc = leftC + dc;
                if (rr < 0 || rr >= size || cc < 0 || cc >= size)
                    continue;
                var inOuter = (dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6);
                var onRim = (dr === 0 || dr === 6 || dc === 0 || dc === 6);
                var inCore = (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4);
                setFunc(rr, cc, inOuter && (onRim || inCore));
            }
        }
    }

    placeFinder(0, 0);
    placeFinder(0, size - 7);
    placeFinder(size - 7, 0);

    // Alignment patterns
    var ac = spec.align;
    for (var ai = 0; ai < ac.length; ai++) {
        for (var aj = 0; aj < ac.length; aj++) {
            var ar = ac[ai];
            var acol = ac[aj];
            if (reserved[ar][acol])
                continue;
            for (var adr = -2; adr <= 2; adr++) {
                for (var adc = -2; adc <= 2; adc++) {
                    var dist = Math.max(Math.abs(adr), Math.abs(adc));
                    setFunc(ar + adr, acol + adc, dist !== 1);
                }
            }
        }
    }

    // Timing patterns
    for (var t = 8; t < size - 8; t++) {
        if (!reserved[6][t])
            setFunc(6, t, (t % 2) === 0);
        if (!reserved[t][6])
            setFunc(t, 6, (t % 2) === 0);
    }

    // Dark module & reserve format areas
    setFunc(size - 8, 8, true);
    for (var f = 0; f < 9; f++) {
        if (!reserved[8][f]) setFunc(8, f, false);
        if (!reserved[f][8]) setFunc(f, 8, false);
    }
    for (var f2 = 0; f2 < 8; f2++) {
        if (!reserved[8][size - 8 + f2]) setFunc(8, size - 8 + f2, false);
        if (f2 < 7 && !reserved[size - 1 - f2][8]) setFunc(size - 1 - f2, 8, false);
    }

    // 4. Zigzag data placement
    var bitIdx = 0;
    var upward = true;
    for (var rightCol = size - 1; rightCol >= 1; rightCol -= 2) {
        if (rightCol === 6)
            rightCol = 5;
        for (var step = 0; step < size; step++) {
            var row = upward ? (size - 1 - step) : step;
            for (var dx = 0; dx < 2; dx++) {
                var col = rightCol - dx;
                if (!reserved[row][col]) {
                    base[row][col] = (bitIdx < streamBits.length) ? streamBits[bitIdx++] : 0;
                }
            }
        }
        upward = !upward;
    }

    // 5. Evaluate masks 0..7 and pick lowest penalty
    var bestGrid = null;
    var bestScore = 1e9;
    for (var mask = 0; mask < 8; mask++) {
        var trial = new Array(size);
        for (var tr = 0; tr < size; tr++) {
            trial[tr] = new Array(size);
            for (var tc = 0; tc < size; tc++) {
                var bit = base[tr][tc];
                if (!reserved[tr][tc] && _maskBit(mask, tr, tc))
                    bit ^= 1;
                trial[tr][tc] = bit;
            }
        }
        _placeFormat(trial, size, spec.ecBits, mask);
        var sc = _penaltyScore(trial, size);
        if (sc < bestScore) {
            bestScore = sc;
            bestGrid = trial;
        }
    }

    return {
        size: size,
        version: spec.v,
        ecLevel: spec.ecBits === 0 ? "M" : "L",
        modules: bestGrid
    };
}
