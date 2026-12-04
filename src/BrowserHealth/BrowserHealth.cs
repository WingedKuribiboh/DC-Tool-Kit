// Browser Health - WinForms window and command line for Core.cs.
//   "Browser Health.exe"                     open the window
//   "Browser Health.exe" /scan [/out:FILE]   write a text report (read-only)
//   /home:DIR                                use DIR as the user profile folder (copied or test profiles)
// Build: src\BrowserHealth\build.bat (Windows) or build.sh (Mac, mono).
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Text;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyTitle("Browser Health")]
[assembly: System.Reflection.AssemblyProduct("Browser Health")]
[assembly: System.Reflection.AssemblyVersion("1.0.0.0")]
[assembly: System.Reflection.AssemblyFileVersion("1.0.0.0")]

namespace BrowserHealth
{
    static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            string outFile = null; bool scan = false;
            foreach (var a in args)
            {
                if (a == "/scan") scan = true;
                else if (a.StartsWith("/out:")) outFile = a.Substring(5);
                else if (a.StartsWith("/home:")) Scanner.Home = Path.GetFullPath(a.Substring(6));
            }
            if (scan)
            {
                string report = Report(Scanner.Scan());
                if (outFile != null) File.WriteAllText(outFile, report, Encoding.UTF8); else Console.Write(report);
                return 0;
            }
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new MainForm());
            return 0;
        }

        public static readonly string[] Titles = { "Extensions", "Search Engines", "Notifications", "New Tab && Start Pages" };

        public static string Report(ScanResult r)
        {
            var b = new StringBuilder();
            b.AppendLine("Browser Health report - " + Environment.MachineName + " - " + DateTime.Now.ToString("yyyy-MM-dd HH:mm"));
            b.AppendLine("Browsers found: " + (r.Browsers.Count == 0 ? "none" : string.Join(", ", r.Browsers.ToArray())));
            foreach (Kind k in Enum.GetValues(typeof(Kind)))
            {
                b.AppendLine().AppendLine("== " + Titles[(int)k].Replace("&&", "&"));
                foreach (var i in r.Items.Where(x => x.Kind == k))
                    b.AppendLine("  [" + i.Browser.Name + " / " + i.Profile + "] " + i.Name + (i.Status == "" ? "" : "  (" + i.Status + ")") + "  " + i.Detail);
            }
            foreach (var e in r.Errors) b.AppendLine("! " + e);
            return b.ToString();
        }
    }

    class MainForm : Form
    {
        readonly TabControl tabs = new TabControl { Dock = DockStyle.Fill };
        readonly List<ListView> lists = new List<ListView>();
        readonly Label found = new Label { AutoSize = true, Padding = new Padding(4, 8, 12, 0) };
        readonly Label note = new Label { Dock = DockStyle.Bottom, Height = 38, Padding = new Padding(8, 4, 8, 0) };
        ScanResult result = new ScanResult();

        public MainForm()
        {
            Text = "Browser Health";
            Font = new Font("Segoe UI", 9f);
            ClientSize = new Size(960, 560);
            MinimumSize = new Size(760, 420);
            StartPosition = FormStartPosition.CenterScreen;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch (Exception) { }

            var top = new FlowLayoutPanel { Dock = DockStyle.Top, Height = 40, Padding = new Padding(4) };
            top.Controls.Add(Button("Rescan", (s, e) => Rescan()));
            top.Controls.Add(Button("Save report...", (s, e) => SaveReport()));
            top.Controls.Add(Button("Open backups", (s, e) => OpenBackups()));
            top.Controls.Add(found);

            foreach (Kind k in Enum.GetValues(typeof(Kind)))
            {
                var page = new TabPage();
                var list = new ListView { Dock = DockStyle.Fill, View = View.Details, FullRowSelect = true, HideSelection = false, ShowItemToolTips = true };
                list.Columns.Add("Browser", 110); list.Columns.Add("Profile", 120); list.Columns.Add("Name", 240);
                list.Columns.Add("Status", 90); list.Columns.Add("Details", 360);
                list.SelectedIndexChanged += (s, e) => ShowNote();
                var bar = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 40, Padding = new Padding(4) };
                if (k == Kind.Extension) bar.Controls.Add(Button("Delete selected", (s, e) => Apply("Delete", i => i.Remove)));
                if (k == Kind.SearchEngine)
                {
                    bar.Controls.Add(Button("Delete selected", (s, e) => Apply("Delete", i => i.Remove)));
                    bar.Controls.Add(Button("Reset default to built-in", (s, e) => Apply("Reset the default search engine for", i => i.ResetDefault)));
                    bar.Controls.Add(Button("Choose another in browser...", (s, e) => OpenSettings()));
                }
                if (k == Kind.Notification) bar.Controls.Add(Button("Block selected", (s, e) => Apply("Block notifications from", i => i.Remove)));
                if (k == Kind.NewTab) bar.Controls.Add(Button("Remove selected", (s, e) => Apply("Remove", i => i.Remove)));
                bar.Controls.Add(Button("Select all", (s, e) => { foreach (ListViewItem x in list.Items) x.Selected = true; list.Focus(); }));
                page.Controls.Add(list);
                page.Controls.Add(bar);
                tabs.TabPages.Add(page);
                lists.Add(list);
            }
            tabs.SelectedIndexChanged += (s, e) => ShowNote();
            Controls.Add(tabs);
            Controls.Add(note);
            Controls.Add(top);
            Shown += (s, e) => Rescan();
        }

        static Button Button(string text, EventHandler click)
        {
            var b = new Button { Text = text, AutoSize = true, Height = 28 };
            b.Click += click;
            return b;
        }

        void Rescan()
        {
            Cursor = Cursors.WaitCursor;
            try { result = Scanner.Scan(); }
            finally { Cursor = Cursors.Default; }
            foreach (Kind k in Enum.GetValues(typeof(Kind)))
            {
                var list = lists[(int)k];
                list.BeginUpdate();
                list.Items.Clear();
                foreach (var i in result.Items.Where(x => x.Kind == k))
                {
                    var row = new ListViewItem(new[] { i.Browser.Name, i.Profile, i.Name, i.Status, i.Detail }) { Tag = i, ToolTipText = i.Detail };
                    if (i.IsDefault) row.Font = new Font(list.Font, FontStyle.Bold);
                    list.Items.Add(row);
                }
                list.EndUpdate();
                tabs.TabPages[(int)k].Text = Program.Titles[(int)k].Replace("&&", "&") + " (" + list.Items.Count + ")";
            }
            found.Text = result.Browsers.Count == 0 ? "No supported browsers found." : "Found: " + string.Join(", ", result.Browsers.ToArray());
            ShowNote();
            if (result.Errors.Count > 0)
                MessageBox.Show(this, string.Join("\n", result.Errors.ToArray()), "Some items could not be read", MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }

        List<Item> Selected()
        {
            return lists[tabs.SelectedIndex].SelectedItems.Cast<ListViewItem>().Select(x => (Item)x.Tag).ToList();
        }

        void ShowNote()
        {
            if (tabs.SelectedIndex < 0 || tabs.SelectedIndex >= lists.Count) return;
            var s = Selected();
            note.Text = s.Count == 1 ? (s[0].Detail + "\n" + s[0].Note) : "Select one or more rows. The current default search engine is shown in bold.";
        }

        void Apply(string verb, Func<Item, Action> pick)
        {
            var items = Selected().Where(i => pick(i) != null).ToList();
            if (items.Count == 0) { MessageBox.Show(this, "Select at least one row this action applies to.", Text); return; }
            string names = string.Join("\n", items.Take(12).Select(i => "  " + i.Browser.Name + ": " + i.Name).ToArray());
            if (items.Count > 12) names += "\n  ... and " + (items.Count - 12) + " more";
            if (MessageBox.Show(this, verb + ":\n\n" + names + "\n\nA backup is kept on this PC.", Text, MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;
            foreach (var b in items.Select(i => i.Browser).Distinct())
            {
                if (Scanner.Running(b).Length == 0) continue;
                if (MessageBox.Show(this, b.Name + " is running and has to be closed first.\n\nClose it now? Unsaved work in the browser is lost.", Text,
                        MessageBoxButtons.YesNo, MessageBoxIcon.Warning) != DialogResult.Yes) return;
                if (!Scanner.Close(b)) { MessageBox.Show(this, "Could not close " + b.Name + ". Nothing was changed.", Text); return; }
            }
            var errors = new List<string>();
            var done = new HashSet<Action>();
            foreach (var i in items)
            {
                var a = pick(i);
                if (!done.Add(a)) continue;
                try { a(); }
                catch (Exception ex) { errors.Add(i.Browser.Name + ": " + i.Name + " - " + ex.Message); }
            }
            Rescan();
            if (errors.Count > 0) MessageBox.Show(this, string.Join("\n", errors.ToArray()), "Some changes failed", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }

        void OpenSettings()
        {
            var s = Selected();
            if (s.Count == 0) { MessageBox.Show(this, "Select a search engine of the browser you want to change.", Text); return; }
            var b = s[0].Browser;
            try { Clipboard.SetText(b.SettingsUrl); } catch (Exception) { }
            try { Process.Start(b.Exe, b.SettingsUrl); } catch (Exception) { }
            MessageBox.Show(this, "Pick the new default search engine in " + b.Name + ".\n\nIf its settings page did not open, paste this into the address bar (already copied):\n" + b.SettingsUrl, Text);
        }

        void SaveReport()
        {
            using (var d = new SaveFileDialog { FileName = "BrowserHealth-" + Environment.MachineName + ".txt", Filter = "Text file|*.txt",
                       InitialDirectory = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory) })
                if (d.ShowDialog(this) == DialogResult.OK) File.WriteAllText(d.FileName, Program.Report(result), Encoding.UTF8);
        }

        void OpenBackups()
        {
            Directory.CreateDirectory(Backup.Root);
            Process.Start(Backup.Root);
        }
    }
}
