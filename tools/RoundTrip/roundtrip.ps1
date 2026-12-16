# Windows PowerShell 5.1 (WinRT projection) 版 round-trip：
# 用 Windows 自己的 Windows.UI.Xaml.Markup.XamlBinaryWriter 把 xaml/ 编回 XBF，跟 xbf/ 原文件比较。
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.UI.Xaml.Markup.XamlBinaryWriter, Windows.UI.Xaml, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.DataWriter, Windows.Storage.Streams, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.DataReader, Windows.Storage.Streams, ContentType=WindowsRuntime]

# ---- build + load minimal IXamlMetadataProvider (csc, .NET Framework + WinMD) ----
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$facade = Get-ChildItem 'C:\Program Files (x86)\Reference Assemblies\Microsoft\Framework\.NETFramework' -Directory -ErrorAction SilentlyContinue |
          Sort-Object Name -Descending | ForEach-Object { Join-Path $_.FullName 'Facades\System.Runtime.dll' } |
          Where-Object { Test-Path $_ } | Select-Object -First 1
$refs = @('C:\Windows\System32\WinMetadata\Windows.UI.Xaml.winmd','C:\Windows\System32\WinMetadata\Windows.Foundation.winmd','System.Runtime.WindowsRuntime.dll')
if ($facade) { $refs += $facade }
$cscArgs = @('/nologo','/t:library','/out:provider.dll') + ($refs | ForEach-Object { '/r:' + $_ }) + @('tools\RoundTrip\provider.cs','tools\RoundTrip\synthprovider.cs')
& $csc @cscArgs 2>&1 | Out-String | Write-Output
$asm = [Reflection.Assembly]::LoadFrom((Resolve-Path provider.dll).Path)
$nsLines = New-Object System.Collections.Generic.HashSet[string]
Get-ChildItem xaml -Recurse -Filter *.xaml | ForEach-Object {
  $t = [System.IO.File]::ReadAllText($_.FullName)
  [regex]::Matches($t, 'xmlns:[A-Za-z0-9_]+="using:([^"]+)"') | ForEach-Object {
    $v = 'using:' + $_.Groups[1].Value
    [void]$nsLines.Add($v + '|' + $_.Groups[1].Value)
  }
}
[System.IO.File]::WriteAllLines((Join-Path (Get-Location) 'xmlns.txt'), [string[]]$nsLines)
"xmlns entries: $($nsLines.Count)"
$nsFile = Join-Path (Get-Location) 'xmlns.txt'
$ctor = $asm.GetType('SynthProvider').GetConstructor(@([string]))
$provider = $ctor.Invoke(@([string]$nsFile))
"provider: $($provider.GetType().FullName)"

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
        $r = [Windows.UI.Xaml.Markup.XamlBinaryWriter]::Write($ins, $outs, $provider)

        if ($out.Size -gt 0) {
            $out.Seek(0) | Out-Null
            $dr = New-Object Windows.Storage.Streams.DataReader($out)
            $null = Await ($dr.LoadAsync([uint32]$out.Size)) ([uint32])
            $buf = New-Object byte[] $out.Size
            $dr.ReadBytes($buf)
            $dest = Join-Path (Join-Path (Get-Location) 'out') ($rel -replace '\.xaml$', '.xbf')
            $dd = Split-Path $dest -Parent
            if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
            [System.IO.File]::WriteAllBytes($dest, $buf)
        }
        $origLen = if (Test-Path $origPath) { (Get-Item $origPath).Length } else { -1 }
        $same = ($out.Size -eq $origLen)
        if ($same) { $exact++ } else { $diff++ }
        "RT $rel produced=$($out.Size) orig=$origLen sameSize=$same errLn=$($r.LineNumber) errPos=$($r.LinePosition) inIdx=$($r.InputStreamIndex)"
    } catch {
        $err++
        "RT $rel EXCEPTION: $($_.Exception.Message)"
    }
}
"TOTAL=$($files.Count) same=$exact diff=$diff err=$err"
