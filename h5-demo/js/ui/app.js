/**
 * 《密信·1958》H5 —— 界面层（场景、信件、档案、设置、剧情与结算）
 *
 * 结构：
 *   App（入口与状态）
 *     ├─ SceneManager   场景切换与过渡
 *     ├─ EnvelopeScreen 信件（关卡选择）
 *     ├─ ArchiveScreen  档案柜（剧情回顾）
 *     ├─ SettingsScreen 设置
 *     ├─ StoryOverlay   剧情浮层（开始前阅读 / 档案重读）
 *     └─ ResultOverlay  结算浮层
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};
    var Util = NS.Util;
    var I18n = NS.I18n;
    var Save = NS.Save;
    var Audio = NS.Audio;
    var Levels = NS.Levels;

    var doc = global.document;

    function $(sel, root) { return (root || doc).querySelector(sel); }
    function $$(sel, root) { return Array.prototype.slice.call((root || doc).querySelectorAll(sel)); }

    // ===================== 场景管理 =====================
    var SceneManager = {
        current: 'main',
        busy: false,
        scenes: {},

        init: function () {
            var self = this;
            $$('.scene').forEach(function (el) {
                var name = el.id.replace('scene-', '');
                self.scenes[name] = el;
                el.setAttribute('aria-hidden', el.classList.contains('active') ? 'false' : 'true');
            });
        },

        switchTo: function (name, opts) {
            opts = opts || {};
            var self = this;
            if (!this.scenes[name] || (this.busy && !opts.force)) return;
            var target = this.scenes[name];
            var current = this.scenes[this.current];

            var apply = function () {
                if (current && current !== target) {
                    current.classList.remove('active');
                    current.setAttribute('aria-hidden', 'true');
                }
                target.classList.add('active');
                target.setAttribute('aria-hidden', 'false');
                self.current = name;
                if (opts.onEnter) opts.onEnter();
            };

            if (opts.instant || this.current === name) {
                apply();
                return;
            }
            this.busy = true;
            this.fade(true, function () {
                apply();
                self.fade(false, function () { self.busy = false; });
            });
        },

        fade: function (on, done) {
            var el = $('#scene-transition');
            if (!el) { if (done) done(); return; }
            el.classList.add('active');
            el.style.opacity = on ? '1' : '0';
            global.setTimeout(function () {
                if (!on) el.classList.remove('active');
                if (done) done();
            }, on ? 260 : 320);
        }
    };

    // ===================== 关卡选择（信件） =====================
    var EnvelopeScreen = {
        index: 1,

        render: function (app) {
            var level = Levels.get(this.index);
            var unlocked = Save.isUnlocked(app.save, this.index);
            var rec = Save.levelRecord(app.save, this.index);

            $('#level-title').textContent = I18n.pick(level.title);
            $('#level-brief').textContent = I18n.pick(level.brief);
            var storyBox = $('#level-story');
            storyBox.innerHTML = '';
            I18n.pick(level.story).forEach(function (line) {
                var p = doc.createElement('p');
                p.className = 'intro-line';
                p.textContent = line;
                storyBox.appendChild(p);
            });
            $('#level-mechanic').textContent = I18n.pick(level.mechanic);
            $('#page-indicator').textContent = this.index + ' / ' + Levels.count;

            var record = $('#level-record');
            if (!unlocked) {
                record.innerHTML = '<span class="lock-mark">🔒</span> ' + I18n.t('envelope.locked') +
                    ' · ' + I18n.t('envelope.lockedTip');
                record.className = 'level-record locked';
            } else {
                var stars = '★'.repeat(rec.stars) + '☆'.repeat(3 - rec.stars);
                record.innerHTML = '<span class="record-stars">' + stars + '</span>' +
                    (rec.best ? '<span class="record-best">' + I18n.t('common.best') + ' ' + Util.formatNumber(rec.best) + '</span>' : '');
                record.className = 'level-record unlocked';
            }

            var startBtn = $('[data-action="start-level"]');
            startBtn.disabled = !unlocked;
            startBtn.classList.toggle('disabled', !unlocked);

            var navs = $$('.letter-nav .nav-btn');
            navs[0].classList.toggle('disabled', this.index <= 1);
            navs[1].classList.toggle('disabled', this.index >= Levels.count);
        },

        prev: function (app) {
            if (this.index > 1) { this.index--; this.render(app); Audio.play('ui-page'); }
        },

        next: function (app) {
            if (this.index < Levels.count) { this.index++; this.render(app); Audio.play('ui-page'); }
        }
    };

    // ===================== 档案柜 =====================
    var ArchiveScreen = {
        render: function (app) {
            var container = $('#files-container');
            container.innerHTML = '';
            Levels.list.forEach(function (level, i) {
                var id = i + 1;
                var rec = Save.levelRecord(app.save, id);
                var unlocked = Save.isUnlocked(app.save, id);
                var cleared = !!rec.cleared;
                var folder = doc.createElement('div');
                folder.className = 'file-folder ' + (cleared ? 'unlocked cleared' : (unlocked ? 'unlocked pending' : 'locked'));
                folder.dataset.level = String(id);
                var status = cleared
                    ? ('★'.repeat(rec.stars) + '☆'.repeat(3 - rec.stars) + ' · ' + I18n.t('common.best') + ' ' + Util.formatNumber(rec.best))
                    : (unlocked ? I18n.t('briefcase.read') : I18n.t('briefcase.sealed'));
                folder.innerHTML =
                    '<div class="folder-tab">' + I18n.t('common.level', id) + '</div>' +
                    '<div class="folder-body">' +
                    '<span class="file-name">' + I18n.pick(level.title).replace(/^第.关 · /, '') + '</span>' +
                    '<span class="file-status">' + status + '</span></div>';
                if (cleared || unlocked) {
                    folder.addEventListener('click', function () {
                        Audio.play('ui-open');
                        app.story.open('read', Levels.get(id), cleared);
                    });
                }
                container.appendChild(folder);
            });
        }
    };

    // ===================== 设置 =====================
    var SettingsScreen = {
        bind: function (app) {
            var music = $('#music-volume');
            var sfx = $('#sfx-volume');
            var quality = $('#graphics-quality');
            var language = $('#language');

            music.addEventListener('input', function () {
                app.save.settings.musicVolume = Number(music.value);
                $('#music-value').textContent = music.value + '%';
                Audio.setConfig(app.save.settings);
                Save.save(app.save);
            });
            sfx.addEventListener('input', function () {
                app.save.settings.sfxVolume = Number(sfx.value);
                $('#sfx-value').textContent = sfx.value + '%';
                Audio.setConfig(app.save.settings);
                Save.save(app.save);
                Audio.play('ui-click');
            });
            quality.addEventListener('change', function () {
                app.save.settings.quality = quality.value;
                Save.save(app.save);
                if (app.controller) app.controller.setQuality(quality.value);
            });
            language.addEventListener('change', function () {
                app.save.settings.language = language.value;
                Save.save(app.save);
                app.setLanguage(language.value);
                app.refreshTexts();
            });
            $('[data-action="reset-progress"]').addEventListener('click', function () {
                if (!global.confirm(I18n.t('settings.resetConfirm'))) return;
                app.save = Save.reset();
                app.save.settings = {
                    musicVolume: Number(music.value),
                    sfxVolume: Number(sfx.value),
                    quality: quality.value,
                    language: language.value
                };
                Save.save(app.save);
                app.toast(I18n.t('settings.resetDone'));
                EnvelopeScreen.index = 1;
                ArchiveScreen.render(app);
                EnvelopeScreen.render(app);
                SettingsScreen.refresh(app);
            });
        },

        refresh: function (app) {
            var s = app.save.settings;
            $('#music-volume').value = s.musicVolume;
            $('#music-value').textContent = s.musicVolume + '%';
            $('#sfx-volume').value = s.sfxVolume;
            $('#sfx-value').textContent = s.sfxVolume + '%';
            $('#graphics-quality').value = s.quality;
            $('#language').value = s.language;
            var stats = app.save.stats || { shots: 0, destroyed: 0 };
            $('#settings-stats').textContent = I18n.t('settings.stats', stats.shots, stats.destroyed);
        }
    };

    // ===================== 剧情浮层 =====================
    var StoryOverlay = {
        mode: 'play',
        level: null,
        page: 0,
        pages: [],

        open: function (mode, level, cleared) {
            this.mode = mode;
            this.level = level;
            this.page = 0;
            var lines = I18n.pick(level.story).slice();
            // 只有已通关的档案才揭示结语，避免提前剧透
            if (mode === 'read' && cleared) {
                var epi = I18n.pick(level.epilogue);
                if (epi && epi.length) lines = lines.concat(epi);
            }
            this.pages = lines.length ? lines : [''];
            $('#story-chapter').textContent = I18n.pick(level.title);
            $('#story-mechanic').textContent = I18n.pick(level.mechanic);
            $('#overlay-story').classList.remove('hidden');
            $('[data-action="story-skip"]').textContent = mode === 'read' ? I18n.t('common.close') : I18n.t('story.skip');
            this.render();
            Audio.play('ui-page');
        },

        render: function () {
            var body = $('#story-body');
            body.innerHTML = '';
            var p = doc.createElement('p');
            p.className = 'story-line';
            p.textContent = this.pages[this.page];
            body.appendChild(p);
            $('#story-progress').textContent = (this.page + 1) + ' / ' + this.pages.length;
            var nextBtn = $('[data-action="story-next"]');
            var isLast = this.page >= this.pages.length - 1;
            nextBtn.textContent = isLast ? (this.mode === 'read' ? I18n.t('common.close') : I18n.t('story.begin')) : I18n.t('story.next');
            Audio.play('ui-page');
        },

        next: function (app) {
            if (this.page < this.pages.length - 1) {
                this.page++;
                this.render();
                return;
            }
            this.close(app);
        },

        close: function (app) {
            $('#overlay-story').classList.add('hidden');
            if (this.mode === 'play') {
                app.beginLevel(this.level);
            } else if (SceneManager.current === 'game') {
                app.controller.setBlocked(false);
                app.controller.resume();
            } else {
                ArchiveScreen.render(app);
            }
        }
    };

    // ===================== 结算浮层 =====================
    var ResultOverlay = {
        level: null,
        result: null,
        hasNext: false,

        open: function (app, level, result) {
            this.level = level;
            this.result = result;
            this.hasNext = result.won && level.id < Levels.count;

            $('#result-title').textContent = result.won ? I18n.t('result.win') : I18n.t('result.lose');
            $('#result-title').className = result.won ? 'win' : 'lose';

            var starsBox = $('#result-stars');
            starsBox.innerHTML = '';
            for (var i = 1; i <= 3; i++) {
                var s = doc.createElement('span');
                s.className = 'star' + (i <= result.stars ? ' on' : '');
                s.textContent = '★';
                s.style.animationDelay = (i * 0.12) + 's';
                starsBox.appendChild(s);
            }

            $('#result-score').textContent = Util.formatNumber(result.score);
            var notes = [];
            if (!result.won) notes.push(I18n.t('result.targetsLeft', result.targetsLeft || 0));
            if (result.isNewBest && result.won) notes.push(I18n.t('result.newRecord'));
            if (result.unlockedLevel) notes.push(I18n.t('toast.unlocked', I18n.t('common.level', result.unlockedLevel)));
            if (result.won && level.id === Levels.count) notes.push(I18n.t('result.allCleared'));
            $('#result-note').textContent = notes.join(' · ');

            $('[data-action="result-next"]').style.display = this.hasNext ? '' : 'none';
            $('#overlay-result').classList.remove('hidden');
            if (result.unlockedLevel) Audio.play('unlock');
        },

        close: function () {
            $('#overlay-result').classList.add('hidden');
        }
    };

    // ===================== 应用主体 =====================
    var App = {
        save: null,
        controller: null,
        story: StoryOverlay,
        result: ResultOverlay,

        init: function () {
            this.save = Save.load();
            // 允许用 ?lang=en 临时切换语言（便于分享 / 截图 / 验收）
            var forcedLang = /[?&]lang=(en|zh)\b/.exec(global.location.search || '');
            if (forcedLang) this.save.settings.language = forcedLang[1];
            this.setLanguage(this.save.settings.language, true);
            Audio.setConfig(this.save.settings);

            SceneManager.init();
            this.controller = new NS.GameController($('#game-canvas'), { quality: this.save.settings.quality });
            this.wireController();
            this.wireActions();
            SettingsScreen.bind(this);
            SettingsScreen.refresh(this);
            EnvelopeScreen.render(this);
            ArchiveScreen.render(this);
            this.refreshTexts();

            // 首次交互后解锁音频
            var self = this;
            var unlock = function () {
                Audio.unlock();
                if (self.save.settings.musicVolume > 0 && !Audio.isMusicPlaying()) Audio.startMusic();
                global.removeEventListener('pointerdown', unlock);
                global.removeEventListener('keydown', unlock);
            };
            global.addEventListener('pointerdown', unlock);
            global.addEventListener('keydown', unlock);

            this.controller.start();
        },

        setLanguage: function (lang, silent) {
            I18n.set(lang);
            if (!silent) I18n.applyToDom(doc);
        },

        refreshTexts: function () {
            I18n.applyToDom(doc);
            EnvelopeScreen.render(this);
            ArchiveScreen.render(this);
            SettingsScreen.refresh(this);
        },

        toast: function (text) {
            var el = $('#toast');
            el.textContent = text;
            el.classList.remove('hidden');
            el.classList.add('show');
            global.clearTimeout(this._toastTimer);
            this._toastTimer = global.setTimeout(function () {
                el.classList.remove('show');
                global.setTimeout(function () { el.classList.add('hidden'); }, 400);
            }, 2600);
        },

        // ---------- 关卡流程 ----------
        beginLevel: function (level) {
            this.controller.loadLevel(level);
            this.controller.setBlocked(false);
            this.controller.resume();
            SceneManager.switchTo('game', {
                onEnter: function () {
                    App.controller.renderer.resize();
                    App.updateHud();
                }
            });
            this.save.stats = this.save.stats || { shots: 0, destroyed: 0 };
            Save.save(this.save);
        },

        updateHud: function () {
            var sim = this.controller.sim;
            if (!sim) return;
            $('#current-score').textContent = Util.formatNumber(sim.score);
            $('#hud-targets').textContent = sim.targetsRemaining();
            var icons = $('.shots-icons');
            var need = sim.level.shots;
            if (icons.children.length !== need) {
                icons.innerHTML = '';
                for (var i = 0; i < need; i++) {
                    var s = doc.createElement('span');
                    s.className = 'shot-icon';
                    icons.appendChild(s);
                }
            }
            $$('.shot-icon', icons).forEach(function (el, i) {
                el.classList.toggle('active', i < sim.shotsLeft);
            });
        },

        togglePause: function (force) {
            var menu = $('.pause-menu');
            var sim = this.controller.sim;
            if (!sim) return;
            var show = force === undefined ? menu.classList.contains('hidden') : force;
            if (sim.phase === 'won' || sim.phase === 'lost') show = false;
            menu.classList.toggle('hidden', !show);
            if (show) {
                this.controller.setBlocked(true);
                this.controller.pause();
                Audio.play('ui-open');
            } else {
                this.controller.setBlocked(false);
                this.controller.resume();
            }
        },

        finishLevel: function (result) {
            var level = this.controller.level;
            this.updateHud();
            var outcome = Save.recordResult(this.save, level.id, result);
            result.isNewBest = outcome.isNewBest;
            result.unlockedLevel = outcome.unlockedLevel;
            this.save.stats = this.save.stats || { shots: 0, destroyed: 0 };
            this.save.stats.shots += result.shotsUsed || 0;
            this.save.stats.destroyed += (result.targetsDestroyed || 0) + (result.blocksDestroyed || 0);
            Save.save(this.save);

            this.controller.setBlocked(true);
            var self = this;
            global.setTimeout(function () {
                self.result.open(self, level, result);
                ArchiveScreen.render(self);
                SettingsScreen.refresh(self);
            }, 700);
        },

        wireController: function () {
            var self = this;
            var c = this.controller;

            c.events.on('level-loaded', function () {
                self.updateHud();
            });
            c.events.on('score', function () {
                self.updateHud();
            });
            c.events.on('shot-end', function () {
                self.updateHud();
            });
            c.events.on('win', function (r) {
                self.finishLevel(r);
            });
            c.events.on('lose', function (r) {
                self.finishLevel(r);
            });
            c.events.on('request-pause', function () {
                if (SceneManager.current !== 'game') return;
                self.togglePause();
            });
            c.events.on('request-restart', function () {
                if (SceneManager.current !== 'game') return;
                self.togglePause(true);
            });
        },

        wireActions: function () {
            var self = this;
            doc.addEventListener('click', function (evt) {
                var el = evt.target.closest('[data-action]');
                if (!el) return;
                var action = el.dataset.action;
                Audio.unlock();
                if (action !== 'exit-game') Audio.play('ui-click');

                switch (action) {
                    case 'open-envelope':
                        EnvelopeScreen.render(self);
                        SceneManager.switchTo('envelope');
                        break;
                    case 'open-briefcase':
                        ArchiveScreen.render(self);
                        SceneManager.switchTo('briefcase');
                        break;
                    case 'open-settings':
                        SettingsScreen.refresh(self);
                        SceneManager.switchTo('settings');
                        break;
                    case 'back-to-main':
                        SceneManager.switchTo('main');
                        break;
                    case 'exit-game':
                        if (global.confirm(I18n.t('exit.confirm'))) {
                            self.toast(I18n.t('exit.thanks'));
                            try { global.close(); } catch (e) { /* 浏览器通常不允许脚本关闭窗口 */ }
                        }
                        break;
                    case 'prev-level':
                        EnvelopeScreen.prev(self);
                        break;
                    case 'next-level':
                        EnvelopeScreen.next(self);
                        break;
                    case 'start-level':
                        StoryOverlay.open('play', Levels.get(EnvelopeScreen.index));
                        break;
                    case 'story-next':
                        StoryOverlay.next(self);
                        break;
                    case 'story-skip':
                        StoryOverlay.close(self);
                        break;
                    case 'toggle-pause':
                        self.togglePause();
                        break;
                    case 'resume-game':
                        self.togglePause(false);
                        break;
                    case 'restart-level':
                        self.togglePause(false);
                        self.controller.restart();
                        self.updateHud();
                        break;
                    case 'quit-level':
                        self.togglePause(false);
                        SceneManager.switchTo('envelope', {
                            onEnter: function () { EnvelopeScreen.render(self); }
                        });
                        break;
                    case 'result-retry':
                        ResultOverlay.close();
                        self.controller.restart();
                        self.controller.setBlocked(false);
                        self.updateHud();
                        break;
                    case 'result-next':
                        ResultOverlay.close();
                        EnvelopeScreen.index = Math.min(Levels.count, self.controller.level.id + 1);
                        StoryOverlay.open('play', Levels.get(EnvelopeScreen.index));
                        break;
                    case 'result-back':
                        ResultOverlay.close();
                        EnvelopeScreen.render(self);
                        SceneManager.switchTo('envelope');
                        break;
                    case 'reset-progress':
                        break;
                }
            });
        }
    };

    NS.App = App;
    NS.SceneManager = SceneManager;

    // ===================== 开发/自检模式 =====================
    /**
     * 通过 URL 参数驱动，便于自动化冒烟测试与录屏：
     *   ?dev=1&level=1&shots=27.5,0.873;40,1   直接进关并按脚本发射
     *   ?dev=1&level=2&input=1                 用合成指针事件走真实「拖拽→发射」链路
     */
    var Dev = {
        params: null,
        enabled: false,

        parse: function () {
            var search = global.location && global.location.search ? global.location.search : '';
            this.params = {};
            search.replace(/^\?/, '').split('&').forEach(function (kv) {
                if (!kv) return;
                var parts = kv.split('=');
                this.params[decodeURIComponent(parts[0])] = decodeURIComponent(parts[1] || '');
            }, this);
            this.enabled = this.params.dev === '1';
            return this.enabled;
        },

        levelId: function () {
            return Math.max(1, Math.min(Levels.count, Number(this.params.level || 1)));
        },

        shots: function () {
            var raw = this.params.shots || '';
            return raw.split(';').filter(Boolean).map(function (pair) {
                var p = pair.split(',').map(Number);
                return { angle: p[0] || 0, power: p[1] === undefined ? 1 : p[1] };
            });
        },

        run: function (app) {
            var self = this;
            var level = Levels.get(this.levelId());
            EnvelopeScreen.index = level.id;
            app.save.maxUnlocked = Math.max(app.save.maxUnlocked, level.id);
            app.beginLevel(level);

            if (this.params.input === "1" || this.params.input === "hold") {
                global.setTimeout(function () { self.simulateDrag(app, level); }, 600);
                return;
            }

            var queue = this.shots();
            var fireNext = function () {
                var sim = app.controller.sim;
                if (!sim) return;
                if (sim.phase === 'won' || sim.phase === 'lost') {
                    Dev.status('finished');
                    return;
                }
                if (sim.phase !== 'ready') {
                    global.setTimeout(fireNext, 150);
                    return;
                }
                var shot = queue.shift();
                if (!shot) { Dev.status('queue-empty phase=' + sim.phase); return; }
                sim.aimWithAngle(shot.angle, shot.power);
                sim.launch();
                Dev.status('fired ' + shot.angle + '°/' + shot.power);
                global.setTimeout(fireNext, 200);
            };
            global.setTimeout(fireNext, 500);
        },

        /** 用合成 PointerEvent 走真实的输入链路 */
        simulateDrag: function (app, level) {
            var canvas = $('#game-canvas');
            var sim = app.controller.sim;
            var rect = canvas.getBoundingClientRect();
            var toClient = function (x, y) {
                return {
                    clientX: rect.left + app.controller.renderer.viewX + x * app.controller.renderer.viewScale,
                    clientY: rect.top + app.controller.renderer.viewY + y * app.controller.renderer.viewScale
                };
            };
            var start = toClient(sim.anchor.x, sim.anchor.y);
            var end = toClient(sim.anchor.x - 90, sim.anchor.y + 50);

            if (!global.PointerEvent) { Dev.status('no PointerEvent'); return; }

            var hold = this.params.input === 'hold';
            canvas.dispatchEvent(new global.PointerEvent('pointerdown', {
                bubbles: true, cancelable: true, pointerId: 1,
                clientX: start.clientX, clientY: start.clientY
            }));
            var steps = 6;
            for (var i = 1; i <= steps; i++) {
                var x = start.clientX + (end.clientX - start.clientX) * i / steps;
                var y = start.clientY + (end.clientY - start.clientY) * i / steps;
                global.dispatchEvent(new global.PointerEvent('pointermove', {
                    bubbles: true, cancelable: true, pointerId: 1, clientX: x, clientY: y
                }));
            }
            if (hold) {
                Dev.status('aiming(hold) phase=' + app.controller.sim.phase +
                    ' power=' + app.controller.sim.power().toFixed(2));
                return;
            }
            global.dispatchEvent(new global.PointerEvent('pointerup', {
                bubbles: true, cancelable: true, pointerId: 1,
                clientX: end.clientX, clientY: end.clientY
            }));
            Dev.status('drag dispatched, phase=' + app.controller.sim.phase +
                ' dragging=' + app.controller.dragging);
        },

        status: function (text) {
            var el = $('#dev-status');
            if (!el) {
                el = doc.createElement('div');
                el.id = 'dev-status';
                el.style.cssText = 'position:absolute;left:8px;bottom:8px;z-index:500;' +
                    'font:12px/1.4 monospace;color:#ffe9b8;background:rgba(0,0,0,.55);' +
                    'padding:4px 8px;border-radius:3px;pointer-events:none;';
                doc.getElementById('game-container').appendChild(el);
            }
            el.textContent = 'DEV ' + text;
        }
    };

    NS.Dev = Dev;

    doc.addEventListener('DOMContentLoaded', function () {
        App.init();
        global.C1958App = App;
        if (Dev.parse()) Dev.run(App);
    });
})(typeof globalThis !== 'undefined' ? globalThis : this);
