# RUN-TACHI-PREVIEW-01 技术交接

项目 system-awakening-20261021；员工 technical-lead；2026-10-24；接收人 root，状态待接收。

当前候选为 `run-tachi-v3-grounded`。初版动作被独立QA判定FAIL；初版技术证据/GIF/截图完整保留在 `exports/before-v1/`，不作为动作合格依据。原v3导出与十轮运行证据另存 `exports/before-v3-grounded/`。root已实看v3联系表并授权接触脚对齐和窗口布局收紧，尚未表示自然度或用户最终验收通过。

## 最新接地与窗口验收

美术将主manifest切换为 `run-tachi-v3-grounded`，播放器未改sprite数据和播放逻辑；仅CSS限制画布显示最大高度并保持完整画布比例。`exports/grounded-validation.json` 实际确认当前revision/8帧/640ms、加载与播放正常且无pageerror或失败请求。原速/半速GIF及联系表已用新manifest重导出，原速实际FFprobe仍8帧各80ms；最新frame-validation明确grounded及新hash，全部alpha边界未碰画布。

实际Chrome 1265×712截图 `exports/连续预览-运行截图.png` 已本人实看：完整人物、刀尖和脚及原速/半速/播放按钮同屏。DOM实测舞台底519px、按钮底571px、帧序底620px，均在712px内；另03/07截图检查不同姿态画布未裁。未重复旧v3十轮测试，旧browser-validation.json仍明确记载v3 revision，不冒认为grounded证据。接地修正的动作自然度与完整连续视觉仍由root/QA决定。

## 交付

- 连续播放器：http://127.0.0.1:52014/ 。默认自动原速、面向右，8×80ms=640ms；可暂停/恢复、半速、双向逐帧、点选帧、开关地面参照。
- 启动：在项目根执行 `& 'E:/Program Files/nodejs/node.exe' 'design/奔跑连续预览-20261024/serve.cjs'`。随机可用端口由控制台打印；仅监听127.0.0.1，所有响应no-store。当前服务由exec session 31048保持。
- `exports/奔跑循环-原速.gif`、`exports/奔跑循环-半速.gif`、`exports/完整八帧联系表.png`、`exports/连续预览-运行截图.png`。
- `tools/preview-export.cjs` 从完整PNG合成素色背景，再用既有FFmpeg编码；`tools/preview-browser-check.cjs` 复用既有Playwright/Chrome作真实浏览器验证。

## 输入和实现边界

实际读取美术 `assets/run.json`，确认revision=`run-tachi-v3`，帧路径为 `v3/frames/run-01.png` 至08：512×512、8完整帧、固定anchor(256,460)、groundY460、80ms×8；输入文件SHA256逐项在 `exports/frame-validation.json`。运行时每次只drawImage一张完整sprite，不拆肢、独立缩放肢体、翻面、插帧或混帧；页面统一1.12倍显示。源图意图性上下起伏原样保留。

只写本任务index.html/preview.js/style.css/serve.cjs/tools/preview-*、exports/和本交接。未写assets、游戏版本或组内记忆；原59298游戏服务未动。

## 验证

v3实际Chrome 155.0.8059.85 headless，1280×1000：originalTenLoops.revision实际记录run-tachi-v3；原速实际循环10轮、实际显示历史含8→1；半速等待1350ms时动作时钟推进684.05ms；暂停250ms时clock不变；8→下一帧1、1→上一帧8、原速恢复、地面开关通过。pageerror=[]，requestfailed=[]；详见 `exports/browser-validation.json`。JS语法检查通过。

既有FFprobe实际核原速GIF8帧，各80ms，总640ms；导出命令无限循环。8源帧非透明范围均未碰512画布边，详见 `exports/frame-validation.json`。本人实看完整八帧联系表和运行截图：刀尖与靴子均在画布内，未发现播放器裁切。

首次按媒体统一入口尝试Python失败：其venv launcher指向已消失3.13.12。未改runtime/依赖；改用项目既有 `_tools/node_modules/@napi-rs/canvas`、Node22.15.1和runtime记录的FFmpeg9.0.1成功导出。

## 未验证与接收动作

代码和边界检查不证明动作自然、零脚滑或人体结构完全正确。连续视觉及8→1接缝交独立player-experience和root复核；手机、硬件性能、真人、游戏内接入未验证。本次不接入game-v7。root打开预览和原速GIF后决定是否可交用户观看。
