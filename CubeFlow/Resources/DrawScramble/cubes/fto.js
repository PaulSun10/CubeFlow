const Canvas = require('canvas');
const replay = require('../fto_state');
const raster = require('../raster_geometry');

// Orthographic views from opposite octahedron vertices. Each half exposes
// four faces. Keep the native 0,4,8 corner order, including on the reverse.
const side = 144, gap = 12, span = 2 * side + gap;
const front = [side / 2, side / 2], back = [span - side / 2, side / 2];
const a = [0, 0], b = [side, 0], c = [side, side], d = [0, side];
const mirror = ([x, y]) => [span - x, y];
const aa = mirror(a), bb = mirror(b), cc = mirror(c), dd = mirror(d);
const vertices = [
    [front,a,b], [front,c,d], [back,aa,dd], [back,cc,bb],
    [back,dd,cc], [back,bb,aa], [front,d,a], [front,b,c]
];
const defaults = ['#ffffff','#44ee00','#aaaaaa','#ff8000','#f4f400','#2266ff','#ff0000','#8800dd'];
// csTimer's octahedron faceNames reordered by its native faceMap.
const labels = ['U', 'F', 'BR', 'BL', 'D', 'B', 'R', 'L'];
function point(v, row, column) {
    return [0,1].map(axis => (1-row/3)*v[0][axis] + (row-column)/3*v[1][axis] + column/3*v[2][axis]);
}
function polygons() {
    const result = [];
    vertices.forEach((v,face) => {
        let sticker = 0;
        for (let row=0;row<3;row++) for(let col=0;col<=row;col++) {
            result.push({face,index:face*9+sticker++, points:[point(v,row,col),point(v,row+1,col),point(v,row+1,col+1)]});
            if(col<row) result.push({face,index:face*9+sticker++,points:[point(v,row,col),point(v,row,col+1),point(v,row+1,col+1)]});
        }
    });
    return result;
}
function genImage(scramble, scheme) {
    const colors = scheme==='default' ? defaults : scheme.match(/#[0-9a-fA-F]{6}/g);
    if (!colors || colors.length!==8) throw new Error('FTO needs eight face colors');
    const stickers = replay.state(scramble);
    const canvas = new Canvas.createCanvas(span+8,side+8), ctx=canvas.getContext('2d');
    const fit=raster.fitted(canvas.width,canvas.height,span,side,ctx.getTransform().a);
    ctx.setTransform(fit.scale,0,0,fit.scale,fit.x,fit.y);
    const edges = new Map();
    for(const polygon of polygons()) {
        ctx.beginPath(); polygon.points.forEach((p,i) => i ? ctx.lineTo(...p) : ctx.moveTo(...p));
        ctx.closePath();ctx.fillStyle=colors[stickers[polygon.index]];ctx.fill();
        for(let i=0;i<3;i++) {
            const a=polygon.points[i],b=polygon.points[(i+1)%3];
            const key=[a,b].map(p=>p.map(x=>x.toFixed(5)).join(',')).sort().join('|');edges.set(key,[a,b]);
        }
    }
    ctx.beginPath(); for(const [a,b] of edges.values()) {ctx.moveTo(...a);ctx.lineTo(...b);}
    ctx.strokeStyle='#000000';ctx.lineJoin='round';ctx.lineWidth=fit.stroke/fit.scale;ctx.stroke();
    vertices.forEach((triangle, face) => {
        const x = triangle.reduce((total, p) => total + p[0], 0) / 3;
        const y = triangle.reduce((total, p) => total + p[1], 0) / 3;
        ctx.faceLabel(labels[face], x, y, 12);
    });
    return canvas.toBuffer();
}
module.exports={genImage,polygons,vertices,labels,width:span+8,height:side+8};
