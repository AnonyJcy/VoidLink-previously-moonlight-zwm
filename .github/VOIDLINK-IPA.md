# VoidLink iPhone 云编译

[VoidLink iOS IPA 工作流](https://github.com/AnonyJcy/VoidLink-previously-moonlight-zwm/actions/workflows/voidlink-ipa.yml) 从上游 `Integration` 的确定提交编译 iPhone ARM64 设备包。工作流位于默认分支 `ReadmeBranch`，Fork 的 `Integration` 随上游快进。每天北京时间 08:23 检查，只有应用源码或依赖等构建输入变动时才使用 macOS Runner。Actions 中的 **Run workflow** 可随时手动构建。

构建使用 GitHub 标准 `macos-26` Runner 与 Xcode 26.6，递归检出固定版本的子模块，并使用上游锁定的 Swift Package 版本。IPA 包含 VoidLink GPL-3.0 许可证、上游作者声明及 EasyTier LGPL-3.0 许可证。参考了 [PUEHMC 的设备归档与 IPA 打包流程](https://github.com/PUEHMC/VoidLink-Auto_Build)。

## 旁加载和功能

- IPA 使用 `iphoneos` ARM64，包含 EasyTier 的嵌入式 Framework，无 Apple 团队 ID、预置描述文件或代码签名。使用 AltStore Classic 导入后由个人 Apple 账号重签。
- EasyTier 走应用内无 TUN 的实现，内核要求 iOS 15 或更高版本，无 Network Extension、Personal VPN 或 App Groups entitlement。须同时重签其嵌入式 Framework。
- USB 直连使用兼容的 Foundation Sunshine 主机、主机侧 usbmux 与 iPhone 的环回端口。原有控制器配件协议及本地网络用途说明保留。
- 剪贴板和文件传输由 Foundation Sunshine 提供服务，iOS 侧分别使用系统粘贴权限和文稿选择器授权。
- Actions 验证设备架构、IPA 结构、签名状态及 EasyTier 入口。AltStore 安装与四项功能的运行依赖真机和相应主机环境。

## GitHub Releases

准备包含应用源码、子模块及依赖的对应源码和构建脚本的公开 `.tar.gz` 归档。仓库 Actions Variables 中的 `VOIDLINK_RELEASE_SOURCE_COMMIT` 是该归档对应的上游提交，`VOIDLINK_RELEASE_SOURCE_URL` 是公开 HTTPS 地址，`VOIDLINK_RELEASE_SOURCE_SHA256` 是归档的 64 位小写十六进制校验和。满足这些条件后运行工作流，即可自动创建以此上游提交为标签的 Release。Release 附 IPA、对应源码、SHA-256 校验和以及上游更新日志。

当前 EasyTier 清单列出了预编译内核的定制提交 `8af252570708b9c5775588693b3f9567e82e4f32`。公开发布完整 IPA 仍需要该内核的对应源码及构建配置。验证构建可选填 `recipient_certificate`，使用 Base64 DER 格式的 RSA 加密证书接收仅可由相应私钥解密的 Actions 资产。它与 Apple 签名证书独立。
