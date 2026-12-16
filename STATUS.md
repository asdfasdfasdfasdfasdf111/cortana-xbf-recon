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

## 00:47 进展
- 打出 error info 后定位到两类问题并修了第一类：
  - `Value="…"` 写法的基元资源 (`<Double Value="0.4"/>`, `<Thickness Value="0"/>`, `<Color …>`) →
    规范化成 `<x:Double>0.4</x:Double>` / `<Thickness>0</Thickness>` / `<Color>#FF999999</Color>`（60 行 6 文件）
- 规范化后 error 位置往后跳了（说明有效），新 error 是 **自定义类型无法解析**：
  `common:StringToVisibilityConverter` / `userControls:SearchResultCompactCard` /
  `userControls:FavoriteAddEditForm` / `Grid.VisualStateGroups` 等 → 因为传的是 NullProvider
  (所有 GetXamlType 都返回 null)。
- 下一步：写一个能返回 **合成 IXamlType/IXamlMember** 的 IXamlMetadataProvider（按名字合成：
  FullName=全名, IsConstructible=true, IsCollection/IsDictionary 按名字/后缀猜,
  GetMember(name) 返回合成 IXamlMember）→ 让 XamlBinaryWriter 能把自定义类型也编出 XBF。
- 待办：① 该 provider；② produced vs orig 语义树对比（XbfDump）；③ 手机 Windows.UI.Xaml.dll 的 reader 反编译。
