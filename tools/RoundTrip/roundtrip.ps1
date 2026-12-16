# Windows PowerShell 5.1 (WinRT projection) 版 round-trip：
# 用 Windows 自己的 Windows.UI.Xaml.Markup.XamlBinaryWriter 把 xaml/ 编回 XBF，跟 xbf/ 原文件比较。
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.UI.Xaml.Markup.XamlBinaryWriter, Windows.UI.Xaml, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.DataWriter, Windows.Storage.Streams, ContentType=WindowsRuntime]

function Await($WinRtTask, $ResultType) {
    $asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
        $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
    $asTask = $asTaskGeneric.MakeGenericMethod($ResultType)
    $netTask = $asTask.Invoke($null, @($WinRtTask))
    $netTask.Wait(-1) | Out-Null
    $netTask.Result
}

$root = (Get-Location).Path
$xamlRoot = Join-Path $root 'xaml'
$xbfRoot  = Join-Path $root 'xbf'
$files = Get-ChildItem -Path $xamlRoot -Recurse -Filter *.xaml | Sort-Object FullName
$exact = 0; $diff = 0; $err = 0
foreach ($f in $files) {
    $rel = $f.FullName.Substring($xamlRoot.Length).TrimStart('\')
    $origPath = Join-Path $xbfRoot ($rel -replace '\.xaml$', '.xbf')
    try {
        $text = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
        $in  = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
        $dw  = New-Object Windows.Storage.Streams.DataWriter($in)
        $dw.WriteBytes($bytes)
        Await ($dw.StoreAsync()) ([uint32]) | Out-Null
        $dw.DetachStream() | Out-Null
        $in.Seek(0)

        $out = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
        $ins  = New-Object 'System.Collections.Generic.List[Windows.Storage.Streams.IRandomAccessStream]'
        $outs = New-Object 'System.Collections.Generic.List[Windows.Storage.Streams.IRandomAccessStream]'
        $ins.Add($in); $outs.Add($out)
        $null = [Windows.UI.Xaml.Markup.XamlBinaryWriter]::Write($ins, $outs, $null)

        $origLen = if (Test-Path $origPath) { (Get-Item $origPath).Length } else { -1 }
        $same = ($out.Size -eq $origLen)
        if ($same) { $exact++ } else { $diff++ }
        "RT $rel produced=$($out.Size) orig=$origLen sameSize=$same"
    } catch {
        $err++
        "RT $rel EXCEPTION: $($_.Exception.Message)"
    }
}
"TOTAL=$($files.Count) same=$exact diff=$diff err=$err"
