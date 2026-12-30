// Forward arguments as Unicode, without cmd.exe expansion. Standard streams
// are inherited, so the agent can pipe JSON into dotctl.exe --json.
using System;
using System.IO;
using System.Diagnostics;
using System.Text;
class DotCtl {
    static string Quote(string s) {
        var b = new StringBuilder("\"");
        int n = 0;
        foreach (char c in s) {
            if (c == '\\') { n++; continue; }
            b.Append('\\', c == '"' ? 2*n+1 : n).Append(c);
            n = 0;
        }
        return b.Append('\\', 2*n).Append('"').ToString();
    }
    static int Main(string[] args) {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string cli = Path.Combine(dir, @"resources\app\cli.cjs");
        var p = new ProcessStartInfo(Path.Combine(dir, "Dot.exe"));
        p.UseShellExecute = false;
        p.EnvironmentVariables["ELECTRON_RUN_AS_NODE"] = "1";
        p.EnvironmentVariables["NODE_NO_WARNINGS"] = "1";
        p.Arguments = Quote(cli);
        foreach (var arg in args) p.Arguments += " " + Quote(arg);
        using (var child = Process.Start(p)) {
            child.WaitForExit();
            return child.ExitCode;
        }
    }
}
