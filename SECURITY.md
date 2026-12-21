# Privacy and security · 隐私与安全

## What the app can access

- macOS grants system audio access to the application. This is a sensitive permission. While enabled and authorized, Yuanyin reads Core Audio process metadata to decide when to route playback. The app picker shows process names and IDs locally.
- The tap reads other playback on one device. Yuanyin excludes itself, detected input app families and the manually selected family. This filter uses sampled process metadata. It can miss separate helpers, audio during app transitions or the actual call if you select the wrong process. Other applications' sound, including private conversations, can be relayed.
- Automatic detection can mistake a recorder, streaming tool or audio mixer for a call. Manual mode accepts **any playing process**, even outside a call. It may stay active after hang-up if the app keeps output open. Use **Manual only** without a selection, pause or quit when in doubt.
- Audio is processed in memory. There is no microphone capture, audio file output, network client or telemetry. The only preferences the app writes are pause and manual-mode flags. macOS manages permission, optional login registration and its own system diagnostics. Revoke access in System Settings at any time.
- The app uses private system interfaces for ducking and checking/requesting consent. Only macOS grants access. A missing permission or unavailable required API prevents routing. If audio behaves unexpectedly, quit the app.

## Release trust

ZIPs contain locally signed universal apps, without Developer ID or notarization. A matching checksum checks integrity only. For stronger assurance review the tagged source and build it locally. Never disable Gatekeeper or System Integrity Protection for this app.

Use GitHub's **Security → Report a vulnerability** when available. Do not put sensitive details, personal paths, raw system logs, screenshots of app lists or recordings into public issues. If private reporting is unavailable, open a minimal issue asking for a private reporting channel.

## 中文摘要

系统音频权限允许应用访问本机播放的声音。启用且已授权时，原音读取音频进程状态，菜单中的应用名和进程编号只在本机显示。转发期间会排除自身、已识别的输入应用和手动指定的应用及相关进程。进程识别有误、应用切换或选错进程时，私人通话也可能被转发。

录音或直播软件也可能触发自动模式。手动模式允许指定任何播放进程，挂断后如果进程保持输出，转发也会持续。可清除选择、暂停、退出，或在系统设置撤销授权。

音频仅在内存中处理。应用不采集麦克风，不保存录音，不联网，不做遥测，只记住暂停和手动模式两个偏好。系统负责权限、登录项与自身诊断。原音使用未公开的音量及权限接口，缺少必要接口或授权时不启动转发。

发布包未经 Apple 公证。校验和只验证文件完整性。请保留系统安全保护，有疑虑时自行检查源码并构建。发现安全问题请优先使用 GitHub 私密报告功能。公开反馈请勿附原始系统日志、个人路径、进程列表截图或录音。
