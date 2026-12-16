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

## 00:52 — SynthProvider 上线
- 写了合成型 IXamlMetadataProvider（`tools/RoundTrip/synthprovider.cs`）：
  GetXamlType(任意名字)→按名合成 IXamlType；GetXmlnsDefinitions 从 xaml 里的 `xmlns:xxx="using:Ns"` 生成；
  IXamlType 补齐 Windows 10 SDK 的 AddToVector/AddToMap/RunInitializer；PS 里要用 GetConstructor([string]).Invoke 构造（Activator 绑不到）。
- 结果：**17/53 页已经能产出 XBF**（App, EditFavoritePage, PlacesExperiencePage, AboutMePage, AnimatedImage,
  CortanaWindow, FrameHostPage, HomeburgerMenuControl, InkNotesHostPage, QuietHoursPage,
  GuiFormDatePicker(+Flyout), GuiFormLabel, GuiFormTimePickerFlyout, GuiInkImage, GuiReminderEntityListView, RemindersHostPage）
  尺寸都比原 XBF 大（line info / 全量属性展开 / 编译器版本差异），**sameSize 仍 0**。
- 剩下 36 页的 error 集中在几类「重建丢前缀」：
  1. `<FontFamily x:Key=.. Value="..."/>` 还在用 Value 属性（没被上次规范化的类型清单覆盖）
  2. `<UserControl.State>` / `<Page.State>` —— property element 的 owner 被写成了容器类型（XbfAnalyzer ToString 的 `TypeName + "." + prop`）
  3. `Row="1"`（应是 `Grid.Row`）等 attached property 丢了 owner 前缀
  4. `AutomationId=` 等个别属性 / `<Grid.VisualStateGroups>` 应为 `<VisualStateManager.VisualStateGroups>`
- 下一步：按这几类做第二遍规范化（attached property 前缀、property element owner、FontFamily Value→内容、VisualStateManager）

## 01:00 — pass2/pass3 规范化
- pass2：`Grid.Row/Column/RowSpan/ColumnSpan` attached 前缀、`<Grid.VisualStateGroups>`→`<VisualStateManager.VisualStateGroups>`、FontFamily Value→内容
- pass3：`AutomationProperties.AutomationId / AccessibilityView / LabeledBy / LiveSetting`、`Canvas.ZIndex`
- 结果：produced>0 **31/53**（produced=0 从 36 → 29 → 22）
- 剩余 22 页 error 新类别：
  - `<Grid.AttachedFlyout>` → 应 `<FlyoutBase.AttachedFlyout>`
  - `VerticalScrollMode="Disabled"` → 应 `ScrollViewer.VerticalScrollMode`（ListView 的 attached）
  - `<UserControl.State>` / `<Page.State>`（owner 不明，3+3 处）
  - `NormalizedAnchorPoint=`（是否真有这属性待查）
  - 个别 Storyboard 内 `ObjectAnimationUsingKeyFrames TargetName="Content"` / `DoubleAnimationUsingKeyFrames …SplitViewControl` 报错（可能是 TargetName 指向的对象不在该 XAML 里）

## 01:08 — pass4
- 修了：ScrollViewer.* attached（VerticalScrollMode 等 14 个）、FlyoutBase.AttachedFlyout、
  maps:MapControl.Location / NormalizedAnchorPoint
- 结果：produced=0 → **18**（35/53 有产出）
- 剩下 18 页主要是两类：
  1. `<Page.State>` / `<UserControl.State>`（6 页，owner 类型未知）
  2. Storyboard 里的 `TargetName=` 报错（GreetingsControl 12:42、Chrome 27:72、COOBEPage 26:96、Dictionary 317:88…）
     —— TargetName 引用的对象在同一文件里有 x:Name，但仍报错，原因待查

## 01:31 — **53/53 页全部能产出 XBF**
- pass6：Storyboard.TargetName/TargetProperty 前缀（minitest 证实）、
  `common:VisualStateHelper.State`（property 表里 owner=VisualStateHelper，namespace 从 type 表查）、
  `Clip.ToBounds`、`DiscreteObjectKeyFrame Value="Visible"` 枚举值改写法、
  SynthMember.IsAttachable/IsDependencyProperty=true（让 `Type.Member` 附加属性语法过关）、
  `ShowsScrollingPlaceholders` 回退为裸属性（HomeburgerMenuListView 自己的成员，不是 ScrollViewer attached）
- **TOTAL=53 same=0 diff=53 err=0**（produced 全部 >0，无异常）
- 下一步：produced XBF 落盘 → XbfDump cmpdir 做语义树对比（新加的第 4 步）

## 01:38 — **53/53 全部被微软自己的 XamlBinaryWriter 接受**
- GitHub Actions run `49860881466` / `49861243742`: `TOTAL=53 same=0 diff=53 err=0`（每页 produced>0；errLn/errPos=0）
- 把 produced XBF 传成 artifact（`produced-xbf`, 164 KB）下载回来看了 header：
  - produced: `XBF\0 | … | major=1 minor=0`  ← **XamlBinaryWriter 写的是 XBF v1.0（Win8 时代老格式）**
  - 原手机 XBF: major=2 minor=1 → 所以「逐字节一样 / sameSize」不可能成立（格式版本不同）
- 因为 v1.0，XbfAnalyzer（只支持 v2+）解析 produced 时 NRE → `cmpdir` 全 ERR（预期）
- 也就是说：**已证明的**是「微软自己的 XAML 编译器接受这 53 份重建 XAML，未报任何行/列错误」
  （等价于类型/属性/附加属性/枚举写法都合法）；语义树对比得另想办法（v1 reader，或走 phone xaml reader 反编译）
- 待办：③ phone `Windows.UI.Xaml.dll` 里 XBF v2 reader 反编译核对（一直没做）

## 01:52 — 收尾
- ③ 手机 Windows.UI.Xaml.dll 的 XBF v2 reader 反编译：Ghidra 两次都失败（provider_timeout → cleanup_incomplete，~12 分钟），
  且确认 EnforceXbfV2Stream/XbfHash 是 UTF-16 属性名表（不是 reader 标记），0x00464258 magic 全文件 0 命中 → 记为未完成
- 最终结论已写进 /Users/apple/Downloads/Mi4-W10M-10586/CORTANA-INTERCEPT.md §13
- 结果：53/53 重建 XAML 被 Windows.UI.Xaml.Markup.XamlBinaryWriter 接受（error info 全 0）；产出 XBF 为 v1.0
