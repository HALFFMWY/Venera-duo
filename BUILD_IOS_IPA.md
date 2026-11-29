# 如何把本工程变成可签名的 IPA

## 为什么现在导入失败

签名工具（轻松签、全能签、爱思等）只接受**已经编译好的 App 包**，目录必须是：

```
Payload/
└── Runner.app/
    ├── Runner
    ├── Info.plist
    ├── App.framework/
    └── ...
```

当前 `Venera-Next` 是 **Dart 源码工程**：

```
Venera-Next/
├── lib/        ← Dart 源码
├── ios/        ← Xcode 工程
├── packages/
└── pubspec.yaml
```

把源码文件夹压缩后改名成 `.ipa`，里面没有 `Payload/Runner.app`，所以会提示“未识别到 Payload 或 .app 应用包结构”。改名不会触发编译。

## 方案一：先安装官方编译版（不包含折叠屏改造）

`Downloads/VeneraNext-ios-1.18.5+254.zip` 已经是正确结构，直接把后缀改成 `.ipa` 就能导入签名工具：

```text
VeneraNext-ios-1.18.5+254.zip  →  VeneraNext-ios-1.18.5+254.ipa
```

注意：这个版本没有本次折叠屏适配。

## 方案二：在 macOS 上构建（含折叠屏改造）

需要：macOS + Xcode 16.4 + Flutter 3.41.4 + Rust。

```bash
cd Venera-Next
bash tool/build_ios_unsigned_ipa.sh
```

产物：

```
build/ios/iphoneos/VeneraNext-ios.ipa
```

把这个文件导入签名工具，用你的证书重签即可。

## 方案三：用 GitHub Actions 云端构建（没有 Mac 时）

已准备好适合直接上传的源码包（`pubspec.yaml` 位于压缩包根目录）：

```
Desktop/Venera-Next-repo-root.zip
```

1. 新建一个 GitHub 仓库，把压缩包**解压后的全部内容**放到仓库根目录并提交。
   - 根目录应该能直接看到 `pubspec.yaml`、`lib/`、`ios/`。
2. 打开仓库的 **Actions → 构建未签名 iOS IPA → Run workflow**。
3. 等待约 15–30 分钟，下载 `VeneraNext-ios-unsigned` 产物。
4. 解压得到 `.ipa`，导入签名工具重签。

对应工作流已放在：

```
.github/workflows/build-ios-unsigned.yml
```

上游原本的 `.github/workflows/build.yml` 也有完整 iOS 构建作业，可以二选一。

## 常见问题

- **Windows 能不能直接打出 IPA？** 不能。iOS 编译依赖 Xcode，只能运行在 macOS；Windows 只能做 Dart 静态分析和单元测试。
- **能不能在已编译的 .app 里直接改 Dart 代码？** 不能。Flutter Release 的 `App.framework/App` 是 AOT 机器码，改不了业务逻辑，必须重新编译。
- **签名失败/闪退？** 确认使用的是未签名 IPA，用你自己的证书重签；Bundle ID 默认是 `com.github.cyrilpeng.veneranext`，如果证书冲突可在 Xcode 或签名工具里改。
