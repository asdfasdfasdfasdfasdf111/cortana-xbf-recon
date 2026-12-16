// Minimal IXamlMetadataProvider so XamlBinaryWriter.Write(...) can be called from a desktop process.
using System;
using Windows.UI.Xaml.Markup;

public sealed class NullProvider : IXamlMetadataProvider
{
    public IXamlType GetXamlType(Type type) { return null; }
    public IXamlType GetXamlType(string fullName) { return null; }
    public XmlnsDefinition[] GetXmlnsDefinitions() { return new XmlnsDefinition[0]; }
}
