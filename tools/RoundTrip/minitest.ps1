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

$sv = [Windows.UI.Xaml.Controls.ScrollViewer, Windows.UI.Xaml, ContentType=WindowsRuntime]
$sv.GetProperties() | Where-Object { $_.Name -like '*Placeholder*' } | ForEach-Object { "SVPROP $($_.Name)" }
$clip = [Windows.UI.Xaml.Media.Clip, Windows.UI.Xaml, ContentType=WindowsRuntime]
$clip.GetProperties() | ForEach-Object { "CLIPPROP $($_.Name)" }

$hdr = '<UserControl xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">'
$ftr = '</UserControl>'

$sX1 = $hdr + @'
  <Grid x:Name="G">
    <Grid.Children>
      <Button x:Name="B">
        <Button.Resources>
          <Storyboard x:Key="S">
            <ObjectAnimationUsingKeyFrames Storyboard.TargetName="B" Storyboard.TargetProperty="Visibility">
              <DiscreteObjectKeyFrame KeyTime="0" Value="Visible"/>
            </ObjectAnimationUsingKeyFrames>
          </Storyboard>
        </Button.Resources>
      </Button>
    </Grid.Children>
  </Grid>
'@ + $ftr
TryWrite2 'X1 DOKF value attr' $sX1

$sX2 = $hdr + @'
  <Grid x:Name="G">
    <Grid.Children>
      <Button x:Name="B">
        <Button.Resources>
          <Storyboard x:Key="S">
            <ObjectAnimationUsingKeyFrames Storyboard.TargetName="B" Storyboard.TargetProperty="Visibility">
              <DiscreteObjectKeyFrame KeyTime="0">
                <DiscreteObjectKeyFrame.Value>
                  <Visibility>Visible</Visibility>
                </DiscreteObjectKeyFrame.Value>
              </DiscreteObjectKeyFrame>
            </ObjectAnimationUsingKeyFrames>
          </Storyboard>
        </Button.Resources>
      </Button>
    </Grid.Children>
  </Grid>
'@ + $ftr
TryWrite2 'X2 DOKF Visibility elem' $sX2

$sX3 = $hdr + @'
  <Grid x:Name="G">
    <Grid.Children>
      <Button x:Name="B">
        <Button.Resources>
          <Storyboard x:Key="S">
            <ObjectAnimationUsingKeyFrames Storyboard.TargetName="B" Storyboard.TargetProperty="Visibility">
              <DiscreteObjectKeyFrame KeyTime="0">
                <DiscreteObjectKeyFrame.Value>
                  <Visibility Value="Visible"/>
                </DiscreteObjectKeyFrame.Value>
              </DiscreteObjectKeyFrame>
            </ObjectAnimationUsingKeyFrames>
          </Storyboard>
        </Button.Resources>
      </Button>
    </Grid.Children>
  </Grid>
'@ + $ftr
TryWrite2 'X3 DOKF Visibility Value attr (current form)' $sX3

exit 0
