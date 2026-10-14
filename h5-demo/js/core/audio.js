/**
 * 《密信·1958》H5 —— 音频（全部由 WebAudio 实时合成，不依赖任何音频文件）
 *
 * 好处：项目零外部资源依赖，离线可玩，仓库体积小。
 * 若浏览器不支持 WebAudio，所有调用都会安静地失败，不影响游戏流程。
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};

    var ctx = null;
    var masterSfx = null;
    var masterMusic = null;
    var noiseBuffer = null;
    var started = false;
    var config = { musicVolume: 60, sfxVolume: 80, quality: 'medium' };
    var music = { playing: false, timer: null, nextTime: 0, step: 0 };

    // 校歌《永恒的东风》（郭沫若词 / 吕骥曲）主旋律，1=F，每乐句 16 个八分音符
    var N = {                               // 简谱音级 -> 频率（Hz）
        '1': 349.23, '2': 392.00, '3': 440.00, '4': 466.16,
        '5': 523.25, '6': 587.33, '7': 659.25, 'i': 698.46
    };
    function lo(n) { return N[n] / 2; }    // 低音（下方加点）
    var MELODY = [
        // 迎接着永恒的东风，
        523.25, 587.33, 587.33, 0, 523.25, 392.00, 392.00, 0, 440.00, 0, 0, 0, 349.23, 0, 392.00, 0,
        // 把红旗高举起来
        392.00, 0, 523.25, 0, 523.25, 440.00, 440.00, 0, 523.25, 392.00, 392.00, 0, 349.23, 349.23, 392.00, 0,
        // 插上科学的高峰
        523.25, 0, 0, 0, 587.33, 0, 523.25, 466.16, 0, 0, 392.00, 440.00, 587.33, 0, 440.00, 0,
        // 科学的高峰在不断创造
        523.25, 523.25, 587.33, 0, 523.25, 440.00, 440.00, 0, 349.23, 349.23, 392.00, 0, 523.25, 0, 0, 0,
        // 高峰要高到无穷
        587.33, 523.25, 523.25, 0, 349.23, 440.00, 523.25, 587.33, 440.00, 0, 0, 0, 0, 0, 0, 0,
        // 红旗要红过九重
        523.25, 0, 587.33, 0, 523.25, 440.00, 392.00, 440.00, 523.25, 0, 0, 0, 0, 0, 0, 0,
        // 我们是中国的好儿女，要刻苦锻炼
        440.00, 440.00, 440.00, 0, 440.00, 440.00, 440.00, 0, 392.00, 440.00, 392.00, 349.23, 261.63, 0, 293.66, 0,
        // 辛勤劳动，在党的温暖抚育
        349.23, 440.00, 587.33, 0, 440.00, 0, 0, 0, 293.66, 293.66, 440.00, 440.00, 392.00, 0, 440.00, 0,
        // 坚强领导下，为共产主义事业做先锋
        392.00, 440.00, 392.00, 349.23, 261.63, 0, 293.66, 0, 523.25, 523.25, 440.00, 440.00, 440.00, 0, 523.25, 0,
        // 又红又专，理实交融，团结互助，活泼英勇
        349.23, 440.00, 440.00, 440.00, 523.25, 523.25, 523.25, 0, 587.33, 587.33, 523.25, 0, 659.25, 0, 523.25, 0,
        // 永远向人民学习
        587.33, 587.33, 587.33, 0, 587.33, 0, 523.25, 440.00, 0, 0, 392.00, 0, 523.25, 349.23, 0, 0,
        // 学习伟大领袖毛泽东
        349.23, 0, 587.33, 0, 523.25, 523.25, 349.23, 0, 440.00, 0, 392.00, 0, 0, 0, 0, 0
    ];
    var BASS = [lo('1'), lo('1'), lo('7'), lo('7'), lo('1'), lo('1'), lo('5'), lo('5')];
    var STEP = 0.30;

    function supported() {
        return !!(global.AudioContext || global.webkitAudioContext);
    }

    function init() {
        if (started || !supported()) return started;
        try {
            var Ctor = global.AudioContext || global.webkitAudioContext;
            ctx = new Ctor();
            masterSfx = ctx.createGain();
            masterSfx.gain.value = config.sfxVolume / 100;
            masterSfx.connect(ctx.destination);

            masterMusic = ctx.createGain();
            masterMusic.gain.value = (config.musicVolume / 100) * 0.5;
            masterMusic.connect(ctx.destination);

            // 噪声缓冲（用于破碎、撞击等）
            var len = Math.floor(ctx.sampleRate * 1.2);
            noiseBuffer = ctx.createBuffer(1, len, ctx.sampleRate);
            var data = noiseBuffer.getChannelData(0);
            for (var i = 0; i < len; i++) data[i] = Math.random() * 2 - 1;

            started = true;
        } catch (e) {
            if (global.console) global.console.warn('[Audio] 初始化失败', e);
            started = false;
        }
        return started;
    }

    function unlock() {
        if (!started) init();
        if (ctx && ctx.state === 'suspended') ctx.resume();
    }

    function setConfig(next) {
        if (!next) return config;
        if (next.musicVolume !== undefined) config.musicVolume = Number(next.musicVolume);
        if (next.sfxVolume !== undefined) config.sfxVolume = Number(next.sfxVolume);
        if (next.quality !== undefined) config.quality = next.quality;
        if (masterSfx) masterSfx.gain.value = config.sfxVolume / 100;
        if (masterMusic) masterMusic.gain.value = (config.musicVolume / 100) * 0.5;
        return config;
    }

    // ===== 基础音源 =====
    function tone(opts) {
        if (!ctx) return;
        var t0 = ctx.currentTime + (opts.delay || 0);
        var osc = ctx.createOscillator();
        var gain = ctx.createGain();
        osc.type = opts.type || 'sine';
        osc.frequency.setValueAtTime(opts.freq, t0);
        if (opts.to) osc.frequency.exponentialRampToValueAtTime(Math.max(20, opts.to), t0 + opts.dur);

        var peak = (opts.gain === undefined ? 0.3 : opts.gain);
        gain.gain.setValueAtTime(0.0001, t0);
        gain.gain.exponentialRampToValueAtTime(peak, t0 + Math.min(0.02, opts.dur * 0.2));
        gain.gain.exponentialRampToValueAtTime(0.0001, t0 + opts.dur);

        var node = osc;
        if (opts.filter) {
            var f = ctx.createBiquadFilter();
            f.type = opts.filter;
            f.frequency.value = opts.filterFreq || 800;
            node.connect(f);
            node = f;
        }
        node.connect(gain);
        gain.connect(opts.bus === 'music' ? masterMusic : masterSfx);
        osc.start(t0);
        osc.stop(t0 + opts.dur + 0.02);
    }

    function noise(opts) {
        if (!ctx || !noiseBuffer) return;
        var t0 = ctx.currentTime + (opts.delay || 0);
        var src = ctx.createBufferSource();
        src.buffer = noiseBuffer;
        src.loop = true;

        var filter = ctx.createBiquadFilter();
        filter.type = opts.filter || 'bandpass';
        filter.frequency.setValueAtTime(opts.freq || 1000, t0);
        if (opts.to) filter.frequency.exponentialRampToValueAtTime(Math.max(40, opts.to), t0 + opts.dur);
        filter.Q.value = opts.q === undefined ? 1 : opts.q;

        var gain = ctx.createGain();
        var peak = opts.gain === undefined ? 0.25 : opts.gain;
        gain.gain.setValueAtTime(0.0001, t0);
        gain.gain.exponentialRampToValueAtTime(peak, t0 + 0.008);
        gain.gain.exponentialRampToValueAtTime(0.0001, t0 + opts.dur);

        src.connect(filter);
        filter.connect(gain);
        gain.connect(masterSfx);
        src.start(t0);
        src.stop(t0 + opts.dur + 0.02);
    }

    // ===== 音效表 =====
    var SFX = {
        'ui-click': function () {
            tone({ freq: 660, to: 880, dur: 0.07, type: 'triangle', gain: 0.18 });
        },
        'ui-page': function () {
            noise({ filter: 'bandpass', freq: 1400, to: 600, dur: 0.28, q: 0.8, gain: 0.16 });
            tone({ freq: 420, to: 320, dur: 0.18, type: 'triangle', gain: 0.08 });
        },
        'ui-open': function () {
            tone({ freq: 300, to: 520, dur: 0.22, type: 'sine', gain: 0.14 });
            noise({ filter: 'highpass', freq: 1600, dur: 0.18, gain: 0.08 });
        },
        /** 旁白引入：低沉弦乐铺底 + 纸张摩擦（README E-9） */
        'narration-open': function () {
            tone({ freq: 110, dur: 1.6, type: 'sine', gain: 0.10 });
            tone({ freq: 164.81, dur: 1.3, type: 'triangle', gain: 0.05, delay: 0.06 });
            tone({ freq: 220, to: 196, dur: 1.1, type: 'sine', gain: 0.04, delay: 0.14 });
            noise({ filter: 'bandpass', freq: 2400, to: 700, dur: 0.5, q: 0.7, gain: 0.11 });
        },
        'paper': function () {
            noise({ filter: 'bandpass', freq: 2100, to: 900, dur: 0.3, q: 0.8, gain: 0.1 });
            tone({ freq: 360, to: 300, dur: 0.14, type: 'triangle', gain: 0.05 });
        },
        'stretch': function () {
            tone({ freq: 180, to: 420, dur: 0.26, type: 'sawtooth', gain: 0.07, filter: 'lowpass', filterFreq: 900 });
        },
        'launch': function () {
            noise({ filter: 'bandpass', freq: 300, to: 1600, dur: 0.3, q: 0.7, gain: 0.2 });
            tone({ freq: 620, to: 140, dur: 0.32, type: 'triangle', gain: 0.14 });
        },
        'impact': function (opt) {
            var strength = Math.min(1, (opt && opt.strength) || 0.5);
            tone({ freq: 150, to: 70, dur: 0.12, type: 'sine', gain: 0.12 + 0.2 * strength });
            noise({ filter: 'lowpass', freq: 900, to: 300, dur: 0.12, gain: 0.1 + 0.12 * strength });
        },
        'break-glass': function () {
            noise({ filter: 'highpass', freq: 2600, dur: 0.34, gain: 0.3 });
            tone({ freq: 2200, to: 1400, dur: 0.16, type: 'triangle', gain: 0.16 });
            tone({ freq: 3100, to: 1900, dur: 0.12, type: 'triangle', gain: 0.1, delay: 0.05 });
        },
        'break-wood': function () {
            noise({ filter: 'bandpass', freq: 760, to: 340, dur: 0.26, q: 1.1, gain: 0.3 });
            tone({ freq: 220, to: 120, dur: 0.2, type: 'square', gain: 0.1 });
        },
        'break-stone': function () {
            noise({ filter: 'lowpass', freq: 520, to: 180, dur: 0.42, gain: 0.34 });
            tone({ freq: 110, to: 55, dur: 0.32, type: 'sine', gain: 0.22 });
        },
        'target': function () {
            tone({ freq: 880, to: 1320, dur: 0.26, type: 'sine', gain: 0.24 });
            tone({ freq: 1320, dur: 0.3, type: 'sine', gain: 0.12, delay: 0.08 });
        },
        'win': function () {
            [523, 659, 784, 1047].forEach(function (f, i) {
                tone({ freq: f, dur: 0.42, type: 'triangle', gain: 0.2, delay: i * 0.12 });
            });
        },
        'lose': function () {
            [392, 330, 262].forEach(function (f, i) {
                tone({ freq: f, dur: 0.5, type: 'sine', gain: 0.18, delay: i * 0.16 });
            });
        },
        'unlock': function () {
            [659, 880, 1175].forEach(function (f, i) {
                tone({ freq: f, dur: 0.3, type: 'triangle', gain: 0.16, delay: i * 0.09 });
            });
        }
    };

    function play(name, opt) {
        if (!started) return;
        if (config.sfxVolume <= 0) return;
        unlock();
        var fn = SFX[name];
        if (!fn) return;
        try { fn(opt); } catch (e) { /* 忽略音频异常 */ }
    }

    // ===== 背景音乐 =====
    function scheduleMusic() {
        if (!music.playing || !ctx) return;
        var horizon = ctx.currentTime + 1.2;
        while (music.nextTime < horizon) {
            var t = music.nextTime + 0.05;
            var i = music.step % MELODY.length;
            var note = MELODY[i];
            if (note > 0) {
                var delay = Math.max(0, t - ctx.currentTime);
                tone({ freq: note, dur: STEP * 1.6, type: 'triangle', gain: 0.10, delay: delay, bus: 'music' });
                if (config.quality === 'high') {
                    tone({ freq: note * 2, dur: STEP, type: 'sine', gain: 0.03, delay: delay, bus: 'music' });
                }
            }
            if (music.step % 8 === 0) {
                var bassNote = BASS[(music.step / 8) % BASS.length];
                tone({ freq: bassNote, dur: STEP * 7, type: 'sine', gain: 0.12, delay: Math.max(0, t - ctx.currentTime), bus: 'music' });
            }
            music.step++;
            music.nextTime += STEP;
        }
    }

    function startMusic() {
        if (!started) init();
        if (!ctx || music.playing) return;
        unlock();
        music.playing = true;
        music.nextTime = ctx.currentTime + 0.1;
        music.step = 0;
        scheduleMusic();
        music.timer = global.setInterval(scheduleMusic, 400);
    }

    function stopMusic() {
        music.playing = false;
        if (music.timer) {
            global.clearInterval(music.timer);
            music.timer = null;
        }
    }

    NS.Audio = {
        supported: supported,
        init: init,
        unlock: unlock,
        isReady: function () { return started; },
        setConfig: setConfig,
        getConfig: function () { return config; },
        play: play,
        startMusic: startMusic,
        stopMusic: stopMusic,
        isMusicPlaying: function () { return music.playing; }
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);
