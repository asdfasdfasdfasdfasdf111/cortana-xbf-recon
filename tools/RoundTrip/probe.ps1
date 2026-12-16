$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.UI.Xaml.Markup.XamlBinaryWriter, Windows.UI.Xaml, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType=WindowsRuntime]

function TryWrite($xamlText, $provider) {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($xamlText)
    $in = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
    $dw = New-Object Windows.Storage.Streams.DataWriter($in)
    $dw.WriteBytes($bytes); $dw.StoreAsync() | Out-Null; $dw.DetachStream() | Out-Null; $in.Seek(0)
    $out = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
    $ins  = New-Object 'System.Collections.Generic.List[Windows.Storage.Streams.IRandomAccessStream]'
    $outs = New-Object 'System.Collections.Generic.List[Windows.Storage.Streams.IRandomAccessStream]'
    $ins.Add($in); $outs.Add($out)
    try { $null = [Windows.UI.Xaml.Markup.XamlBinaryWriter]::Write($ins, $outs, $provider); "WRITE OK size=$($out.Size)" }
    catch { "WRITE ERR: $($_.Exception.Message)" }
}

$minXaml = '<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"><TextBlock Text="hi"/></Grid>'
"--- null provider, minimal xaml"
TryWrite $minXaml $null

"--- csc provider"
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $csc /nologo /t:library /out:provider.dll /r:C:\Windows\System32\WinMetadata\Windows.UI.Xaml.winmd /r:C:\Windows\System32\WinMetadata\Windows.Foundation.winmd /r:System.Runtime.WindowsRuntime.dll tools\RoundTrip\provider.cs 2>&1 | Out-String | Write-Output
if (Test-Path provider.dll) {
    try {
        $asm = [Reflection.Assembly]::LoadFrom((Resolve-Path provider.dll).Path)
        $p = $asm.CreateInstance('NullProvider')
        "provider loaded: $($p.GetType().FullName)"
        "--- provider, minimal xaml"
        TryWrite $minXaml $p
    } catch { "LOAD ERR: $($_.Exception.Message)" }
} else { "provider.dll not built" }
