using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Net.Http;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace XWire.Services
{
    public class GitHubAsset
    {
        public string Name { get; set; }
        public string DownloadUrl { get; set; }
        public long Size { get; set; }
    }

    public static class GitHubDownloader
    {
        private static readonly HttpClient _http;

        static GitHubDownloader()
        {
            ServicePointManager.SecurityProtocol =
                SecurityProtocolType.Tls12 | (SecurityProtocolType)3072 | SecurityProtocolType.Tls11;
            _http = new HttpClient();
            _http.Timeout = TimeSpan.FromMinutes(3);
            _http.DefaultRequestHeaders.Add("User-Agent", "XWire-Turkey/1.0 (+Windows)");
            _http.DefaultRequestHeaders.Add("Accept", "application/vnd.github+json");
        }

        public static async Task<GitHubAsset> FindLatestReleaseAssetAsync(string ownerRepo, Func<string, bool> namePredicate)
        {
            string apiUrl = string.Format("https://api.github.com/repos/{0}/releases/latest", ownerRepo);
            Logger.Info(string.Format("GitHub sürümü sorgulanıyor: {0}", ownerRepo));

            string json = await _http.GetStringAsync(apiUrl);
            JavaScriptSerializer ser = new JavaScriptSerializer();
            ser.MaxJsonLength = 10 * 1024 * 1024;
            Dictionary<string, object> root = ser.Deserialize<Dictionary<string, object>>(json);

            if (root != null && root.ContainsKey("assets"))
            {
                ArrayList assets = root["assets"] as ArrayList;
                if (assets != null)
                {
                    foreach (object item in assets)
                    {
                        Dictionary<string, object> a = item as Dictionary<string, object>;
                        if (a == null) continue;
                        string name = a.ContainsKey("name") ? Convert.ToString(a["name"]) : "";
                        string url = a.ContainsKey("browser_download_url") ? Convert.ToString(a["browser_download_url"]) : "";
                        long size = a.ContainsKey("size") ? Convert.ToInt64(a["size"]) : 0;

                        if (!string.IsNullOrEmpty(name) && !string.IsNullOrEmpty(url) && namePredicate(name.ToLowerInvariant()))
                        {
                            return new GitHubAsset { Name = name, DownloadUrl = url, Size = size };
                        }
                    }
                }
            }
            return null;
        }

        public static async Task<string> DownloadFileAsync(string url, string destinationPath, Action<int> onProgress = null)
        {
            string dir = Path.GetDirectoryName(destinationPath);
            if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir))
            {
                Directory.CreateDirectory(dir);
            }

            Logger.Info("İndiriliyor: " + url);
            using (HttpResponseMessage resp = await _http.GetAsync(url, HttpCompletionOption.ResponseHeadersRead))
            {
                resp.EnsureSuccessStatusCode();
                long? total = resp.Content.Headers.ContentLength;

                using (Stream src = await resp.Content.ReadAsStreamAsync())
                using (FileStream dst = new FileStream(destinationPath, FileMode.Create, FileAccess.Write, FileShare.None, 81920, true))
                {
                    byte[] buffer = new byte[81920];
                    long totalRead = 0;
                    int read;
                    int lastPct = -1;

                    while ((read = await src.ReadAsync(buffer, 0, buffer.Length)) > 0)
                    {
                        await dst.WriteAsync(buffer, 0, read);
                        totalRead += read;
                        if (total.HasValue && total.Value > 0 && onProgress != null)
                        {
                            int pct = (int)((totalRead * 100L) / total.Value);
                            if (pct != lastPct)
                            {
                                lastPct = pct;
                                onProgress(pct);
                            }
                        }
                    }
                }
            }
            if (onProgress != null) onProgress(100);
            Logger.Success("İndirme tamamlandı: " + Path.GetFileName(destinationPath));
            return destinationPath;
        }

        public static Task ExtractZipOverwriteAsync(string zipPath, string extractDir)
        {
            return Task.Run(delegate
            {
                if (!Directory.Exists(extractDir)) Directory.CreateDirectory(extractDir);
                using (ZipArchive archive = ZipFile.OpenRead(zipPath))
                {
                    foreach (ZipArchiveEntry entry in archive.Entries)
                    {
                        string fullPath = Path.GetFullPath(Path.Combine(extractDir, entry.FullName));
                        string targetRoot = Path.GetFullPath(extractDir);
                        if (!fullPath.StartsWith(targetRoot, StringComparison.OrdinalIgnoreCase)) continue;

                        if (string.IsNullOrEmpty(entry.Name))
                        {
                            if (!Directory.Exists(fullPath)) Directory.CreateDirectory(fullPath);
                        }
                        else
                        {
                            string parent = Path.GetDirectoryName(fullPath);
                            if (!string.IsNullOrEmpty(parent) && !Directory.Exists(parent))
                            {
                                Directory.CreateDirectory(parent);
                            }
                            entry.ExtractToFile(fullPath, true);
                        }
                    }
                }
            });
        }

        public static string FindFileRecursive(string rootDir, string fileName)
        {
            if (!Directory.Exists(rootDir)) return null;
            try
            {
                string[] files = Directory.GetFiles(rootDir, fileName, SearchOption.AllDirectories);
                if (files != null && files.Length > 0)
                {
                    // Prefer x86_64 or x64 folders when multiple binaries exist
                    foreach (string f in files)
                    {
                        string lower = f.ToLowerInvariant();
                        if (lower.Contains("x86_64") || lower.Contains("x64") || lower.Contains("amd64"))
                            return f;
                    }
                    return files[0];
                }
            }
            catch { }
            return null;
        }
    }
}
