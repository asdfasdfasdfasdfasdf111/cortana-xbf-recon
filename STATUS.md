# Status (2026-12-17 00:50 +08)

## 已通
- GitHub Actions `windows-latest` 上成功调到微软自己的
  `Windows.UI.Xaml.Markup.XamlBinaryWriter.Write(IList<IRandomAccessStream>, IList<IRandomAccessStream>, IXamlMetadataProvider)`
  （用 Windows PowerShell 5.1 的 WinRT 投影）。
- 但必须先给一个 `IXamlMetadataProvider`（传 null → E_INVALIDARG "The parameter is incorrect"）。
  做法：`csc.exe`（.NET Framework 4.x，`/r:` WinMetadata 的 `Windows.UI.Xaml.winmd` + `Windows.Foundation.winmd`
  + `Facades\System.Runtime.dll`）编出 `NullProvider : IXamlMetadataProvider`，
  `[Reflection.Assembly]::LoadFrom` 后在 PS 里传进去。
  → 最小 XAML 写成功（713 字节 XBF）。

## 53 个页面的 round-trip（第一次带 provider）
- 一部分出字节：App.xaml(617 vs 原 443)、PlacesExperiencePage(1717 vs 913)、AnimatedImage(1488 vs 871) …
- 多数 produced=0（Write 没写出来，返回的 XamlBinaryWriterErrorInformation 还没打）
- 尺寸与原 XBF 不同（line info / 编译顺序 / 版本差异，符合预期）

## 下一步
1) 打出 XamlBinaryWriter 返回的 error info（LineNumber/LinePosition）看报错原因；
2) 用 XbfDump（XbfAnalyzer）解析 produced 的 XBF，和 xbf/ 的解析结果做「语义树对比」；
3) 仍要做的 ①：手机 `Windows.UI.Xaml.dll` 的 XBF v2 reader 反编译验证（Ghidra 任务被 kill，尚未完成）。
