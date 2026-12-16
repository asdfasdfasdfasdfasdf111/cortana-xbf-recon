// 用 Windows 自己的 XAML 编译器（Windows.UI.Xaml.Markup.XamlBinaryWriter）把
// 我们反解出来的 XAML 重新编译成 XBF，再和手机镜像里的原 XBF 对比。
using System.Text;
using Windows.UI.Xaml.Markup;

internal static class Program
{
    private static int Main(string[] args)
    {
        var root = args.Length > 0 ? args[0] : ".";
        var xamlDir = Path.Combine(root, "xaml");
        var xbfDir = Path.Combine(root, "xbf");
        var files = Directory.GetFiles(xamlDir, "*.xaml", SearchOption.AllDirectories)
                             .OrderBy(f => f, StringComparer.Ordinal).ToArray();

        int exact = 0, diff = 0, err = 0;
        foreach (var xf in files)
        {
            var rel = Path.GetRelativePath(xamlDir, xf);
            var origPath = Path.Combine(xbfDir, Path.ChangeExtension(rel, ".xbf"));
            try
            {
                var text = File.ReadAllText(xf, Encoding.UTF8);
                var inStream = new MemoryStream(Encoding.UTF8.GetBytes(text));
                var outStream = new MemoryStream();
                IList<Stream> inputs = new List<Stream> { inStream };
                IList<Stream> outputs = new List<Stream> { outStream };

                XamlBinaryWriterErrorInformation info;
                XamlBinaryWriter.Write(inputs, outputs, out info);

                var produced = outStream.ToArray();
                var original = File.Exists(origPath) ? File.ReadAllBytes(origPath) : Array.Empty<byte>();
                var same = produced.Length == original.Length && produced.AsSpan().SequenceEqual(original);
                Console.WriteLine($"{rel} produced={produced.Length} orig={original.Length} same={same} " +
                                  $"errLine={info.LineNumber} errPos={info.LinePosition}");
                if (same) exact++; else diff++;
            }
            catch (Exception ex)
            {
                err++;
                Console.WriteLine($"{rel} EXCEPTION {ex.GetType().Name}: {ex.Message}");
            }
        }

        Console.WriteLine($"TOTAL={files.Length} exact={exact} diff={diff} exception={err}");
        return 0;
    }
}
