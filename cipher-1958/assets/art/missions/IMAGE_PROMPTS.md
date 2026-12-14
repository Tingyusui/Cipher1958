# Rongjin 十二关美术生成提示词

场景底图、透明图集及单张素材使用内置 ImageGen 生成。入库文件按 Godot 的分层布局裁切、对位和导入。图集提示词按行从左到右给出部件。

## 校史六关场景底图

每张底图的提示词按场景名拼入以下开头，随后接通用风格和对应的场景描述。

```text
Use case: historical-scene. Asset: <slug> standalone raster background for a history puzzle game.
Art direction for Cipher1958, an original 2D Chinese university history game: hand-painted gouache with fine graphite, a softly worn archival paper surface, period-observed Chinese architecture, natural restrained light, believable physical materials, muted umber and ink tones. Production-ready clean plate, no text, no figures, no UI, no graphic frame, absolutely no collage. Wide 16:9 side-on orthographic stage composition, camera level, very shallow perspective, canvas edge to edge. Bold visual hierarchy, clear open middle, lower contrast in the central gameplay plane.
```

### first-class

March 1978 university classroom in Hefei on a quiet fresh spring morning. Frontal uninterrupted warm ivory limewash wall, dark green-brown wood wainscot from 63 to 86 percent down, worn warm wooden plank floor only in the bottom 14 percent. Cool dawn from the left. Keep the main wall broad and empty, with texture, baseboard, subtle plaster, soft late-winter light. Only along bottom edge include quiet partial foreground school benches pushed into the left and right corners. The scene will composite a high sash window at far left, wide blackboard in the middle, clock upper right, door far right, and teacher desk below, so omit all of these objects.

### first-light

1989 Hefei synchrotron optics hall. Frontal pale sage-grey limewashed industrial wall, dark olive skirting and a worn slate floor starting 86 percent down. Cable trays and conduits in the top 16 percent, very subtle wall segmentation, fixed transport tubes confined to the bottom strip; subdued warm overhead fluorescent light. Most of the wall is uninterrupted so separately drawn optical platforms, mirrors, shutters and instruments can occupy it. No foreground equipment.

### micius

2016 astronomical observatory dome interior in a rocky Chinese mountain region at night. Orthographic cross-section looking onto a brushed gunmetal interior curved dome, ribs only along the outer roof silhouette and margins, the central dome interior broad and subtle in deep slate blue-grey. Continuous architectural dome enclosure fills the frame; do not draw any sky, distinct opening, stars, telescope, satellite, window or machine. Warm low light coming from the bottom edges, with low dark sienna wall and warm charcoal nonslip floor restricted to the lower 14 percent. Faint hardware texture. Preserve a dark sky-like top middle for a moving observation slit to be layered later.

### empty-classroom

An empty Chinese university classroom at dawn in 2020 with soft blue window light from left and a hint of amber at far edge, calm uninterrupted wall and a dark green chalkboard between 30 and 68 percent horizontal and 14 to 52 percent vertical, a large blue-grey window at left between 5 and 25 percent horizontal, pale warm plaster, subtle wooden panels, old terrazzo beginning 84 percent down. A few empty and out-of-focus wood student desks entirely at the lower corners. Keep the middle-lower stage open. No lectern, computers, wall outlets, cables or electronics.

### cooling

2025 Chinese quantum computing laboratory, frontal side-on lab architecture at night: empty cream-grey lab wall, desaturated blue lower wall panels, warm utility lighting, off-white conduit route and thin cable tray near top only, shallow floor confined to the last 16 percent, a wall ventilation grille near far left. Restrained color and an uncluttered evenly lit center. A huge gold dilution refrigerator, tall racks, gas bottles, a poster and a control console will be composited over this, so omit them and omit all other machines and furniture.

### reply-2026

A perfectly frontal orthographic wall surface suitable for horizontal repetition as one artwork tile, original 2D side-scrolling university history museum in Hefei at closing time in 2026. Warm dark olive textured plaster across upper 75 percent, modest continuous dark walnut wall rail at mid-to-low wall, darker vertical-panel walnut wainscot from 72 to 86 percent, continuous wooden floor with small realistic grain in lower 14 percent. Plain ceiling cornice and softly lit recessed top edge. Edges identical in luminosity, all horizontal lines perfectly straight, gently even warm light and dark enough that brass cabinets and cream plaques will read. No columns, doors, lights, showcases, furniture, letters, emblems, labels, banners, or props. Output a slightly portrait 680:720 square-like wall tile, unlike a panoramic view.

## 早期六关场景底图

每张底图的提示词按场景名拼入以下开头，随后接通用风格和对应的场景描述。

```text
Use case: historical-scene. Asset: <slug> standalone game background.
Original Chinese university history 2D game, realistically observed hand-painted gouache and fine graphite, fine lightly worn natural materials, warm subdued palette and strong depth via lighting, no text, no UI, no people. Wide 16:9 side-on orthographic landscape, level camera, near stage straight and flat, lower contrast in the central gameplay plane. Decorative background only, keep active hardware, actors and targets out.
```

### red-brick-cart

1958 university construction brickworks on a bright dusty autumn afternoon. A modest Beijing courtyard with worn ochre grey brickwork, distant roofs and a low chimney near the left quarter, sky about top third, empty dusty work yard at lower half. No brick pile, cart, kiln in the foreground, bridge, trench, people, throwing device. Ground and its geometry will be overpainted across the lowest 24 percent.

### machine-room

1960 107 computer laboratory at China University of Science and Technology, a side elevation on quiet old buff plaster walls in a high-ceiling room with a glimpse of overhead conduit and a low sage-painted dado, worn lacquered wood floor starting 84% down. Suggest era with long surface-mounted conduits and sparse dark bakelite fittings at edges. Keep entire central wall open for six greenish-gray computer cabinets to be layered over. No fans, ceiling air conditioning, windows, desks, monitors, active electronics or machines.

### find-tube

1960 electronics repair bench and spares room in China, pale warm grey plaster with darker paint at bottom, subtle array of defocused compact boxes and period spare inventory behind glass only in the two remote corners, east window light, quiet dusty green and umber handheld-machine oil tones, floor at last sixth. Leave stage open for front bench, shelves and test fixtures. No center equipment, no modern devices.

### roof-radio

1958 university rooftop in low old Beijing skyline with warm brick parapets in distance and old tiled grey roofs, wide hazy muted sky, crisp cloud light, warm umber tar and mortar rooftop deck in the bottom 15 percent. Keep the panorama visually flat and spacious: no foreground boxes, transmitter, generator, mast, cables or antennas. Horizon at 58% down.

### print-shop

1958 university letterpress workshop in China. An old warm plaster and dusty cream painted wood workspace with green lower wall, steel warehouse windows at upper left, gentle afternoon dust light. Floor of dark worn boards starting 85% down. At most faint shelving only at the far sides. Blank central stage for trestle, typesetting rack and press, no machines, text or posters.

### core-crate

1970 troop transport apron for the Chinese university relocation to Hefei, wide eye-level side perspective, dusty pale blue and golden taupe skies, background terminal or hangar roof silhouettes below horizon at 60% down, landing area quiet and broad, flat aged concrete in the lowest 18 percent. Foreground space reserved for cargo aircraft silhouette and wooden crate, so show no aircraft, no crates, no crane, no signage or modern ground vehicles.

## 校史主线透明图集

每张图集使用以下通用描述，随后接对应的对象清单。

```text
Use case: illustration-story. Asset: production sprite atlas for the original Cipher1958 Chinese university history game, historical objects hand-painted in textured gouache, clean silhouettes, light from upper left, subtle warm archival pigments. Transparent surrounding canvas and transparent holes throughout. Orthographic side or front elevation exactly as named. Render each separate isolated prop centered within its own cell of a perfectly regular THREE COLUMN by THREE ROW grid across a square canvas. Cell boundaries at exactly 1/3 and 2/3; all objects are fully inside their cell with generous transparent gutter. Do not render actual grid lines, shadows on the ground, numbers, text, logos, cards, tiles, or cell backgrounds. Size each object to fill its cell without crossing the gutter. Lettering and moving widgets will be overlaid by code.
```

### classroom-fixtures

1978 Chinese school. Row 1 left to right: aged honey wood 6-pane high window tall fixed perimeter wood frame and sill with empty alpha openings; one wide shallow 3-pane sash of same window style with muted translucent pale blue glass; small curved dull brass window latch horizontal. Row 2: round wooden wall clock with ivory face, small dark hour tick marks and empty center, no hands, no numerals; small T-shaped brass winding key upright; tall slim wooden classroom ruler with top hole and subtle calibration ticks, vertical. Row 3: sturdy tall dark wood school door frame with open alpha doorway through the center; tall flat school door panel green-brown wood with frosted glass upper inset and small brass handle on right; pair of very narrow long undyed cotton drapes with gentle folds, isolated with a large alpha gap between them.

### classroom-desk

1978 Chinese school. Row 1 left to right: front elevation wide dark honey brown teacher desk, two solid end panels, simple apron rail; open off-white paper notebook with plain lined pages, very shallow perspective; stack of tied brown paper school books seen front. Row 2: small cardboard chalk box holding white chalk; small upright dark blue black glass ink bottle square bottom and black cap; irregular shallow black ink spill isolated. Row 3: upright brass school handbell with slender varnished dark wood handle on top; vintage teaching divider compass metal legs splayed down symmetrically from top pivot with one pencil, no band; short broken off-white cylindrical chalk stub horizontal.

### optics

1989 Chinese synchrotron laboratory equipment, faded titanium, olive and bakelite. Row 1 left to right: wide horizontal optical translation rail with clamps and an alignment laser emitting to the right, no ray; metallic mirror in solid square brass mount, stand and knob, narrow oblique reflective surface; rectangular off-white phosphor target plate in narrow frame. Row 2: industrial red handwheel for beam shutter, circular; horizontal rectangular metal monochromator control cabinet, analog dial, no text; shielded terminal station box with dark circular emitter on left. Row 3: dark lead brick barrier texture sample rectangular and clean edges; compact thick bolted circular vacuum sight glass set into square metal workpiece; freestanding analog equipment cabinet with CRT, dials and indicator lamps.

### observatory

2016 realistic optical ground station. Row 1 left to right: long horizontal right-facing blue-gray steel optical telescope tube, tube only, left end narrow, right end circular objective; pale gray heavy fork-shaped telescope mount from front left; satellite Micius as rectilinear warm gold insulation central body and two wide blue-black solar wings, straight-on, no signal. Row 2: dark tall APD cooled instrumentation tower, rack face seen front, narrow metallic indents and small blank display; low broad right control cabinet with two front-facing dark monitor frames and keyboard; raised metal observation shutter panel tall ribs, rectangular. Row 3: dark stained wood oblong blank building name plaque; slim black keyboard with gently discernible keys; flanged matte black optical tube coupling.

### remote-class

2020 Chinese university classroom equipment, muted natural realistic materials. Row 1 left to right: wide plain dark varnished teacher's podium desk, straight front with wooden legs and routed cables absent; opened laptop dark graphite with completely dark blank widescreen display and subtly foreshortened keyboard protruding down, facing directly forward; horizontal small matte charcoal USB port hub with four visible socket recesses and no icons. Row 2: circular ring light on tall thin floor tripod, light is switched off dark matte off-white ring; small cube webcam on black narrow floor tripod, neutral dark plastic, frontal; short desktop gooseneck microphone with stable black weighted circular base. Row 3: off-white dual wall outlet data and power vertical plastic plate; short loose transparent Ethernet RJ45 crystal plug pointing right, no trailing cable; black wall power plug with two bright prongs pointing right, no cable.

### quantum

2025 restrained real quantum lab equipment. Row 1 left to right: tall symmetrical exposed gold cryogenic dilution refrigerator on narrow graphite tubular support, platinum bellows at top, six horizontal brass/copper stacked cooling plates descending, meticulous grey wire runs; tiny square blue-green chip carrier with gold perimeter pins and silver central die, top down; tall slim dark test rack four instrument trays with meters and scope faces, unlabeled. Row 2: two cylindrical full-height gas cylinders beside each other on narrow steel carts, muted blue-grey and dull turquoise, brass knobs on each cylinder, without hose; dark low technical control desk with empty forward wide monitor, slim keyboard below; tall portrait antique brass picture frame holding blank warm cream poster paper, no graphics. Row 3: small brass vacuum valve side view; controller black bakelite button with brass surround; thin vertical copper condenser tube assembly.

### end-cases

2026 quiet university historical archive museum decor, aged dark walnut, brushed brass, wine velvet, warm cream. Row 1 left to right: straight-on brown walnut and brushed-brass rectangular wall display niche, dark red velvet interior, no glass glare, no object in it, slightly landscape; short two narrow brass stanchions linked by a lazy shallow draped deep red velvet rope, hardware neatly visible, no signage; empty portrait deep-red fabric banner, subtle gold double hairline boundary, wooden rods top and bottom, no tassels. Row 2: empty long wide shallow walnut caption plate with hairline brass outer rim and quiet dark flat inset; aged textured cream archive letter paper rectangular and near square, finely frayed corners, blank, subdued crease; irregular round red wax seal with empty depressed center. Row 3: 1959 cream handwritten-letter artifact with blank folded parchment and half-open beige diagonal envelope and two red sealing wax spots, no visible words; walnut 1958 exhibit end doorway with tall blank name plate panel; warm dark walnut modern exhibition end-wall portrait blank brass name plate.

### end-exhibits

Small museum archive miniatures, separated silhouettes. Row 1 left to right: 1970 rough pine railway packing crate with diagonal wood supports and two small red clay bricks beside it, front left perspective; 1978 school chalkboard rectangular old wood frame and chalk tray, dark olive blank slate facing front; 1989 circular silver synchrotron storage ring with optical stainless tubes intersecting, view slightly oblique from above, no laser. Row 2: 2008 Beijing Olympic style historic auspicious-cloud torch artifact, red and silver curled paper form stood upright with dark base, no logos or lettering; 2016 Chinese Micius satellite warm gold cube and two long navy solar wings, facing front, no lights; 2020 orange-brown table with dark laptop whose screen is black and adjacent dark USB hub with three small metal sockets. Row 3: lower section of open gold quantum dilution refrigerator centered over blue-green chip package on thin gold cold plate, no glow; 2026 pale empty parchment exhibit poster in walnut frame portrait facing front; tilted square silver mirror on small rolling dolly, gleaming but dim.

## 早期关卡与展厅小道具图集

每张图集使用以下通用描述，随后接对应的对象清单。

```text
Use case: illustration-story. Asset: production sprite atlas for Cipher1958, an original Chinese university history puzzle game. Beautiful hand-painted matte textured gouache and fine graphite, historically observed period objects, clean edges, warm archival pigment, upper left light. Render the NINE separate isolated props centered on a geometrically regular THREE COLUMN by THREE ROW grid across a square transparent image. The cell boundaries are at 1/3 and 2/3. Each cell gets exactly one named item rendered completely inside its bounds with substantial clear transparent gutter. No visible rules, no printed signage, captions, text or logos, no shadow backgrounds. Camera poses as specified; favor orthographic silhouettes.
```

### brickwork

1958 Beijing campus brickworks. Row 1: small handmade single reddish fired clay brick viewed at a slight oblique angle with brown pores; little round terracotta clay marble in sienna; circular dark wooden wagon wheel with narrow spokes straight from the side. Row 2: rustic long horizontal weathered wood plank from the side; squat brickwork lime and brick kiln with arched dark mouth and rectangular tall chimney, from straight in front; strapped stack of red bricks from low frontline view. Row 3: stripped block and side rails of an empty wood freight cart, seen straight side-on, no wheels; Y-shaped simple rough wood braced stand seen side-on; long narrow dark iron latch on plate.

### computer-room

1960 Chinese 107 vacuum tube computer lab details. Row 1: tall narrow olive-grey floor cabinet front, central black rack opening in the upper two thirds with five rows of valves and toggle switches, plain lower door; early computer narrow square chassis filled with faintly glowing little amber glass vacuum tubes in neat ranks; shallow rectangular metal magnetic-core memory frame with ferrite beads woven into delicate arrays in four visible racks, front-on. Row 2: caged floorstanding round steel fan from the front with four charcoal blades; short rectangular cast iron power switch enclosure with ceramic fuse holders, lid, empty left-bottom face for moving a handle; dark olive tabletop five-unit teleprinter with platen lid and wide tray from front. Row 3: circular perforated empty aluminum reel, face view; small worn hexagonal steel nut facing viewer with a visible transparent hole; tall warm wood sash with simple clear blue-grey panes upright.

### tube-bench

1960 Chinese 107 vacuum tube computer repair details. Row 1: tall olive steel rack with narrow shelves of many tiny dark glass vacuum tubes and a plain lower cabinet; tall olive steel rack with greyer rails and no loose tools; side view broad old dark brown workbench with thick wood slab top, open area below. Row 2: tested spare electronic vacuum tube upright, short silver leads at bottom, glass cylinder above; circular ceramic sockets on a brass plate; squat early cathode-ray oscilloscope, grey green cabinet and subdued circular dark screen. Row 3: small hexagonal steel nut straight face with actual alpha center; broad 1960 teletype machine viewed front; wall-mounted industrial power box, narrow dark olive sheet metal and cream ceramic accoutrements.

### radio-roof

1958 improvised Beijing campus rooftop radio equipment. Row 1: dark-grey portable metal radio transmitter front with analog meter and knobs, left large matte flat panel without writing; hand-cranked contemporary generator with long horizontal ribbed metal body, base plate and flywheel seen side on; upright narrow iron aerial mast with lattice, very thin and tall, no cables. Row 2: squat shallow weather-beaten brown storage radio toolbox with unlit open interior visible from front; pair of wide dull round metal PA horns on simple common metal plate from side; squat sloped plaster roof stair enclosure viewed front. Row 3: small flattish warm grey loose stone; vertical iron wedge; dark wood and steel clamp seen straight on.

### letterpress

1958 campus publishing shop. Row 1: classical horizontal black iron letterpress machine side-on with broad green-black cast body and no exterior moving pieces, blank front; black cast iron circular spoked flywheel exactly straight from side, no shaft fixture drawn; horizontal iron platen press plate viewed from a slightly elevated side angle. Row 2: front-on wooden open printer's type case full of small square lead sorts; wide weathered type compositor's narrow bench straight on with a thick wood board and two legs; old horizontal paper feed tray, dark wood and iron sides, no paper. Row 3: small plain dark grey rectangular lead spacing block from shallow side view; blank off-white paper sheet and narrow print-margin area; boxed black ink tin viewed from side.

### packing

1970 Chinese university transport apron. Row 1: rough brown heavy rectangular pine packing crate straight-fronted, broad horizontal planks and two diagonal braces, no lid; narrow low rectangular wooden packing crate lid from the side; delicate 1960s electronic magnetic core component plate and metal corners with ferrite wire mesh, no lettering. Row 2: 1970 anonymous Chinese olive drab silver-grey turboprop cargo plane side view, pointing left, no logos, no letters, no identification marks; wooden platform freight ramp thin and long with side rail seen side-on; straight wide top section of rustic blue-grey steel loading gantry. Row 3: steel ball bearing single silvery sphere with soft graphite texture; small brass cargo latch plate side-on; thin dark iron hand crank.

### exhibit-cues

Original modern university history exhibit details with old materials. Row 1: short broken white old school chalk stick horizontal; small portable vintage square red glass beacon lamp with metal base and thin circular knockdown handle, switch off; ethernet RJ45 plug with translucent plastic and small length of coiled black cable. Row 2: 45 degree reflective silver mirror in a small brass mount on a short four-wheel dolly; old rectangular cream paper with subtle edge crease and pale red vertical ruling, unmarked; blank dark walnut framed cream rectangular museum plaque tall. Row 3: dull brass little sconce with softly lit bulb and bronze wall mount; dark walnut low museum bench in a straight side elevation; discolored small square pine drawer knob.

## 单张素材与增补图集

### 1978 窗外

Use case: historical-scene. In the center of an upright 178:232 window interior picture for a 1978 Hefei classroom drawn in matte archival gouache, show an early spring pale blue sky, faded low Chinese tiled school roofs and a couple of distant leafy trees. Sky mostly in top half, roofs low at about 63%, gentle first warm sun. Full-bleed painted scene with no framing, no windows, walls, bars, text, labels, or people.

### 2016 星空

Use case: historical-scene. Wide 16:9 patch of authentic night sky for the 2016 Chinese Micius ground station in an archival hand-painted fine gouache game. Very dark slate ink field, sparse cold ivory point stars, subtle dusting of a diffuse Milky Way in the far right and a couple of cross glints. Empty dark left and middle, no scenery, moon, landmarks, observatories, satellites, shapes, lasers or text. Stars will sit underneath gameplay and must be restrained.

### 1978 门口学生

Use case: historical-scene. Asset: isolated transparent character group sprite for game Cipher1958. In early March 1978 in Hefei, the first Chinese university youth class crowd at the doorway. Exactly twenty-one Chinese children and young teenagers, including four girls, young school uniforms and modest padded workaday jackets in muted navy, rust, grey and earth, several old-fashioned soft cloth shoulder schoolbags, a few red scarves. The smallest pupil is at the front, with two slightly taller faces behind, layered with the larger group receding down a narrow corridor. Faces quiet curiosity, intelligent, lifelike, in a delicate archival gouache and graphite aesthetic, gentle amber light from behind and soft cool front light. Very narrow upright composition, full length principal figures with feet forming a single floor baseline, all twenty-one closely grouped with only faces and shoulders of most rear rows showing. No surrounding walls, floor, scenery, scene framing, labels or text. Areas between bodies are transparent, lightly feathered boundaries, and transparent surrounding canvas.

### 教室装置与仪器增补

Use case: illustration-story. Transparent production sprite atlas for original Chinese university history puzzle game. Archival gouache and fine graphite, muted natural colors, textured historical objects. NINE isolated objects in a rigid square THREE COLUMN x THREE ROW regular grid with boundaries at thirds. Center each item in its respective cell with large transparent gutter. Alpha surrounds all objects, no tile backgrounds, no grid lines, no labels, no logos, no lettering. Read left to right by row. Row 1: 1978 empty large wide dark green chalkboard with handworn walnut outer trim and chalk tray matching Chinese classroom; 1978 wide deep red cloth school banner without lettering, brass end rails; 1978 open lined ivory teacher notebook heavily stained with spreading navy ink. Row 2: wall-mounted 1960 industrial fan with dark steel round radial cage genuinely transparent between the bars, no blades so rotating blades may composite; 2020 vertical black USB-A plug with silver connector pointed UP; 2020 audio 3.5mm compact jack plug brass head pointed UP. Row 3: 1989 long narrow mirror stripe laid flat horizontal in machinery mount, wide silver mirror pointing straight front; 1989 horizontal optical lab worktable instrument rail no laser body; 2025 close-cropped low rectangular late-2020s scientific graphic poster paper framed in brown wood, no markings.

### 1970 货机

Use case: historical-scene. Asset: an isolated transparent side-elevation cargo aircraft sprite for Cipher1958, an original Chinese university historical game. Late-1960s / 1970 small anonymous high-wing fabric-covered utility transport, four-to-eight-seat fuselage silhouette, parked, facing RIGHT. Camera perfectly side-on at cabin height, rear tail on left, front cockpit and nose on right, no exaggerated perspective. Hand-painted archival gouache and graphite, subtly worn olive drab fabric and muted warm grey-green metal, fine rivets, restrained late-day highlights from upper left. Tail and wing may reach upper third, wheels are at the bottom, fuselage occupies the middle third at x=25% of the crop. IMPORTANT rear cargo hatch will be composited in-engine: at x=20 to 42 percent of the overall plane silhouette use a broad solid rectangular fuselage area uninterrupted by equipment, windows, lettering, contrast changes or brace wires, with room for a hatch at y=44 to 66 percent. Front cockpit windows to right, quiet landing gear shadows confined to structure. The silhouette should be roughly twice as wide as it is tall (tall because it is a small plane with upper wing and undercarriage). Entire aircraft visible with just a little transparent padding. No truck, ground, sky, labels, brand, roundels or lettering; do not render hatch or an opening. True alpha background.

### 早期机关支架及教室小道具

Use case: illustration-story. Asset: production sprite atlas for original Chinese university history puzzle game Cipher1958. Historical hand-painted archival gouache and fine graphite, muted matte pigments, upper-left light, no text, no logos. Transparent canvas, exactly NINE separate isolated sprites in a regular THREE COLUMN by THREE ROW grid, cell boundaries exactly thirds, ample alpha gutters, each object fully inside its own cell. First five sprites are stable narrow freestanding equipment jigs, exactly front elevation: two small splayed short grip tabs at the top in a slightly open Y silhouette, a very narrow tall straight upright stem, short fitting or floor plate at the bottom. Depict no elastic, moving parts, projectile, ammunition, markings or instructions. Row 1 left to right: 1960 laboratory olive-drab bakelite and steel calibration pedestal; 1960 oxidized brass electronics fixture with dark oak upright; 1958 rooftop broadcast repair stand in old grey angle iron and worn dark wood. Row 2: 1958 printer's wood-and-black-iron typesetting jig with low dark foot; 1970 small airfield crate-packing handling stand, graphite steel vertical tube fixed to low wooden base; small horizontal 1978 paper door sign blank warm ivory paper with two torn bits of yellowed tape at upper corners. Row 3: tiny round dark iron brass school ruler pin facing straight on; tiny ash grey eraser block with powdery chalk marks from slight top down; tiny old black hardwood tabletop knob.

### 2026 回信纸

Use case: historical-scene. Asset: production texture for the right-hand handwritten letter in Cipher1958, an original Chinese university history game. Straight orthographic front view of one entire square-ish cream Chinese correspondence sheet, approximately 526:534, fills almost the entire canvas, very subtle ivory paper fibers and warm softly aged deckled edge, corners flat with at most a tiny fold in the upper right. Broad plain warmly luminous center keeps multiple lines of small dark handwritten Chinese highly readable. Alpha only outside the paper edges. Fully blank: absolutely NO text, NO vertical or horizontal lines, NO rules or printed grids, NO marks, no seals or symbols, no framing and no other papers. Tactile archival matte gouache and graphite illustration, restrained, gentle amber lights, much cleaner and lighter than an old wrinkled letter.
