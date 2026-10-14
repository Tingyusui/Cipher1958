/**
 * 《密信·1958》H5 —— 关卡数据
 *
 * 逻辑分辨率固定 1280 × 720；地面高度由 level.groundY 指定。
 * 关卡由「构件」（blocks，矩形）与「目标物」（targets，圆形）组成，
 * 另可放置初始动态圆形（balls，例如可滚动的玻璃球机关）。
 *
 * 坐标约定：矩形以中心点定位；圆形以圆心定位。
 *
 * 叙事字段（按 README v0.2 第 3 / 5 章）：
 *   narration  旁白引入：拆封前播放，只作时代暗示，**不含**密信内容 / 任务 / 玩法提示 / 具体数值
 *   background 密信第一块：历史背景
 *   mission    密信第二块：实体任务（可验证的目标）
 *   strategy   密信第三块：可执行的行动建议（角度 / 力度 / 瞄准点 / 连锁顺序）
 *   story      关卡剧情：进入密信与结算时读的信
 *   epilogue   结算结语：任务达成后才揭示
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
            title: { zh: '第一封密信 · 戈壁滩的呼唤', en: 'Letter 1 · Call of the Gobi' },
            narration: {
                zh: [
                    '风从西北来，吹得帐篷布一直响。',
                    '桌上多了一封信：纸很干，边角却像被人反复捏过。',
                    '这封信本不该被看到——可信封上那枚火漆，是按你的名字封的。',
                    '读完它，或者把它烧掉。你只有这两条路。'
                ],
                en: [
                    'The wind comes from the north-west and never stops worrying the canvas.',
                    'A letter has appeared on the desk: dry paper, but the corners look as if they were gripped again and again.',
                    'This letter was never meant to be seen — yet the seal on it was pressed for your name.',
                    'Read it, or burn it. There is no third way.'
                ]
            },
            background: {
                zh: [
                    '1958 年前后，国家的科学事业被推到最前面：为了研制原子弹、导弹与人造卫星，一批新的高校与研究机构接连筹建，中国科学技术大学也在这一年创办于北京。',
                    '同一年，一批科研人员离开城市，向西而去。他们的名字从公开记录里淡出，通信地址只剩一个信箱号码，家信要经过检查才能寄出。',
                    '戈壁滩上没有路、没有水、没有现成的房子。第一顶帐篷是在风里立起来的，第一张桌子是几只木箱拼的。',
                    '那一代人没有留下多少文字。留下来的，是他们一件一件做完的事——从最基础的一根柱子、一块砖开始。'
                ],
                en: [
                    'Around 1958 the country put science at the very front: to develop the atomic bomb, the missile and the satellite, new universities and institutes were founded one after another — the University of Science and Technology of China among them, founded in Beijing that same year.',
                    'That year a group of researchers left the cities and went west. Their names faded from the public record; their address was reduced to a post-office box, and family letters had to pass inspection.',
                    'There were no roads, no water and no ready-made houses out on the Gobi. The first tent was raised in the wind, and the first desk was a few crates pushed together.',
                    'That generation left few words behind. What they left was the work itself, finished piece by piece — starting with a single post and a single brick.'
                ]
            },
            mission: {
                zh: '在三次投掷机会之内，让立在脚手架顶上的那面靶标落地。靶标落尽，这一封密信就算有了回音。',
                en: 'Within three throws, bring down the target standing on top of the scaffold. Once it falls, this letter has its answer.'
            },
            strategy: {
                zh: [
                    '把皮兜向后拉到九成力上下，出手角度压在 27° 附近。',
                    '不要直接去打架子顶上的靶标：瞄右边那根细玻璃柱的中段，柱子一断，横梁会带着靶标一起翻下来。',
                    '若第一发只打断了左边那根柱，第二发把角度抬高两度，补在剩下那根上。'
                ],
                en: [
                    'Draw the pouch back to about ninety per cent power and keep the release angle near 27°.',
                    'Do not aim at the target on top: aim at the middle of the thin glass column on the right. Break it and the beam will tip the target over with it.',
                    'If the first throw only snaps the left column, raise the angle by two degrees and put the next throw into the one still standing.'
                ]
            },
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
            title: { zh: '第二封密信 · 校园初建', en: 'Letter 2 · The Campus Rises' },
            narration: {
                zh: [
                    '这一封的纸比上一封新，折痕也齐整。',
                    '有人在纸上画了几道竖线，又在其中一道旁边点了点。',
                    '风还是一样的风，只是这回，纸上带着砖灰的味道。',
                    '盖房子的人都知道：再结实的墙，也有站不住的那一刻。'
                ],
                en: [
                    'The paper in this one is newer than the last, and the folds are tidy.',
                    'Someone drew a few vertical strokes on it, then tapped beside one of them.',
                    'The wind is the same wind; only now the paper smells of brick dust.',
                    'Anyone who has raised a wall knows: even the steadiest wall has a moment when it cannot stand.'
                ]
            },
            background: {
                zh: [
                    '1958 年建校之初，校园还是一片工地：教室、宿舍与实验室同时开工，师生一边建校、一边攻关。',
                    '没有现成的教学设备，仪器要自己动手做；砖、木料和水泥按计划分配，谁也不敢浪费一根木头。',
                    '白天搬砖扛木，夜里在灯下推演公式。有人把图纸铺在床板上，算到天亮。',
                    '后来人们说，那几年盖起来的楼不算漂亮，可每一块砖都知道自己是干什么用的。'
                ],
                en: [
                    'When the university was founded in 1958, the campus was still a building site: classrooms, dormitories and laboratories went up at the same time, and teachers and students built while they researched.',
                    'There was no ready-made equipment — instruments had to be made by hand. Bricks, timber and cement were allocated by plan, and nobody dared waste a single plank.',
                    'By day they carried bricks and timber; by night they worked formulas under the lamp. Some spread their drawings on a bed board and calculated until dawn.',
                    'Years later people said those buildings were not beautiful, but every brick knew what it was for.'
                ]
            },
            mission: {
                zh: '在三次投掷机会之内，让两处靶标全部落地：一处坐在木梁上，一处立在右侧地面上。',
                en: 'Within three throws, bring down both targets: the one resting on the wooden beam and the one standing on the ground to the right.'
            },
            strategy: {
                zh: [
                    '第一发打两根木柱之间的上沿：角度 35° 上下、接近满力，让整根横梁塌下去，把梁上那面靶标一起压落。',
                    '第二发立刻压低角度：15° 左右、满力，贴着地面推过去，收拾右边地面上那面靶标。',
                    '若第一发只打断了一根木柱，先把地面那面清掉，剩下的机会回头补另一根柱子。'
                ],
                en: [
                    'First throw at the upper edge between the two timber posts: about 35°, nearly full power, so the whole beam comes down and carries the target on it with it.',
                    'Second throw drops low at once: around 15° at full power, skimming the ground to clear the target standing on the right.',
                    'If the first throw only breaks one post, clear the ground target first and use what is left on the other post.'
                ]
            },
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
            title: { zh: '第三封密信 · 实验室风云', en: 'Letter 3 · Storm in the Lab' },
            narration: {
                zh: [
                    '这一封是从门缝里塞进来的，纸角沾着机油。',
                    '屋里的人都在低头算数，谁也不看谁。',
                    '有人在你背后轻声说：算得再准，也只够打一次。',
                    '剩下的几次，得自己想明白。'
                ],
                en: [
                    'This one was pushed through the gap under the door; there is machine oil on the corner.',
                    'Everyone in the room is bent over their figures and no one looks up.',
                    'Someone behind you says, quietly: being accurate buys you one throw, no more.',
                    'The rest you will have to work out yourself.'
                ]
            },
            background: {
                zh: [
                    '1958 年前后，实验室的条件与今天完全不同：没有电子计算机，手摇计算机和算盘就是主力。一组数据要让几个人分别算，算到结果一致才敢用。',
                    '图纸改过一版又一版，草稿纸堆到桌角外面；用过的纸翻过来再写一遍，是那时的常态。',
                    '当时的说法是「边干边学」：原理现学，设备现造，出错就重来，代价是无数个通宵。',
                    '后来整理档案的人说，那几年存下来的草稿纸，装了几十只麻袋。'
                ],
                en: [
                    'Around 1958 a laboratory looked nothing like it does today: there were no computers — hand-cranked calculators and the abacus did the work. One set of figures was calculated by several people separately, and only trusted when the answers matched.',
                    'Drawings were revised version after version, and scratch paper piled past the corner of the desk; writing on the back of used paper was simply normal.',
                    'The phrase of the day was "learn while doing": principles studied on the spot, equipment built on the spot, mistakes started over — at the cost of countless nights.',
                    'The people who later sorted the archive said the scratch paper kept from those years filled dozens of sacks.'
                ]
            },
            mission: {
                zh: '在四次投掷机会之内，让实验台上的两面靶标全部落地：一面在台面上，一面在右侧的小台面上。',
                en: 'Within four throws, bring down both targets on the bench: one lying on the bench top, one on the small table to the right.'
            },
            strategy: {
                zh: [
                    '第一发打实验台左端那半截台面：角度 27° 上下、满力，台面一断，台上的玻璃球会顺着斜面滚向右边。',
                    '台面上的靶标不必直接命中，让它随着石台面一起落下来即可；滚出去的玻璃球会顺路撞掉右台那面。',
                    '如果玻璃球停在半路，剩下的机会把角度压到 25° 附近，直接敲右侧台面的下沿。'
                ],
                en: [
                    'First throw at the left half of the bench top: about 27° at full power — once the top breaks, the glass sphere on it rolls down the slope to the right.',
                    'You do not need to hit the target on the bench directly; let it fall with the stone top, and the rolling sphere will take out the one on the right table on its way.',
                    'If the sphere stops halfway, bring the angle down to about 25° and strike the lower edge of the right-hand table instead.'
                ]
            },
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
            title: { zh: '第四封密信 · 蘑菇云升起', en: 'Letter 4 · The Mushroom Cloud' },
            narration: {
                zh: [
                    '信封上没有字，只在封口处按了一枚很深的指印。',
                    '纸很薄，能透出背面写过的字——那些字被水浸过，看不清了。',
                    '门外有车在等，发动机一直没有熄火。',
                    '有些事一旦开始算，就没有停下来的道理。'
                ],
                en: [
                    'There is no writing on this envelope, only a deep thumbprint pressed into the seal.',
                    'The paper is thin enough to show words written on the other side — soaked through by water, no longer legible.',
                    'A car is waiting outside. Its engine has never been switched off.',
                    'Some things, once you start calculating them, have no reason to stop.'
                ]
            },
            background: {
                zh: [
                    '1964 年 10 月 16 日，中国第一颗原子弹在罗布泊上空爆炸成功。从下定决心到这一天，用了六年。',
                    '试验场在戈壁深处：铁塔、观测站、掩体都要在风沙里建起来，一吨钢材、一袋水泥都要从几百公里外运进去。',
                    '参试人员的家信要经过审查。很多人直到多年以后，家里人才知道他们那几年在哪里。',
                    '他们把「认真」做到了极致：每一个关键数据都由两拨人独立计算，对不上就推倒重来。'
                ],
                en: [
                    'On 16 October 1964 China\'s first atomic bomb detonated successfully above Lop Nur. Six years had passed since the decision to go ahead.',
                    'The test site lay deep in the Gobi: the tower, the observation posts and the shelters all had to be built in blowing sand, and every ton of steel and every sack of cement was hauled in from hundreds of kilometres away.',
                    'Letters home from the participants were censored. For many, their families only learned years later where they had been.',
                    'They took "careful" to its limit: every critical figure was calculated independently by two teams, and if the results disagreed, the work started over.'
                ]
            },
            mission: {
                zh: '在三次投掷机会之内，让铁塔上的三面靶标全部落地。塔基一断，上面两层自然会跟着倒。',
                en: 'Within three throws, bring down all three targets on the tower. Break the base and the two levels above will follow.'
            },
            strategy: {
                zh: [
                    '第一发打塔基：角度 40°、满力，瞄准左侧那根承重柱的下三分之一处。',
                    '塔身会先向左倾，第二发抬到 35° 附近，补右侧那根承重柱，让整座塔从中间折断。',
                    '顶层那面靶标常常挂在半空，别为它单独用掉一次机会——先让中段塌下来的构件把它砸下去。'
                ],
                en: [
                    'First throw at the base: 40° at full power, aimed at the lower third of the left load-bearing column.',
                    'The tower will lean left; raise the second throw to about 35° and hit the right column so the whole structure snaps at mid-height.',
                    'The top target often hangs in mid-air — do not spend a throw on it. Let the collapsing middle section knock it down for you.'
                ]
            },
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
            title: { zh: '第五封密信 · 密信传承', en: 'Letter 5 · The Letter Passed On' },
            narration: {
                zh: [
                    '最后一封没有信封，就那样夹在档案里。',
                    '纸已经发脆，字还是原来的字。',
                    '最底下压着一份名单，上面都是些陌生的名字。',
                    '风还在吹。读到这里，你已经知道该做什么了。'
                ],
                en: [
                    'The last one has no envelope at all; it was simply filed among the papers.',
                    'The paper has grown brittle, but the words are the same words.',
                    'A list is pressed underneath, full of names you do not know.',
                    'The wind is still blowing. By now you know what has to be done.'
                ]
            },
            background: {
                zh: [
                    '1964 年之后，戈壁上的工作并没有停下来：更多人从各地抽调过来，住进地窝子，接着算、接着做。',
                    '他们的档案里没有几张照片：工作证上只有编号，通信地址只有一个信箱号码。',
                    '几十年后整理档案的人发现，有些信一直没有寄出去——收信人的名字，被时间盖了过去。',
                    '今天把这些纸翻出来，是想让人知道：那几年，有一群人把名字留在了纸上，把该做的事做成了。'
                ],
                en: [
                    'After 1964 the work in the Gobi did not stop: more people were transferred in from all over the country, moved into pit dwellings, and went on calculating and building.',
                    'Their files hold almost no photographs: an ID card with a number on it, and a post-office box for an address.',
                    'Decades later, the archivists found letters that had never been sent — the names of their recipients covered over by time.',
                    'These papers are brought out today for one reason: so that people know that in those years a group of people left their names on paper and finished what had to be done.'
                ]
            },
            mission: {
                zh: '在四次投掷机会之内，让钢板后面的四面靶标全部落地。正面的钢板打不穿，得从它上面绕过去。',
                en: 'Within four throws, bring down all four targets behind the steel plate. The plate cannot be punched through — you have to go over it.'
            },
            strategy: {
                zh: [
                    '第一发绕开钢板：角度 42° 上下、九成力多一点，越过钢板顶端去打后面的木架。',
                    '木梁一塌，正上方那面靶标会自己掉下来；右侧台面上的两面，用同样的角度补射即可。',
                    '如果首发撞在钢板上沿弹开，把角度再抬三度，让弹道从钢板顶端擦过去。'
                ],
                en: [
                    'Lift the first throw over the plate: about 42° at a little over ninety per cent power, clearing the top edge to reach the timber frame behind it.',
                    'When the beam comes down the target above it falls by itself; use the same angle for the two on the right-hand table.',
                    'If the first throw clips the top of the plate and ricochets, add three degrees so the arc grazes over the edge.'
                ]
            },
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

    // ===== 旁白红线（README E-8）=====
    /**
     * 旁白只允许隐隐约约的暗示：不得出现具体日期数值、地名与真实人物姓名，
     * 也不得剧透密信内容、任务目标与玩法提示。
     * 这里把「可机械检查」的那部分固化成规则，供 validate() 与单元测试共用；
     * 「是否剧透」属于人工复核项，见 README 第 9 章。
     */
    var NARRATION_PATTERNS = [
        { re: /[0-9０-９]/, why: '出现数字（E-8 禁止具体数值）' },
        { re: /(罗布泊|北京|戈壁|西北戈壁|马兰|玉门|合肥|中国科学技术大学|中科大)/, why: '出现具体地名 / 机构名（E-8）' },
        { re: /(郭沫若|钱学森|邓稼先|钱三强|吕骥|毛泽东)/, why: '出现真实人物姓名（E-8）' },
        { re: /(第[一二三四五六七八九十]关|关卡|靶标|玻璃柱|弹弓|发射|投掷|角度|力度)/, why: '出现任务或玩法提示（E-8）' },
        { re: /(原子弹|导弹|人造卫星|两弹一星|蘑菇云|试验场)/, why: '直接点破题材（E-8 只允许暗示）' }
    ];

    /** 返回旁白违反红线的说明列表（空数组表示合规） */
    function narrationViolations(lines) {
        var problems = [];
        (lines || []).forEach(function (line, i) {
            NARRATION_PATTERNS.forEach(function (rule) {
                if (rule.re.test(line)) problems.push('旁白第 ' + (i + 1) + ' 行' + rule.why + '：' + line);
            });
        });
        return problems;
    }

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

        // ===== 叙事契约（README v0.2 §3.4 / §3.5）=====
        if (!level.narration || !level.narration.zh || level.narration.zh.length < 3) {
            problems.push('缺少旁白引入（至少 3 行，E-6）');
        } else {
            problems = problems.concat(narrationViolations(level.narration.zh));
            problems = problems.concat(narrationViolations(level.narration.en || []));
        }
        if (!level.background || !level.background.zh || level.background.zh.length < 3) {
            problems.push('缺少历史背景（至少 3 段，E-11）');
        }
        if (!level.mission || !level.mission.zh) problems.push('缺少实体任务（E-11）');
        if (!level.strategy || !level.strategy.zh || level.strategy.zh.length < 2) {
            problems.push('缺少行动建议（至少 2 条，E-11 / T-2）');
        } else {
            // T-2：建议必须可执行 —— 至少给出角度、力度、瞄准点或连锁顺序之一
            var actionable = level.strategy.zh.some(function (line) {
                return /(角度|力度|满力|瞄|击|打|补|压|抬|滚|断|塌)/.test(line);
            });
            if (!actionable) problems.push('行动建议不可执行（T-2）');
        }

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
        narrationViolations: narrationViolations,
        NARRATION_PATTERNS: NARRATION_PATTERNS,
        helpers: { box: box, circle: circle, boxOn: boxOn, circleOn: circleOn }
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);
