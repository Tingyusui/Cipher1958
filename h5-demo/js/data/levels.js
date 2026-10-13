/**
 * 《密信·1958》H5 —— 关卡数据
 *
 * 逻辑分辨率固定 1280 × 720；地面高度由 level.groundY 指定。
 * 关卡由「构件」（blocks，矩形）与「目标物」（targets，圆形）组成，
 * 另可放置初始动态圆形（balls，例如可滚动的玻璃球机关）。
 *
 * 坐标约定：矩形以中心点定位；圆形以圆心定位。
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};

    var WORLD = { w: 1280, h: 720 };

    // ===== 构件构造器 =====
    function box(x, y, w, h, material) {
        return { shape: 'box', x: x, y: y, w: w, h: h, material: material || 'wood' };
    }
    function circle(x, y, r, material) {
        return { shape: 'circle', x: x, y: y, r: r, material: material || 'target' };
    }
    /** 以「底部对齐 baseY」的方式放置矩形 */
    function boxOn(x, baseY, w, h, material) {
        return box(x, baseY - h / 2, w, h, material);
    }
    /** 以「底部对齐 baseY」的方式放置圆形 */
    function circleOn(x, baseY, r, material) {
        return circle(x, baseY - r, r, material);
    }

    var GY = 620;   // 默认地面高度

    // ===================== 关卡定义 =====================
    var LEVELS = [
        {
            id: 1,
            theme: 'gobi',
            title: { zh: '第一关 · 戈壁滩的呼唤', en: 'Level 1 · Call of the Gobi' },
            brief: { zh: '基础发射 · 命中目标', en: 'Basic launch · hit the target' },
            story: {
                zh: [
                    '1958年，为研制「两弹一星」，中国科学技术大学在北京创建。',
                    '同一年，一批科学家告别家人，隐姓埋名，奔赴西北戈壁。',
                    '你收到一封没有署名的密信，信封里只有一张手绘的地图和一句话：',
                    '「到戈壁来，把该做的事做完。」'
                ],
                en: [
                    'In 1958, to support the "Two Bombs, One Satellite" program, the University of Science and Technology of China was founded in Beijing.',
                    'That same year, a group of scientists left their families behind and headed for the Gobi Desert, their names erased from record.',
                    'You receive an unsigned secret letter. Inside there is only a hand-drawn map and one line:',
                    '"Come to the Gobi. Finish what must be finished."'
                ]
            },
            mechanic: { zh: '核心机制：拖动发射器蓄力，命中戈壁上的目标物', en: 'Core mechanic: drag the launcher to aim and hit the target' },
            epilogue: {
                zh: ['第一顶帐篷在风沙里支了起来。这里没有路，也没有名字——但有人在，事就能成。'],
                en: ['The first tent rose in the blowing sand. No roads, no names — but as long as people are here, it can be done.']
            },
            shots: 3,
            starScores: [500, 800, 1000],
            bodies: [
                boxOn(760, GY, 28, 120, 'glass'),
                boxOn(860, GY, 28, 120, 'glass'),
                boxOn(810, GY - 120, 170, 26, 'wood'),
                circleOn(810, GY - 146, 24, 'target')
            ]
        },
        {
            id: 2,
            theme: 'campus',
            title: { zh: '第二关 · 校园初建', en: 'Level 2 · The Campus Rises' },
            brief: { zh: '借力坍塌 · 一石二鸟', en: 'Use collapse · one shot, two hits' },
            story: {
                zh: [
                    '建校之初，校舍简陋，师生一边建校一边攻关。',
                    '白天搬砖扛木，夜里在灯下推演公式。',
                    '一封新的密信夹在图纸里，上面写着：「结构越稳，越要从承重处下手。」'
                ],
                en: [
                    'In the early days the campus was rough; students and teachers built while they researched.',
                    'By day they carried bricks and timber, by night they worked formulas under the lamp.',
                    'A new letter is tucked among the blueprints: "The steadier the structure, the more you must strike at what bears the load."'
                ]
            },
            mechanic: { zh: '核心机制：击碎承重柱，让上层结构砸向目标物', en: 'Core mechanic: break the load-bearing columns and let the structure fall' },
            epilogue: {
                zh: ['教室的灯一直亮到后半夜。有人说，那时候的灯光，比星星还密。'],
                en: ['The classroom lights burned long past midnight. Some say those lights were denser than the stars.']
            },
            shots: 3,
            starScores: [1000, 1400, 1600],
            bodies: [
                boxOn(820, GY, 40, 130, 'wood'),
                boxOn(880, GY, 40, 130, 'wood'),
                boxOn(850, GY - 130, 150, 30, 'wood'),
                circleOn(850, GY - 160, 22, 'target'),
                boxOn(950, GY, 46, 46, 'glass'),
                circleOn(1030, GY, 24, 'target')
            ]
        },
        {
            id: 3,
            theme: 'lab',
            title: { zh: '第三关 · 实验室风云', en: 'Level 3 · Storm in the Lab' },
            brief: { zh: '连环触发 · 借力打力', en: 'Chain reaction · let the ball do the work' },
            story: {
                zh: [
                    '图纸、算盘、手摇计算机，桌面被草稿纸淹没。',
                    '在没有超级计算机的年代，每一个数据都要反复验算。',
                    '密信上说：「你已经很准了。但真正的难题，从来不是一锤子买卖。」'
                ],
                en: [
                    'Blueprints, abacuses, hand-cranked calculators — the desks drowned in scratch paper.',
                    'Before supercomputers, every number had to be checked again and again.',
                    'The letter says: "You are accurate now. But the real problem is never solved by a single blow."'
                ]
            },
            mechanic: { zh: '核心机制：击落实验台上的玻璃球，让它滚进目标区', en: 'Core mechanic: knock the glass sphere off the bench and let it roll into the targets' },
            epilogue: {
                zh: ['方案终于通过了。有人把草稿纸一张张叠好，说：留着，将来还有用。'],
                en: ['The design finally passed review. Someone stacked the scratch paper carefully: "Keep it. It will be useful one day."']
            },
            shots: 4,
            starScores: [1250, 1500, 1800],
            bodies: [
                boxOn(700, GY, 34, 136, 'wood'),
                boxOn(900, GY, 34, 136, 'wood'),
                boxOn(800, GY - 136, 260, 28, 'stone'),
                circleOn(830, GY - 164, 28, 'glass'),
                circleOn(890, GY - 164, 22, 'target'),
                boxOn(1080, GY, 120, 30, 'wood'),
                circleOn(1080, GY - 30, 24, 'target'),
                boxOn(1180, GY, 40, 120, 'glass')
            ]
        },
        {
            id: 4,
            theme: 'nuclear',
            title: { zh: '第四关 · 蘑菇云升起', en: 'Level 4 · The Mushroom Cloud' },
            brief: { zh: '精准打击 · 直取塔心', en: 'Precision strike · pierce the tower' },
            story: {
                zh: [
                    '1964年10月16日，罗布泊上空升起巨大的蘑菇云。',
                    '举世震惊的背后，是无数个不眠之夜，是算到纸都磨破的公式。',
                    '密信只有四个字：「就在今天。」'
                ],
                en: [
                    'On 16 October 1964, a vast mushroom cloud rose over Lop Nur.',
                    'Behind the world\'s astonishment were countless sleepless nights and formulas worn through the paper.',
                    'The letter holds only four words: "It happens today."'
                ]
            },
            mechanic: { zh: '核心机制：三发之内击碎塔基，连环摧毁高处目标', en: 'Core mechanic: break the tower base within three shots and bring down the upper targets' },
            epilogue: {
                zh: ['巨响过后，戈壁安静得能听见彼此的心跳。有人哭了，有人只是站着，很久没有说话。'],
                en: ['After the roar, the desert was quiet enough to hear each other\'s heartbeat. Some wept; some simply stood, silent for a long time.']
            },
            shots: 3,
            starScores: [1500, 1900, 2150],
            bodies: [
                boxOn(840, GY, 44, 120, 'stone'),
                boxOn(960, GY, 44, 120, 'stone'),
                boxOn(900, GY - 120, 220, 28, 'wood'),
                circleOn(900, GY - 148, 24, 'target'),
                boxOn(860, GY - 148, 30, 100, 'glass'),
                boxOn(940, GY - 148, 30, 100, 'glass'),
                boxOn(900, GY - 248, 180, 28, 'stone'),
                circleOn(900, GY - 276, 24, 'target'),
                boxOn(900, GY - 324, 44, 44, 'wood'),
                circleOn(900, GY - 368, 22, 'target')
            ]
        },
        {
            id: 5,
            theme: 'sunrise',
            title: { zh: '第五关 · 密信传承', en: 'Level 5 · The Letter Passed On' },
            brief: { zh: '综合考验 · 致敬先辈', en: 'Final test · in honour of the pioneers' },
            story: {
                zh: [
                    '很多年后，档案室的铁柜被打开，那封密信再次出现。',
                    '纸已经发黄，字迹却依然清晰：「国家需要你。」',
                    '收信人一栏，写着你的名字。'
                ],
                en: [
                    'Years later, a steel cabinet in the archive was opened, and the letter surfaced again.',
                    'The paper had yellowed, but the words were still clear: "The country needs you."',
                    'In the space for the recipient, it bears your name.'
                ]
            },
            mechanic: { zh: '核心机制：绕过钢板屏障，用四发摧毁全部目标', en: 'Core mechanic: bypass the steel barrier and destroy every target in four shots' },
            epilogue: {
                zh: [
                    '你把信折好，放回信封。',
                    '戈壁的风依旧很大，但那些名字，已经刻进了这片土地里。',
                    '—— 致敬所有隐姓埋名的先辈。'
                ],
                en: [
                    'You fold the letter and put it back in the envelope.',
                    'The Gobi wind still blows hard, but those names are carved into this land.',
                    '— In honour of every pioneer whose name was never told.'
                ]
            },
            shots: 4,
            starScores: [2000, 2400, 2700],
            bodies: [
                boxOn(640, GY, 34, 220, 'steel'),
                boxOn(820, GY, 40, 130, 'wood'),
                boxOn(1000, GY, 40, 130, 'wood'),
                boxOn(910, GY - 130, 240, 30, 'wood'),
                boxOn(910, GY - 160, 24, 60, 'steel'),
                circleOn(850, GY - 160, 22, 'target'),
                circleOn(970, GY - 160, 22, 'target'),
                circleOn(1060, GY, 24, 'target'),
                boxOn(1140, GY, 100, 30, 'stone'),
                circleOn(1140, GY - 30, 24, 'target')
            ]
        }
    ];

    // ===================== 校验 =====================
    /**
     * 结构性校验：返回问题列表（空数组表示合法）。
     * 用于单元测试与 tools/level-check.js。
     */
    function validate(level) {
        var problems = [];
        var groundY = level.groundY || GY;

        if (!level.title || !level.title.zh) problems.push('缺少标题');
        if (!level.story || !level.story.zh || !level.story.zh.length) problems.push('缺少剧情文本');
        if (!level.epilogue || !level.epilogue.zh) problems.push('缺少结语文本');
        if (!(level.shots >= 1)) problems.push('发射次数必须 >= 1');
        if (!level.starScores || level.starScores.length !== 3) problems.push('starScores 必须为 3 个阈值');

        var targets = 0;
        var all = [];
        for (var i = 0; i < level.bodies.length; i++) {
            var b = level.bodies[i];
            all.push(b);
            if (b.material === 'target') targets++;
            if (!NS.Materials.get(b.material)) problems.push('未知材质: ' + b.material);

            var minX, maxX, minY, maxY;
            if (b.shape === 'circle') {
                if (!(b.r > 0)) problems.push('圆形半径非法: ' + JSON.stringify(b));
                minX = b.x - b.r; maxX = b.x + b.r; minY = b.y - b.r; maxY = b.y + b.r;
            } else {
                if (!(b.w > 0 && b.h > 0)) problems.push('矩形尺寸非法: ' + JSON.stringify(b));
                minX = b.x - b.w / 2; maxX = b.x + b.w / 2;
                minY = b.y - b.h / 2; maxY = b.y + b.h / 2;
            }
            if (minX < 0 || maxX > WORLD.w) problems.push('构件超出世界边界: ' + b.material + '@' + b.x);
            if (maxY > groundY + 0.5) problems.push('构件陷入地面: ' + b.material + '@' + b.x + ',' + b.y);
        }
        if (targets === 0) problems.push('关卡至少需要一个目标物');

        // 初始重叠检测（重叠会导致开局抖动甚至爆炸）
        for (var m = 0; m < all.length; m++) {
            for (var n = m + 1; n < all.length; n++) {
                if (overlaps(all[m], all[n])) {
                    problems.push('初始重叠: #' + m + '(' + all[m].material + ') 与 #' + n + '(' + all[n].material + ')');
                }
            }
        }
        return problems;
    }

    function overlaps(a, b) {
        var ax0 = a.shape === 'circle' ? a.x - a.r : a.x - a.w / 2;
        var ax1 = a.shape === 'circle' ? a.x + a.r : a.x + a.w / 2;
        var ay0 = a.shape === 'circle' ? a.y - a.r : a.y - a.h / 2;
        var ay1 = a.shape === 'circle' ? a.y + a.r : a.y + a.h / 2;
        var bx0 = b.shape === 'circle' ? b.x - b.r : b.x - b.w / 2;
        var bx1 = b.shape === 'circle' ? b.x + b.r : b.x + b.w / 2;
        var by0 = b.shape === 'circle' ? b.y - b.r : b.y - b.h / 2;
        var by1 = b.shape === 'circle' ? b.y + b.r : b.y + b.h / 2;
        var slack = 0.6;    // 允许极小贴合
        return ax0 < bx1 - slack && ax1 > bx0 + slack && ay0 < by1 - slack && ay1 > by0 + slack;
    }

    /** 返回关卡（1 基） */
    function get(id) {
        return LEVELS[Math.max(0, Math.min(LEVELS.length - 1, id - 1))];
    }

    function groundYOf(level) {
        return level.groundY || GY;
    }

    NS.Levels = {
        WORLD: WORLD,
        DEFAULT_GROUND_Y: GY,
        list: LEVELS,
        count: LEVELS.length,
        get: get,
        groundYOf: groundYOf,
        validate: validate,
        helpers: { box: box, circle: circle, boxOn: boxOn, circleOn: circleOn }
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);
