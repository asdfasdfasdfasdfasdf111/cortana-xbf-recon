using System.Text;
using XbfAnalyzer.Xbf;

class Program
{
    static int Main(string[] args)
    {
        if (args.Length >= 3 && args[0] == "cmpdir") return CompareDirs(args[1], args[2]);
        if (args.Length < 1) { Console.WriteLine("usage: XbfDump <file.xbf> [xaml|json|props|types] | XbfDump cmpdir <dirA> <dirB>"); return 1; }
        var mode = args.Length > 1 ? args[1] : "xaml";
        try
        {
            var r = new XbfReader(args[0]);
            if (mode == "json") Console.WriteLine(ToJson(r.RootObject));
            else if (mode == "types")
            {
                foreach (var t in r.TypeTable) Console.WriteLine(t.Namespace?.Name + "|" + t.Name);
            }
            else if (mode == "props")
            {
                for (int i = 0; i < r.PropertyTable.Length; i++)
                    Console.WriteLine(i + "\t" + r.PropertyTable[i].Name + "\t" + r.PropertyTable[i].Type?.Name);
            }
            else Console.WriteLine(r.RootObject.ToString());
            return 0;
        }
        catch (Exception e)
        {
            Console.Error.WriteLine("ERR: " + e.Message);
            Console.Error.WriteLine(e.StackTrace);
            return 2;
        }
    }

    static int CompareDirs(string a, string b)
    {
        int eq = 0, ne = 0, err = 0;
        foreach (var f in System.IO.Directory.GetFiles(a, "*.xbf", System.IO.SearchOption.AllDirectories).OrderBy(x => x, StringComparer.Ordinal))
        {
            var rel = System.IO.Path.GetRelativePath(a, f);
            var orig = System.IO.Path.Combine(b, rel);
            try
            {
                var ta = new XbfReader(f).RootObject.ToString();
                var tb = new XbfReader(orig).RootObject.ToString();
                var same = ta == tb;
                Console.WriteLine("CMP " + rel + " " + (same ? "EQUAL" : "DIFF") + " lenA=" + ta.Length + " lenB=" + tb.Length);
                if (same) eq++; else ne++;
            }
            catch (Exception e) { err++; Console.WriteLine("CMP " + rel + " ERR " + e.Message); }
        }
        Console.WriteLine("CMPTOTAL eq=" + eq + " ne=" + ne + " err=" + err);
        return 0;
    }

    static string ToJson(XbfObject o)
    {
        var sb = new StringBuilder();
        WriteObj(sb, o);
        return sb.ToString();
    }
    static void WriteObj(StringBuilder sb, XbfObject o)
    {
        sb.Append('{');
        sb.Append("\"type\":\"").Append(Esc(o.TypeName)).Append("\",");
        sb.Append("\"name\":").Append(o.Name == null ? "null" : "\"" + Esc(o.Name) + "\"").Append(',');
        sb.Append("\"props\":{");
        bool first = true;
        foreach (var p in o.Properties)
        {
            if (!first) sb.Append(',');
            first = false;
            sb.Append('"').Append(Esc(p.Name)).Append("\":");
            if (p.Value is XbfObject) WriteObj(sb, (XbfObject)p.Value);
            else if (p.Value is XbfObjectCollection) WriteColl(sb, (XbfObjectCollection)p.Value);
            else sb.Append('"').Append(Esc(p.Value?.ToString() ?? "")).Append('"');
        }
        sb.Append("},\"children\":");
        WriteColl(sb, o.Children);
        sb.Append('}');
    }
    static void WriteColl(StringBuilder sb, XbfObjectCollection c)
    {
        sb.Append('[');
        bool first = true;
        foreach (var ch in c)
        {
            if (!first) sb.Append(',');
            first = false;
            WriteObj(sb, ch);
        }
        sb.Append(']');
    }
    static string Esc(string s) => s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\n", "\\n").Replace("\r", "");
}
