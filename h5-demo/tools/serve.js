#!/usr/bin/env node
/**
 * 零依赖静态服务器（用于本地预览《密信·1958》H5）
 *
 *   node tools/serve.js [端口]
 *   npm start
 *
 * 之所以不用第三方依赖：整个项目保持「开箱即用、无需 npm install」。
 */
'use strict';

const http = require('http');
const fs = require('fs');
const os = require('os');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const PORT = Number(process.argv[2] || process.env.PORT || 8080);
const HOST = process.env.HOST || '0.0.0.0';

const MIME = {
    '.html': 'text/html; charset=utf-8',
    '.js': 'text/javascript; charset=utf-8',
    '.mjs': 'text/javascript; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.json': 'application/json; charset=utf-8',
    '.svg': 'image/svg+xml',
    '.png': 'image/png',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.webp': 'image/webp',
    '.ico': 'image/x-icon',
    '.woff': 'font/woff',
    '.woff2': 'font/woff2',
    '.ttf': 'font/ttf',
    '.mp3': 'audio/mpeg',
    '.ogg': 'audio/ogg',
    '.wav': 'audio/wav',
    '.map': 'application/json; charset=utf-8',
    '.txt': 'text/plain; charset=utf-8',
    '.md': 'text/markdown; charset=utf-8'
};

function send(res, status, body, headers) {
    res.writeHead(status, Object.assign({
        'Cache-Control': 'no-cache',
        'X-Content-Type-Options': 'nosniff'
    }, headers || {}));
    res.end(body);
}

const server = http.createServer((req, res) => {
    let pathname;
    try {
        pathname = decodeURIComponent(new URL(req.url, 'http://localhost').pathname);
    } catch (e) {
        return send(res, 400, 'Bad Request');
    }
    if (pathname.endsWith('/')) pathname += 'index.html';

    const filePath = path.join(ROOT, path.normalize(pathname));
    if (!filePath.startsWith(ROOT)) return send(res, 403, 'Forbidden');

    fs.stat(filePath, (err, stat) => {
        if (err || !stat.isFile()) {
            return send(res, 404, 'Not Found: ' + pathname, { 'Content-Type': 'text/plain; charset=utf-8' });
        }
        const ext = path.extname(filePath).toLowerCase();
        const type = MIME[ext] || 'application/octet-stream';
        res.writeHead(200, {
            'Content-Type': type,
            'Content-Length': stat.size,
            'Cache-Control': 'no-cache'
        });
        fs.createReadStream(filePath).pipe(res);
    });
});

function localAddresses() {
    const out = [];
    const nets = os.networkInterfaces();
    Object.keys(nets).forEach(name => {
        (nets[name] || []).forEach(net => {
            if (net.family === 'IPv4' && !net.internal) out.push(net.address);
        });
    });
    return out;
}

server.listen(PORT, HOST, () => {
    console.log('《密信·1958》H5 本地预览已启动：');
    console.log('  本机   http://localhost:' + PORT + '/');
    localAddresses().forEach(ip => {
        console.log('  局域网 http://' + ip + ':' + PORT + '/   （手机同网段可直接访问）');
    });
    console.log('  自检   http://localhost:' + PORT + '/?dev=1&level=1&shots=27.5,0.873');
    console.log('按 Ctrl+C 结束。');
});
