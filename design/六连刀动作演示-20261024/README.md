# 六连刀连续动作演示

任务 COMBO6-DEMO-20261024。root生成16部件rig与最终验收；技术负责分件映射、连续骨架、合成、渲染和QC；美术提供动作合同并独立复核。只写本目录，旧横斩、game-v6、组记忆均未改。

## 交付与结构

`renders/六连刀连续动作演示-v1.mp4`：20秒，1280×720，30fps/600帧，含本地合成轻whoosh/impact，未用旁白或配乐。两轮3.8秒原速→0.45×一轮→原速一轮。主角约300px，右下约94px。

`index.html`、`scene.js`、`rig-config.json/js`为实际HyperFrames源码。没有独立AI姿态硬切或交叉淡化：手轨关键点先以两段IK求出肩肘角，连续Hermite曲线插值关节角后正向解腕；髋、胸、膝、头独立连续运动。刀与右手握点共用同一坐标，刀长123px固定。腰带重叠为一条，袖料盖住黑色孔端面，靴区从原图同源分裁以独立接地。头宽只在80–100%间变化，正背只切换头/躯干/披风，未镜像或旋转整个人。

六峰值遵循美术合同 .32/.81/1.35/1.97/2.60/3.43秒；第4向左后下劈，前足为轴、后足1.60–1.95秒做20px短步、10px抬足弧，落地后锁定，3.55–3.80末尾恢复。第5先深蹲再伸腿上挑，第6胸髋膝一起前折下沉，刀尖约触地并停顿.06秒。六招之间不回idle。

## 验证与复现

`qc/no-fx-continuous.mp4`为同源3.8秒无特效预览；`qc/no-fx-poses.png`为无debug关键姿态。`qc/final-contact-sheet.png`、`qc/final-turn-continuous-sheet.png`和`qc/final-slam-continuous-sheet.png`均从最终MP4解码：覆盖六峰值、1.55–2.21秒回身换步，以及2.55–3.51秒挑砸衔接，每.06秒采样。`qc/final-verification.json`和`qc/ffprobe.json`记录真实视频hash/尺寸/时长/音轨、骨长误差与刀长误差。

```powershell
& 'E:/Environment/media-runtime/Invoke-Media.ps1' -Tool Video -ToolArguments @('check','--json')
& 'E:/Environment/media-runtime/Invoke-Media.ps1' -Tool Video -ToolArguments @('render','--quality','delivery','--fps','30','--output','renders/六连刀连续动作演示-v1.mp4')
& 'E:/Program Files/nodejs/node.exe' final-qc.cjs
```

cached HyperFrames 0.8.114，实际截图捕获+硬件GPU。usage子命令不支持，额度unknown，未升级或安装。自动check不验证canvas内部的动作自然度与文字对比，须看真实抽帧/原速；root与美术负责最终接受。

## 边界

这是离线动作与反馈设计演示。六个虚拟训练靶位于各招真实连续刀尖轨迹的接触点，反馈在接触时刻后产生，未实现游戏碰撞、伤害、输入或战斗逻辑。没有真人、手机或游戏性能验证。2D分件转身和遮挡仍有平面感，不能声称等同逐帧手绘动画。
