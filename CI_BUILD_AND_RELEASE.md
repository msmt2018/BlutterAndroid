# BlutterAndroid：Dart 版本构建、APK 打包与 CI 上传

## 1. 工作流入口

工作流：`.github/workflows/android-apk.yml`

触发方式：

- push 到 `main` 或本功能分支，且变更命中工作流路径过滤规则；
- GitHub Actions 页面手动执行 `Android APK (Dart runtime)`；
- 手动执行时可传入一个或多个 Dart 版本，例如 `3.3.4` 或 `3.3.4,3.4.0`。

默认构建版本为 Dart VM 3.3.4。该默认值用于本次版本适配和 CI 编译验证，不代表 APK 已包含仓库历史列出的所有 Dart 版本。要构建完整版本集合，必须在输入中显式提供完整版本列表；运行库数量、构建时间和 APK 大小会随版本数增加。

## 2. CI 环境

- Ubuntu 24.04 x86_64 runner；
- Temurin JDK 21；
- Python 3.11；
- Android SDK Platform 37.0、Build Tools 36.0.0；
- Android NDK r27c（27.2.12479018）；
- Android Gradle Plugin 9.1.1、Gradle 9.3.1、Kotlin Gradle Plugin 2.4.20（满足 API 37.0 的工具链兼容要求）；
- CMake、Ninja、GNU make/autotools；
- ICU 70.1 与 Capstone 4.0.2 源码归档使用仓库内的原始归档。

Dart SDK 不整体克隆。每个版本使用 Git sparse checkout，仅获取 `runtime`、`tools` 和 `third_party/double-conversion`。

## 3. 构建顺序

1. 安装 Java/Python/Android SDK/NDK。
2. 解包 ICU 与 Capstone 源码。
3. 构建 host ICU，再构建 Android ICU shared 库。
4. 构建 Android ARM64 Capstone。
5. 拉取所选 Dart SDK tag。
6. 运行 `patch_all_snapshot.py`。
7. 运行 `build_dartvm_bionic.py <versions...>`。
8. 运行 `build_blutter_bionic.py <versions...>`。
9. 运行 `build_jnilibs_bionic.py`，生成每版本 PIE 可执行文件和共享依赖。
10. 检查 ARM64 ELF、Android linker interpreter 和 NEEDED 项。
11. 运行 `build_apk.sh assembleDebug`。
12. 上传 APK、JNI runtime ZIP 和 SHA-256 清单为 GitHub Actions artifact。

## 4. 输出

默认单版本构建应生成：

```text
app/src/main/jniLibs/arm64-v8a/
├── libblutter_3_3_4.so
├── libcapstone.so
├── libicuuc.so
├── libicudata.so
├── libicui18n.so
└── libc++_shared.so
```

Actions artifact 包含：

- `BlutterAndroid-debug-<version>.apk`：CI debug 签名 APK；
- `blutter-jniLibs-arm64-v8a.zip`：当前构建版本的运行库及共享依赖；
- `SHA256SUMS.txt`：文件完整性校验。

该工作流上传的是 Actions artifact，不会自动创建 GitHub Release，也不会将二进制写入 Git。Release 发布应在运行时样本验证和签名配置完成后单独执行。

## 5. 本地构建

`build_apk.sh` 不再写死某台开发机的 JDK/SDK 路径。先配置：

```bash
export JAVA_HOME=/path/to/jdk-21
export ANDROID_HOME=/path/to/android-sdk
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export NDK="$ANDROID_HOME/ndk/27.2.12479018"
```

再执行：

```bash
./build_apk.sh assembleDebug
# 或使用已配置 signing.properties 的 release 签名：
./build_apk.sh assembleRelease
```

## 6. Dart 3.3.4 验收边界

CI 的成功意味着 Dart 3.3.4 的 Dart VM 静态库、Blutter ARM64 binary、JNI 依赖和 APK 构建链成功。它**不等同于**真实 Flutter 3.3.4 AOT 样本分析已经通过。

最终发布前仍需在真实设备上验证：

- App 能识别 Dart 3.3.4；
- 加载并执行 `libblutter_3_3_4.so`；
- snapshot 解析、Object Pool 解析与 ARM64 分析完整；
- `asm/`、`objs.txt`、`pp.txt`、Frida 模板均能正确生成；
- 输出与桌面版 Blutter 对同一样本的结果交叉核对。

## 7. 安全与凭据

- 不把 keystore、`signing.properties`、密码或私钥提交到仓库。
- CI 默认构建 debug APK；若要发布正式 release APK，应通过 GitHub Secrets 注入签名材料，并在单独的受控发布步骤中签名。
- 使用 `GITHUB_TOKEN` 的最小权限。当前工作流只需 `contents: read` 和 Actions artifact 上传，不申请仓库写权限。
