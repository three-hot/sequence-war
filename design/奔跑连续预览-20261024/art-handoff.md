# RUN-TACHI-ART-01 美术交接（待主协调验收）

项目：system-awakening-20261021。接收：root、technical-lead、player-experience。

已交 assets/frames/run-01.png 至 run-08.png（统一 512×512 RGBA）、assets/run-atlas.png（2048×1024）、assets/run.json、assets/source-clean.png、assets/contact-sheet.png、assets/art-check.json、assets/source-provenance.json。最终真实提示词、原始图路径及输入基准见 provenance。使用内置 imagegen，一次编辑；未使用 CLI 或代码绘制新姿态。

源 1774×887，按四列两行完整槽位裁切；列边界 0/443/884/1328/1774，行边界 0/443/887。所有帧共同 scale=1，固定槽位平移 (34,46)，未按独立包围盒适配、贴地或居中。固定 anchor=(256,460)，groundY=460 为共用地面参照，腾空与原图轻微上下起伏保留。每帧 80ms，12.5fps，循环 640ms。

已验证：实际查看基准、生成源及深浅背景接触表；8 个完整人物各有连续腿靴、无脚部断开，细长太刀/剑尖完整，标题/编号/网格/关节点已去除。逐帧 alpha>8 包围盒 x=34..463、y=54..458，无边界像素；原透明源 997798 个 alpha0 像素，最终 atlas 1521412 个 alpha0 像素。半透明边缘按原生成数据保留，未阈值抠图或合白底。静态检查不能替代动态自然度验收。

残余与未验证：QA 定帧检查指出 01≈05、02≈06、03≈07、04≈08，前景腿似始终向髋前、后景腿始终髋后，未见可靠半周期前后交换。美术复看承认疑点成立；源基准彩点编码左右不能替代真实遮挡交换，当前不报奔跑动作通过。按 QA 要求暂不重生成，交 root 决定受影响 05–08 帧的局部修复；完整性与透明/裁切仍通过。8→1 衔接、实际播放自然度待动态复核；美术本人尚未查看 HTML 连播、未接游戏、未真人观察。源带少量低 alpha 边缘像素，深浅背景未见显著色边。未改 game-v7、任何旧图或他人产物。

接收动作：技术加载 run.json 连播；QA 独立看完整双腿与交替；root 实看连续效果后决定候选是否通过。游戏基线不变。

## 第一轮局部返工 v2（待接收，未替换播放入口）

旧完整资产已无损备份 assets/before-v1。v2 产物在 assets/v2：source-05-08-candidate.png、source-05-single.png（漏远臂的中间失败样）、source-05-complete.png（两臂补齐候选）、source-03-04.png；各次真实 prompt-*.txt；8 张 frames/run-01.png…08.png、run-atlas.png、run.json、contact-sheet.png、art-check.json。复现 tools/art-pack-v2.cjs。全程内置 imagegen，不代码绘制/扭曲人物。

返工依据：原图彩点不能证明双腿真的交替。固定右近腿亮银、左远腿暗；03 后近腿蹬地、04 后近腿折收、05 暗远腿前承重与亮近腿后折、06 亮近腿前提/暗远腿支撑、07 亮近腿前摆/暗远腿后蹬、08 亮近腿前伸/暗远腿后折。本人已实际查看源与最终完整接触表；候选明暗追踪相比 v1 明确，仍交 QA 动态验证，不以此自报通过。

打包：01/02复用旧完整帧；03/04源画布887格统一缩为512（scale512/887）；05源画布1254方统一缩为512（scale512/1254）；06–08同一原稿统一scale.75及槽位平移(39,-5)。源刀尖跨名义等宽格，使用完整人物连通域提取，不拆肢体；淡alpha依最近完整人物归属保留，防止断刀/邻格碎片。未依据单帧内容包围盒自动填满或贴地；具体来源、参数、边界见 v2/art-check.json。8帧alpha>8均0触边。

残余：05补臂候选前空手变黑拳套且更直；03/04近腿银色高光面积扩大，06–08头身比例较旧帧轻微漂移。源构图和画布有生成差异，不能称完全像素锁定身份。当前正式 assets/run.json/frames 没有切换；root/QA 接收 v2 后再由技术切换。游戏与旧资产不变。

## v3：整张单批局部编辑，替代被 root 拒绝的 v2

root 实看 v2 后拒绝接入：05头身/前臂漂移、03/04银大腿甲像换装，根因为分批重生成。本轮改为唯一原 assets/source-clean.png 目标，内置 imagegen 一次编辑全8格，仅调整原腿部高光阴影与近远遮挡，黑布裤子仍黑布、原小银护膝边界保留。实际输出 assets/v3/source-clean.png（1774×887），真实提示词 prompt.txt，来源 source-provenance.json。

v3完整可加载候选：assets/v3/frames/run-01.png…08.png、run-atlas.png、run.json、contact-sheet.png、art-check.json。复现：node tools/art-pack.cjs <v3原始生成PNG> <assets/v3绝对路径>。当前正式入口和 before-v1、v2 均未改。

本人实际查看 v3 源和深浅底接触表：全部双臂/双腿/靴与细长刀尖完整；03/04后亮前暗、05后亮前暗、06–08前亮后暗，01/02近原样；无v2银色大腿甲或05手臂比例漂移。打包共同scale1，固定原槽位列边界0/443/884/1328/1774、行0/443/887，共同平移(34,46)，无按独立包围盒缩放或贴地。少量刀尖跨格，以完整人物连通域归属提取、淡alpha最近归属保留，不拆身体，仍用原固定槽位原点。8帧alpha>8边界x32..463/y54..461，0触边；anchor(256,460)、groundY460、80ms×8。

v3状态：已交root/QA独立静态与动态复核，候选尚未宣称通过。生成编辑并非原图逐像素锁定，原图各相位轻微头髋变化仍保留；真实遮挡/腿部轨迹与循环自然度由最终连续播放判断。未改游戏或发布。

## root 候选接收及清单切换

root已实际查看v3接触表，确认人物比例/双臂/服装一致性与腿明暗追踪较v2改善，接收为本轮连续预览候选；此为候选接收，不代替最终动态观感验收。按root明确指示，仅更新 assets/run.json：revision=run-tachi-v3，atlas=v3/run-atlas.png，frames[].file=v3/frames/run-01.png…08.png。8个目标文件实际存在，80ms×8、anchor/groundY及画布规格不变。

选定入口供技术/QA：assets/run.json；实际帧 assets/v3/frames/，实际图集 assets/v3/run-atlas.png，接触表 assets/v3/contact-sheet.png。v1的 assets/frames/、source-clean.png、run-atlas.png 和 before-v1、v2、v3全部原稿均保留。未改任何游戏。最终连续播放观感仍交QA/root复核。

## v3-grounded：显式足底接触点对齐

root浏览器实看和QA发现接地相位悬空后，按明确足底/后蹬趾区域校准；未重新生成、拆腿、缩放或变形，只将完整RGBA人物做整数垂直平移。修正前v3帧保持原位，另逐字节备份 assets/v3-grounded/before-v3raw/frames/。原v3/source-clean.png不改。

取人工指定靴底/后蹬趾ROI内alpha≥128最低像素，过滤淡边缘颗粒，不以全身bbox定位：01 (367,452) dy+8；02 (279,460) dy0；03 (139,459) dy+1；05 (373,451) dy+9；06 (289,453) dy+7；07 (177,454) dy+6。六接触点修后y均460。04腾空dy=(03偏移1+05偏移9)/2=5，08腾空dy=(07偏移6+01偏移8)/2=7，修后保留23px/12px实际离地间隔，未贴地。

实际产物 assets/v3-grounded/frames/、run-atlas.png、run.json、offsets-contact.json、contact-sheet.png；主 assets/contact-sheet.png更新为修后接触表。全部8帧lostPixels=0，六接触点实际回读alpha≥128；8份修前备份与原v3帧逐字节一致。本人已实际看修后深浅背景接触表，六帧脚底/脚趾贴基线、两帧腾空保留。复现 tools/art-ground-contact.cjs。

当前assets/run.json revision=run-tachi-v3-grounded，指向v3-grounded/frames/run-01.png…08.png及v3-grounded/run-atlas.png，80ms×8/512画布/groundY460不变。修后连续播放仍由技术导出并QA/root复核；未改游戏或旧原稿。
