using System;
using System.Text;
using System.Web.Script.Serialization;

internal static class Bridge
{
    static readonly JavaScriptSerializer json = new JavaScriptSerializer();

    static string Handle(string command)
    {
        switch (command)
        {
            case "codex": return UsageProvider.ReadCodexJson();
            default: throw new ArgumentException("Unknown command");
        }
    }

    static void Main()
    {
        Console.InputEncoding = Console.OutputEncoding = new UTF8Encoding(false);
        string command;
        while ((command = Console.ReadLine()) != null)
        {
            try { Console.WriteLine(Handle(command)); }
            catch (Exception ex) { Console.WriteLine(json.Serialize(new {error = ex.Message})); }
        }
    }
}
