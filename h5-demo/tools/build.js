#!/usr/bin/env node
/**
 * 打包脚本：把可发布的静态资源收集到 dist/，并生成校验清单与 zip 压缩包。
 *
 *   node tools/build.js
 *   npm run build
 *
 * 产物：
 *   dist/                       可直接丢到任意静态托管（GitHub Pages / Nginx / OSS）
 *   dist/BUILD_INFO.txt         构建时间、版本、文件清单与 SHA-256
 *   dist/cipher1958-h5-<版本>.zip  便于交付/分发（依赖系统 zip 命令，缺失时自动跳过）
 */
'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { execFileSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const DIST = path.join(ROOT, 'dist');
const pkg = JSON.parse(fs.readFileSync(path.join(ROOT, 'package.json'), 'utf8'));

/** 需要进入发布包的文件 / 目录 */
const INCLUDE = ['index.html', 'css', 'js', 'docs', 'README.md', 'CHANGELOG.md'];
/** 明确排除的内容 */
const EXCLUDE = [/\.DS_Store$/, /\.map$/, /\.md\.bak$/];

/**
 * 字体不进版本库（体积大，见根目录 .gitignore），但发布包必须自带，
 * 否则 dist/ 打开后 @font-face 取不到文件会静默回退成楷体。
 * 优先级：子集体积最小 -> 修复版 -> 原版，取第一个存在的。
 */
const FONT_CANDIDATES = [
    'assets/fonts/郭沫若书法字体-subset.ttf',
    'assets/fonts/郭沫若书法字体-fixed.ttf',
    'assets/fonts/郭沫若书法字体.ttf'
];

/** 字表清单（体积小、进版本库），随包发布便于查「某个字能不能用书法字体」 */
const FONT_MANIFEST = 'assets/font-charset.json';

function walk(target) {
    const stat = fs.statSync(target);
    if (stat.isFile()) return [target];
    return fs.readdirSync(target)
        .filter(name => !EXCLUDE.some(re => re.test(name)))
        .sort()
        .flatMap(name => walk(path.join(target, name)));
}

function rmrf(dir) {
    if (fs.existsSync(dir)) fs.rmSync(dir, { recursive: true, force: true });
}

function sha256(file) {
    return crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
}

function main() {
    rmrf(DIST);
    fs.mkdirSync(DIST, { recursive: true });

    const files = INCLUDE
        .map(rel => path.join(ROOT, rel))
        .filter(p => fs.existsSync(p))
        .flatMap(walk);

    // 字体：单独挑一个打进包，并告知用了哪一个
    const fontRel = FONT_CANDIDATES.find(rel => fs.existsSync(path.join(ROOT, rel)));
    if (fontRel) files.push(path.join(ROOT, fontRel));

    // 字表清单（可选，缺失时只提示）
    const hasManifest = fs.existsSync(path.join(ROOT, FONT_MANIFEST));
    if (hasManifest) files.push(path.join(ROOT, FONT_MANIFEST));

    const manifest = [];
    let totalBytes = 0;
    for (const abs of files) {
        const rel = path.relative(ROOT, abs);
        const dest = path.join(DIST, rel);
        fs.mkdirSync(path.dirname(dest), { recursive: true });
        fs.copyFileSync(abs, dest);
        const size = fs.statSync(abs).size;
        totalBytes += size;
        manifest.push({ path: rel.split(path.sep).join('/'), bytes: size, sha256: sha256(abs) });
    }

    const stamp = new Date().toISOString();
    const lines = [
        '《密信·1958》H5 构建产物',
        '版本      : ' + pkg.version,
        '构建时间  : ' + stamp,
        '文件数量  : ' + manifest.length,
        '总大小    : ' + (totalBytes / 1024).toFixed(1) + ' KB',
        '',
        '文件清单（SHA-256）',
        '------------------'
    ].concat(manifest.map(m => `${m.sha256}  ${String(m.bytes).padStart(8)}  ${m.path}`));
    lines.push('', '部署方式：把本目录内容整体上传到任意静态服务器即可，无需后端。');
    lines.push('本地预览：node tools/serve.js 8080');
    fs.writeFileSync(path.join(DIST, 'BUILD_INFO.txt'), lines.join('\n') + '\n', 'utf8');
    fs.writeFileSync(path.join(DIST, 'manifest.json'),
        JSON.stringify({ name: pkg.name, version: pkg.version, builtAt: stamp, files: manifest }, null, 2), 'utf8');

    // 打 zip（可选）
    const zipName = `cipher1958-h5-${pkg.version}.zip`;
    const zipPath = path.join(DIST, zipName);
    let zipped = false;
    try {
        execFileSync('zip', ['-r', '-q', zipName, '.', '-x', zipName, '-x', 'BUILD_INFO.txt'],
            { cwd: DIST, stdio: 'pipe' });
        zipped = fs.existsSync(zipPath);
    } catch (e) {
        zipped = false;
    }

    console.log('构建完成：dist/');
    console.log('  文件 %d 个，共 %s KB', manifest.length, (totalBytes / 1024).toFixed(1));
    if (fontRel) {
        console.log('  字体 %s（%s KB）', fontRel, (fs.statSync(path.join(ROOT, fontRel)).size / 1024).toFixed(1));
    } else {
        console.log('  警告：未找到任何字体文件，包内 @font-face 会回退到楷体');
        console.log('        先在根目录放好「郭沫若书法字体.ttf」并运行 tools/font-repair.js');
    }
    if (!hasManifest) {
        console.log('  提示：未找到 %s，可运行 npm run font:manifest 生成字表清单', FONT_MANIFEST);
    }
    if (zipped) {
        const kb = (fs.statSync(zipPath).size / 1024).toFixed(1);
        console.log('  压缩包 %s（%s KB）', zipName, kb);
    } else {
        console.log('  未生成 zip（系统缺少 zip 命令），dist/ 目录可直接部署');
    }
    console.log('  校验清单 dist/BUILD_INFO.txt');
}

main();
