# Contributing · 参与开发

Use a recent macOS SDK with the Apple Command Line Tools. Keep the app free of external dependencies. When changing behavior, add a failing regression test before the fix.

| Command | Purpose |
| --- | --- |
| `make test` | Synthetic call selection, permission states, failure recovery, real-time buffers, workflow checks |
| `make verify` | Tests plus universal app, bundle metadata, localization and signature |
| `make package` | Verify ZIP contents against the allowlist, extract and verify the signed app and checksum |
| `make check-hardware` | Optional local test with the default device, without starting audio IO |

For audio changes, check a real call with a separate player at a comfortable volume. Compare enabled and paused playback. Check hang-up, denied consent, a device change and sleep. Report only the macOS version, app type, output type and behavior. Avoid recording calls or sharing raw logs.

## Releasing

1. Update `VERSION` to a numeric three-part version and adjust both README examples. Run `make package` in a clean checkout.
2. After review and successful CI on `main`, create a matching tag such as `v1.0.0` on the latest commit using a maintainer account. Do not pre-create a release. A tag created by the default workflow token will not trigger a new workflow.
3. The release workflow tests and packages on macOS with read-only repository access. A separate job downloads the two files from that run, verifies the version, tag, branch tip and checksum, then creates the release. It has no checkout or Apple credentials. Do not move the tag or advance main during the run.
4. Check the release and verify the downloaded archive. These are ad hoc signed builds. Do not label them notarized.

The release workflow is intended for GitHub-hosted runners. Restrict creation of version tags to trusted maintainers. Keep actions pinned to full commit IDs. CI for pull requests has read-only access and does not publish.

## 中文说明

先写失败测试，再修改实现。执行 `make package` 验证测试、双架构构建、签名、ZIP 内容和校验和。修改音频功能后请用独立播放器对比通话时的启用与暂停效果，并检查挂断、拒绝授权、设备切换和休眠。不要上传通话录音或原始系统日志。

发布前同时更新 `VERSION` 和两份 README。主分支审查与 CI 通过后，由维护者给最新提交创建匹配的版本标签，例如 `v1.0.0`。不要预建 Release。工作流会在只读任务中打包，再由独立任务校验并发布。等待完成后，下载 ZIP 复核。发布包只有临时签名，未经过 Apple 公证。
