# Probe: which Storyboard attribute makes XamlBinaryWriter fail (line/pos only tells where).
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.UI.Xaml.Markup.XamlBinaryWriter, Windows.UI.Xaml, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.DataWriter, Windows.Storage.Streams, ContentType=WindowsRuntime]

$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$facade = Get-ChildItem 'C:\Program Files (x86)\Reference Assemblies\Microsoft\Framework\.NETFramework' -Directory -ErrorAction SilentlyContinue |
          Sort-Object Name -Descending | ForEach-Object { Join-Path $_.FullName 'Facades\System.Runtime.dll' } |
          Where-Object { Test-Path $_ } | Select-Object -First 1
$refs = @('C:\Windows\System32\WinMetadata\Windows.UI.Xaml.winmd','C:\Windows\System32\WinMetadata\Windows.Foundation.winmd','System.Runtime.WindowsRuntime.dll')
if ($facade) { $refs += $facade }
$cscArgs = @('/nologo','/t:library','/out:provider.dll') + ($refs | ForEach-Object { '/r:' + $_ }) + @('tools\RoundTrip\provider.cs','tools\RoundTrip\synthprovider.cs')
& $csc @cscArgs 2>&1 | Out-String | Write-Output
$asm = [Reflection.Assembly]::LoadFrom((Resolve-Path provider.dll).Path)
$nsFile = Join-Path (Get-Location) 'xmlns.txt'
if (-not (Test-Path $nsFile)) { [System.IO.File]::WriteAllLines($nsFile, [string[]]@()) }
$provider = $asm.GetType('SynthProvider').GetConstructor(@([string])).Invoke(@([string]$nsFile))

function TryWrite2($name, $xamlText) {
    try {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($xamlText)
        $in = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
        $dw = New-Object Windows.Storage.Streams.DataWriter($in)
        $dw.WriteBytes($bytes); $dw.StoreAsync() | Out-Null; $dw.DetachStream() | Out-Null; $in.Seek(0)
        $out = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
        $ins  = New-Object 'System.Collections.Generic.List[Windows.Storage.Streams.IRandomAccessStream]'
        $outs = New-Object 'System.Collections.Generic.List[Windows.Storage.Streams.IRandomAccessStream]'
        $ins.Add($in); $outs.Add($out)
        $r = [Windows.UI.Xaml.Markup.XamlBinaryWriter]::Write($ins, $outs, $provider)
        "$name size=$($out.Size) errLn=$($r.LineNumber) errPos=$($r.LinePosition)"
    } catch { "$name EXCEPTION $($_.Exception.Message)" }
}

$hdr = '<UserControl xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" xmlns:local="using:Cortana.UI.Views">'
$ftr = '</UserControl>'

function Res($name, $inner) {
    TryWrite2 $name ($hdr + "`n  <Grid x:Name=`"G`">`n    <Grid.Resources>`n" + $inner + "`n    </Grid.Resources>`n    <TextBlock Text=`"x`"/>`n  </Grid>`n" + $ftr)
}

Res 'L empty storyboard' '<Storyboard x:Key="S"/>'
Res 'M sb duration' '<Storyboard x:Key="S" Duration="0:0:0.05"/>'
Res 'N sb + DA bare' '<Storyboard x:Key="S"><DoubleAnimation/></Storyboard>'
Res 'O sb + DA duration' '<Storyboard x:Key="S"><DoubleAnimation Duration="0:0:0.05"/></Storyboard>'
Res 'P sb + DA to' '<Storyboard x:Key="S"><DoubleAnimation To="0"/></Storyboard>'
Res 'Q sb + DA targetname' '<Storyboard x:Key="S"><DoubleAnimation TargetName="G"/></Storyboard>'
Res 'R sb + DA targetprop' '<Storyboard x:Key="S"><DoubleAnimation TargetProperty="Opacity"/></Storyboard>'

exit 0
