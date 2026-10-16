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
        'menu.envelopeEmpty': { zh: '密信已全部送达', en: 'Every letter has been delivered' },
        'menu.briefcase': { zh: '档案', en: 'Archive' },
        'menu.settings': { zh: '设置', en: 'Settings' },
        'menu.exit': { zh: '退出', en: 'Quit' },

        'common.back': { zh: '← 返回', en: '← Back' },
        'common.close': { zh: '关闭', en: 'Close' },
        'common.confirm': { zh: '确定', en: 'OK' },
        'common.cancel': { zh: '取消', en: 'Cancel' },
        'common.level': { zh: '第 %d 封密信', en: 'Letter %d' },
        'common.cleared': { zh: '任务达成', en: 'Delivered' },
        'common.best': { zh: '最佳成效', en: 'Best' },
        'common.stars': { zh: '星级', en: 'Stars' },

        'envelope.title': { zh: '信件', en: 'Letters' },
        'envelope.start': { zh: '开始阅读', en: 'Start reading' },
        'envelope.pickupHint': { zh: '拿起桌上的信', en: 'Pick up the letter' },

        // 旁白写在信封旁边、一次显示完，只留一个「拆封」入口（E-9 / E-10）
        'narration.open': { zh: '拆封', en: 'Break the seal' },

        'letter.background': { zh: '历史背景', en: 'Historical background' },
        'letter.mission': { zh: '任务', en: 'The task' },
        'letter.strategy': { zh: '行动建议', en: 'How to go about it' },
        'letter.start': { zh: '开始行动', en: 'Begin' },
        'letter.revealHint': { zh: '点击信纸，立即显示全文', en: 'Click the paper to show everything at once' },

        'briefcase.title': { zh: '档案', en: 'Archive' },
        'briefcase.tip': { zh: '点击已归档的密信，重读那段往事', en: 'Open an archived letter to reread that chapter' },
        'briefcase.read': { zh: '展开档案', en: 'Open file' },
        'briefcase.empty': { zh: '档案尚未归档', en: 'No file has been archived yet' },
        'briefcase.emptyTip': { zh: '完成一件待办，这里就会多出一份档案', en: 'Finish a task and its file will appear here' },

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
        'settings.resetConfirm': { zh: '确定要清空全部归档记录吗？', en: 'Erase every archived record?' },
        'settings.resetDone': { zh: '进度已重置', en: 'Progress reset' },
        'settings.stats': { zh: '累计投掷 %d 次 · 摧毁 %d 处设施', en: '%d throws · %d structures destroyed' },

        'hud.score': { zh: '战果', en: 'Tally' },
        'hud.shots': { zh: '机会', en: 'Throws' },
        'hud.targets': { zh: '目标', en: 'Targets' },
        'hud.pause': { zh: '暂停', en: 'Pause' },
        'hud.aim': { zh: '拖动蓄力', en: 'Drag to aim' },
        'hud.ready': { zh: '松开发射', en: 'Release to fire' },

        'pause.title': { zh: '暂停', en: 'Paused' },
        'pause.resume': { zh: '继续游戏', en: 'Resume' },
        'pause.restart': { zh: '重新来一次', en: 'Start over' },
        'pause.quit': { zh: '回到书桌', en: 'Back to the desk' },

        // 剧情浮层只服务公文包的档案重读（B-2 / E-18）
        'story.skip': { zh: '跳过', en: 'Skip' },
        'story.next': { zh: '继续', en: 'Continue' },
        // 档案重读界面的「任务回忆」：重进这一封对应的关卡（B-6）
        'story.replay': { zh: '任务回忆', en: 'Relive the mission' },

        'result.win': { zh: '任务达成', en: 'Mission accomplished' },
        'result.lose': { zh: '还差一点', en: 'Not quite' },
        'result.score': { zh: '本次战果', en: 'Tally' },
        'result.newRecord': { zh: '新纪录！', en: 'New record!' },
        'result.targetsLeft': { zh: '还有 %d 处目标没有摧毁', en: '%d target(s) left standing' },
        'result.retry': { zh: '再试一次', en: 'Try again' },
        'result.backToDesk': { zh: '回到书桌', en: 'Back to the desk' },
        'result.allDelivered': { zh: '密信已全部送达', en: 'Every letter has been delivered' },

        'exit.confirm': { zh: '确定要退出游戏吗？', en: 'Quit the game?' },
        'exit.thanks': { zh: '感谢游玩《密信·1958》！', en: 'Thanks for playing Cipher 1958!' },
        'restart.confirm': { zh: '确定要重新开始本关吗？', en: 'Restart this level?' },

        'toast.nextLetter': { zh: '收到下一封密信：%s', en: 'A new letter has arrived: %s' }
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
