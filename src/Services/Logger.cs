using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using XWire.Models;

namespace XWire.Services
{
    public static class Logger
    {
        private static readonly object _lock = new object();
        private static readonly List<LogEntry> _entries = new List<LogEntry>();

        public static event Action<LogEntry> OnLog;

        public static string CurrentLogFile
        {
            get
            {
                return Path.Combine(
                    AppConfig.LogsDir,
                    string.Format("xwire-{0:yyyyMMdd}.log", DateTime.Now));
            }
        }

        public static void Info(string message) { Write(LogLevel.Info, message); }
        public static void Success(string message) { Write(LogLevel.Success, message); }
        public static void Warn(string message) { Write(LogLevel.Warning, message); }
        public static void Error(string message) { Write(LogLevel.Error, message); }

        public static void Write(LogLevel level, string message)
        {
            LogEntry entry = new LogEntry
            {
                Timestamp = DateTime.Now,
                Level = level,
                Message = message
            };

            lock (_lock)
            {
                _entries.Add(entry);
                if (_entries.Count > 1000)
                {
                    _entries.RemoveAt(0);
                }
                try
                {
                    File.AppendAllText(CurrentLogFile, entry.Formatted + Environment.NewLine, Encoding.UTF8);
                }
                catch { }
            }

            Action<LogEntry> handler = OnLog;
            if (handler != null)
            {
                try { handler(entry); } catch { }
            }
        }

        public static List<LogEntry> GetSnapshot()
        {
            lock (_lock)
            {
                return new List<LogEntry>(_entries);
            }
        }

        public static string GetFullText()
        {
            StringBuilder sb = new StringBuilder();
            foreach (LogEntry e in GetSnapshot())
            {
                sb.AppendLine(e.Formatted);
            }
            return sb.ToString();
        }
    }
}
