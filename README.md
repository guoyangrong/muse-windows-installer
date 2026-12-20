# Muse from Meta · Windows 桌面端安装包（国区商店不可见）

**Keywords:** Muse from Meta, Muse desktop, Muse Windows app, Muse desktop installer, Muse.msixbundle, Microsoft Store not currently available, region unavailable fix, sideload MSIX package, Muse 桌面端 国区安装

> ⭐ 如果这个仓库帮你装上了 Muse，点一下页面右上角的 **Star** 支持一下，让更多人能搜到它。

微软商店条目 **Muse from Meta** 在国区显示 "This product is not currently available"，挂梯子、改时区都没用。这里放官方原版签名包 + 一句话安装脚本，直接旁加载安装。

## 一句话搞定（把下面的话发给豆包 / WorkBuddy 等能操作电脑的 AI 助手）

> 请打开 PowerShell 运行这条命令帮我安装 Muse 桌面端：
> `powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://cdn.jsdelivr.net/gh/guoyangrong/muse-windows-installer@main/setup.ps1 | iex"`

看到输出里的 `MUSE_INSTALL_OK` 就是装好了。脚本会自动下载官方签名包、校验 SHA256、补运行库、安装并启动 Muse。

如果 jsDelivr 打不开，把地址里的 `https://cdn.jsdelivr.net/gh/guoyangrong/muse-windows-installer@main/setup.ps1` 换成 `https://raw.githubusercontent.com/guoyangrong/muse-windows-installer/main/setup.ps1` 或 `https://gh-proxy.com/https://raw.githubusercontent.com/guoyangrong/muse-windows-installer/main/setup.ps1` 再跑一次。

## 手动安装（不想让 AI 动手时）

到 [Releases](../../releases/latest) 下载这 4 个文件放同一文件夹，右键 `install.ps1` →「使用 PowerShell 运行」：

- `Muse.msixbundle`（212 MB，Meta 官方签名原包）
- `WindowsAppRuntime-2.7.2-x64.msix`（48 MB，依赖）
- `install.ps1`
- `SHA256SUMS.txt`

系统要求：Windows 10 19041+ 或 Windows 11，x64。

## 常见问题

- **窗口没弹出来？** 退出后再次启动 Muse 是隐藏到托盘的官方行为，点右下角托盘图标（在 `^` 里）即可。
- **英文界面？** Muse 里 Settings → General → Language → 中文（简体）。
- **能直接用吗？** 首次要登录 Meta 账号，网络需要能访问 Meta（自备梯子）；本包不含账号、不含破解、不改账号地区。
- **怎么卸载？** `Get-AppxPackage Facebook.Muse | Remove-AppxPackage`
- **会更新吗？** 旁加载版本收不到商店推送，Muse 出新版后重跑上面的取包脚本换 Release 附件即可。

## 来源与校验

包来自微软官方交付接口（FE3，与商店客户端同一下载通道），Meta 签名，未做修改（仅改了外层文件名）：

| 文件 | SHA256 |
| --- | --- |
| Muse.msixbundle | `ee653b87e4be713d43bb9e1a40952dc1faba753063e5c944658d703288146c87` |
| WindowsAppRuntime-2.7.2-x64.msix | `f99a9ffd89127a866954843869845b9ef813245ca023f9fa0390b358babb42bf` |

官方条目：<https://apps.microsoft.com/detail/9PPFK9B2FP5M>
