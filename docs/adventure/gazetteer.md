# 旅团沿途地名

大陆按 11 组地区、63 个可抵达地点组织。56 项有可追溯的地名、地区、遗迹或建筑原型，另有 7 项为本工程补写的行路地点。表中英文是资料索引，部分中文是工作译名。原型有时只出现在一句故事或一片大区域中。具体的城镇规模、地理坐标、买卖、委托和沿途见闻均为游戏改编。

以 [世界地图](https://map.leagueoflegends.com/en_US) 和各地区的官方故事为优先依据，使用 [Runeterra 资料索引](https://wiki.leagueoflegends.com/en-us/Runeterra) 与 [中文地图索引](https://lol-lore.netlify.app/map/?place=official-pin-frostguard) 补查小地点和译名。资料横跨不同版本，不假定每条描述在同一个历史时点成立。城邦边界为旅行分区，未复刻官方地图的轮廓、纹章或美术资源。

## 地理与地方组织

账册中的行会、联系人和双边商路均为原创剧情设计。双城海峡在界面中统称皮尔特沃夫与祖安所在的旅行分区。旅团的个人信任和两个行会的关系属于[游戏机制](caravan.md)。它们不定义原作中的主权、疆界和人名。按地区找联络人、当地特产、事件和待备物件请看[资源表](../assets/production.md)。

## 编辑原则

- 先查小地点实际出现的段落。山口、码头、独立小国和废墟都可以承载一个停靠点，游戏类型只决定可用模型和补给规则。把地区或地标改成聚落时，应在对应分区注明。
- 中文显示名、英文索引和原创旅途文字来自 [marches.json](../../data/adventure/marches.json)。`sites` 以稳定 ID 关联 `gazetteer`，坐标使用世界 X/Z。行军、任务、存档、网络均用 ID。旧英文 ID 是早期原型保留的键名，不能按今天的地名重命名。
- 每组首行是手记地图的定位目标，也是本地区运送后续事件的中心。中心未必是政治首都。修改译名时同步检查 `realms` 第三列和存档重标记规则，运行[只更新文字的命令](../../tools/journey_art/README.md)。游戏内见闻随时间可能被正在发生的事件覆盖。

## 德玛西亚

[奎因的传记](https://universe.leagueoflegends.com/en_US/story/champion/quinn/)提及厄文戴尔的猎户和农家。[盖伦资料](https://universe.leagueoflegends.com/en_US/champion/garen/)、[德玛西亚地名索引](https://wiki.leagueoflegends.com/en-us/Demacia)与[中文故事索引](https://lol-lore.netlify.app/articles/demacia-rising/)用于核对溪谷村、云丛、福斯拜罗和边境地名。维斯卡锡亚、针溪郡分别取林村和沿岸一站，范围经过压缩。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 德玛西亚雄都 | The Great City of Demacia | 城池 | `sunspire` | -105 / -32 | 白石城墙在晨光中连成一条线，广场的守卫正等着旅人前来试剑。 |
| 溪谷村 | Brookhollow | 聚落 | `wheat` | -134 / -16 | 住在溪畔的人家把面包放在窗台上晾凉，过桥的车夫常在这里歇脚。 |
| 云丛 | Cloudfield | 聚落 | `ferry` | -97 / -12 | 村人把麦捆码在去东境的路上。渡船靠岸时，孩子们总抢着帮信使牵马。 |
| 福斯拜罗 | Fossbarrow | 聚落 | `sentinel` | -116 / -57 | 北地的石屋围住一口老井。天一黑，守夜人便轮流点起窗灯。 |
| 密银城 | High Silvermere | 城池 | `coppice` | -148 / -42 | 高地的层层白墙遮住了山风，石匠的錾子从天亮一直响到正午。 |
| 厄文戴尔 | Uwendale | 聚落 | `spire` | -82 / -48 | 猎人用羽枝在岔口留下路标。山村的集市上能换到皮革和风干肉。 |
| 维斯卡锡亚 | Vaskasia | 林地 | `orchard` | -161 / -24 | 海风把新锯木板的味道吹上山路。岸边几处林村合用一条运木的车道。 |
| 针溪郡 | Needlebrook | 港口 | `harbor` | -148 / -7 | 小船趁着退潮靠岸。海角的酒馆给远道来的戏班留着一间空屋。 |

## 弗雷尔卓德

[北境地区志](https://universe.leagueoflegends.com/en_US/region/freljord/)、[努努故事的中文对照](https://lol-lore.netlify.app/narratives/universe-nunu-color-story/)和[弗雷尔卓德地点索引](https://wiki.leagueoflegends.com/en-us/Freljord)提供线索。深渊的可交易位置设在入口守桥岗。冰之子的村庄沿用描述性名称。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 霜卫要塞 | The Frostguard Citadel | 城池 | `silver` | -97 / -99 | 蓝冰中的墙垣连着深渊。引路人只肯把我们送到最外侧的岗亭。 |
| 奈尔扎亚格 | Naljaäg | 聚落 | `deer` | -132 / -91 | 瀑布下的磨轮重新转了起来。老人说起旧事前，总要先听一听水声。 |
| 冰之子的村庄 | Village of the Ice Children | 聚落 | `wells` | -69 / -87 | 牧人把牲口赶到风墙背后。短夏里收下的谷粒要留一半，用来熬过下一场雪。 |
| 古霜口 | Ghulfrost | 要塞 | `ridge` | -139 / -56 | 两壁间的冰层一到午后就开始松动。山民总在日出时赶路。 |
| 拉克斯塔克 | Rakelstake | 圣所 | `chapel` | -43 / -112 | 朝圣者把旅途中的小物件留在石旁。雪下还藏着上一季的布条。 |
| 嚎哭深渊 | Howling Abyss | 要塞 | `gale` | -25 / -86 | 深渊里传来呜咽般的风声。守桥人的炉子日夜不灭。 |
| 格拉泽港 | Glaserport | 港口 | `ice` | -139 / -99 | 狼船用铁索拴在冰封的港湾里。船匠一边补帆，一边等春汛。 |

## 诺克萨斯

[德莱厄斯的传记](https://universe.leagueoflegends.com/en_US/story/champion/darius/)提及贝西利科。[克烈的传记](https://universe.leagueoflegends.com/en_US/story/champion/kled/)给出德鲁涅战场的名字，本作补写了山口镇。[Sisterhood of War I · Old Wounds](https://universe.leagueoflegends.com/en_US/story/sisterhood-of-war-i/)写到血崖与龙门之间的行军和码头。林地经营点是改编。德雷坎的译名另对照[弗拉基米尔故事](https://lol-lore.netlify.app/narratives/universe-vladimir-color-story/)与[诺克萨斯索引](https://wiki.leagueoflegends.com/en-us/Noxus)。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 不朽堡垒 | The Immortal Bastion | 城池 | `red` | 14 / -56 | 黑色巨墙下，十几种口音在军需官的桌前讨价还价。 |
| 特里威尔 | Trevale | 聚落 | `embers` | -13 / -41 | 村民把收好的庄稼堆在军道旁，等征粮车和南边的商贩。 |
| 德雷坎 | Drekan | 聚落 | `deep` | 23 / -31 | 从堡垒来的马车还带着城里的泥。驿夫把今日的征粮令张贴在井台边。 |
| 德鲁涅 | Drugne | 聚落 | `spring` | 39 / -73 | 山口的小镇外仍有一段旧壕沟。穿过镇口就能看见通往北境的军旗。 |
| 掘沃堡 | The Delverhold | 要塞 | `halls` | 2 / -91 | 高处的锤声顺着矿道传下来，山口的铁匠给每辆货车都钉了新辋。 |
| 血崖林地 | Bloodcliffs | 林地 | `hollow` | 65 / -62 | 赤色岩壁间的风把木屑卷向海面。军用车队在林缘换上更结实的轮轴。 |
| 贝西利科 | Basilich | 港口 | `steel` | 61 / -30 | 海港的旧巷挤满水手和临时雇工。东来的盐货还带着潮气。 |
| 龙门 | The Drakkengate | 要塞 | `border` | 44 / -52 | 卸船的军士把海图卷进油布，关口的登记册里已写满了东行商人的姓名。 |

## 皮尔特沃夫与祖安

[皮尔特沃夫](https://universe.leagueoflegends.com/en_US/region/piltover/)和[祖安](https://universe.leagueoflegends.com/en_US/region/zaun/)在游戏中共用海峡分组，保留独立地点。边界市场参考[祖安地区索引](https://wiki.leagueoflegends.com/en-us/Zaun)中的市集，作为上层与下层之间的贸易站。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 皮尔特沃夫 | Piltover | 城池 | `cape` | 32 / 3 | 进步之城的层层屋顶直通海天。商行的钟声和工坊的汽笛交替响起。 |
| 太阳之门 | Sun Gates | 港口 | `salt` | 44 / 15 | 驳船在海闸前排队。闸门每开一次，两侧货栈的价牌就要改写。 |
| 祖安 | Zaun | 城池 | `gulls` | 25 / 12 | 升降机穿过灰霾，落在玻璃与铁搭成的街市上。楼下的工坊仍亮着灯。 |
| 边界市场 | Boundary Markets | 聚落 | `heath` | 10 / -11 | 来自双城的货物在摊布上碰头。修表匠也肯收下祖安的零件。 |

## 恕瑞玛

核对[恕瑞玛地区志](https://universe.leagueoflegends.com/en_US/region/shurima/)与[地名索引](https://wiki.leagueoflegends.com/en-us/Shurima)。首府、绿洲聚落和遗址分别用城池、集市或驿站表现，纳祖芒使用独立地标。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 恕瑞玛城 | City of Shurima | 城池 | `bridge` | -37 / 81 | 太阳圆盘投下巨大的阴影。车队总挑着阴凉地停下来给水囊灌水。 |
| 泽瑞玛 | Zirima | 要塞 | `wind` | -71 / 55 | 城外的旧驿道又被沙子盖住了，向导用铜铃替走散的驮队引路。 |
| 卑尔居恩 | Bel’zhun | 聚落 | `song` | -16 / 40 | 集市上混杂着帝国的货币和沙漠的方言，谁都在等海边的新消息。 |
| 纳祖芒 | Nazumah | 城池 | `reeds` | -24 / 111 | 绿洲周围晾着猎手的皮甲。井旁的人会先问你见过什么巨兽。 |
| 维考拉 | Vekaura | 聚落 | `ash` | -4 / 70 | 沙土间仍能看见旧街的轮廓。先行的旅人在墙根垒了几座路标。 |
| 髓印集市 | Marrowmark | 聚落 | `hill` | -68 / 103 | 白骨似的高拱遮住了烈日，皮具、香料和旧地图一直摆到路口。 |
| 库恰尔 | Quchar | 聚落 | `oasis` | -90 / 84 | 骆驼商人把货筐围成一圈。每到黄昏，这里就成了讲故事的地方。 |
| 纳施拉美 | Nashramae | 港口 | `sunport` | -99 / 38 | 海风卷起满街的彩旗。港边的工匠正打磨日轮形状的金属饰片。 |

## 巨神峰

参考[巨神峰的地区资料](https://universe.leagueoflegends.com/en_US/region/mount-targon/)与[山地地点索引](https://wiki.leagueoflegends.com/en-us/Targon)。岩居选取一组洞屋，山道使用石拱下的关口。山麓营地与隐径是旅团路线需要的两个原创地点。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 巨神峰山麓 | **本作原创** | 城池 | `copper` | -124 / 70 | 仰头只能看见云层。攀登者在这最后一处大营检查长绳和冰镐。 |
| 拉阔尔岩居 | Rakkor Caves | 聚落 | `kiln` | -110 / 96 | 沿岩壁凿出的石阶向上，洞屋的门口挂着长绳。赶集的人挑着草药从石桥经过。 |
| 穹顶山道 | The Vaulted Road | 要塞 | `rust` | -106 / 56 | 风在石拱间回旋。山道狭窄，三辆货车必须分开通过。 |
| 至日神殿 | Temple of the Solstice | 圣所 | `earth` | -139 / 44 | 第一道阳光越过石脊，烈阳教派的晨祷便从殿里传了出来。 |
| 皎月隐径 | **本作原创** | 矿场 | `crags` | -152 / 90 | 月亮升起时，碎石间的银色矿脉才会显出清晰的纹理。 |

## 以绪塔尔

[以绪塔尔地区志](https://universe.leagueoflegends.com/en_US/region/ixtal/?mv=image-gallery-3)列出王城之外的欧姆卡和帕若萨等村落。赛姆丘尔等地另查[以绪塔尔索引](https://wiki.leagueoflegends.com/en-us/Universe%3AIxtal)。丛林一站指向向导据点，翡翠河口是新增的换船地点。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 以绪奥肯 | Ixaocan | 城池 | `hawk` | 50 / 75 | 层叠的石阶和水道隐在林冠之后。没有当地人引路，很难再走回去。 |
| 帕若萨 | Paretha | 聚落 | `long` | 19 / 53 | 古道穿过林间的旧聚落。路旁开着卖花露的小摊，香味沾上袖口，入夜也散不去。 |
| 赛姆丘尔 | Semchul | 要塞 | `stone` | 66 / 46 | 守园人正在修补林缘的屏障。听见枝叶晃动之前，先等他向你招手。 |
| 欧姆卡 | Ohmka | 聚落 | `fall` | 19 / 99 | 雨林深处只有一段木梯通往村口。午后落雨时，人们把竹篓收回檐下。 |
| 翡翠河口 | **本作原创** | 港口 | `isle` | 81 / 64 | 从雨林漂下来的木筏在这里换上风帆，驶向蟒行群岛的海路。 |
| 库莽古丛林 | Kumungu Jungle | 林地 | `vine` | 59 / 102 | 藤蔓遮住旧路，向导让我们沿着河流辨认方向。 |

## 艾欧尼亚

参考[艾欧尼亚地区志](https://universe.leagueoflegends.com/en_US/region/ionia/)、[Leaving Weh’le](https://universe.leagueoflegends.com/en_US/story/akali-color-story/)与[地名索引](https://wiki.leagueoflegends.com/en-us/Ionia)。无极村按遗址处理，修道院、寺院和岛港采用不同建筑。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 普雷西典 | The Placidium of Navori | 城池 | `pearl` | 142 / -70 | 纳沃利的风从花树间穿过。殿前的台阶上，行人都自觉放轻了脚步。 |
| 斐洛尔 | Fae’lor | 港口 | `reed` | 109 / -46 | 旧战船的龙骨还留在岸边。引航人仔细地把旗帜收进箱底。 |
| 希拉娜修道院 | Hirana Monastery | 圣所 | `temple` | 124 / -91 | 石阶隐入群峰，晚钟在山谷里一层层地回响。 |
| 无极村遗址 | Wuju | 聚落 | `bamboo` | 165 / -42 | 年轻的旅人把落花扫到路边，给旧村的石碑腾出一片空地。 |
| 均衡寺院 | Kinkou Monastery | 圣所 | `soft` | 172 / -82 | 穿过细密的竹影，山中小道通往一道半掩的木门。 |
| 崴里 | Weh’le | 港口 | `cove` | 148 / -22 | 潮水退去，隐蔽的泊位才显出来。即使熟悉海路，也得等村民带路。 |

## 比尔吉沃特

[比尔吉沃特地区志](https://universe.leagueoflegends.com/en_US/region/bilgewater/)与[港区索引](https://wiki.leagueoflegends.com/en-us/Bilgewater)用于区分海湾、屠宰码头和桥市。原本相邻的城区被拉开为三个可抵达位置，方便处理海运。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 比尔吉沃特湾 | Bilgewater Bay | 港口 | `corsair` | 134 / 25 | 悬赏单压着船期表。还没把缆绳系好，就有人来兜售航道消息。 |
| 屠夫之桥 | Butcher’s Bridge | 要塞 | `rook` | 117 / 40 | 吊桥下停着装满货物的小艇，水手的喊声和高处的争吵混在一起。 |
| 屠宰码头 | Slaughter Docks | 港口 | `wreck` | 152 / 19 | 海兽的骨架吊在木梁下，码头工人踩着湿漉漉的木板来回奔走。 |

## 暗影岛

[暗影岛地区志](https://universe.leagueoflegends.com/en_US/region/shadow-isles/)和[锤石传记](https://universe.leagueoflegends.com/en_US/story/champion/thresh/)提供海力亚与地下秘库的背景。秘库为描述性改编，交易发生在入口。为靠岸补给新增黑雾锚地。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 海力亚遗址 | Helia | 城池 | `veil` | 173 / 98 | 昔日的高塔只剩剪影。守灯人叮嘱我们千万不要回应雾里的招呼。 |
| 黑雾锚地 | **本作原创** | 港口 | `mist` | 151 / 84 | 这里没有常住的船夫。渡船只靠岸片刻，连灯火都要压得很低。 |
| 海力亚秘库 | Vaults beneath Helia | 圣所 | `ruin` | 185 / 80 | 旧石阶在雾里一路向下。大门石缝中透出微光，谁也不肯先把手伸进去。 |

## 瓦洛兰腹地

参考[瓦洛兰地理索引](https://wiki.leagueoflegends.com/en-us/Universe%3AValoran)中独立小国的地名。阿伯马克和诺克米尔奇在游戏中各有一个停靠点。腹地只是调度分组，牧集、南渡与界桥由项目补写。

| 地点 | 资料索引或来源 | 本作类型 | 稳定 ID | X / Z | 旅途见闻 |
| --- | --- | --- | --- | --- | --- |
| 阿伯马克 | Arbormark | 城池 | `glen` | -47 / -32 | 森林边的使团营帐连在一起。从几条不同道路来的旅人围火交换消息。 |
| 诺克米尔奇 | Nockmirch | 要塞 | `marsh` | -34 / -59 | 小国的守卫把旧界碑搬到了路旁，便于两边的商队辨认边界。 |
| 白绒牧集 | **本作原创** | 聚落 | `sheep` | -66 / -16 | 每年剪羊毛时，几处牧场会在这里搭起同一座集市。 |
| 瓦洛兰南渡 | **本作原创** | 港口 | `watch` | -20 / -16 | 南去的谷物、北来的香料和各地的口音在渡口相遇。 |
| 山麓界桥 | **本作原创** | 聚落 | `ford` | -61 / -63 | 驿卒把三面不同的路牌钉在同一根柱子上，免得过客走错了国境。 |
