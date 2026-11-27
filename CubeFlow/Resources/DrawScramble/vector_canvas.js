// Canvas recorder for the fitted polygon renderers. Geometry and state still
// come from the bundled DrawScramble modules, not from a second puzzle engine.
let viewport, packet;
const join = {miter: 0, round: 1, bevel: 2};
const cap = {butt: 0, round: 1, square: 2};
function rgb(hex) {
    if (typeof hex !== 'string' || !/^#([a-f\d]{3}|[a-f\d]{6})$/i.test(hex)) {
        throw new Error('Unsupported paint color');
    }
    const digits = hex.slice(1);
    return parseInt(digits.length === 3 ? digits.replace(/./g, c => c + c) : digits, 16);
}
const canvasShim = {
    createCanvas: function(width, height) {
        const scaleFit = Math.min(viewport[0] / width, viewport[1] / height);
        const pixelWidth = Math.max(1, Math.floor(width * scaleFit * viewport[2]));
        const scale = pixelWidth / width;
        const pixelHeight = Math.ceil(height * scale);
        const stream = [];
        let a = scale, d = scale, x = 0, y = 0;
        function point(op, px, py) {
            stream.push(op, a * px + x, d * py + y);
        }
        const context = {
            getTransform: () => ({a, d}),
            setTransform: (sa, b, c, sd, sx, sy) => {
                if (b !== 0 || c !== 0 || sa !== sd || sa <= 0) throw new Error('Unsupported canvas transform');
                [a, d, x, y] = [sa, sd, sx, sy];
            },
            beginPath: () => stream.push(0),
            moveTo: (px, py) => point(1, px, py),
            lineTo: (px, py) => point(2, px, py),
            bezierCurveTo: (x1, y1, x2, y2, px, py) => {
                point(6, x1, y1);
                stream.push(a * x2 + x, d * y2 + y, a * px + x, d * py + y);
            },
            arc: (px, py, radius, start, end) => {
                if (start !== 0 || end !== 2 * Math.PI) throw new Error('Expected a full dial circle');
                point(7, px, py);
                stream.push(a * radius, d * radius);
            },
            closePath: () => stream.push(3),
            fillStyle: '#000',
            strokeStyle: '#000',
            lineJoin: 'miter',
            lineCap: 'butt',
            lineWidth: 1,
            fill: () => stream.push(4, rgb(context.fillStyle)),
            stroke: () => {
                const stretched = a !== d;
                stream.push(stretched ? 8 : 5, rgb(context.strokeStyle),
                    a * context.lineWidth * (legacy ? strokeScale : 1),
                    join[context.lineJoin], cap[context.lineCap]);
                if (stretched) stream.push(d / a);
            },
            fillText: (word, px, py) => {
                if ((word !== 'U' && word !== 'F') || context.font !== '20px serif' ||
                    context.textAlign !== 'center' || context.textBaseline !== 'middle') {
                    throw new Error('Unexpected diagram label');
                }
                point(9, px, py);
                stream.push(word.charCodeAt(0), 20 * a, d / a, rgb(context.fillStyle));
            },
            faceLabel: (word, px, py, size) => {
                point(10, px, py);
                stream.push(size * a, word.length, ...Array.from(word, c => c.charCodeAt(0)));
            },
        };
        if (legacy && strokeScale > 1) {
            const inset = strokeScale * 10 / 2 + 1 / scale;
            a *= (width - 2 * inset) / width;
            d *= (height - 2 * inset) / height;
            x = y = inset * scale;
        }
        return {
            width: pixelWidth,
            height: pixelHeight,
            getContext: () => context,
            toBuffer: () => (packet = [pixelWidth, pixelHeight, ...stream]),
        };
    }
};
const cache = Object.create(null);
const factories = Object.create(null);
function define(name, source) {
    factories[name] = new Function('require', 'module', 'exports', source);
}
function requireModule(name) {
    if (name === 'canvas') return canvasShim;
    if (cache[name]) return cache[name].exports;
    if (!factories[name]) throw new Error('Missing module: ' + name);
    const module = {exports:{}};
    cache[name] = module;
    factories[name](request => {
        if (!request.startsWith('.')) return requireModule(request.replace(/\.js$/, ''));
        const path = name.split('/').slice(0,-1);
        for (const component of request.split('/')) {
            if (component === '..') path.pop();
            else if (component !== '.' && component) path.push(component);
        }
        return requireModule(path.join('/').replace(/\.js$/, ''));
    }, module, module.exports);
    return module.exports;
}
let legacy, strokeScale;
function record(key, scramble, palette, stroke, width, height, dpr) {
    packet = null;
    viewport = [width, height, dpr];
    globalThis.cubeFlowDiagramStrokeScale = stroke;
    legacy = !/^(111|222|333|444|555|666|777|888|999|fto)$/.test(key);
    strokeScale = stroke;
    requireModule('main').genImage(key, scramble, palette);
    return JSON.stringify(packet);
}
// Explicitly expose entry points to the JavaScriptCore host.
globalThis.define = define;
globalThis.record = record;
