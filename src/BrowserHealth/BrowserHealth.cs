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

        public static readonly string[] Titles = { "Extensions", "Search Engines", "Notifications", "Home && New Tab Pages" };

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
        readonly ComboBox browserBox = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = 170 };
        readonly ComboBox profileBox = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = 230 };
        bool filling;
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

            var filter = new FlowLayoutPanel { Dock = DockStyle.Top, Height = 36, Padding = new Padding(4) };
            filter.Controls.Add(new Label { Text = "Browser:", AutoSize = true, Padding = new Padding(4, 6, 0, 0) });
            filter.Controls.Add(browserBox);
            filter.Controls.Add(new Label { Text = "Profile:", AutoSize = true, Padding = new Padding(12, 6, 0, 0) });
            filter.Controls.Add(profileBox);
            browserBox.SelectedIndexChanged += (s, e) => { if (!filling) { FillProfiles(null); ShowItems(); } };
            profileBox.SelectedIndexChanged += (s, e) => { if (!filling) ShowItems(); };

            foreach (Kind k in Enum.GetValues(typeof(Kind)))
            {
                var page = new TabPage();
                var list = new ListView { Dock = DockStyle.Fill, View = View.Details, FullRowSelect = true, HideSelection = false, ShowItemToolTips = true };
                list.Columns.Add("Browser", 110); list.Columns.Add("Profile", 120); list.Columns.Add("Name", 240);
                list.Columns.Add("Status", 90); list.Columns.Add("Details", 360);
                list.SelectedIndexChanged += (s, e) => ShowNote();
                var bar = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 40, Padding = new Padding(4) };
                if (k == Kind.Extension) bar.Controls.Add(Button("Remove selected", (s, e) => Apply("Remove", i => i.Remove)));
                if (k == Kind.SearchEngine)
                {
                    bar.Controls.Add(Button("Remove selected", (s, e) => Apply("Remove", i => i.Remove)));
                    bar.Controls.Add(Button("Change default...", (s, e) => ChangeDefault()));
                    bar.Controls.Add(Button("Reset default to built-in", (s, e) => Apply("Reset the default search engine for", i => i.ResetDefault)));
                }
                if (k == Kind.Notification)
                {
                    bar.Controls.Add(Button("Remove permission", (s, e) => Apply("Remove the notification permission of", i => i.Remove)));
                    bar.Controls.Add(Button("Block selected", (s, e) => Apply("Block notifications from", i => i.Block)));
                }
                if (k == Kind.NewTab)
                {
                    bar.Controls.Add(Button("Change...", (s, e) => ChangePage()));
                    bar.Controls.Add(Button("Remove selected", (s, e) => Apply("Remove", i => i.Remove)));
                }
                bar.Controls.Add(Button("Select all", (s, e) => { foreach (ListViewItem x in list.Items) x.Selected = true; list.Focus(); }));
                page.Controls.Add(list);
                page.Controls.Add(bar);
                tabs.TabPages.Add(page);
                lists.Add(list);
            }
            tabs.SelectedIndexChanged += (s, e) => ShowNote();
            Controls.Add(tabs);
            Controls.Add(note);
            Controls.Add(filter);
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
            FillBrowsers();
            ShowItems();
            found.Text = result.Browsers.Count == 0 ? "No supported browsers found." : "Found: " + string.Join(", ", result.Browsers.ToArray());
            ShowNote();
            if (result.Errors.Count > 0)
                MessageBox.Show(this, string.Join("\n", result.Errors.ToArray()), "Some items could not be read", MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }

        const string AllBrowsers = "All browsers", AllProfiles = "All profiles";

        // Refills the drop-downs after a scan, keeping the current choice when it still exists.
        void FillBrowsers()
        {
            string browser = browserBox.SelectedItem as string, profile = profileBox.SelectedItem as string;
            filling = true;
            browserBox.Items.Clear();
            browserBox.Items.Add(AllBrowsers);
            foreach (var b in result.Browsers) browserBox.Items.Add(b);
            browserBox.SelectedIndex = Math.Max(0, browserBox.Items.IndexOf(browser ?? AllBrowsers));
            filling = false;
            FillProfiles(profile);
        }

        void FillProfiles(string keep)
        {
            string browser = browserBox.SelectedItem as string;
            filling = true;
            profileBox.Items.Clear();
            profileBox.Items.Add(AllProfiles);
            foreach (var p in result.Profiles.Where(x => x.Browser.Name == browser)) profileBox.Items.Add(p.Name);
            profileBox.SelectedIndex = Math.Max(0, profileBox.Items.IndexOf(keep ?? AllProfiles));
            profileBox.Enabled = browser != AllBrowsers;
            filling = false;
        }

        void ShowItems()
        {
            string browser = browserBox.SelectedItem as string, profile = profileBox.SelectedItem as string;
            foreach (Kind k in Enum.GetValues(typeof(Kind)))
            {
                var list = lists[(int)k];
                list.BeginUpdate();
                list.Items.Clear();
                foreach (var i in result.Items.Where(x => x.Kind == k && (browser == AllBrowsers || x.Browser.Name == browser)
                                                     && (profile == AllProfiles || x.Profile == profile)))
                {
                    var row = new ListViewItem(new[] { i.Browser.Name, i.Profile, i.Name, i.Status, i.Detail }) { Tag = i, ToolTipText = i.Detail };
                    if (i.IsDefault) row.Font = new Font(list.Font, FontStyle.Bold);
                    list.Items.Add(row);
                }
                list.EndUpdate();
                tabs.TabPages[(int)k].Text = Program.Titles[(int)k].Replace("&&", "&") + " (" + list.Items.Count + ")";
            }
            ShowNote();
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
            Run(items, pick);
        }

        void Run(List<Item> items, Func<Item, Action> pick)
        {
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

        Item One(string what)
        {
            var s = Selected();
            if (s.Count == 1) return s[0];
            MessageBox.Show(this, "Select one " + what + " first.", Text);
            return null;
        }

        void ChangeDefault()
        {
            var i = One("search engine (the one that should become the default)");
            if (i == null) return;
            if (i.IsDefault) { MessageBox.Show(this, i.Name + " is already the default. Select the engine you want instead.", Text); return; }
            // Browsers sign this setting, so it is changed in the browser itself and then checked here.
            Guided(i, i.Browser.SettingsUrl, i.Browser.SettingsUrl,
                "make \"" + i.Name + "\" the default search engine",
                x => x.Kind == Kind.SearchEngine && x.IsDefault && x.Name == i.Name);
        }

        void ChangePage()
        {
            var i = One("home or startup page");
            if (i == null) return;
            if (i.SetValue == null && i.ChangePage == null)
            {
                MessageBox.Show(this, "This page comes from an extension. Remove it instead.", Text);
                return;
            }
            string url = Ask("New address for \"" + i.Name + "\" in " + i.Browser.Name + " / " + i.Profile + ":", i.Status == "" ? "https://" : i.Detail);
            if (url == null) return;
            Uri parsed;
            if (!Uri.TryCreate(url, UriKind.Absolute, out parsed) || (parsed.Scheme != "http" && parsed.Scheme != "https" && parsed.Scheme != "about")
                || url.IndexOfAny(new[] { '\r', '\n' }) >= 0)
            {
                MessageBox.Show(this, "Enter a full address, such as https://www.google.com", Text);
                return;
            }
            if (i.SetValue != null) { Run(new List<Item> { i }, x => () => x.SetValue(url)); return; }
            Guided(i, i.ChangePage, url, "set the " + i.Name.ToLowerInvariant() + " to " + url + " (copied to the clipboard)",
                x => x.Kind == Kind.NewTab && x.Name == i.Name && x.Detail.TrimEnd('/') == url.TrimEnd('/'));
        }

        // Opens the browser's settings, waits for the technician, then rescans to confirm the change.
        void Guided(Item i, string page, string clipboard, string task, Func<Item, bool> done)
        {
            try { Clipboard.SetText(clipboard); } catch (Exception) { }
            string args = page;
            if (!i.Browser.Firefox && i.ProfileDir != null && i.ProfileDir != i.Browser.DataDir)
                args = "--profile-directory=\"" + Path.GetFileName(i.ProfileDir) + "\" " + page;
            try { Process.Start(i.Browser.Exe, args); } catch (Exception) { }
            var answer = MessageBox.Show(this, "In " + i.Browser.Name + ", profile " + i.Profile + ", " + task + ".\n\n" +
                "If the settings page did not open, type this in the address bar:\n" + page +
                "\n\nThen click OK to check.", Text, MessageBoxButtons.OKCancel);
            if (answer != DialogResult.OK) return;
            Rescan();
            bool ok = result.Items.Any(x => x.Browser.Name == i.Browser.Name && x.ProfileDir == i.ProfileDir && done(x));
            MessageBox.Show(this, ok ? "Confirmed: the change is in place."
                : "The change does not show yet. Close the browser so it saves its settings, then click Rescan.", Text);
        }

        string Ask(string prompt, string value)
        {
            using (var f = new Form { Text = Text, ClientSize = new Size(480, 120), FormBorderStyle = FormBorderStyle.FixedDialog,
                       StartPosition = FormStartPosition.CenterParent, MaximizeBox = false, MinimizeBox = false, Font = Font })
            {
                var label = new Label { Text = prompt, Bounds = new Rectangle(12, 10, 456, 36) };
                var box = new TextBox { Text = value, Bounds = new Rectangle(12, 50, 456, 24) };
                var ok = new Button { Text = "OK", DialogResult = DialogResult.OK, Bounds = new Rectangle(302, 84, 80, 28) };
                var cancel = new Button { Text = "Cancel", DialogResult = DialogResult.Cancel, Bounds = new Rectangle(388, 84, 80, 28) };
                f.Controls.AddRange(new Control[] { label, box, ok, cancel });
                f.AcceptButton = ok;
                f.CancelButton = cancel;
                return f.ShowDialog(this) == DialogResult.OK ? box.Text.Trim() : null;
            }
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
