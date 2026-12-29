// Launcher di The Real Pain: controlla l'ultima versione su GitHub, la scarica se e' nuova e apre il gioco.
// Si compila con compila.ps1, usando il compilatore gia' presente in Windows (C# 5).
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Reflection;
using System.Security.Cryptography;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: AssemblyTitle("The Real Pain Launcher")]
[assembly: AssemblyProduct("The Real Pain")]

class Launcher : Form
{
#if PROVA
    static readonly string Api = Environment.GetEnvironmentVariable("TRP_API");
    static readonly string Dir = Environment.GetEnvironmentVariable("TRP_DIR");
#else
    const string Api = "https://api.github.com/repos/@REPO@/releases/latest";
    static readonly string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "TheRealPain");
#endif
    const string Zip = "TheRealPain.zip", Exe = "TheRealPain.exe", Self = "TheRealPain-Launcher.exe";
    static string Game { get { return Path.Combine(Dir, Exe); } }
    static string Ver { get { return Path.Combine(Dir, "versione.txt"); } }

    readonly Label text = new Label();
    readonly Panel bar = new Panel();
    readonly Button again = new Button();
    int shown = -1;

    Launcher()
    {
        Text = "The Real Pain"; ClientSize = new Size(480, 170); BackColor = Color.FromArgb(14, 12, 12); ForeColor = Color.FromArgb(224, 212, 189);
        FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false; StartPosition = FormStartPosition.CenterScreen;
        try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }
        var title = new Label { Text = "The Real Pain", Font = new Font("Georgia", 20, FontStyle.Bold), AutoSize = true, Location = new Point(20, 16) };
        text.Font = new Font("Segoe UI", 10); text.SetBounds(22, 64, 436, 44);
        bar.SetBounds(22, 116, 0, 8); bar.BackColor = Color.FromArgb(204, 41, 31);
        again.Text = "Riprova"; again.SetBounds(358, 126, 100, 32); again.FlatStyle = FlatStyle.Flat; again.Visible = false;
        again.Click += delegate { again.Visible = false; Begin(); };
        Controls.AddRange(new Control[] { title, text, bar, again });
        Shown += delegate { Begin(); };
    }

    void Begin() { new Thread(Work) { IsBackground = true }.Start(); }
    void Ui(Action a) { try { BeginInvoke(a); } catch (InvalidOperationException) { } }
    void Say(string s) { Ui(delegate { text.Text = s; }); }
    void Fill(double k) { int w = (int)(436 * k); if (w != shown) { shown = w; Ui(delegate { bar.Width = w; }); } }

    void Work()
    {
        string problem = null;
        try
        {
            Say("Controllo se c'è una versione nuova…");
            var rel = Latest();
            string tag = (string)rel["tag_name"];
            string have = File.Exists(Game) && File.Exists(Ver) ? File.ReadAllText(Ver).Trim() : "";
            if (have != tag) Update(rel, tag);
            try { UpdateSelf(rel); } catch (Exception) { }      // riprova al prossimo avvio
        }
        catch (WebException) { problem = "Non riesco a raggiungere GitHub."; }
        catch (IOException) { problem = "Non riesco a scrivere il gioco: è già aperto, o il disco è pieno."; }
        catch (Exception e) { problem = e.Message; }

        if (!File.Exists(Game))
        {
            Say(problem ?? "Il gioco non è stato installato.");
            Ui(delegate { again.Visible = true; });
            return;
        }
        if (problem != null) { Say(problem + " Avvio la versione che hai già."); Thread.Sleep(3000); }
        else { Fill(1); Say("Avvio il gioco…"); }
        try { Process.Start(new ProcessStartInfo(Game) { WorkingDirectory = Dir, UseShellExecute = false }); }
        catch (Exception e) { Say("Il gioco non parte: " + e.Message); Ui(delegate { again.Visible = true; }); return; }
        Thread.Sleep(800);
        Ui(Close);
    }

    static HttpWebResponse Open(string url)
    {
        var q = (HttpWebRequest)WebRequest.Create(url);
        q.UserAgent = "TheRealPain-Launcher"; q.Timeout = 12000; q.ReadWriteTimeout = 20000;
        return (HttpWebResponse)q.GetResponse();
    }

    static Dictionary<string, object> Latest()
    {
        using (var r = Open(Api))
        using (var s = new StreamReader(r.GetResponseStream()))
            return new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(s.ReadToEnd());
    }

    static Dictionary<string, object> Asset(Dictionary<string, object> rel, string name)
    {
        foreach (object o in (System.Collections.IEnumerable)rel["assets"])
        {
            var a = (Dictionary<string, object>)o;
            if ((string)a["name"] == name) return a;
        }
        return null;
    }

    // Impronta dichiarata da GitHub: "sha256:..."
    static string Digest(Dictionary<string, object> a)
    {
        object d;
        string s = a != null && a.TryGetValue("digest", out d) ? d as string : null;
        return s != null && s.StartsWith("sha256:") ? s.Substring(7).ToLowerInvariant() : null;
    }

    static string Hash(string file)
    {
        using (var h = SHA256.Create())
        using (var f = File.OpenRead(file))
            return BitConverter.ToString(h.ComputeHash(f)).Replace("-", "").ToLowerInvariant();
    }

    // Scarica e controlla l'impronta: un file rotto o diverso non si usa mai.
    void Download(Dictionary<string, object> a, string to, string label)
    {
        string want = Digest(a);
        if (want == null) throw new Exception("Manca l'impronta di sicurezza del file.");
        long size = Convert.ToInt64(a["size"]), got = 0;
        using (var r = Open((string)a["browser_download_url"]))
        using (var s = r.GetResponseStream())
        using (var f = File.Create(to))
        {
            var b = new byte[1 << 16]; int n;
            while ((n = s.Read(b, 0, b.Length)) > 0)
            {
                f.Write(b, 0, n); got += n;
                if (label == null) continue;
                int old = shown; Fill(Math.Min(1.0, (double)got / size));
                if (shown != old) Say(string.Format("{0}  {1} / {2} MB", label, got >> 20, size >> 20));
            }
        }
        if (Hash(to) != want) { File.Delete(to); throw new Exception("Il file scaricato è rovinato."); }
    }

    static void Swap(string fresh, string at)
    {
        if (File.Exists(at)) File.Delete(at);
        File.Move(fresh, at);
    }

    void Update(Dictionary<string, object> rel, string tag)
    {
        var a = Asset(rel, Zip);
        if (a == null) throw new Exception("Nell'ultima versione manca il gioco.");
        Directory.CreateDirectory(Dir);
        string z = Path.Combine(Dir, "scarico.zip"), fresh = Game + ".nuovo";
        Download(a, z, "Scarico la versione " + tag.TrimStart('v'));
        Say("Installo la versione " + tag.TrimStart('v') + "…");
        using (var arc = ZipFile.OpenRead(z))
        {
            var e = arc.GetEntry(Exe);
            if (e == null) throw new Exception("Nell'archivio manca il gioco.");
            e.ExtractToFile(fresh, true);
            Swap(fresh, Game);
            var l = arc.GetEntry("LEGGIMI.md");
            if (l != null) l.ExtractToFile(Path.Combine(Dir, "LEGGIMI.md"), true);
        }
        File.WriteAllText(Ver, tag);
        File.Delete(z);
    }

    // Un exe in uso non si sovrascrive ma si puo' rinominare: il launcher nuovo vale dal prossimo avvio.
    void UpdateSelf(Dictionary<string, object> rel)
    {
        string me = Application.ExecutablePath, old = me + ".vecchio", fresh = me + ".nuovo";
        var a = Asset(rel, Self);
        if (Digest(a) == null || Digest(a) == Hash(me)) return;
        Download(a, fresh, null);
        if (File.Exists(old)) File.Delete(old);
        File.Move(me, old);
        try { File.Move(fresh, me); } catch { File.Move(old, me); throw; }
    }

    [STAThread]
    static void Main()
    {
        bool first;
        using (new Mutex(true, "TheRealPainLauncher", out first))
        {
            if (!first) return;
            try { File.Delete(Application.ExecutablePath + ".vecchio"); } catch { }
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;      // TLS 1.2
            Application.EnableVisualStyles();
            Application.Run(new Launcher());
        }
    }
}
