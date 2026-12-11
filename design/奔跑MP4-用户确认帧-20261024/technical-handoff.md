# RUN-USER-MP4-TECH-02

项目 system-awakening-20261021；technical-lead；2026-10-24；交root接收。

- 实际视频：`exports/细长太刀-奔跑连续演示.mp4`，1,668,538字节。播放页 `http://127.0.0.1:56713/`，独立127.0.0.1/no-store服务器，支持MP4 Range请求；启动 `& 'E:/Program Files/nodejs/node.exe' 'design/奔跑MP4-用户确认帧-20261024/serve.cjs'`，随机可用端口。当前exec session1844保持。
- 输入仅本目录 `assets/frames/run-01.png` 至08和 `assets/run.json`；编码时manifest尚无revision，以SHA256为精确版本标记。`exports/mp4-validation.json`保存manifest、用户reference-approved.png、最终source-clean.png、8帧及视频hash。未用旧v3/grounded；未改assets、旧预览、任何游戏或组内记忆。root授权兜底提取前，美术现成帧包恰已落地，故实际未执行兜底。
- FFprobe实际核1280×720、H264、yuv420p、50/1fps、512帧、10.240000秒，无音频；全文件解码到null实际exit0。8完整sprite统一1.2倍画在浅底，不拆肢/光流/混帧，fps转换每姿势4帧，16轮。`+faststart`已实际编码。代码初次因alpha≤8残点触边而拒绝，修正为与美术一致的alpha>8可见边界核验；没有更改任何源像素，8帧可见范围及输出范围均完整。
- Chrome155实际静音自动播放、1280×720/10.24秒、结尾回环到0.02秒、无pageerror通过，记录 `exports/browser-validation.json`。首次固定等待500ms不足以等seek后回环，改为等待实际currentTime<1条件通过；不是修改视频或掩盖播放错误。本人实看 `exports/MP4-浏览器播放截图.png`，完整刀尖双脚可见。抽取输出0/28/32/508真实解码帧，合成 `exports/首尾与8到1解码证据.png`；八姿势联系表为 `exports/关键帧接触表.png`。
- 运行命令 `node tools/encode-mp4.cjs --fast`：按root催交先视频/参数/全解码，不导额外GIF。工具复用已安装Node/@napi-rs/canvas/FFmpeg，未安装/下载/改环境。已读HyperFrames入口，按明确现有sprite导出合同执行；HF usage由root检查，未虚称执行HF渲染。

独立QA负责视频逐帧4帧保持与姿势来源核对；用户已确认的八姿势未由技术重新裁决。比例/刀长艺术验收交root/用户；本报告不以参数通过证明自然度。未验手机或游戏内接入。
