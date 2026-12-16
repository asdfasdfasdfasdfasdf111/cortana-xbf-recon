$ErrorActionPreference = 'Continue'
"--- WinMetadata files ---"
Get-ChildItem 'C:\Windows\System32\WinMetadata' | ForEach-Object { "WM: $($_.Name)" }

Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.UI.Xaml.Markup.XamlBinaryWriter, Windows.UI.Xaml, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType=WindowsRuntime]

$code = @'
using System;
using Windows.UI.Xaml.Markup;

public sealed class NullProvider : IXamlMetadataProvider
{
    public IXamlType GetXamlType(Type type) { return null; }
    public IXamlType GetXamlType(string fullName) { return null; }
    public XmlnsDefinition[] GetXmlnsDefinitions() { return new XmlnsDefinition[0]; }
}
'@
try {
    $refs = @(
      'C:\Windows\System32\WinMetadata\Windows.UI.Xaml.winmd',
      'C:\Windows\System32\WinMetadata\Windows.Foundation.FoundationContract.winmd'
    ) | Where-Object { Test-Path $_ }
    Add-Type -TypeDefinition $code -ReferencedAssemblies $refs -ErrorAction Stop
    "ADDTYPE OK"
    $p = New-Object NullProvider
    "provider: $($p.GetType().FullName)"
    $xaml = '<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"><TextBlock Text="hi"/></Grid>'
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($xaml)
    $in = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
    $dw = New-Object Windows.Storage.Streams.DataWriter($in)
    $dw.WriteBytes($bytes)
    $dw.StoreAsync() | Out-Null
    $dw.DetachStream() | Out-Null
    $in.Seek(0)
    $ins  = New-Object 'System.Collections.Generic.List[Windows.Storage.Streams.IRandomAccessStream]'
    $outs = New-Object 'System.Collections.Generic.List[Windows.Storage.Streams.IRandomAccessStream]'
    $out = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
    $ins.Add($in); $outs.Add($out)
    try { $r = [Windows.UI.Xaml.Markup.XamlBinaryWriter]::Write($ins, $outs, $p); "WRITE OK size=$($out.Size)"; $r | Format-List | Out-String | Write-Output }
    catch { "WRITE ERR: $($_.Exception.Message)" }
} catch {
    "ADDTYPE ERR: $($_.Exception.Message)"
}
