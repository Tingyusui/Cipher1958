/**
 * 《密信·1958》H5 —— 界面层（场景、密信、档案、设置、剧情与结算）
 *
 * 结构（README v0.2 第 3 章）：
 *   App（入口与状态）
 *     ├─ SceneManager   场景切换与过渡
 *     ├─ Desk           主界面伪 3D 工作台的视差（M-1）
 *     ├─ MainScreen     主界面状态：队首密信 / 空信封（M-5）
 *     ├─ EnvelopeScreen 信封界面状态机：拾起 → 旁白引入 → 密信内容（E-1 ~ E-18）
 *     ├─ ArchiveScreen  档案柜：只收已归档的密信，无记录时是空白档案页（B-1 ~ B-5 / M-6）
 *     ├─ SettingsScreen 设置
 *     ├─ StoryOverlay   关卡剧情浮层（只服务公文包的档案重读，B-2）
 *     └─ ResultOverlay  结算浮层
 *
 * 信封界面**不是关卡选择界面**：一个存档进度只对应一封当前密信，
 * 队首由存档推导（Save.queueHead），界面上没有翻页箭头、页码与锁定占位。
 *
 * 三个状态都在同一画面里完成（E-9 / E-14 / E-18）：
 *   - 旁白**不弹窗**：信还封着留在画面中，旁白写在它旁边，一次全部显示完；
 *   - 「开始行动」**立即**进入关卡，不再插播居中剧情浮层（剧情改在档案里重读）。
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

    // ===================== 主界面：伪 3D 工作台视差（M-1） =====================
    var Desk = {
        bind: function () {
            var room = $('#desk-room');
            if (!room) return;
            var target = { x: 0, y: 0 };
            var current = { x: 0, y: 0 };
            var raf = null;

            var step = function () {
                current.x += (target.x - current.x) * 0.07;
                current.y += (target.y - current.y) * 0.07;
                room.style.setProperty('--px', current.x.toFixed(3));
                room.style.setProperty('--py', current.y.toFixed(3));
                if (Math.abs(target.x - current.x) > 0.002 || Math.abs(target.y - current.y) > 0.002) {
                    raf = global.requestAnimationFrame(step);
                } else {
                    raf = null;
                }
            };

            global.addEventListener('pointermove', function (evt) {
                var rect = room.getBoundingClientRect();
                if (!rect.width || !rect.height) return;
                target.x = Math.max(-1, Math.min(1, ((evt.clientX - rect.left) / rect.width - 0.5) * 2));
                target.y = Math.max(-1, Math.min(1, ((evt.clientY - rect.top) / rect.height - 0.5) * 2));
                if (!raf) raf = global.requestAnimationFrame(step);
            });
        }
    };

    // ===================== 主界面状态（M-5 / E-16） =====================
    var MainScreen = {
        render: function (app) {
            var head = Save.queueHead(app.save);
            var empty = head === null;

            var envelope = $('.envelope-btn');
            if (envelope) {
                envelope.classList.toggle('is-empty', empty);
                envelope.setAttribute('aria-label', empty ? I18n.t('menu.envelopeEmpty') : I18n.t('menu.envelope'));
                envelope.setAttribute('title', empty ? I18n.t('menu.envelopeEmpty') : I18n.t('envelope.pickupHint'));
            }

            var briefcase = $('.briefcase-btn');
            if (briefcase) {
                briefcase.classList.toggle('has-files', Save.clearedCount(app.save) > 0);
            }
        }
    };

    // ===================== 信封界面：拾起 → 旁白 → 密信（第 3 章） =====================
    var EnvelopeScreen = {
        state: 'pickup',        // pickup | narration | letter
        level: null,            // 当前队首密信（E-2）
        revealed: false,

        /** 进入信封界面：只认存档里的队首密信；全部送达时给出提示而不是黑屏（M-5） */
        open: function (app) {
            var head = Save.queueHead(app.save);
            if (head === null) {
                app.toast(I18n.t('menu.envelopeEmpty'));
                Audio.play('ui-page');
                return false;
            }
            this.level = Levels.get(head);
            this.render(app);
            this.setState(app, 'pickup');
            SceneManager.switchTo('envelope');
            return true;
        },

        /** 状态切换（E-3 ~ E-11：三个互斥状态） */
        setState: function (app, state) {
            this.state = state;
            var scene = $('#scene-envelope');
            if (scene) scene.setAttribute('data-state', state);
            var pickup = $('.pickup-stage');
            var narration = $('.narration-stage');
            var letter = $('.letter-stage');
            if (pickup) pickup.classList.toggle('hidden', state !== 'pickup');
            if (narration) narration.classList.toggle('hidden', state !== 'narration');
            if (letter) letter.classList.toggle('hidden', state !== 'letter');
        },

        render: function (app) {
            var level = this.level;
            if (!level) return;

            $('#letter-title').textContent = I18n.pick(level.title);

            var bg = $('#letter-background');
            bg.innerHTML = '';
            I18n.pick(level.background).forEach(function (line) {
                var p = doc.createElement('p');
                p.className = 'intro-line';
                p.textContent = line;
                bg.appendChild(p);
            });

            $('#letter-mission').textContent = I18n.pick(level.mission);

            var ul = $('#letter-strategy');
            ul.innerHTML = '';
            I18n.pick(level.strategy).forEach(function (line) {
                var li = doc.createElement('li');
                li.textContent = line;
                ul.appendChild(li);
            });

            // 逐行显现的顺序：区块标题 → 该区块内容（E-14）
            var idx = 0;
            $$('.letter-block').forEach(function (block) {
                var title = $('.letter-block-title', block);
                if (title) title.style.setProperty('--i', String(idx++));
                $$('.intro-line, .letter-mission, .letter-strategy li', block).forEach(function (el) {
                    el.style.setProperty('--i', String(idx++));
                });
            });

            var paper = $('.letter-paper');
            if (paper) paper.classList.remove('revealed');
            this.revealed = false;
        },

        // ---------- 状态一：拾起 → 触发旁白（E-6） ----------
        startNarration: function (app) {
            var lines = I18n.pick(this.level.narration) || [];
            if (!lines.length) { this.openLetter(app); return; }
            this.renderNarration(app);
            this.setState(app, 'narration');
            // 旁白不再逐行推进：弦乐铺底一次起，纸张摩擦错开半拍落在文字上（E-9）
            Audio.play('narration-open');
            global.setTimeout(function () { Audio.play('paper'); }, 260);
        },

        /**
         * 旁白写在信封旁边、**一次全部显示完**（E-9）：
         * 没有遮罩、没有居中弹窗，也没有「点击任意处继续」的反复点击（E-10）。
         */
        renderNarration: function (app) {
            var lines = I18n.pick(this.level.narration) || [];
            var body = $('#narration-body');
            if (!body) return;
            body.innerHTML = '';
            lines.forEach(function (line, i) {
                var p = doc.createElement('p');
                p.className = 'narration-line';
                p.style.setProperty('--i', String(i));
                p.textContent = line;
                body.appendChild(p);
            });
        },

        /** 语言切换后重建旁白：内容一次到位，不保留「读到第几行」的中间态 */
        rebuildNarration: function (app) {
            if (this.state !== 'narration') return;
            this.renderNarration(app);
        },

        // ---------- 状态三：密信内容（E-11 ~ E-15） ----------
        openLetter: function (app) {
            this.render(app);
            this.setState(app, 'letter');
            Audio.play('ui-open');
        },

        /**
         * 离开信封界面（E-18）：信纸、旁白与「未读」状态一起撤下，
         * 关卡画面之上不留任何本界面的元素；下次回来仍从「拾起」开始。
         */
        leave: function (app) {
            var paper = $('.letter-paper');
            if (paper) {
                paper.classList.remove('revealed');
                paper.scrollTop = 0;
            }
            var body = $('#narration-body');
            if (body) body.innerHTML = '';
            this.revealed = false;
            this.setState(app, 'pickup');
        },

        /** 点击信纸：立即显示全文（E-14） */
        revealLetter: function () {
            if (this.revealed) return;
            this.revealed = true;
            var paper = $('.letter-paper');
            if (paper) paper.classList.add('revealed');
        }
    };

    // ===================== 档案柜（B-1 ~ B-5 / M-6） =====================
    var ArchiveScreen = {
        render: function (app) {
            var container = $('#files-container');
            container.innerHTML = '';

            var folded = Levels.list.filter(function (level) {
                return !!Save.levelRecord(app.save, level.id).cleared;
            });

            // 无任何归档：一张空白档案页 + 说明（M-6）
            if (!folded.length) {
                var blank = doc.createElement('div');
                blank.className = 'archive-blank';
                blank.innerHTML =
                    '<span class="blank-title">' + I18n.t('briefcase.empty') + '</span>' +
                    '<span class="blank-tip">' + I18n.t('briefcase.emptyTip') + '</span>';
                container.appendChild(blank);
                return;
            }

            // 未通关的密信完全不出现在档案里（B-3）
            folded.forEach(function (level) {
                var rec = Save.levelRecord(app.save, level.id);
                var folder = doc.createElement('div');
                folder.className = 'file-folder cleared';
                folder.dataset.level = String(level.id);
                var name = I18n.pick(level.title).split(' · ').slice(1).join(' · ') || I18n.pick(level.title);
                var stars = '★'.repeat(rec.stars) + '☆'.repeat(3 - rec.stars);
                folder.innerHTML =
                    '<div class="folder-tab">' + I18n.t('common.level', level.id) + '</div>' +
                    '<div class="folder-body">' +
                    '<span class="file-name">' + name + '</span>' +
                    '<span class="file-status">' + stars + ' · ' + I18n.t('common.best') + ' ' +
                    Util.formatNumber(rec.best) + '</span>' +
                    '<span class="file-read">' + I18n.t('briefcase.read') + '</span>' +
                    '</div>';
                folder.addEventListener('click', function () {
                    Audio.play('ui-open');
                    app.story.open(level);
                });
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
                app.refreshScreens();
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

    // ===================== 关卡剧情浮层（只服务档案重读，B-2） =====================
    /**
     * 进入关卡时**不再**插播剧情浮层（E-14 / E-18）：玩家点「开始行动」即刻开打。
     * 关卡剧情改为通关后在公文包「档案」里重读（B-2），浮层只在这一条路径上出现。
     */
    var StoryOverlay = {
        level: null,
        page: 0,
        pages: [],

        open: function (level) {
            this.level = level;
            this.page = 0;
            var lines = I18n.pick(level.story).slice();
            var epi = I18n.pick(level.epilogue);
            if (epi && epi.length) lines = lines.concat(epi);
            this.pages = lines.length ? lines : [''];
            $('#story-chapter').textContent = I18n.pick(level.title);
            $('#overlay-story').classList.remove('hidden');
            $('[data-action="story-skip"]').textContent = I18n.t('common.close');
            this.render();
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
            nextBtn.textContent = isLast ? I18n.t('common.close') : I18n.t('story.next');
            Audio.play('paper');
        },

        next: function (app) {
            if (this.page < this.pages.length - 1) {
                this.page++;
                this.render();
                return;
            }
            this.close(app);
        },

        /** 只收起浮层，不触发任何跳转 —— 进入关卡前用它清场（E-18） */
        hide: function () {
            $('#overlay-story').classList.add('hidden');
        },

        close: function (app) {
            this.hide();
            ArchiveScreen.render(app);
        }
    };

    // ===================== 结算浮层 =====================
    var ResultOverlay = {
        level: null,
        result: null,

        open: function (app, level, result) {
            this.level = level;
            this.result = result;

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
            if (result.won) notes.push(I18n.t('common.cleared'));
            // 通关即推进队首：桌上信封自动换成下一封（E-16），这里只做告知
            if (result.unlockedLevel) {
                notes.push(I18n.t('toast.nextLetter', I18n.t('common.level', result.unlockedLevel)));
            }
            if (result.won && level.id === Levels.count) notes.push(I18n.t('result.allDelivered'));
            $('#result-note').textContent = notes.join(' · ');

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
            this.refreshScreens();
            this.refreshTexts();
            Desk.bind();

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

        /** 与存档相关的界面状态：主界面队首 / 信封三态 / 档案归档情况 */
        refreshScreens: function () {
            MainScreen.render(this);
            if (EnvelopeScreen.level) {
                var head = Save.queueHead(this.save);
                // 队首前移后，信封界面若还开着就换成新的那一封
                if (head !== null && EnvelopeScreen.level.id !== head) {
                    EnvelopeScreen.level = Levels.get(head);
                    EnvelopeScreen.setState(this, 'pickup');
                }
            }
            if (EnvelopeScreen.level) EnvelopeScreen.render(this);
            ArchiveScreen.render(this);
        },

        refreshTexts: function () {
            I18n.applyToDom(doc);
            this.refreshScreens();
            EnvelopeScreen.rebuildNarration(this);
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
            // 进入关卡前清场：任何浮层都不得跟到关卡画面里（E-18）
            StoryOverlay.hide();
            ResultOverlay.close();
            this.controller.loadLevel(level);
            this.controller.setBlocked(false);
            this.controller.resume();
            SceneManager.switchTo('game', {
                onEnter: function () {
                    App.controller.renderer.resize();
                    App.updateHud();
                    // 过场之后再让信封界面归零：信纸、旁白与「读到哪」都不跟到关卡里（E-18）
                    EnvelopeScreen.leave(App);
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
                self.refreshScreens();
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

        /** 回到书桌：主界面上的信封会自动换成新的队首（E-16） */
        backToDesk: function () {
            this.refreshScreens();
            SceneManager.switchTo('main');
        },

        wireActions: function () {
            var self = this;
            doc.addEventListener('click', function (evt) {
                var el = evt.target.closest('[data-action]');
                if (!el) return;
                var action = el.dataset.action;
                Audio.unlock();
                if (action !== 'exit-game') Audio.play('ui-click');

                // M-9：文字类控件点击后留下「左右多次画线」的墨迹
                var ink = evt.target.closest('.ink-text');
                if (ink) {
                    ink.classList.add('stroking');
                    global.setTimeout(function () { ink.classList.remove('stroking'); }, 700);
                }

                switch (action) {
                    case 'open-envelope':
                        MainScreen.render(self);
                        EnvelopeScreen.open(self);
                        break;
                    case 'pickup-letter':
                        Audio.play('ui-open');
                        EnvelopeScreen.startNarration(self);
                        break;
                    case 'open-letter':
                        EnvelopeScreen.openLetter(self);
                        break;
                    case 'reveal-letter':
                        EnvelopeScreen.revealLetter();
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
                        self.backToDesk();
                        break;
                    case 'exit-game':
                        if (global.confirm(I18n.t('exit.confirm'))) {
                            self.toast(I18n.t('exit.thanks'));
                            try { global.close(); } catch (e) { /* 浏览器通常不允许脚本关闭窗口 */ }
                        }
                        break;
                    case 'start-level':
                        // 「开始行动」一步进入关卡：不弹剧情浮层、不停留（E-14）；
                        // 信封界面的归零交给 beginLevel，免得过场里先闪一下「拾起」态（E-18）
                        self.beginLevel(EnvelopeScreen.level);
                        break;
                    case 'story-next':
                        StoryOverlay.next(self);
                        break;
                    case 'story-replay':
                        // 档案重读界面的「任务回忆」：重进这一封对应的关卡（B-6）。
                        // 档案只收已通关的密信（B-3），走到这里的一定已通关；
                        // beginLevel 会按 E-18 把浮层清场。
                        if (StoryOverlay.level) self.beginLevel(StoryOverlay.level);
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
                        self.backToDesk();
                        break;
                    case 'result-retry':
                        ResultOverlay.close();
                        self.controller.restart();
                        self.controller.setBlocked(false);
                        self.updateHud();
                        break;
                    case 'result-back':
                        ResultOverlay.close();
                        self.backToDesk();
                        break;
                    case 'reset-progress':
                        break;
                }
            });

            // 键盘可达性：回车 / 空格等同于点击信件与公文包
            doc.addEventListener('keydown', function (evt) {
                if (evt.key === 'Escape' && !evt.repeat && !SceneManager.busy) {
                    if (!$('#overlay-story').classList.contains('hidden')) {
                        evt.preventDefault();
                        self.story.close(self);
                    } else if (['briefcase', 'envelope', 'settings'].indexOf(SceneManager.current) !== -1) {
                        evt.preventDefault();
                        self.backToDesk();
                    }
                    return;
                }
                if (evt.key !== 'Enter' && evt.key !== ' ' && evt.key !== 'Spacebar') return;
                var el = evt.target.closest ? evt.target.closest('[data-action][role="button"]') : null;
                if (!el) return;
                evt.preventDefault();
                el.click();
            });
        }
    };

    NS.App = App;
    NS.SceneManager = SceneManager;
    NS.MainScreen = MainScreen;
    NS.EnvelopeScreen = EnvelopeScreen;
    NS.ArchiveScreen = ArchiveScreen;

    // ===================== 开发/自检模式 =====================
    /**
     * 通过 URL 参数驱动，便于自动化冒烟测试与录屏：
     *   ?dev=1&level=1&shots=27.5,0.873;40,1   直接进关并按脚本发射
     *   ?dev=1&level=2&input=1                 用合成指针事件走真实「拖拽→发射」链路
     *   ?dev=1&screen=letter&level=2           直接停在信封界面的某个状态（截图 / 验收用）
     *                                          screen 取 envelope | narration | letter | briefcase | main
     *   ?dev=1&clear=all&screen=main           伪造「已归档 N 封」的存档，验收空信封 / 空档案等状态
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

        /** 只影响本地存档，用于验收「已归档若干封」之后的界面状态 */
        seedSave: function (app) {
            var clear = this.params.clear;
            if (clear === undefined) return false;
            var n = clear === 'all' ? Levels.count : Math.max(0, Math.min(Levels.count, Number(clear) || 0));
            app.save.levels = {};
            for (var id = 1; id <= n; id++) {
                app.save.levels[String(id)] = { cleared: true, stars: 3, best: 1000 + id * 120, attempts: 1 };
            }
            app.save.maxUnlocked = Math.min(Levels.count, n + 1);
            Save.save(app.save);
            app.refreshScreens();
            Dev.status('seeded cleared=' + n);
            return true;
        },

        levelId: function () {
            return Math.max(1, Math.min(Levels.count, Number(this.params.level || 1)));
        },

        /** 直接把界面停在某个状态，供截图与人工验收 */
        openScreen: function (app) {
            var screen = this.params.screen;
            if (!screen) return false;

            if (screen === 'main') {
                app.backToDesk();
                SceneManager.switchTo('main', { instant: true });
                return true;
            }
            if (screen === 'briefcase') {
                ArchiveScreen.render(app);
                SceneManager.switchTo('briefcase', { instant: true });
                return true;
            }
            if (screen === 'envelope' || screen === 'narration' || screen === 'letter') {
                if (this.params.level) {
                    var id = this.levelId();
                    app.save.maxUnlocked = Math.max(app.save.maxUnlocked, id);
                    EnvelopeScreen.level = Levels.get(id);
                } else {
                    EnvelopeScreen.level = Levels.get(Save.queueHead(app.save) || 1);
                }
                EnvelopeScreen.render(app);
                EnvelopeScreen.setState(app, 'pickup');
                SceneManager.switchTo('envelope', { instant: true });
                if (screen === 'narration') EnvelopeScreen.startNarration(app);
                if (screen === 'letter') EnvelopeScreen.openLetter(app);
                return true;
            }
            return false;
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
        if (Dev.parse()) {
            Dev.seedSave(App);
            if (!Dev.openScreen(App)) Dev.run(App);
        }
    });
})(typeof globalThis !== 'undefined' ? globalThis : this);
