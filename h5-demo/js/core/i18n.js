/**
 * 《密信·1958》H5 —— 多语言（简体中文 / English）
 *
 * 用法：
 *   I18n.t('menu.envelope')            取当前语言的短句
 *   I18n.pick({ zh: '甲', en: 'A' })   取双语对象中的一种
 *   I18n.applyToDom(document)          给带 data-i18n 的元素批量填充
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};

    var STRINGS = {
        'app.title': { zh: '密信·1958', en: 'Cipher 1958' },
        'app.subtitle': { zh: 'A Secret Letter from the Gobi', en: 'A Secret Letter from the Gobi' },

        'menu.envelope': { zh: '信件', en: 'Letters' },
        'menu.briefcase': { zh: '档案', en: 'Archive' },
        'menu.settings': { zh: '设置', en: 'Settings' },
        'menu.exit': { zh: '退出', en: 'Quit' },
        'menu.hint': { zh: '拖动发射器，把校徽投出去', en: 'Drag the launcher and fling the emblem' },

        'common.back': { zh: '← 返回', en: '← Back' },
        'common.prev': { zh: '← 上一关', en: '← Prev' },
        'common.next': { zh: '下一关 →', en: 'Next →' },
        'common.close': { zh: '关闭', en: 'Close' },
        'common.confirm': { zh: '确定', en: 'OK' },
        'common.cancel': { zh: '取消', en: 'Cancel' },
        'common.level': { zh: '第 %d 关', en: 'Level %d' },
        'common.locked': { zh: '未解锁', en: 'Locked' },
        'common.cleared': { zh: '已通关', en: 'Cleared' },
        'common.best': { zh: '最高分', en: 'Best' },
        'common.stars': { zh: '星级', en: 'Stars' },

        'envelope.title': { zh: '信件', en: 'Letters' },
        'envelope.start': { zh: '开始阅读', en: 'Start Reading' },
        'envelope.locked': { zh: '尚未抵达', en: 'Not yet reached' },
        'envelope.lockedTip': { zh: '通关上一关后解锁', en: 'Clear the previous level to unlock' },
        'envelope.page': { zh: '%d / %d', en: '%d / %d' },

        'briefcase.title': { zh: '档案柜', en: 'Archive' },
        'briefcase.tip': { zh: '点击已通关的档案，重读那段往事', en: 'Click a cleared file to reread the story' },
        'briefcase.sealed': { zh: '未解锁', en: 'Locked' },
        'briefcase.read': { zh: '阅读档案', en: 'Open file' },

        'settings.title': { zh: '设置', en: 'Settings' },
        'settings.music': { zh: '音乐音量', en: 'Music volume' },
        'settings.sfx': { zh: '音效音量', en: 'Sound volume' },
        'settings.quality': { zh: '画面质量', en: 'Graphics' },
        'settings.quality.low': { zh: '低', en: 'Low' },
        'settings.quality.medium': { zh: '中', en: 'Medium' },
        'settings.quality.high': { zh: '高', en: 'High' },
        'settings.language': { zh: '语言', en: 'Language' },
        'settings.lang.zh': { zh: '中文', en: '中文' },
        'settings.lang.en': { zh: 'English', en: 'English' },
        'settings.reset': { zh: '重置进度', en: 'Reset progress' },
        'settings.resetConfirm': { zh: '确定要清空所有通关记录吗？', en: 'Erase all progress?' },
        'settings.resetDone': { zh: '进度已重置', en: 'Progress reset' },
        'settings.stats': { zh: '累计发射 %d 次 · 摧毁 %d 个构件', en: '%d shots fired · %d objects destroyed' },

        'hud.score': { zh: '得分', en: 'Score' },
        'hud.shots': { zh: '剩余', en: 'Shots' },
        'hud.targets': { zh: '目标', en: 'Targets' },
        'hud.pause': { zh: '暂停', en: 'Pause' },
        'hud.aim': { zh: '拖动蓄力', en: 'Drag to aim' },
        'hud.ready': { zh: '松开发射', en: 'Release to fire' },

        'pause.title': { zh: '暂停', en: 'Paused' },
        'pause.resume': { zh: '继续游戏', en: 'Resume' },
        'pause.restart': { zh: '重新开始', en: 'Restart' },
        'pause.quit': { zh: '退出关卡', en: 'Quit level' },

        'story.skip': { zh: '跳过', en: 'Skip' },
        'story.next': { zh: '继续', en: 'Continue' },
        'story.begin': { zh: '出发', en: 'Set out' },
        'story.mechanic': { zh: '核心机制', en: 'Mechanic' },

        'result.win': { zh: '任务完成', en: 'Mission Complete' },
        'result.lose': { zh: '还差一点', en: 'Not Quite' },
        'result.score': { zh: '本关得分', en: 'Score' },
        'result.newRecord': { zh: '新纪录！', en: 'New record!' },
        'result.targetsLeft': { zh: '剩余目标 %d 个', en: '%d target(s) left' },
        'result.retry': { zh: '再试一次', en: 'Try again' },
        'result.nextLevel': { zh: '下一关', en: 'Next level' },
        'result.backToEnvelope': { zh: '回到信件', en: 'Back to letters' },
        'result.allCleared': { zh: '全部关卡已通关 —— 密信已交付', en: 'All levels cleared — the letter is delivered' },

        'exit.confirm': { zh: '确定要退出游戏吗？', en: 'Quit the game?' },
        'exit.thanks': { zh: '感谢游玩《密信·1958》！', en: 'Thanks for playing Cipher 1958!' },
        'restart.confirm': { zh: '确定要重新开始本关吗？', en: 'Restart this level?' },

        'toast.unlocked': { zh: '解锁：%s', en: 'Unlocked: %s' }
    };

    var current = 'zh';

    function set(lang) {
        current = (lang === 'en') ? 'en' : 'zh';
        if (global.document && global.document.documentElement) {
            global.document.documentElement.setAttribute('lang', current === 'en' ? 'en' : 'zh-CN');
        }
        return current;
    }

    function lang() { return current; }

    function t(key, a, b) {
        var entry = STRINGS[key];
        var text = entry ? (entry[current] || entry.zh) : key;
        if (a !== undefined) text = text.replace('%d', a).replace('%s', a);
        if (b !== undefined) text = text.replace('%d', b).replace('%s', b);
        return text;
    }

    /** 从 {zh, en} 对象取值 */
    function pick(obj) {
        if (!obj) return '';
        if (typeof obj === 'string') return obj;
        return obj[current] || obj.zh || '';
    }

    /** 批量替换 DOM 中的 data-i18n / data-i18n-attr 文本 */
    function applyToDom(root) {
        var doc = root || global.document;
        if (!doc || !doc.querySelectorAll) return;
        Array.prototype.forEach.call(doc.querySelectorAll('[data-i18n]'), function (el) {
            el.textContent = t(el.getAttribute('data-i18n'));
        });
        Array.prototype.forEach.call(doc.querySelectorAll('[data-i18n-tip]'), function (el) {
            el.setAttribute('title', t(el.getAttribute('data-i18n-tip')));
        });
    }

    NS.I18n = {
        strings: STRINGS,
        set: set,
        lang: lang,
        t: t,
        pick: pick,
        applyToDom: applyToDom
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);
