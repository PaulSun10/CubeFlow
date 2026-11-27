// Pinned cs0x7f state model: 1579492aa43c794d529057386c489702 @ 30ef16c7db1d2758fe359786ee140a0f321b94e9.
/*
MIT Licence

Copyright (c) 2024 Chen Shuang

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
*/
"use strict";

// Destination-to-source sticker permutations in CubeFlow's historical face order.
const turns = {
    U: [4, 6, 5, 1, 8, 7, 3, 2, 0, 22, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 35, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 9, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 63, 65, 64, 68, 67, 53, 55, 52, 51, 58, 59, 60, 50, 49, 62, 57, 61, 66, 54, 56, 69, 70, 71],
    F: [31, 1, 2, 3, 4, 5, 6, 7, 8, 13, 15, 14, 10, 17, 16, 12, 11, 9, 18, 19, 20, 21, 22, 23, 24, 25, 0, 27, 28, 29, 30, 26, 32, 33, 34, 35, 36, 37, 38, 39, 54, 56, 55, 59, 58, 45, 46, 47, 48, 49, 50, 51, 52, 53, 71, 66, 70, 57, 63, 65, 60, 61, 62, 44, 64, 43, 42, 67, 68, 69, 41, 40],
    BR: [0, 1, 2, 3, 17, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 27, 22, 24, 23, 19, 26, 25, 21, 20, 18, 4, 28, 29, 30, 31, 32, 33, 34, 35, 53, 48, 52, 39, 45, 47, 42, 43, 44, 62, 46, 61, 60, 49, 50, 51, 59, 58, 54, 55, 56, 57, 36, 38, 37, 41, 40, 63, 64, 65, 66, 67, 68, 69, 70, 71],
    BL: [0, 1, 2, 3, 4, 5, 6, 7, 18, 9, 10, 11, 12, 8, 14, 15, 16, 17, 13, 19, 20, 21, 22, 23, 24, 25, 26, 31, 33, 32, 28, 35, 34, 30, 29, 27, 71, 37, 70, 69, 40, 41, 42, 68, 67, 44, 39, 43, 48, 36, 38, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 45, 47, 46, 50, 49],
    D: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 27, 29, 28, 32, 31, 17, 19, 16, 15, 22, 23, 24, 14, 13, 26, 21, 25, 30, 18, 20, 33, 34, 35, 40, 42, 41, 37, 44, 43, 39, 38, 36, 58, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 71, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 45],
    B: [0, 1, 2, 3, 18, 20, 19, 23, 22, 9, 10, 11, 12, 13, 14, 15, 16, 17, 35, 30, 34, 21, 27, 29, 24, 25, 26, 8, 28, 7, 6, 31, 32, 33, 5, 4, 67, 37, 38, 39, 40, 41, 42, 43, 44, 49, 51, 50, 46, 53, 52, 48, 47, 45, 54, 55, 56, 57, 58, 59, 60, 61, 36, 63, 64, 65, 66, 62, 68, 69, 70, 71],
    R: [17, 12, 16, 3, 9, 11, 6, 7, 8, 26, 10, 25, 24, 13, 14, 15, 23, 22, 18, 19, 20, 21, 0, 2, 1, 5, 4, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 53, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 63, 58, 60, 59, 55, 62, 61, 57, 56, 54, 40, 64, 65, 66, 67, 68, 69, 70, 71],
    L: [35, 1, 34, 33, 4, 5, 6, 32, 31, 8, 3, 7, 12, 0, 2, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 9, 11, 10, 14, 13, 36, 37, 38, 39, 40, 41, 42, 43, 54, 45, 46, 47, 48, 44, 50, 51, 52, 53, 49, 55, 56, 57, 58, 59, 60, 61, 62, 67, 69, 68, 64, 71, 70, 66, 65, 63]
};

function state(notation) {
    let stickers = Array.from({length: 72}, (_, i) => Math.floor(i / 9));
    const text = notation.trim();
    if (!text) return stickers;
    for (const token of text.split(/\s+/)) {
        const move = /^(U|F|BR|BL|D|B|R|L)('?|2)$/.exec(token);
        if (!move) throw new Error('Invalid FTO notation');
        const p = turns[move[1]];
        stickers = p.map(i => stickers[move[2] ? p[i] : i]);
    }
    return stickers;
}

module.exports = { state };
