# RUN-USER-MP4-ART-02 美术交接

项目system-awakening-20261021；接收root、technical-lead、player-experience。用户最新附图为唯一动作权威，实际复制assets/reference-approved.png并查看，hash2325dd850a23fa6c68fda29cf426cf45c1e52c5d235633ebf716a34b7589255d。此前v3动作/腿部明暗重设计不用于本轮。

已交assets/frames/run-01.png…08.png（512×512真实透明完整人物）、run-atlas.png（4×2）、run.json、source-clean.png、contact-sheet.png、raw-frames修前帧、offsets-contact.json、weapon-measurements.json、provenance.json及全部真实提示词/中间生成稿。内置imagegen统一4×2清理/武器局部编辑，没有代码绘刀或拆腿拼装。

唯一选定清单revision=run-user-approved-tachi-v1；frames相对assets，每帧80ms，8帧循环640ms，groundY460，anchor(256,460)。技术按16轮输出10.24秒1280×720H264，MP4本身由技术制作。本岗位未改游戏或上一轮预览。

提取使用8完整人物连通域归属保留低alpha边缘，统一scale1与固定原槽位，禁止逐帧bbox填满；随后仅整人物垂直平移，01/02/03/05/06/07从显式脚底/后蹬趾ROI取alpha≥128接触点对齐y460，dy依次[-7,-11,-18,0,18,20,19,6]；04/08使用邻接相位偏移均值，保留腾空。8帧lostPixels0，raw-frames保留，源不改。本人实际查看最终深浅底接触表，完整双臂/腿/靴/刀尖，无裁切。

刀测量是人工近似guard/tip直线弦及同帧身体高度归一化，不把提示词当达标证据。最终刀弦约188–196px；归一化原图比率约[1.43,1.49,1.34,1.43,1.45,1.41,1.43,1.50]，微弧中线略长。不能声称精准增加50%；root因用户催交明确要求停止新增imagegen迭代、采用已返回结果立即出MP4，已遵循。最末05刀角修正采用完整已返回稿，其余角色动作未重新设计。

交接注意：技术首MP4曾抢读未接地raw帧；最终接地帧及带revision/hash清单ready后已通知技术重新--fast编码。应交最终接地版。最终动态/MP4观感交root/QA复核，美术不代其宣称通过。
