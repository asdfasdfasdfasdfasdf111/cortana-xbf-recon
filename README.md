# cortana-xbf-recon

Windows 10 Mobile 10586 · `Microsoft.Windows.Cortana 1.6.1.52` 的 **XBF 2.1 → XAML 重建** 与
「源码级」验证。

## 这是什么

| 目录 | 内容 |
|---|---|
| `xbf/` | 从手机镜像（`MainOS\Windows\SystemApps\Microsoft.Windows.Cortana_cw5n1h2txyewy`）原样抽出的 **53 个 XBF**（编译态 XAML） |
| `xaml/` | 用 XBF v2 读取器把上面这些 XBF **反解出来的 XAML**（1.2 MB，含 VisualState / Storyboard） |
| `tools/XbfDump/` | 批量 XBF → XAML 的控制台工具（引擎来自 `misenhower/XbfAnalyzer`，Apache-2.0） |
| `tools/RoundTrip/` | 用 **Windows 自己的** `Windows.UI.Xaml.Markup.XamlBinaryWriter` 把 `xaml/` 重新编译成 XBF，再跟 `xbf/` 逐字节对比 |
| `.github/workflows/xbf-roundtrip.yml` | 在 **windows-latest** runner 上跑上面那步 |

## 为什么

`xaml/` 是第三方 XBF 读取器（XbfAnalyzer）产出的 **假设**，不是权威。
为了「源码级」确认，拿 **微软自己的 XAML 编译器** `XamlBinaryWriter`（在 `Windows.UI.Xaml.dll` 里）
把重建的 XAML 编回 XBF，与原 XBF 逐字节对比：

- **exact = 53** ⇒ 微软自己的实现认可这份重建（源码级）。
- diff 的话看是哪里差（line info 之类的 `LineInfoAbsolute` 肯定要重新生成，故未必逐字节一致）。

## 本地跑

```
dotnet run --project tools/XbfDump/XbfDump.csproj -c Release -- xbf/Views/SearchBoxControl.xbf xaml
```

Windows 上：

```
dotnet run --project tools/RoundTrip/RoundTrip.csproj -c Release -- .
```

## 出处 / License

- XBF、XAML 来源于 Microsoft 的 Windows 10 Mobile 10586 镜像（`Microsoft.Windows.Cortana_cw5n1h2txyewy`）。
- `tools/XbfDump/Xbf/*` 来自 https://github.com/misenhower/XbfAnalyzer （Apache License 2.0）。
- 本仓库：Apache License 2.0（见 `LICENSE`）。
