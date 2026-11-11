# 《密信·1958》Godot 原型 —— 关卡数据
#
# 由 h5-demo/js/data/levels.js 迁移而来。逻辑分辨率固定 1280 × 720；
# 地面高度由 level.groundY 指定（缺省 DEFAULT_GROUND_Y）。
#
# 关卡由「构件」（矩形 box）与「目标物」（圆形 circle，材质 target）组成，
# 另可放置初始动态圆形（例如可滚动的玻璃球机关）。
#
# 坐标约定：矩形以中心点定位；圆形以圆心定位。
#
# 叙事字段（按 README v0.2 第 3 / 5 章）：
#   narration  旁白引入：拆封前播放，只作时代暗示，**不含**密信内容 / 任务 / 玩法提示 / 具体数值
#   background 密信第一块：历史背景
#   mission    密信第二块：实体任务（可验证的目标）
#   strategy   密信第三块：可执行的行动建议（角度 / 力度 / 瞄准点 / 连锁顺序）
#   story / epilogue 保留为演示历史素材，档案不再展示
#   reply      独立的任务完成回函（来自 selfcheck/demo_catalog.json）
#   scene      每项任务自己的玩法场景，目录顺序与稳定 id 分离
class_name C1958Levels
extends RefCounted

## 逻辑分辨率
const WORLD := {"w": 1280.0, "h": 720.0}

## 默认地面高度
const DEFAULT_GROUND_Y := 620.0

## 初始重叠检测允许的极小贴合量
const OVERLAP_SLACK := 0.6


# ============================================================ 构件构造器

static func box(x: float, y: float, w: float, h: float, material: String = "wood") -> Dictionary:
	return {"shape": "box", "x": x, "y": y, "w": w, "h": h, "material": material}


static func circle(x: float, y: float, r: float, material: String = "target") -> Dictionary:
	return {"shape": "circle", "x": x, "y": y, "r": r, "material": material}


## 以「底部对齐 base_y」的方式放置矩形
static func box_on(x: float, base_y: float, w: float, h: float, material: String = "wood") -> Dictionary:
	return box(x, base_y - h / 2.0, w, h, material)


## 以「底部对齐 base_y」的方式放置圆形
static func circle_on(x: float, base_y: float, r: float, material: String = "target") -> Dictionary:
	return circle(x, base_y - r, r, material)


# ============================================================ 关卡定义
# 现有弹弓演示定义；正式任务由 selfcheck/demo_catalog.json 决定数量、顺序与场景。
# H5 已冻结，不再作为数据源或校验基准。

static func _build_levels() -> Array[Dictionary]:
	var gy := DEFAULT_GROUND_Y
	return [
		{
			"id": 1,
			"theme": "gobi",
			"title": {"zh": "第一封密信 · 戈壁滩的呼唤", "en": "Letter 1 · Call of the Gobi"},
			"narration": {
				"zh": [
					"风从西北来，吹得帐篷布一直响。",
					"桌上多了一封信：纸很干，边角却像被人反复捏过。",
					"这封信本不该被看到——可信封上那枚火漆，是按你的名字封的。",
					"读完它，或者把它烧掉。你只有这两条路。",
				],
				"en": [
					"The wind comes from the north-west and never stops worrying the canvas.",
					"A letter has appeared on the desk: dry paper, but the corners look as if they were gripped again and again.",
					"This letter was never meant to be seen — yet the seal on it was pressed for your name.",
					"Read it, or burn it. There is no third way.",
				],
			},
			"background": {
				"zh": [
					"1958 年前后，国家的科学事业被推到最前面：为了研制原子弹、导弹与人造卫星，一批新的高校与研究机构接连筹建，中国科学技术大学也在这一年创办于北京。",
					"同一年，一批科研人员离开城市，向西而去。他们的名字从公开记录里淡出，通信地址只剩一个信箱号码，家信要经过检查才能寄出。",
					"戈壁滩上没有路、没有水、没有现成的房子。第一顶帐篷是在风里立起来的，第一张桌子是几只木箱拼的。",
					"那一代人没有留下多少文字。留下来的，是他们一件一件做完的事——从最基础的一根柱子、一块砖开始。",
				],
				"en": [
					"Around 1958 the country put science at the very front: to develop the atomic bomb, the missile and the satellite, new universities and institutes were founded one after another — the University of Science and Technology of China among them, founded in Beijing that same year.",
					"That year a group of researchers left the cities and went west. Their names faded from the public record; their address was reduced to a post-office box, and family letters had to pass inspection.",
					"There were no roads, no water and no ready-made houses out on the Gobi. The first tent was raised in the wind, and the first desk was a few crates pushed together.",
					"That generation left few words behind. What they left was the work itself, finished piece by piece — starting with a single post and a single brick.",
				],
			},
			"mission": {
				"zh": "在三次投掷机会之内，让立在脚手架顶上的那面靶标落地。靶标落尽，这一封密信就算有了回音。",
				"en": "Within three throws, bring down the target standing on top of the scaffold. Once it falls, this letter has its answer.",
			},
			"strategy": {
				"zh": [
					"把皮兜向后拉到九成力上下，出手角度压在 27° 附近。",
					"不要直接去打架子顶上的靶标：瞄右边那根细玻璃柱的中段，柱子一断，横梁会带着靶标一起翻下来。",
					"若第一发只打断了左边那根柱，第二发把角度抬高两度，补在剩下那根上。",
				],
				"en": [
					"Draw the pouch back to about ninety per cent power and keep the release angle near 27°.",
					"Do not aim at the target on top: aim at the middle of the thin glass column on the right. Break it and the beam will tip the target over with it.",
					"If the first throw only snaps the left column, raise the angle by two degrees and put the next throw into the one still standing.",
				],
			},
			"story": {
				"zh": [
					"1958年，为研制「两弹一星」，中国科学技术大学在北京创建。",
					"同一年，一批科学家告别家人，隐姓埋名，奔赴西北戈壁。",
					"你收到一封没有署名的密信，信封里只有一张手绘的地图和一句话：",
					"「到戈壁来，把该做的事做完。」",
				],
				"en": [
					"In 1958, to support the \"Two Bombs, One Satellite\" program, the University of Science and Technology of China was founded in Beijing.",
					"That same year, a group of scientists left their families behind and headed for the Gobi Desert, their names erased from record.",
					"You receive an unsigned secret letter. Inside there is only a hand-drawn map and one line:",
					"\"Come to the Gobi. Finish what must be finished.\"",
				],
			},
			"epilogue": {
				"zh": ["第一顶帐篷在风沙里支了起来。这里没有路，也没有名字——但有人在，事就能成。"],
				"en": ["The first tent rose in the blowing sand. No roads, no names — but as long as people are here, it can be done."],
			},
			"shots": 3,
			"starScores": [500, 800, 1000],
			"bodies": [
				box_on(760.0, gy, 28.0, 120.0, "glass"),
				box_on(860.0, gy, 28.0, 120.0, "glass"),
				box_on(810.0, gy - 120.0, 170.0, 26.0, "wood"),
				circle_on(810.0, gy - 146.0, 24.0, "target"),
			],
		},
		{
			"id": 2,
			"theme": "campus",
			"title": {"zh": "第二封密信 · 校园初建", "en": "Letter 2 · The Campus Rises"},
			"narration": {
				"zh": [
					"这一封的纸比上一封新，折痕也齐整。",
					"有人在纸上画了几道竖线，又在其中一道旁边点了点。",
					"风还是一样的风，只是这回，纸上带着砖灰的味道。",
					"盖房子的人都知道：再结实的墙，也有站不住的那一刻。",
				],
				"en": [
					"The paper in this one is newer than the last, and the folds are tidy.",
					"Someone drew a few vertical strokes on it, then tapped beside one of them.",
					"The wind is the same wind; only now the paper smells of brick dust.",
					"Anyone who has raised a wall knows: even the steadiest wall has a moment when it cannot stand.",
				],
			},
			"background": {
				"zh": [
					"1958 年建校之初，校园还是一片工地：教室、宿舍与实验室同时开工，师生一边建校、一边攻关。",
					"没有现成的教学设备，仪器要自己动手做；砖、木料和水泥按计划分配，谁也不敢浪费一根木头。",
					"白天搬砖扛木，夜里在灯下推演公式。有人把图纸铺在床板上，算到天亮。",
					"后来人们说，那几年盖起来的楼不算漂亮，可每一块砖都知道自己是干什么用的。",
				],
				"en": [
					"When the university was founded in 1958, the campus was still a building site: classrooms, dormitories and laboratories went up at the same time, and teachers and students built while they researched.",
					"There was no ready-made equipment — instruments had to be made by hand. Bricks, timber and cement were allocated by plan, and nobody dared waste a single plank.",
					"By day they carried bricks and timber; by night they worked formulas under the lamp. Some spread their drawings on a bed board and calculated until dawn.",
					"Years later people said those buildings were not beautiful, but every brick knew what it was for.",
				],
			},
			"mission": {
				"zh": "在三次投掷机会之内，让两处靶标全部落地：一处坐在木梁上，一处立在右侧地面上。",
				"en": "Within three throws, bring down both targets: the one resting on the wooden beam and the one standing on the ground to the right.",
			},
			"strategy": {
				"zh": [
					"第一发打两根木柱之间的上沿：角度 35° 上下、接近满力，让整根横梁塌下去，把梁上那面靶标一起压落。",
					"第二发立刻压低角度：15° 左右、满力，贴着地面推过去，收拾右边地面上那面靶标。",
					"若第一发只打断了一根木柱，先把地面那面清掉，剩下的机会回头补另一根柱子。",
				],
				"en": [
					"First throw at the upper edge between the two timber posts: about 35°, nearly full power, so the whole beam comes down and carries the target on it with it.",
					"Second throw drops low at once: around 15° at full power, skimming the ground to clear the target standing on the right.",
					"If the first throw only breaks one post, clear the ground target first and use what is left on the other post.",
				],
			},
			"story": {
				"zh": [
					"建校之初，校舍简陋，师生一边建校一边攻关。",
					"白天搬砖扛木，夜里在灯下推演公式。",
					"一封新的密信夹在图纸里，上面写着：「结构越稳，越要从承重处下手。」",
				],
				"en": [
					"In the early days the campus was rough; students and teachers built while they researched.",
					"By day they carried bricks and timber, by night they worked formulas under the lamp.",
					"A new letter is tucked among the blueprints: \"The steadier the structure, the more you must strike at what bears the load.\"",
				],
			},
			"epilogue": {
				"zh": ["教室的灯一直亮到后半夜。有人说，那时候的灯光，比星星还密。"],
				"en": ["The classroom lights burned long past midnight. Some say those lights were denser than the stars."],
			},
			"shots": 3,
			"starScores": [1000, 1400, 1600],
			"bodies": [
				box_on(820.0, gy, 40.0, 130.0, "wood"),
				box_on(880.0, gy, 40.0, 130.0, "wood"),
				box_on(850.0, gy - 130.0, 150.0, 30.0, "wood"),
				circle_on(850.0, gy - 160.0, 22.0, "target"),
				box_on(950.0, gy, 46.0, 46.0, "glass"),
				circle_on(1030.0, gy, 24.0, "target"),
			],
		},
		{
			"id": 3,
			"theme": "lab",
			"title": {"zh": "第三封密信 · 实验室风云", "en": "Letter 3 · Storm in the Lab"},
			"narration": {
				"zh": [
					"这一封是从门缝里塞进来的，纸角沾着机油。",
					"屋里的人都在低头算数，谁也不看谁。",
					"有人在你背后轻声说：算得再准，也只够打一次。",
					"剩下的几次，得自己想明白。",
				],
				"en": [
					"This one was pushed through the gap under the door; there is machine oil on the corner.",
					"Everyone in the room is bent over their figures and no one looks up.",
					"Someone behind you says, quietly: being accurate buys you one throw, no more.",
					"The rest you will have to work out yourself.",
				],
			},
			"background": {
				"zh": [
					"1958 年前后，实验室的条件与今天完全不同：没有电子计算机，手摇计算机和算盘就是主力。一组数据要让几个人分别算，算到结果一致才敢用。",
					"图纸改过一版又一版，草稿纸堆到桌角外面；用过的纸翻过来再写一遍，是那时的常态。",
					"当时的说法是「边干边学」：原理现学，设备现造，出错就重来，代价是无数个通宵。",
					"后来整理档案的人说，那几年存下来的草稿纸，装了几十只麻袋。",
				],
				"en": [
					"Around 1958 a laboratory looked nothing like it does today: there were no computers — hand-cranked calculators and the abacus did the work. One set of figures was calculated by several people separately, and only trusted when the answers matched.",
					"Drawings were revised version after version, and scratch paper piled past the corner of the desk; writing on the back of used paper was simply normal.",
					"The phrase of the day was \"learn while doing\": principles studied on the spot, equipment built on the spot, mistakes started over — at the cost of countless nights.",
					"The people who later sorted the archive said the scratch paper kept from those years filled dozens of sacks.",
				],
			},
			"mission": {
				"zh": "在四次投掷机会之内，让实验台上的两面靶标全部落地：一面在台面上，一面在右侧的小台面上。",
				"en": "Within four throws, bring down both targets on the bench: one lying on the bench top, one on the small table to the right.",
			},
			"strategy": {
				"zh": [
					"第一发打实验台左端那半截台面：角度 27° 上下、满力，台面一断，台上的玻璃球会顺着斜面滚向右边。",
					"台面上的靶标不必直接命中，让它随着石台面一起落下来即可；滚出去的玻璃球会顺路撞掉右台那面。",
					"如果玻璃球停在半路，剩下的机会把角度压到 25° 附近，直接敲右侧台面的下沿。",
				],
				"en": [
					"First throw at the left half of the bench top: about 27° at full power — once the top breaks, the glass sphere on it rolls down the slope to the right.",
					"You do not need to hit the target on the bench directly; let it fall with the stone top, and the rolling sphere will take out the one on the right table on its way.",
					"If the sphere stops halfway, bring the angle down to about 25° and strike the lower edge of the right-hand table instead.",
				],
			},
			"story": {
				"zh": [
					"图纸、算盘、手摇计算机，桌面被草稿纸淹没。",
					"在没有超级计算机的年代，每一个数据都要反复验算。",
					"密信上说：「你已经很准了。但真正的难题，从来不是一锤子买卖。」",
				],
				"en": [
					"Blueprints, abacuses, hand-cranked calculators — the desks drowned in scratch paper.",
					"Before supercomputers, every number had to be checked again and again.",
					"The letter says: \"You are accurate now. But the real problem is never solved by a single blow.\"",
				],
			},
			"epilogue": {
				"zh": ["方案终于通过了。有人把草稿纸一张张叠好，说：留着，将来还有用。"],
				"en": ["The design finally passed review. Someone stacked the scratch paper carefully: \"Keep it. It will be useful one day.\""],
			},
			"shots": 4,
			"starScores": [1250, 1500, 1800],
			"bodies": [
				box_on(700.0, gy, 34.0, 136.0, "wood"),
				box_on(900.0, gy, 34.0, 136.0, "wood"),
				box_on(800.0, gy - 136.0, 260.0, 28.0, "stone"),
				circle_on(830.0, gy - 164.0, 28.0, "glass"),
				circle_on(890.0, gy - 164.0, 22.0, "target"),
				box_on(1080.0, gy, 120.0, 30.0, "wood"),
				circle_on(1080.0, gy - 30.0, 24.0, "target"),
				box_on(1180.0, gy, 40.0, 120.0, "glass"),
			],
		},
		{
			"id": 4,
			"theme": "nuclear",
			"title": {"zh": "第四封密信 · 蘑菇云升起", "en": "Letter 4 · The Mushroom Cloud"},
			"narration": {
				"zh": [
					"信封上没有字，只在封口处按了一枚很深的指印。",
					"纸很薄，能透出背面写过的字——那些字被水浸过，看不清了。",
					"门外有车在等，发动机一直没有熄火。",
					"有些事一旦开始算，就没有停下来的道理。",
				],
				"en": [
					"There is no writing on this envelope, only a deep thumbprint pressed into the seal.",
					"The paper is thin enough to show words written on the other side — soaked through by water, no longer legible.",
					"A car is waiting outside. Its engine has never been switched off.",
					"Some things, once you start calculating them, have no reason to stop.",
				],
			},
			"background": {
				"zh": [
					"1964 年 10 月 16 日，中国第一颗原子弹在罗布泊上空爆炸成功。从下定决心到这一天，用了六年。",
					"试验场在戈壁深处：铁塔、观测站、掩体都要在风沙里建起来，一吨钢材、一袋水泥都要从几百公里外运进去。",
					"参试人员的家信要经过审查。很多人直到多年以后，家里人才知道他们那几年在哪里。",
					"他们把「认真」做到了极致：每一个关键数据都由两拨人独立计算，对不上就推倒重来。",
				],
				"en": [
					"On 16 October 1964 China's first atomic bomb detonated successfully above Lop Nur. Six years had passed since the decision to go ahead.",
					"The test site lay deep in the Gobi: the tower, the observation posts and the shelters all had to be built in blowing sand, and every ton of steel and every sack of cement was hauled in from hundreds of kilometres away.",
					"Letters home from the participants were censored. For many, their families only learned years later where they had been.",
					"They took \"careful\" to its limit: every critical figure was calculated independently by two teams, and if the results disagreed, the work started over.",
				],
			},
			"mission": {
				"zh": "在三次投掷机会之内，让铁塔上的三面靶标全部落地。塔基一断，上面两层自然会跟着倒。",
				"en": "Within three throws, bring down all three targets on the tower. Break the base and the two levels above will follow.",
			},
			"strategy": {
				"zh": [
					"第一发打塔基：角度 40°、满力，瞄准左侧那根承重柱的下三分之一处。",
					"塔身会先向左倾，第二发抬到 35° 附近，补右侧那根承重柱，让整座塔从中间折断。",
					"顶层那面靶标常常挂在半空，别为它单独用掉一次机会——先让中段塌下来的构件把它砸下去。",
				],
				"en": [
					"First throw at the base: 40° at full power, aimed at the lower third of the left load-bearing column.",
					"The tower will lean left; raise the second throw to about 35° and hit the right column so the whole structure snaps at mid-height.",
					"The top target often hangs in mid-air — do not spend a throw on it. Let the collapsing middle section knock it down for you.",
				],
			},
			"story": {
				"zh": [
					"1964年10月16日，罗布泊上空升起巨大的蘑菇云。",
					"举世震惊的背后，是无数个不眠之夜，是算到纸都磨破的公式。",
					"密信只有四个字：「就在今天。」",
				],
				"en": [
					"On 16 October 1964, a vast mushroom cloud rose over Lop Nur.",
					"Behind the world's astonishment were countless sleepless nights and formulas worn through the paper.",
					"The letter holds only four words: \"It happens today.\"",
				],
			},
			"epilogue": {
				"zh": ["巨响过后，戈壁安静得能听见彼此的心跳。有人哭了，有人只是站着，很久没有说话。"],
				"en": ["After the roar, the desert was quiet enough to hear each other's heartbeat. Some wept; some simply stood, silent for a long time."],
			},
			"shots": 3,
			"starScores": [1500, 1900, 2150],
			"bodies": [
				box_on(840.0, gy, 44.0, 120.0, "stone"),
				box_on(960.0, gy, 44.0, 120.0, "stone"),
				box_on(900.0, gy - 120.0, 220.0, 28.0, "wood"),
				circle_on(900.0, gy - 148.0, 24.0, "target"),
				box_on(860.0, gy - 148.0, 30.0, 100.0, "glass"),
				box_on(940.0, gy - 148.0, 30.0, 100.0, "glass"),
				box_on(900.0, gy - 248.0, 180.0, 28.0, "stone"),
				circle_on(900.0, gy - 276.0, 24.0, "target"),
				box_on(900.0, gy - 324.0, 44.0, 44.0, "wood"),
				circle_on(900.0, gy - 368.0, 22.0, "target"),
			],
		},
		{
			"id": 5,
			"theme": "sunrise",
			"title": {"zh": "第五封密信 · 密信传承", "en": "Letter 5 · The Letter Passed On"},
			"narration": {
				"zh": [
					"最后一封没有信封，就那样夹在档案里。",
					"纸已经发脆，字还是原来的字。",
					"最底下压着一份名单，上面都是些陌生的名字。",
					"风还在吹。读到这里，你已经知道该做什么了。",
				],
				"en": [
					"The last one has no envelope at all; it was simply filed among the papers.",
					"The paper has grown brittle, but the words are the same words.",
					"A list is pressed underneath, full of names you do not know.",
					"The wind is still blowing. By now you know what has to be done.",
				],
			},
			"background": {
				"zh": [
					"1964 年之后，戈壁上的工作并没有停下来：更多人从各地抽调过来，住进地窝子，接着算、接着做。",
					"他们的档案里没有几张照片：工作证上只有编号，通信地址只有一个信箱号码。",
					"几十年后整理档案的人发现，有些信一直没有寄出去——收信人的名字，被时间盖了过去。",
					"今天把这些纸翻出来，是想让人知道：那几年，有一群人把名字留在了纸上，把该做的事做成了。",
				],
				"en": [
					"After 1964 the work in the Gobi did not stop: more people were transferred in from all over the country, moved into pit dwellings, and went on calculating and building.",
					"Their files hold almost no photographs: an ID card with a number on it, and a post-office box for an address.",
					"Decades later, the archivists found letters that had never been sent — the names of their recipients covered over by time.",
					"These papers are brought out today for one reason: so that people know that in those years a group of people left their names on paper and finished what had to be done.",
				],
			},
			"mission": {
				"zh": "在四次投掷机会之内，让钢板后面的四面靶标全部落地。正面的钢板打不穿，得从它上面绕过去。",
				"en": "Within four throws, bring down all four targets behind the steel plate. The plate cannot be punched through — you have to go over it.",
			},
			"strategy": {
				"zh": [
					"第一发绕开钢板：角度 42° 上下、九成力多一点，越过钢板顶端去打后面的木架。",
					"木梁一塌，正上方那面靶标会自己掉下来；右侧台面上的两面，用同样的角度补射即可。",
					"如果首发撞在钢板上沿弹开，把角度再抬三度，让弹道从钢板顶端擦过去。",
				],
				"en": [
					"Lift the first throw over the plate: about 42° at a little over ninety per cent power, clearing the top edge to reach the timber frame behind it.",
					"When the beam comes down the target above it falls by itself; use the same angle for the two on the right-hand table.",
					"If the first throw clips the top of the plate and ricochets, add three degrees so the arc grazes over the edge.",
				],
			},
			"story": {
				"zh": [
					"很多年后，档案室的铁柜被打开，那封密信再次出现。",
					"纸已经发黄，字迹却依然清晰：「国家需要你。」",
					"收信人一栏，写着你的名字。",
				],
				"en": [
					"Years later, a steel cabinet in the archive was opened, and the letter surfaced again.",
					"The paper had yellowed, but the words were still clear: \"The country needs you.\"",
					"In the space for the recipient, it bears your name.",
				],
			},
			"epilogue": {
				"zh": [
					"你把信折好，放回信封。",
					"戈壁的风依旧很大，但那些名字，已经刻进了这片土地里。",
					"—— 致敬所有隐姓埋名的先辈。",
				],
				"en": [
					"You fold the letter and put it back in the envelope.",
					"The Gobi wind still blows hard, but those names are carved into this land.",
					"— In honour of every pioneer whose name was never told.",
				],
			},
			"shots": 4,
			"starScores": [2000, 2400, 2700],
			"bodies": [
				box_on(640.0, gy, 34.0, 220.0, "steel"),
				box_on(820.0, gy, 40.0, 130.0, "wood"),
				box_on(1000.0, gy, 40.0, 130.0, "wood"),
				box_on(910.0, gy - 130.0, 240.0, 30.0, "wood"),
				box_on(910.0, gy - 160.0, 24.0, 60.0, "steel"),
				circle_on(850.0, gy - 160.0, 22.0, "target"),
				circle_on(970.0, gy - 160.0, 22.0, "target"),
				circle_on(1060.0, gy, 24.0, "target"),
				box_on(1140.0, gy, 100.0, 30.0, "stone"),
				circle_on(1140.0, gy - 30.0, 24.0, "target"),
			],
		},
	]


## 目录只构建一次；空目录也合法，不重建成旧的五关。
const CATALOG_PATH := "res://selfcheck/demo_catalog.json"
const DEMO_SCENE := "res://scenes/game/level.tscn"
static var _levels: Array[Dictionary] = []
static var _loaded := false


static func compose(definitions: Array[Dictionary], catalog: Array) -> Array[Dictionary]:
	var samples := {}
	for definition in definitions:
		samples[int(definition.id)] = definition
	var missions: Array[Dictionary] = []
	for entry in catalog:
		if not entry is Dictionary:
			push_error("任务目录条目必须为对象")
			continue
		var mission: Dictionary = samples.get(int(entry.get("id", 0)), {}).duplicate(true)
		mission.merge(entry, true)
		# JSON 数字读入为浮点数；统一整数 ID，避免存档键变成 "1.0"。
		mission["id"] = int(entry.get("id", 0))
		missions.append(mission)
	return missions


static func list() -> Array[Dictionary]:
	if not _loaded:
		_loaded = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
		if parsed is Array:
			_levels = compose(_build_levels(), parsed)
		else:
			push_error("任务目录必须为数组：%s" % CATALOG_PATH)
	return _levels


static func count() -> int:
	return list().size()


static func ids() -> Array[int]:
	var result: Array[int] = []
	for mission in list():
		result.append(int(mission.id))
	return result


## 按稳定标识取任务；缺失时返回空对象，不能偷偷映射到别的任务。
static func get_level(id: int) -> Dictionary:
	for mission in list():
		if int(mission.id) == id:
			return mission
	return {}


static func ground_y_of(level: Dictionary) -> float:
	return float(level.get("groundY", DEFAULT_GROUND_Y))


# ============================================================ 旁白红线（README E-8）
## 旁白只允许隐隐约约的暗示：不得出现具体日期数值、地名与真实人物姓名，
## 也不得剧透密信内容、任务目标与玩法提示。
## 这里把「可机械检查」的那部分固化成规则，供 validate() 与单元测试共用；
## 「是否剧透」属于人工复核项，见 README 第 9 章。
##
## 注意：Godot 的 RegEx 需要实例化，所以规则表用惰性构建；
## [0-9０-９] 这类显式码位范围在 Godot 上同样有效。
static var _narration_patterns: Array[Dictionary] = []


static func narration_patterns() -> Array[Dictionary]:
	if _narration_patterns.is_empty():
		_narration_patterns = [
			{"re": RegEx.create_from_string("[0-9０-９]"), "why": "出现数字（E-8 禁止具体数值）"},
			{"re": RegEx.create_from_string("(罗布泊|北京|戈壁|西北戈壁|马兰|玉门|合肥|中国科学技术大学|中科大)"), "why": "出现具体地名 / 机构名（E-8）"},
			{"re": RegEx.create_from_string("(郭沫若|钱学森|邓稼先|钱三强|吕骥|毛泽东)"), "why": "出现真实人物姓名（E-8）"},
			{"re": RegEx.create_from_string("(第[一二三四五六七八九十]关|关卡|靶标|玻璃柱|弹弓|发射|投掷|角度|力度)"), "why": "出现任务或玩法提示（E-8）"},
			{"re": RegEx.create_from_string("(原子弹|导弹|人造卫星|两弹一星|蘑菇云|试验场)"), "why": "直接点破题材（E-8 只允许暗示）"},
		]
	return _narration_patterns


## 返回旁白违反红线的说明列表（空数组表示合规）。
static func narration_violations(lines: Array) -> Array[String]:
	var problems: Array[String] = []
	var patterns := narration_patterns()
	for i in lines.size():
		var line := str(lines[i])
		for rule in patterns:
			var re: RegEx = rule["re"]
			if re.search(line) != null:
				problems.append("旁白第 %d 行%s：%s" % [i + 1, rule["why"], line])
	return problems


# ============================================================ 校验

## 结构性校验：返回问题列表（空数组表示合法）。
## 对应 H5 的 `Levels.validate`，用于离线自检与单元测试。
static func validate(level: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ground_y := ground_y_of(level)

	if not _has_text(level, "title", "zh"):
		problems.append("缺少标题")
	if int(level.get("id", 0)) <= 0:
		problems.append("任务必须有正整数稳定标识")
	var scene := str(level.get("scene", ""))
	if scene.is_empty() or not ResourceLoader.exists(scene):
		problems.append("缺少可用的任务场景")
	var reply: Dictionary = level.get("reply", {})
	for field in ["received", "completed", "note"]:
		if str(reply.get(field, "")).strip_edges().is_empty():
			problems.append("缺少回函段落：%s" % field)

	# ===== 叙事契约（README v0.2 §3.4 / §3.5）=====
	var narration_zh := _zh_lines(level, "narration")
	if not narration_zh.is_empty():
		problems.append_array(narration_violations(narration_zh))
		problems.append_array(narration_violations(_lines(level, "narration", "en")))

	if _zh_lines(level, "background").size() < 3:
		problems.append("缺少历史背景（至少 3 段，E-11）")
	if not _has_text(level, "mission", "zh"):
		problems.append("缺少实体任务（E-11）")

	var strategy: Array = _nested(level, "strategy", "zh")
	if strategy.size() < 2:
		problems.append("缺少行动建议（至少 2 条，E-11 / T-2）")
	elif scene == DEMO_SCENE:
		# T-2：建议必须可执行 —— 至少给出角度、力度、瞄准点或连锁顺序之一
		var actionable := false
		var re := RegEx.create_from_string("(角度|力度|满力|瞄|击|打|补|压|抬|滚|断|塌)")
		for line in strategy:
			if re.search(str(line)) != null:
				actionable = true
				break
		if not actionable:
			problems.append("行动建议不可执行（T-2）")

	# 只对当前弹弓演示校验构件；其他玩法不必携带发射次数、材质或星级。
	if scene != DEMO_SCENE:
		return problems

	if int(level.get("shots", 0)) < 1:
		problems.append("发射次数必须 >= 1")
	var star_scores: Array = level.get("starScores", [])
	if star_scores.size() != 3:
		problems.append("starScores 必须为 3 个阈值")

	var bodies: Array = level.get("bodies", [])
	if bodies.is_empty():
		problems.append("关卡没有任何构件")

	var targets := 0
	for i in bodies.size():
		var body: Dictionary = bodies[i]
		var material := str(body.get("material", ""))
		if material == "target":
			targets += 1
		if not C1958Materials.has_material(material):
			problems.append("未知材质: %s" % material)

		var bounds := bounds_of(body)
		if bounds.is_empty():
			problems.append("构件形状非法: %s" % JSON.stringify(body))
			continue
		if bounds["minX"] < 0.0 or bounds["maxX"] > float(WORLD["w"]):
			problems.append("构件超出世界边界: %s@%s" % [material, body.get("x")])
		if bounds["maxY"] > ground_y + 0.5:
			problems.append("构件陷入地面: %s@%s,%s" % [material, body.get("x"), body.get("y")])

	if targets == 0:
		problems.append("关卡至少需要一个目标物")

	# 初始重叠检测（重叠会导致开局抖动甚至爆炸）
	for m in bodies.size():
		for n in range(m + 1, bodies.size()):
			var a: Dictionary = bodies[m]
			var b: Dictionary = bodies[n]
			if overlaps(a, b):
				problems.append("初始重叠: #%d(%s) 与 #%d(%s)" % [m, a.get("material"), n, b.get("material")])
	return problems


## 判定两个构件定义是否重叠（允许 0.6 的极小贴合）。
static func overlaps(a: Dictionary, b: Dictionary) -> bool:
	var ba := bounds_of(a)
	var bb := bounds_of(b)
	if ba.is_empty() or bb.is_empty():
		return false
	return (
		ba["minX"] < bb["maxX"] - OVERLAP_SLACK
		and ba["maxX"] > bb["minX"] + OVERLAP_SLACK
		and ba["minY"] < bb["maxY"] - OVERLAP_SLACK
		and ba["maxY"] > bb["minY"] + OVERLAP_SLACK
	)


## 计算构件的包围盒；形状或尺寸非法时返回空字典。
static func bounds_of(body: Dictionary) -> Dictionary:
	var x := float(body.get("x", 0.0))
	var y := float(body.get("y", 0.0))
	if str(body.get("shape", "box")) == "circle":
		var r := float(body.get("r", 0.0))
		if r <= 0.0:
			return {}
		return {"minX": x - r, "maxX": x + r, "minY": y - r, "maxY": y + r}
	var w := float(body.get("w", 0.0))
	var h := float(body.get("h", 0.0))
	if w <= 0.0 or h <= 0.0:
		return {}
	return {"minX": x - w / 2.0, "maxX": x + w / 2.0, "minY": y - h / 2.0, "maxY": y + h / 2.0}


# ------------------------------------------------------------ 内部取值助手

static func _nested(source: Dictionary, key: String, sub_key: String) -> Variant:
	var node: Variant = source.get(key, null)
	if node is Dictionary:
		return (node as Dictionary).get(sub_key, null)
	return null


static func _zh_lines(level: Dictionary, key: String) -> Array:
	return _lines(level, key, "zh")


## 取 level[key][lang] 的文本行；字符串视为单行，缺失返回空数组。
static func _lines(level: Dictionary, key: String, lang: String) -> Array:
	var value: Variant = _nested(level, key, lang)
	if value is Array:
		return value
	if value is String:
		return [value]
	return []


static func _has_text(level: Dictionary, key: String, sub_key: String) -> bool:
	var value: Variant = _nested(level, key, sub_key)
	if value is String:
		return not (value as String).is_empty()
	if value is Array:
		return not (value as Array).is_empty()
	return false
