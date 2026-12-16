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

$sF = $hdr + @'
  <Grid x:Name="G">
    <Grid.Resources>
      <x:String x:Key="S">hi</x:String>
    </Grid.Resources>
    <TextBlock Text="x"/>
  </Grid>
'@ + $ftr
TryWrite2 'F stringres' $sF

$sG = $hdr + @'
  <Grid x:Name="G">
    <Grid.Resources>
      <SolidColorBrush x:Key="B" Color="Red"/>
    </Grid.Resources>
    <TextBlock Text="x"/>
  </Grid>
'@ + $ftr
TryWrite2 'G brushres' $sG

$sH = $hdr + @'
  <Grid x:Name="G">
    <Grid.Resources>
      <Storyboard x:Key="S">
        <DoubleAnimation TargetName="G" TargetProperty="Opacity" Duration="0:0:0.05" To="0"/>
      </Storyboard>
    </Grid.Resources>
    <TextBlock Text="x"/>
  </Grid>
'@ + $ftr
TryWrite2 'H storyboard direct child' $sH

$sJ = $hdr + @'
  <Grid x:Name="G">
    <VisualStateManager.VisualStateGroups>
      <VisualStateGroup x:Name="VGS">
        <VisualState x:Name="V">
          <VisualState.Storyboard>
            <Storyboard>
              <DoubleAnimation TargetName="G" TargetProperty="Opacity" Duration="0:0:0.05" To="0"/>
            </Storyboard>
          </VisualState.Storyboard>
        </VisualState>
      </VisualStateGroup>
    </VisualStateManager.VisualStateGroups>
    <TextBlock Text="x"/>
  </Grid>
'@ + $ftr
TryWrite2 'J visualstate direct child' $sJ

$sK = $hdr + @'
  <Grid x:Name="G">
    <Grid.Resources>
      <local:MyThing x:Key="T"/>
    </Grid.Resources>
    <TextBlock Text="x"/>
  </Grid>
'@ + $ftr
TryWrite2 'K custom resource type' $sK

exit 0
