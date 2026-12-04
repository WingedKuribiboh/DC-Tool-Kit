// Browser Health - scanning and clean-up logic (no UI). C# 5 only: it must build with the csc.exe in Windows.
// SQLite comes from winsqlite3.dll, which is part of Windows 10/11.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;

namespace BrowserHealth
{
    // ------------------------------------------------------------------ JSON
    // Objects keep their key order and numbers keep their original text: Chromium signs some preference
    // values, so anything we do not mean to change has to be written back with the same value and type.
    class JNum { public string Raw; public JNum(string r) { Raw = r; } }

    class JObj
    {
        public List<string> Keys = new List<string>();
        Dictionary<string, object> map = new Dictionary<string, object>(StringComparer.Ordinal);
        public object this[string k]
        {
            get { object v; return map.TryGetValue(k, out v) ? v : null; }
            set { if (!map.ContainsKey(k)) Keys.Add(k); map[k] = value; }
        }
        public bool Has(string k) { return map.ContainsKey(k); }
        public bool Remove(string k) { if (!map.Remove(k)) return false; Keys.Remove(k); return true; }
        // Dotted path lookup, e.g. "extensions.settings".
        public object At(string path)
        {
            object cur = this;
            foreach (var part in path.Split(new[] { '.' }))
            {
                var o = cur as JObj;
                if (o == null) return null;
                cur = o[part];
            }
            return cur;
        }
        public JObj Obj(string path) { return At(path) as JObj; }
        public string Str(string path) { return At(path) as string; }
        public long Num(string path, long fallback)
        {
            var n = At(path) as JNum;
            double d;
            if (n != null && double.TryParse(n.Raw, NumberStyles.Float, CultureInfo.InvariantCulture, out d)) return (long)d;
            return fallback;
        }
        public bool RemoveAt(string path)
        {
            int i = path.LastIndexOf('.');
            if (i < 0) return Remove(path);
            var o = Obj(path.Substring(0, i));
            return o != null && o.Remove(path.Substring(i + 1));
        }
    }

    static class Json
    {
        public static object Parse(string s) { int i = 0; return Value(s, ref i, 0); }
        static void Ws(string s, ref int i) { while (i < s.Length && (char.IsWhiteSpace(s[i]) || s[i] == '\uFEFF')) i++; }
        static void Expect(string s, ref int i, char c)
        {
            Ws(s, ref i);
            if (i >= s.Length || s[i] != c) throw new InvalidDataException("Bad JSON at position " + i);
            i++;
        }
        static object Value(string s, ref int i, int depth)
        {
            if (depth > 200) throw new InvalidDataException("JSON is nested too deeply");
            Ws(s, ref i);
            if (i >= s.Length) throw new InvalidDataException("Unexpected end of JSON");
            char c = s[i];
            if (c == '{')
            {
                i++;
                var o = new JObj();
                Ws(s, ref i);
                if (i < s.Length && s[i] == '}') { i++; return o; }
                while (true)
                {
                    Ws(s, ref i);
                    string k = Text(s, ref i);
                    Expect(s, ref i, ':');
                    o[k] = Value(s, ref i, depth + 1);
                    Ws(s, ref i);
                    if (i < s.Length && s[i] == ',') { i++; continue; }
                    Expect(s, ref i, '}');
                    return o;
                }
            }
            if (c == '[')
            {
                i++;
                var a = new List<object>();
                Ws(s, ref i);
                if (i < s.Length && s[i] == ']') { i++; return a; }
                while (true)
                {
                    a.Add(Value(s, ref i, depth + 1));
                    Ws(s, ref i);
                    if (i < s.Length && s[i] == ',') { i++; continue; }
                    Expect(s, ref i, ']');
                    return a;
                }
            }
            if (c == '"') return Text(s, ref i);
            if (string.CompareOrdinal(s, i, "true", 0, 4) == 0) { i += 4; return true; }
            if (string.CompareOrdinal(s, i, "false", 0, 5) == 0) { i += 5; return false; }
            if (string.CompareOrdinal(s, i, "null", 0, 4) == 0) { i += 4; return null; }
            int start = i;
            while (i < s.Length && "+-0123456789.eE".IndexOf(s[i]) >= 0) i++;
            if (i == start) throw new InvalidDataException("Bad JSON at position " + i);
            return new JNum(s.Substring(start, i - start));
        }
        static string Text(string s, ref int i)
        {
            Expect(s, ref i, '"');
            var b = new StringBuilder();
            while (i < s.Length)
            {
                char c = s[i++];
                if (c == '"') return b.ToString();
                if (c != '\\') { b.Append(c); continue; }
                char e = s[i++];
                switch (e)
                {
                    case 'n': b.Append('\n'); break;
                    case 't': b.Append('\t'); break;
                    case 'r': b.Append('\r'); break;
                    case 'b': b.Append('\b'); break;
                    case 'f': b.Append('\f'); break;
                    case 'u': b.Append((char)int.Parse(s.Substring(i, 4), NumberStyles.HexNumber)); i += 4; break;
                    default: b.Append(e); break;
                }
            }
            throw new InvalidDataException("Unterminated string in JSON");
        }
        public static string Write(object v) { var b = new StringBuilder(); Put(b, v); return b.ToString(); }
        static void Put(StringBuilder b, object v)
        {
            if (v == null) b.Append("null");
            else if (v is bool) b.Append((bool)v ? "true" : "false");
            else if (v is JNum) b.Append(((JNum)v).Raw);
            else if (v is string) Quote(b, (string)v);
            else if (v is JObj)
            {
                var o = (JObj)v;
                b.Append('{');
                for (int i = 0; i < o.Keys.Count; i++)
                {
                    if (i > 0) b.Append(',');
                    Quote(b, o.Keys[i]); b.Append(':'); Put(b, o[o.Keys[i]]);
                }
                b.Append('}');
            }
            else
            {
                var a = (List<object>)v;
                b.Append('[');
                for (int i = 0; i < a.Count; i++) { if (i > 0) b.Append(','); Put(b, a[i]); }
                b.Append(']');
            }
        }
        static void Quote(StringBuilder b, string s)
        {
            b.Append('"');
            foreach (char c in s)
            {
                if (c == '"' || c == '\\') b.Append('\\').Append(c);
                else if (c == '\n') b.Append("\\n");
                else if (c == '\r') b.Append("\\r");
                else if (c == '\t') b.Append("\\t");
                else if (c < 32 || c == '\u2028' || c == '\u2029') b.Append("\\u").Append(((int)c).ToString("x4"));
                else b.Append(c);
            }
            b.Append('"');
        }
        public static JObj Load(string path)
        {
            if (!File.Exists(path)) return null;
            return Parse(File.ReadAllText(path, Encoding.UTF8)) as JObj;
        }
    }

    // ------------------------------------------------------------------ Mozilla LZ4 (search.json.mozlz4)
    static class MozLz4
    {
        static readonly byte[] Magic = Encoding.ASCII.GetBytes("mozLz40\0");
        public static byte[] Decode(byte[] src)
        {
            if (src.Length < 12 || !src.Take(8).SequenceEqual(Magic)) throw new InvalidDataException("Not a mozLz4 file");
            int size = BitConverter.ToInt32(src, 8);
            if (size < 0 || size > 64 * 1024 * 1024) throw new InvalidDataException("mozLz4 size is not plausible");
            var dst = new byte[size];
            int i = 12, o = 0;
            while (i < src.Length)
            {
                int token = src[i++];
                int lit = token >> 4;
                if (lit == 15) { int x; do { x = src[i++]; lit += x; } while (x == 255); }
                Array.Copy(src, i, dst, o, lit); i += lit; o += lit;
                if (i >= src.Length) break;
                int off = src[i] | (src[i + 1] << 8); i += 2;
                int len = token & 15;
                if (len == 15) { int x; do { x = src[i++]; len += x; } while (x == 255); }
                len += 4;
                if (off == 0 || off > o) throw new InvalidDataException("mozLz4 data is corrupt");
                for (int k = 0; k < len; k++, o++) dst[o] = dst[o - off];
            }
            if (o != size) throw new InvalidDataException("mozLz4 data is truncated");
            return dst;
        }
        // A single literal-only block: valid LZ4, just not compressed.
        public static byte[] Encode(byte[] data)
        {
            var m = new MemoryStream();
            m.Write(Magic, 0, 8);
            m.Write(BitConverter.GetBytes(data.Length), 0, 4);
            if (data.Length < 15) m.WriteByte((byte)(data.Length << 4));
            else
            {
                m.WriteByte(0xF0);
                int rest = data.Length - 15;
                while (rest >= 255) { m.WriteByte(255); rest -= 255; }
                m.WriteByte((byte)rest);
            }
            m.Write(data, 0, data.Length);
            return m.ToArray();
        }
    }

    // ------------------------------------------------------------------ SQLite
    class Db : IDisposable
    {
        const string Lib = "winsqlite3";
        [DllImport(Lib)] static extern int sqlite3_open_v2(byte[] file, out IntPtr db, int flags, IntPtr vfs);
        [DllImport(Lib)] static extern int sqlite3_close(IntPtr db);
        [DllImport(Lib)] static extern int sqlite3_prepare_v2(IntPtr db, byte[] sql, int n, out IntPtr stmt, IntPtr tail);
        [DllImport(Lib)] static extern int sqlite3_bind_text(IntPtr stmt, int i, byte[] text, int n, IntPtr destructor);
        [DllImport(Lib)] static extern int sqlite3_step(IntPtr stmt);
        [DllImport(Lib)] static extern int sqlite3_column_count(IntPtr stmt);
        [DllImport(Lib)] static extern IntPtr sqlite3_column_text(IntPtr stmt, int i);
        [DllImport(Lib)] static extern int sqlite3_column_bytes(IntPtr stmt, int i);
        [DllImport(Lib)] static extern int sqlite3_finalize(IntPtr stmt);
        [DllImport(Lib)] static extern IntPtr sqlite3_errmsg(IntPtr db);

        IntPtr db;
        static byte[] Z(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }
        static string FromUtf8(IntPtr p, int n)
        {
            if (p == IntPtr.Zero) return "";
            var b = new byte[n]; Marshal.Copy(p, b, 0, n); return Encoding.UTF8.GetString(b);
        }
        public Db(string path, bool write)
        {
            int rc = sqlite3_open_v2(Z(path), out db, write ? 2 : 1, IntPtr.Zero);
            if (rc != 0) { Dispose(); throw new IOException("Cannot open " + Path.GetFileName(path) + " (SQLite error " + rc + ")"); }
        }
        public List<string[]> Query(string sql, params string[] args)
        {
            IntPtr st;
            if (sqlite3_prepare_v2(db, Z(sql), -1, out st, IntPtr.Zero) != 0) throw Error();
            try
            {
                for (int i = 0; i < args.Length; i++)
                {
                    var b = Encoding.UTF8.GetBytes(args[i] + "\0");
                    sqlite3_bind_text(st, i + 1, b, b.Length - 1, new IntPtr(-1));
                }
                var rows = new List<string[]>();
                while (true)
                {
                    int rc = sqlite3_step(st);
                    if (rc == 101) return rows;          // done
                    if (rc != 100) throw Error();        // not a row
                    var r = new string[sqlite3_column_count(st)];
                    for (int c = 0; c < r.Length; c++)
                    {
                        IntPtr p = sqlite3_column_text(st, c);
                        r[c] = FromUtf8(p, sqlite3_column_bytes(st, c));
                    }
                    rows.Add(r);
                }
            }
            finally { sqlite3_finalize(st); }
        }
        IOException Error()
        {
            IntPtr p = sqlite3_errmsg(db);
            int n = 0; while (Marshal.ReadByte(p, n) != 0) n++;
            return new IOException("SQLite: " + FromUtf8(p, n));
        }
        public void Dispose() { if (db != IntPtr.Zero) { sqlite3_close(db); db = IntPtr.Zero; } }

        // Reads from a temporary copy so a running browser's lock does not get in the way.
        public static List<string[]> ReadCopy(string path, string sql)
        {
            string tmp = Path.Combine(Path.GetTempPath(), "bh-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(tmp);
            try
            {
                string copy = Path.Combine(tmp, "db");
                foreach (var suffix in new[] { "", "-wal", "-journal" })
                    if (File.Exists(path + suffix)) CopyShared(path + suffix, copy + suffix);
                using (var d = new Db(copy, true)) return d.Query(sql);
            }
            finally { try { Directory.Delete(tmp, true); } catch (IOException) { } }
        }
        static void CopyShared(string from, string to)
        {
            using (var i = new FileStream(from, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var o = File.Create(to)) i.CopyTo(o);
        }
    }

    // ------------------------------------------------------------------ model
    enum Kind { Extension, SearchEngine, Notification, NewTab }

    class Browser
    {
        public string Name, Exe, Process, SettingsUrl, DataDir;
        public bool Firefox;
    }

    class Item
    {
        public Kind Kind;
        public Browser Browser;
        public string Profile, ProfileDir, Name, Detail, Status = "", Note = "";
        public bool IsDefault;
        public Action Remove;        // delete an extension, engine, home page or notification permission
        public Action Block;         // notifications: keep the site on record as blocked
        public Action ResetDefault;  // search engines: go back to the browser's built-in default
        public Action<string> SetValue;   // home pages the tool can write itself
        public string ChangePage;         // otherwise: the browser settings page where it is changed
    }

    class Profile { public Browser Browser; public string Name; }

    class ScanResult
    {
        public List<string> Browsers = new List<string>();
        public List<Profile> Profiles = new List<Profile>();
        public List<Item> Items = new List<Item>();
        public List<string> Errors = new List<string>();
    }

    // Copies of everything about to change stay on the PC being worked on, never on the toolkit drive.
    static class Backup
    {
        public static string Root;
        static string session;
        static HashSet<string> done = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        static int n;
        static string Dir()
        {
            if (session == null) session = Path.Combine(Root, DateTime.Now.ToString("yyyyMMdd-HHmmss"));
            Directory.CreateDirectory(session);
            return session;
        }
        static string Slot(string path)
        {
            string target = Path.Combine(Dir(), (++n).ToString("000") + "-" + Path.GetFileName(path));
            File.AppendAllText(Path.Combine(session, "index.txt"), Path.GetFileName(target) + "  <=  " + path + Environment.NewLine);
            return target;
        }
        public static void Copy(string path)
        {
            if (!File.Exists(path) || done.Contains(path)) return;
            File.Copy(path, Slot(path));
            done.Add(path);
        }
        // "Deletes" a file or folder by moving it into the backup (copy + delete across volumes).
        public static void Take(string path)
        {
            if (File.Exists(path)) { File.Copy(path, Slot(path)); File.Delete(path); }
            else if (Directory.Exists(path)) { CopyDir(path, Slot(path)); Directory.Delete(path, true); }
        }
        static void CopyDir(string from, string to)
        {
            Directory.CreateDirectory(to);
            foreach (var f in Directory.GetFiles(from)) File.Copy(f, Path.Combine(to, Path.GetFileName(f)));
            foreach (var d in Directory.GetDirectories(from)) CopyDir(d, Path.Combine(to, Path.GetFileName(d)));
        }
        public static void Write(string path, byte[] data)
        {
            Copy(path);
            string tmp = path + ".bhtmp";
            File.WriteAllBytes(tmp, data);
            if (File.Exists(path)) File.Replace(tmp, path, null); else File.Move(tmp, path);
        }
        public static void WriteJson(string path, JObj o) { Write(path, new UTF8Encoding(false).GetBytes(Json.Write(o))); }
    }

    // ------------------------------------------------------------------ Chromium family
    static class Chromium
    {
        static readonly string[] PrefFiles = { "Secure Preferences", "Preferences" };

        public static IEnumerable<string> Profiles(string dataDir)
        {
            if (!Directory.Exists(dataDir)) yield break;
            if (File.Exists(Path.Combine(dataDir, "Preferences"))) yield return dataDir;   // Opera
            foreach (var d in Directory.GetDirectories(dataDir))
            {
                string leaf = Path.GetFileName(d);
                if ((leaf == "Default" || leaf.StartsWith("Profile ")) && File.Exists(Path.Combine(d, "Preferences"))) yield return d;
            }
        }

        static string ProfileName(string dir, List<JObj> prefs)
        {
            string leaf = Path.GetFileName(dir), name = null;
            foreach (var p in prefs) name = name ?? p.Str("profile.name");
            return name == null || name == leaf ? leaf : name + " (" + leaf + ")";
        }

        // Applies a change to both preference files and saves those it modified.
        static void Edit(string dir, Func<JObj, bool> change)
        {
            foreach (var f in PrefFiles)
            {
                string path = Path.Combine(dir, f);
                var o = Json.Load(path);
                if (o != null && change(o)) Backup.WriteJson(path, o);
            }
        }

        // Removes a preference together with its tamper-protection signature, so the browser sees it as
        // unset and uses its built-in value. Signatures are never recreated or forged.
        static bool Unset(JObj o, string path)
        {
            bool changed = o.RemoveAt(path);
            changed |= o.RemoveAt("protection.macs." + path);
            changed |= o.RemoveAt("protection.macs." + path + "_encrypted_hash");
            int i = path.LastIndexOf('.');
            if (i > 0) changed |= o.RemoveAt("protection.macs." + path.Substring(0, i) + "_encrypted_hash." + path.Substring(i + 1));
            return changed;
        }

        public static void Scan(Browser b, string dir, ScanResult r)
        {
            var prefs = new List<JObj>();
            foreach (var f in PrefFiles)
            {
                var o = Json.Load(Path.Combine(dir, f));
                if (o != null) prefs.Add(o);
            }
            string profile = ProfileName(dir, prefs);
            r.Profiles.Add(new Profile { Browser = b, Name = profile });
            int first = r.Items.Count;
            Extensions(b, dir, profile, prefs, r);
            Guard(r, b, profile, "search engines", () => Search(b, dir, profile, prefs, r));
            Notifications(b, dir, profile, prefs, r);
            StartPages(b, dir, profile, prefs, r);
            for (int i = first; i < r.Items.Count; i++) r.Items[i].ProfileDir = dir;
        }

        // chrome://settings/search -> chrome://settings/<page>. Opera has a single settings address.
        static string Page(Browser b, string page)
        {
            return b.SettingsUrl.EndsWith("/search") ? b.SettingsUrl.Substring(0, b.SettingsUrl.Length - 6) + page : b.SettingsUrl;
        }

        public static void Guard(ScanResult r, Browser b, string profile, string what, Action a)
        {
            try { a(); }
            catch (Exception ex) { r.Errors.Add(b.Name + " / " + profile + ": could not read " + what + " - " + ex.Message); }
        }

        static void Extensions(Browser b, string dir, string profile, List<JObj> prefs, ScanResult r)
        {
            var merged = new Dictionary<string, List<JObj>>();
            foreach (var p in prefs)
            {
                var set = p.Obj("extensions.settings");
                if (set == null) continue;
                foreach (var id in set.Keys)
                {
                    var e = set[id] as JObj;
                    if (e == null) continue;
                    if (!merged.ContainsKey(id)) merged[id] = new List<JObj>();
                    merged[id].Add(e);
                }
            }
            foreach (var pair in merged)
            {
                string id = pair.Key;
                if (!Regex.IsMatch(id, "^[a-p]{32}$")) continue;
                long location = pair.Value.Max(e => e.Num("location", 0));
                if (location == 5 || location == 10) continue;       // built into the browser
                string rel = pair.Value.Select(e => e.Str("path")).FirstOrDefault(s => !string.IsNullOrEmpty(s));
                string folder = rel == null ? null : (Path.IsPathRooted(rel) ? rel : Path.Combine(Path.Combine(dir, "Extensions"), rel));
                JObj manifest = pair.Value.Select(e => e.Obj("manifest")).FirstOrDefault(m => m != null);
                if (manifest == null && folder != null)
                {
                    try { manifest = Json.Load(Path.Combine(folder, "manifest.json")); } catch (Exception) { }
                }
                if (manifest == null) continue;                      // leftover entry of an uninstalled extension
                string name = Localized(folder, manifest, manifest.Str("name")) ?? id;
                bool disabled = pair.Value.Any(e => e.Num("state", 1) == 0 || HasReasons(e.At("disable_reasons")));
                string note = location == 7 || location == 9 ? "Installed by a policy: it comes back until the policy is removed."
                    : location == 2 || location == 3 || location == 6 ? "Installed by another program: it may come back."
                    : location == 4 || location == 8 ? "Loaded from a folder outside the browser (unpacked)." : "";
                Action remove = () => RemoveExtension(dir, id);
                r.Items.Add(new Item { Kind = Kind.Extension, Browser = b, Profile = profile, Name = name,
                    Detail = id + "  v" + (manifest.Str("version") ?? "?"), Status = disabled ? "Disabled" : "Enabled", Note = note, Remove = remove });
                if (manifest.Str("chrome_url_overrides.newtab") != null)
                    r.Items.Add(new Item { Kind = Kind.NewTab, Browser = b, Profile = profile, Name = "New tab page replaced by " + name,
                        Detail = "chrome-extension://" + id + "/" + manifest.Str("chrome_url_overrides.newtab"), Status = disabled ? "Disabled" : "Active",
                        Note = "Removing it deletes the extension. " + note, Remove = remove });
            }
        }

        static bool HasReasons(object v)
        {
            var list = v as List<object>;
            if (list != null) return list.Count > 0;
            var n = v as JNum;
            return n != null && n.Raw != "0";
        }

        static string Localized(string folder, JObj manifest, string text)
        {
            if (text == null || folder == null || !text.StartsWith("__MSG_") || !text.EndsWith("__")) return text;
            string key = text.Substring(6, text.Length - 8);
            try
            {
                var m = Json.Load(Path.Combine(folder, "_locales", manifest.Str("default_locale") ?? "en", "messages.json"));
                if (m != null)
                    foreach (var k in m.Keys)
                        if (string.Equals(k, key, StringComparison.OrdinalIgnoreCase))
                        {
                            var o = m[k] as JObj;
                            if (o != null) return o.Str("message") ?? text;
                        }
            }
            catch (Exception) { }
            return text;
        }

        static void RemoveExtension(string dir, string id)
        {
            Edit(dir, o =>
            {
                bool changed = Unset(o, "extensions.settings." + id);
                var overrides = o.Obj("extensions.chrome_url_overrides");
                if (overrides != null)
                    foreach (var k in overrides.Keys)
                    {
                        var list = overrides[k] as List<object>;
                        if (list != null) changed |= list.RemoveAll(x => Json.Write(x).Contains(id)) > 0;
                    }
                var pinned = o.At("extensions.pinned_extensions") as List<object>;
                if (pinned != null) changed |= pinned.RemoveAll(x => (x as string) == id) > 0;
                return changed;
            });
            Backup.Take(Path.Combine(dir, "Extensions", id));
        }

        static void ResetDefault(string dir)
        {
            Edit(dir, o =>
            {
                bool changed = false;
                foreach (var p in new[] { "default_search_provider_data.template_url_data", "default_search_provider_data.mirrored_template_url_data",
                                          "default_search_provider.guid", "default_search_provider.synced_guid" })
                    changed |= Unset(o, p);
                return changed;
            });
        }

        static void Search(Browser b, string dir, string profile, List<JObj> prefs, ScanResult r)
        {
            JObj def = null; string guid = null;
            foreach (var p in prefs)
            {
                def = def ?? p.Obj("default_search_provider_data.template_url_data") ?? p.Obj("default_search_provider_data.mirrored_template_url_data");
                guid = guid ?? p.Str("default_search_provider.guid");
            }
            if (def != null) guid = def.Str("synced_guid") ?? guid;
            string db = Path.Combine(dir, "Web Data");
            var rows = File.Exists(db)
                ? Db.ReadCopy(db, "SELECT id, short_name, keyword, url, sync_guid FROM keywords ORDER BY short_name")
                : new List<string[]>();
            Action reset = () => ResetDefault(dir);
            bool found = false;
            foreach (var row in rows)
            {
                string id = row[0], name = row[1], keyword = row[2], url = row[3];
                bool isDefault = !found && ((!string.IsNullOrEmpty(guid) && row[4] == guid) ||
                    (string.IsNullOrEmpty(guid) && def != null && def.Str("url") == url));
                found |= isDefault;
                bool wasDefault = isDefault;
                r.Items.Add(new Item { Kind = Kind.SearchEngine, Browser = b, Profile = profile, Name = name, Detail = keyword + "  -  " + url,
                    IsDefault = isDefault, Status = isDefault ? "DEFAULT" : "", ResetDefault = reset,
                    Remove = () =>
                    {
                        string path = Path.Combine(dir, "Web Data");
                        Backup.Copy(path);
                        using (var d = new Db(path, true)) d.Query("DELETE FROM keywords WHERE id = ?", id);
                        if (wasDefault) ResetDefault(dir);
                    } });
            }
            if (!found)
                r.Items.Add(new Item { Kind = Kind.SearchEngine, Browser = b, Profile = profile,
                    Name = def == null ? "Built-in default" : def.Str("short_name") ?? "Unknown engine",
                    Detail = def == null ? "The default has not been changed from the browser's own" : def.Str("url") ?? "",
                    IsDefault = true, Status = "DEFAULT", ResetDefault = reset, Remove = def == null ? null : reset });
        }

        static void Notifications(Browser b, string dir, string profile, List<JObj> prefs, ScanResult r)
        {
            const string path = "profile.content_settings.exceptions.notifications";
            foreach (var p in prefs)
            {
                var set = p.Obj(path);
                if (set == null) continue;
                foreach (var key in set.Keys)
                {
                    var e = set[key] as JObj;
                    if (e == null || e.Num("setting", 0) != 1) continue;   // 1 = allow
                    string pattern = key;
                    r.Items.Add(new Item { Kind = Kind.Notification, Browser = b, Profile = profile, Name = pattern.Split(new[] { ',' })[0],
                        Detail = "Allowed to send notifications", Status = "Allowed",
                        Remove = () => Edit(dir, o => { var s = o.Obj(path); return s != null && s.Remove(pattern); }),
                        Block = () => Edit(dir, o =>
                        {
                            var s = o.Obj(path);
                            var entry = s == null ? null : s[pattern] as JObj;
                            if (entry == null) return false;
                            entry["setting"] = new JNum("2");               // 2 = block
                            return true;
                        }) });
                }
            }
        }

        static void StartPages(Browser b, string dir, string profile, List<JObj> prefs, ScanResult r)
        {
            bool hasHome = false;
            foreach (var p in prefs)
            {
                string home = p.Str("homepage");
                if (!string.IsNullOrEmpty(home) && !(p.At("homepage_is_newtabpage") is bool && (bool)p.At("homepage_is_newtabpage")))
                {
                    hasHome = true;
                    r.Items.Add(new Item { Kind = Kind.NewTab, Browser = b, Profile = profile, Name = "Home page", Detail = home, Status = "Set",
                        ChangePage = Page(b, "appearance"),
                        Remove = () => Edit(dir, o => Unset(o, "homepage") | Unset(o, "homepage_is_newtabpage")) });
                }
                var urls = p.At("session.startup_urls") as List<object>;
                if (urls != null && p.Num("session.restore_on_startup", 0) == 4)   // 4 = open these pages
                    foreach (var u in urls.OfType<string>())
                        r.Items.Add(new Item { Kind = Kind.NewTab, Browser = b, Profile = profile, Name = "Startup page", Detail = u, Status = "Opens at start",
                            Note = "Removing one clears the whole startup page list.", ChangePage = Page(b, "onStartup"),
                            Remove = () => Edit(dir, o => Unset(o, "session.startup_urls") | Unset(o, "session.restore_on_startup")) });
            }
            if (!hasHome)
                r.Items.Add(new Item { Kind = Kind.NewTab, Browser = b, Profile = profile, Name = "Home page", Detail = "Browser default (new tab page)",
                    ChangePage = Page(b, "appearance") });
        }
    }

    // ------------------------------------------------------------------ Firefox
    static class Firefox
    {
        public static IEnumerable<string> Profiles(string dataDir)
        {
            string ini = Path.Combine(dataDir, "profiles.ini");
            if (!File.Exists(ini)) yield break;
            string section = "", path = null; bool relative = true;
            var found = new List<string>();
            foreach (var line in File.ReadAllLines(ini).Concat(new[] { "[end]" }))
            {
                string l = line.Trim();
                if (l.StartsWith("["))
                {
                    if (section.StartsWith("[Profile") && path != null)
                        found.Add(relative ? Path.Combine(dataDir, path.Replace('/', Path.DirectorySeparatorChar)) : path);
                    section = l; path = null; relative = true;
                }
                else if (l.StartsWith("Path=")) path = l.Substring(5);
                else if (l == "IsRelative=0") relative = false;
            }
            foreach (var f in found.Distinct()) if (Directory.Exists(f)) yield return f;
        }

        public static void Scan(Browser b, string dir, ScanResult r)
        {
            string profile = Path.GetFileName(dir);
            r.Profiles.Add(new Profile { Browser = b, Name = profile });
            int first = r.Items.Count;
            Chromium.Guard(r, b, profile, "extensions", () => Extensions(b, dir, profile, r));
            Chromium.Guard(r, b, profile, "search engines", () => Search(b, dir, profile, r));
            Chromium.Guard(r, b, profile, "notification permissions", () => Notifications(b, dir, profile, r));
            Chromium.Guard(r, b, profile, "home page", () => HomePage(b, dir, profile, r));
            for (int i = first; i < r.Items.Count; i++) r.Items[i].ProfileDir = dir;
        }

        static void Extensions(Browser b, string dir, string profile, ScanResult r)
        {
            var o = Json.Load(Path.Combine(dir, "extensions.json"));
            var addons = o == null ? null : o["addons"] as List<object>;
            if (addons == null) return;
            var settings = Json.Load(Path.Combine(dir, "extension-settings.json"));
            var newTab = settings == null ? null : settings.At("url_overrides.newTabPage.precedenceList") as List<object>;
            foreach (var a in addons.OfType<JObj>())
            {
                string id = a.Str("id"), location = a.Str("location") ?? "";
                if (id == null || a.Str("type") != "extension" || location.StartsWith("app-builtin") || location.StartsWith("app-system")) continue;
                string name = a.Str("defaultLocale.name") ?? id;
                string file = a.Str("path");
                bool active = a.At("active") is bool && (bool)a.At("active");
                string note = location == "app-profile" ? "" : "Installed from outside the profile: it may come back.";
                Action remove = () => RemoveExtension(dir, id, file);
                r.Items.Add(new Item { Kind = Kind.Extension, Browser = b, Profile = profile, Name = name,
                    Detail = id + "  v" + (a.Str("version") ?? "?"), Status = active ? "Enabled" : "Disabled", Note = note, Remove = remove });
                if (newTab != null && newTab.OfType<JObj>().Any(x => x.Str("id") == id))
                {
                    var entry = newTab.OfType<JObj>().First(x => x.Str("id") == id);
                    r.Items.Add(new Item { Kind = Kind.NewTab, Browser = b, Profile = profile, Name = "New tab page replaced by " + name,
                        Detail = entry.Str("value") ?? "", Status = active ? "Active" : "Disabled", Note = "Removing it deletes the extension.", Remove = remove });
                }
            }
        }

        static void RemoveExtension(string dir, string id, string file)
        {
            string json = Path.Combine(dir, "extensions.json");
            var o = Json.Load(json);
            var addons = o == null ? null : o["addons"] as List<object>;
            if (addons != null && addons.RemoveAll(x => x is JObj && ((JObj)x).Str("id") == id) > 0) Backup.WriteJson(json, o);
            string settings = Path.Combine(dir, "extension-settings.json");
            var s = Json.Load(settings);
            if (s != null && Strip(s, id)) Backup.WriteJson(settings, s);
            // Only delete the add-on file when it lives inside this profile.
            string inside = Path.GetFullPath(Path.Combine(dir, "extensions")) + Path.DirectorySeparatorChar;
            if (file != null && Path.GetFullPath(file).StartsWith(inside, StringComparison.OrdinalIgnoreCase)) Backup.Take(file);
            if (id.IndexOfAny(new[] { '/', '\\' }) < 0)
            {
                Backup.Take(Path.Combine(dir, "extensions", id + ".xpi"));
                Backup.Take(Path.Combine(dir, "extensions", id));
            }
            Backup.Take(Path.Combine(dir, "addonStartup.json.lz4"));   // Firefox rebuilds this cache
        }

        static bool Strip(object node, string id)
        {
            bool changed = false;
            var o = node as JObj;
            if (o != null) foreach (var k in o.Keys) changed |= Strip(o[k], id);
            var a = node as List<object>;
            if (a != null)
            {
                changed |= a.RemoveAll(x => x is JObj && ((JObj)x).Str("id") == id) > 0;
                foreach (var x in a) changed |= Strip(x, id);
            }
            return changed;
        }

        static JObj LoadSearch(string dir)
        {
            string f = Path.Combine(dir, "search.json.mozlz4");
            return File.Exists(f) ? Json.Parse(Encoding.UTF8.GetString(MozLz4.Decode(File.ReadAllBytes(f)))) as JObj : null;
        }
        static void SaveSearch(string dir, JObj o)
        {
            Backup.Write(Path.Combine(dir, "search.json.mozlz4"), MozLz4.Encode(new UTF8Encoding(false).GetBytes(Json.Write(o))));
        }
        static void ClearDefault(JObj o)
        {
            foreach (var k in new[] { "defaultEngineId", "defaultEngineIdHash", "current", "hash" }) o.RemoveAt("metaData." + k);
        }
        static string EngineKey(JObj e) { return e.Str("id") ?? e.Str("_name") ?? ""; }

        static void Search(Browser b, string dir, string profile, ScanResult r)
        {
            var o = LoadSearch(dir);
            var engines = o == null ? null : o["engines"] as List<object>;
            if (engines == null) return;
            string defId = o.Str("metaData.defaultEngineId"), defName = o.Str("metaData.current");
            Action reset = () => { var s = LoadSearch(dir); ClearDefault(s); SaveSearch(dir, s); };
            bool found = false;
            foreach (var e in engines.OfType<JObj>())
            {
                if (e.At("_metaData.hidden") is bool && (bool)e.At("_metaData.hidden")) continue;
                string key = EngineKey(e), name = e.Str("_name") ?? key;
                bool builtIn = IsTrue(e, "_isAppProvided") || IsTrue(e, "_isConfigEngine") || (e.Str("_loadPath") ?? "").StartsWith("[app]");
                var urls = e["_urls"] as List<object>;
                string url = urls == null ? "" : urls.OfType<JObj>().Select(u => u.Str("template")).FirstOrDefault() ?? "";
                bool isDefault = (!string.IsNullOrEmpty(defId) && defId == e.Str("id")) || (!string.IsNullOrEmpty(defName) && defName == e.Str("_name"));
                found |= isDefault;
                r.Items.Add(new Item { Kind = Kind.SearchEngine, Browser = b, Profile = profile, Name = name,
                    Detail = builtIn ? "Built into Firefox" : url, IsDefault = isDefault, Status = isDefault ? "DEFAULT" : "",
                    Note = builtIn ? "Built-in engines are hidden rather than deleted." : e.Str("_extensionID") != null ? "Added by an extension: delete the extension too." : "",
                    ResetDefault = reset,
                    Remove = () =>
                    {
                        var s = LoadSearch(dir);
                        var list = (List<object>)s["engines"];
                        var target = list.OfType<JObj>().FirstOrDefault(x => EngineKey(x) == key);
                        if (target == null) return;
                        if (builtIn)
                        {
                            var meta = target["_metaData"] as JObj;
                            if (meta == null) target["_metaData"] = meta = new JObj();
                            meta["hidden"] = true;
                        }
                        else list.Remove(target);
                        if (isDefault) ClearDefault(s);
                        SaveSearch(dir, s);
                    } });
            }
            if (!found)
                r.Items.Add(new Item { Kind = Kind.SearchEngine, Browser = b, Profile = profile, Name = defName ?? "Built-in default",
                    Detail = "Firefox's own default for this region", IsDefault = true, Status = "DEFAULT", ResetDefault = reset });
        }
        static bool IsTrue(JObj o, string k) { return o.At(k) is bool && (bool)o.At(k); }

        static void Notifications(Browser b, string dir, string profile, ScanResult r)
        {
            string db = Path.Combine(dir, "permissions.sqlite");
            if (!File.Exists(db)) return;
            foreach (var row in Db.ReadCopy(db, "SELECT id, origin FROM moz_perms WHERE type = 'desktop-notification' AND permission = 1 ORDER BY origin"))
            {
                string id = row[0];
                r.Items.Add(new Item { Kind = Kind.Notification, Browser = b, Profile = profile, Name = row[1],
                    Detail = "Allowed to send notifications", Status = "Allowed",
                    Remove = () => Permission(db, "DELETE FROM moz_perms WHERE id = ?", id),
                    Block = () => Permission(db, "UPDATE moz_perms SET permission = 2 WHERE id = ?", id) });
            }
        }

        static void Permission(string db, string sql, string id)
        {
            Backup.Copy(db); Backup.Copy(db + "-wal");
            using (var d = new Db(db, true)) d.Query(sql, id);
        }

        // Firefox does not sign these preferences, so a new home page can be written directly.
        static void SetPref(string dir, string pref, string value)
        {
            string line = "user_pref(\"" + pref + "\", \"" + value.Replace("\\", "\\\\").Replace("\"", "\\\"") + "\");";
            foreach (var file in new[] { "prefs.js", "user.js" })
            {
                string path = Path.Combine(dir, file);
                bool exists = File.Exists(path);
                if (!exists && file == "user.js") continue;
                var lines = exists ? File.ReadAllLines(path).ToList() : new List<string>();
                int had = lines.RemoveAll(l => l.TrimStart().StartsWith("user_pref(\"" + pref + "\""));
                if (file == "user.js" && had == 0) continue;
                lines.Add(line);
                Backup.Write(path, new UTF8Encoding(false).GetBytes(string.Join("\n", lines.ToArray()) + "\n"));
            }
        }

        static void HomePage(Browser b, string dir, string profile, ScanResult r)
        {
            var seen = new HashSet<string>();
            foreach (var pref in new[] { "browser.startup.homepage", "browser.newtab.url" })
                foreach (var file in new[] { "user.js", "prefs.js" })
                {
                    string path = Path.Combine(dir, file);
                    if (!File.Exists(path)) continue;
                    var rx = new Regex("^\\s*user_pref\\(\"" + Regex.Escape(pref) + "\",\\s*\"(.*)\"\\);");
                    foreach (var line in File.ReadAllLines(path))
                    {
                        var m = rx.Match(line);
                        if (!m.Success || !seen.Add(pref)) continue;
                        string name = pref;
                        r.Items.Add(new Item { Kind = Kind.NewTab, Browser = b, Profile = profile,
                            Name = pref.EndsWith("homepage") ? "Home page" : "New tab address", Detail = m.Groups[1].Value, Status = "Set",
                            Remove = () => DropPref(dir, name), SetValue = v => SetPref(dir, name, v) });
                    }
                }
            if (!seen.Contains("browser.startup.homepage")) AddDefaultHome(b, dir, profile, r);
        }

        static void AddDefaultHome(Browser b, string dir, string profile, ScanResult r)
        {
            r.Items.Add(new Item { Kind = Kind.NewTab, Browser = b, Profile = profile, Name = "Home page", Detail = "Firefox Home (default)",
                SetValue = v => SetPref(dir, "browser.startup.homepage", v) });
        }

        static void DropPref(string dir, string pref)
        {
            foreach (var file in new[] { "user.js", "prefs.js" })
            {
                string path = Path.Combine(dir, file);
                if (!File.Exists(path)) continue;
                var lines = File.ReadAllLines(path);
                var keep = lines.Where(l => !l.TrimStart().StartsWith("user_pref(\"" + pref + "\"")).ToArray();
                if (keep.Length != lines.Length) Backup.Write(path, new UTF8Encoding(false).GetBytes(string.Join("\n", keep) + "\n"));
            }
        }
    }

    // ------------------------------------------------------------------ browsers
    static class Scanner
    {
        public static string Home;   // set by /home: to scan a copied or test profile instead of this user's

        public static List<Browser> Known()
        {
            string local = Home == null ? Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData) : Path.Combine(Home, "AppData", "Local");
            string roaming = Home == null ? Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData) : Path.Combine(Home, "AppData", "Roaming");
            Backup.Root = Path.Combine(local, "DC-Toolkit", "BrowserHealthBackup");
            Func<string, string, string, string, string, Browser> c = (name, dir, exe, proc, url) =>
                new Browser { Name = name, DataDir = dir, Exe = exe, Process = proc, SettingsUrl = url };
            var list = new List<Browser>
            {
                c("Google Chrome", Path.Combine(local, "Google", "Chrome", "User Data"), "chrome.exe", "chrome", "chrome://settings/search"),
                c("Chrome Beta", Path.Combine(local, "Google", "Chrome Beta", "User Data"), "chrome.exe", "chrome", "chrome://settings/search"),
                c("Microsoft Edge", Path.Combine(local, "Microsoft", "Edge", "User Data"), "msedge.exe", "msedge", "edge://settings/search"),
                c("Brave", Path.Combine(local, "BraveSoftware", "Brave-Browser", "User Data"), "brave.exe", "brave", "brave://settings/search"),
                c("Vivaldi", Path.Combine(local, "Vivaldi", "User Data"), "vivaldi.exe", "vivaldi", "vivaldi://settings/search"),
                c("Chromium", Path.Combine(local, "Chromium", "User Data"), "chrome.exe", "chromium", "chrome://settings/search"),
                c("Opera", Path.Combine(roaming, "Opera Software", "Opera Stable"), "opera.exe", "opera", "opera://settings"),
                c("Opera GX", Path.Combine(roaming, "Opera Software", "Opera GX Stable"), "opera.exe", "opera", "opera://settings"),
                c("Firefox", Path.Combine(roaming, "Mozilla", "Firefox"), "firefox.exe", "firefox", "about:preferences#search")
            };
            list[list.Count - 1].Firefox = true;
            return list;
        }

        public static ScanResult Scan()
        {
            var r = new ScanResult();
            foreach (var b in Known())
            {
                List<string> profiles;
                try { profiles = (b.Firefox ? Firefox.Profiles(b.DataDir) : Chromium.Profiles(b.DataDir)).ToList(); }
                catch (Exception ex) { r.Errors.Add(b.Name + ": " + ex.Message); continue; }
                if (profiles.Count == 0) continue;
                r.Browsers.Add(b.Name);
                foreach (var dir in profiles)
                    Chromium.Guard(r, b, Path.GetFileName(dir), "the profile", () => { if (b.Firefox) Firefox.Scan(b, dir, r); else Chromium.Scan(b, dir, r); });
            }
            return r;
        }

        public static Process[] Running(Browser b)
        {
            if (Home != null) return new Process[0];
            int session = Process.GetCurrentProcess().SessionId;
            return Process.GetProcessesByName(b.Process).Where(p => p.SessionId == session).ToArray();
        }

        // Asks the browser's windows to close, then ends whatever is left (Edge and Chrome keep background processes).
        public static bool Close(Browser b)
        {
            foreach (var p in Running(b)) try { p.CloseMainWindow(); } catch (Exception) { }
            for (int i = 0; i < 20 && Running(b).Length > 0; i++) System.Threading.Thread.Sleep(250);
            foreach (var p in Running(b)) try { p.Kill(); p.WaitForExit(3000); } catch (Exception) { }
            return Running(b).Length == 0;
        }
    }
}
