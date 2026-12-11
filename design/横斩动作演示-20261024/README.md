# 横斩动作设计演示

任务 SLASH-DEMO-20261024；技术负责人执行，root提供imagegen的12帧素材并最终验收。仅修改本目录，game-v6和组记忆未改。

## 交付

- `renders/横斩动作演示-v1.mp4`：14秒、1280×720、30fps；0–5秒三次正常；5–10秒0.28×慢放；10–14秒两次人物无FX对照。
- `qc/contact-sheet.png`、`qc/dense-sheet.png`：从最终MP4解码的关键帧与正常攻势逐1/30秒联系图；`qc/verification.json`、`qc/ffprobe.json`记录实际文件信息。
- `index.html` + `scene.js` + `atlas-config.js/json`：HyperFrames可seek源码；`prepare-atlas.cjs`保留alpha组件识别，`configure.cjs`保留统一比例与脚部锚配置；未改源PNG。

## 复现

在本目录运行：

```powershell
& 'E:/Environment/media-runtime/Invoke-Media.ps1' -Tool Video -ToolArguments @('check','--json')
& 'E:/Environment/media-runtime/Invoke-Media.ps1' -Tool Video -ToolArguments @('render','--quality','delivery','--fps','30','--output','renders/横斩动作演示-v1.mp4')
& 'E:/Program Files/nodejs/node.exe' qc.cjs
```

`render.cjs`是同源Node Canvas+FFmpeg备用路线，本次交付实际使用HyperFrames。未安装、更新或登录任何服务。cached 0.8.114不支持`usage --json`，额度unknown。

## 动作与验证边界

一次动作约0.8秒，12个不同姿态硬切；索引4强透视帧仅1/30秒，接触索引6停2/30秒作为视觉hit stop。正常和慢放均显示全部12姿态；右下人物头顶至脚底约94px。12个alpha主组件原矩形加2px留边，原图越格刀尖完整保留；全帧统一1.4倍，脚部地面用同一行基准；手工root锚只抵消生成图排布差，不逐帧缩放。

蓝白刀轨取各挥刀姿态刀尖坐标，金星/木桩闪亮和抖动只在索引6接触后出现。木桩反应为演示时间线，未接入碰撞、伤害或游戏逻辑。固定镜头、静音，无大光遮挡身体。单帧透视与握点仍有生成素材的小跳变，正常速度连贯性由root最终验收；没有实机、手机、真人手感或性能测试。

HF check已实际通过：lint/runtime/layout无发现；canvas内部文字不在自动contrast审查范围，已目视检查截图。影片由截图捕获+硬件GPU生成，无跨姿态交叉淡化。需区分持帧与新增绘画帧：30fps视频包含设计持帧，并非每帧都有新姿态。
