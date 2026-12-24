# 汉化 / Localization (zh-CN) —— 非侵入式设计

这个目录是 OpenDriverUpdater 的简体中文汉化包。**仓库里不改动任何上游源文件**：上游的 XAML、C#、csproj 在 git 里保持原样，汉化只在**构建时**由脚本应用到工作区（比如 GitHub Actions 的 checkout 目录）里。

```
tools/l10n/
├── en-US.json          英文文案（键 → 英文）
├── zh-CN.json          简体中文文案（键 → 中文，和 en-US.json 键一一对应）
├── patches/
│   └── zh-CN.patch     对 App 源文件的补丁：加 x:Uid、把硬编码英文换成 Loc 调用
├── overlay/
│   └── Loc.cs          新增的 C# 辅助类（运行时读 .resw 资源）
├── apply-l10n.ps1      构建前应用汉化：打补丁 + 放 Loc.cs + 生成 .resw + 校验
├── sync-resw.ps1       由 json 生成 Strings/<lang>/Resources.resw
├── verify.ps1          校验翻译键、x:Uid、Loc 调用是否一致
└── README.md
```

构建时 `apply-l10n.ps1` 会依次：

1. `git apply tools/l10n/patches/zh-CN.patch`（给 XAML 加 `x:Uid`、给 C# 加 `Loc.Get/Format` 调用、csproj 加 `DefaultLanguage=en-US`）；
2. 复制 `overlay/Loc.cs` 到 `src/OpenDriverUpdater.App/Localization/`；
3. 由 `en-US.json` / `zh-CN.json` 生成 `src/OpenDriverUpdater.App/Strings/<lang>/Resources.resw`；
4. 运行 `verify.ps1` 检查所有 `x:Uid` 和 `Loc.*` 键都有对应资源。

这些改动只存在于 CI 的工作区，不会被提交，也不会影响 `git fetch upstream && git merge upstream/main`。

## 从上游同步

本 fork 相对上游只多了两类**新文件**：`.github/workflows/build-zh-cn.yml` 和 `tools/l10n/**`，没有修改任何上游文件，所以同步不会冲突：

```powershell
git fetch upstream
git merge upstream/main      # 或 git rebase upstream/main
git push origin main
```

> 注意：上游自带的 `.github/workflows/build.yml` 在 fork 设置里用 GitHub API 禁用了（文件本身保持原样），否则推送时会自动跑上游的构建。如果上游新增工作流并自动触发，也需要在 fork 的 Actions 页面里禁用。
>
> 同步后如果上游改了 `zh-CN.patch` 涉及的文件，`apply-l10n.ps1` 会明确报错 `The localization patch does not apply to this source tree`。此时把上游新代码合到一条分支上重新生成补丁（见下），不需要解任何冲突。

## 修改翻译文案

只改 `tools/l10n/zh-CN.json`（新键同时在 `en-US.json` 加英文），不用动源码，也不需要提交 `.resw`（它在构建时生成）。

## 新增/更新补丁

当你需要汉化上游新加的界面文字时：

1. 在工作区运行 `./tools/l10n/apply-l10n.ps1`，让当前补丁先应用上；
2. 直接在 `src/OpenDriverUpdater.App/` 里做汉化修改（参照现有模式：XAML 加 `x:Uid` + 保留英文原文，C# 用 `Loc.Get/Format`，逻辑判断用资源键而不是翻译后的文本）；
3. 只针对这些文件重新导出补丁（不要把 `Localization/` 和 `Strings/` 包含进去）：

   ```powershell
   git diff -- src/OpenDriverUpdater.App \
     ':!src/OpenDriverUpdater.App/Localization' \
     ':!src/OpenDriverUpdater.App/Strings' > tools/l10n/patches/zh-CN.patch
   ```

   注意补丁文件要保持 LF 换行（CI 上用 `git apply --ignore-whitespace`，CRLF 也能应用）。
4. 把新文案加入 `zh-CN.json` / `en-US.json`；
5. 恢复工作区（`git checkout -- src` 并删除生成的 `Localization/`、`Strings/`），再在干净树上跑一次 `apply-l10n.ps1` 验证。

## 手动测试（本地）

```powershell
# 应用到当前工作区（会改动工作区文件，仅用于测试）
powershell -ExecutionPolicy Bypass -File tools/l10n/apply-l10n.ps1

# 还原
powershell -ExecutionPolicy Bypass -File tools/l10n/apply-l10n.ps1 -Revert
```

## 语言回退规则

- 默认语言（`DefaultLanguage`）是 `en-US`，非中文系统显示英文。
- 简体中文系统（系统显示语言为 `zh-CN`）显示 `zh-CN` 资源。非打包（unpackaged）WinUI 3 应用按**系统显示语言**匹配资源，不读取"首选语言列表"。
- 资源缺失时：XAML 回退到标签里保留的英文原文；C# 会显示键名（`verify.ps1` 会拦住这种情况）。
