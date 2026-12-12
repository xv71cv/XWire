using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Principal;
using System.Text;
using System.Threading.Tasks;

namespace XWire.Services
{
    public class CommandResult
    {
        public int ExitCode { get; set; }
        public string StdOut { get; set; }
        public string StdErr { get; set; }
        public bool Success { get { return ExitCode == 0; } }
    }

    public static class ProcessHelper
    {
        public static bool IsAdministrator()
        {
            try
            {
                using (WindowsIdentity identity = WindowsIdentity.GetCurrent())
                {
                    WindowsPrincipal principal = new WindowsPrincipal(identity);
                    return principal.IsInRole(WindowsBuiltInRole.Administrator);
                }
            }
            catch
            {
                return false;
            }
        }

        public static bool RestartAsAdministrator()
        {
            try
            {
                string exePath = Assembly.GetExecutingAssembly().Location;
                ProcessStartInfo psi = new ProcessStartInfo
                {
                    FileName = exePath,
                    UseShellExecute = true,
                    Verb = "runas"
                };
                Process.Start(psi);
                return true;
            }
            catch (Exception ex)
            {
                Logger.Warn("Yönetici yükseltme iptal edildi veya başarısız: " + ex.Message);
                return false;
            }
        }

        public static Task<CommandResult> RunCommandAsync(string fileName, string arguments, string workingDirectory = null, int timeoutMs = 45000)
        {
            return Task.Run(delegate
            {
                CommandResult result = new CommandResult { ExitCode = -1, StdOut = "", StdErr = "" };
                try
                {
                    ProcessStartInfo psi = new ProcessStartInfo
                    {
                        FileName = fileName,
                        Arguments = arguments,
                        UseShellExecute = false,
                        RedirectStandardOutput = true,
                        RedirectStandardError = true,
                        CreateNoWindow = true,
                        StandardOutputEncoding = Encoding.UTF8,
                        StandardErrorEncoding = Encoding.UTF8
                    };
                    if (!string.IsNullOrEmpty(workingDirectory) && Directory.Exists(workingDirectory))
                    {
                        psi.WorkingDirectory = workingDirectory;
                    }

                    using (Process proc = new Process())
                    {
                        proc.StartInfo = psi;
                        StringBuilder sbOut = new StringBuilder();
                        StringBuilder sbErr = new StringBuilder();

                        proc.OutputDataReceived += delegate(object s, DataReceivedEventArgs e)
                        {
                            if (e.Data != null) sbOut.AppendLine(e.Data);
                        };
                        proc.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e)
                        {
                            if (e.Data != null) sbErr.AppendLine(e.Data);
                        };

                        proc.Start();
                        proc.BeginOutputReadLine();
                        proc.BeginErrorReadLine();

                        if (!proc.WaitForExit(timeoutMs))
                        {
                            try { proc.Kill(); } catch { }
                            result.ExitCode = -2;
                            result.StdErr = "Komut zaman aşımına uğradı.";
                        }
                        else
                        {
                            proc.WaitForExit();
                            result.ExitCode = proc.ExitCode;
                            result.StdOut = sbOut.ToString().Trim();
                            result.StdErr = sbErr.ToString().Trim();
                        }
                    }
                }
                catch (Exception ex)
                {
                    result.ExitCode = -1;
                    result.StdErr = ex.Message;
                }
                return result;
            });
        }

        public static void KillProcessesByName(string processNameWithoutExe)
        {
            try
            {
                Process[] procs = Process.GetProcessesByName(processNameWithoutExe);
                foreach (Process p in procs)
                {
                    try
                    {
                        p.Kill();
                        p.WaitForExit(3000);
                    }
                    catch { }
                    finally
                    {
                        p.Dispose();
                    }
                }
            }
            catch { }
        }

        public static void OpenFolder(string path)
        {
            try
            {
                if (!Directory.Exists(path)) Directory.CreateDirectory(path);
                Process.Start(new ProcessStartInfo
                {
                    FileName = path,
                    UseShellExecute = true
                });
            }
            catch (Exception ex)
            {
                Logger.Error("Klasör açılamadı: " + ex.Message);
            }
        }

        public static void OpenUrl(string url)
        {
            try
            {
                Process.Start(new ProcessStartInfo
                {
                    FileName = url,
                    UseShellExecute = true
                });
            }
            catch (Exception ex)
            {
                Logger.Error("Bağlantı açılamadı: " + ex.Message);
            }
        }
    }
}
