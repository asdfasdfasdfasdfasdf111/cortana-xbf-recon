// A synthetic IXamlMetadataProvider: fabricates IXamlType/IXamlMember for any name so that
// Windows.UI.Xaml.Markup.XamlBinaryWriter can compile reconstructed XAML that references
// app-defined (Cortana) types that do not exist on the build machine.
using System;
using System.Collections.Generic;
using System.IO;
using Windows.UI.Xaml.Markup;

public sealed class SynthProvider : IXamlMetadataProvider
{
    private readonly Dictionary<string, SynthType> _types = new Dictionary<string, SynthType>();
    private readonly List<KeyValuePair<string, string>> _ns = new List<KeyValuePair<string, string>>();

    public SynthProvider(string nsFile)
    {
        if (File.Exists(nsFile))
        {
            foreach (var line in File.ReadAllLines(nsFile))
            {
                int i = line.IndexOf('|');
                if (i > 0) _ns.Add(new KeyValuePair<string, string>(line.Substring(0, i), line.Substring(i + 1)));
            }
        }
    }

    public IXamlType GetXamlType(Type type) { return GetXamlType(type.FullName); }

    public IXamlType GetXamlType(string fullName)
    {
        if (string.IsNullOrEmpty(fullName)) return null;
        SynthType t;
        if (!_types.TryGetValue(fullName, out t))
        {
            t = new SynthType(fullName);
            _types[fullName] = t;
        }
        return t;
    }

    public XmlnsDefinition[] GetXmlnsDefinitions()
    {
        var arr = new List<XmlnsDefinition>();
        foreach (var kv in _ns)
        {
            var d = new XmlnsDefinition();
            d.XmlNamespace = kv.Key;
            d.Namespace = kv.Value;
            arr.Add(d);
        }
        return arr.ToArray();
    }
}

public sealed class SynthType : IXamlType
{
    private readonly string _name;
    private readonly Dictionary<string, SynthMember> _members = new Dictionary<string, SynthMember>();
    public SynthType(string name) { _name = name; }

    public string FullName { get { return _name; } }
    public IXamlType BaseType { get { return null; } }
    public IXamlMember ContentProperty { get { return GetMember("Content"); } }
    public bool IsArray { get { return false; } }
    public bool IsCollection { get { return _name.EndsWith("Collection") || _name.EndsWith("List"); } }
    public bool IsConstructible { get { return true; } }
    public bool IsDictionary { get { return _name.EndsWith("Dictionary"); } }
    public bool IsMarkupExtension { get { return false; } }
    public bool IsBindable { get { return true; } }
    public IXamlType ItemType { get { return null; } }
    public IXamlType KeyType { get { return null; } }
    public Type UnderlyingType { get { return null; } }
    public object Activator { get { return null; } }
    public object ActivateInstance() { return null; }
    public object CreateFromString(string value) { return value; }
    public void AddToVector(object instance, object value) { }
    public void AddToMap(object instance, object key, object value) { }
    public void RunInitializer() { }

    public IXamlMember GetMember(string name)
    {
        if (name == null) return null;
        SynthMember m;
        if (!_members.TryGetValue(name, out m))
        {
            m = new SynthMember(this, name);
            _members[name] = m;
        }
        return m;
    }
}

public sealed class SynthMember : IXamlMember
{
    private readonly SynthType _target;
    private readonly string _name;
    public SynthMember(SynthType target, string name) { _target = target; _name = name; }

    public bool IsAttachable { get { return false; } }
    public bool IsDependencyProperty { get { return false; } }
    public bool IsReadOnly { get { return false; } }
    public string Name { get { return _name; } }
    public IXamlType Type { get { return new SynthType("System.Object"); } }
    public IXamlType TargetType { get { return _target; } }
    public object GetValue(object instance) { return null; }
    public void SetValue(object instance, object value) { }
}
