using System;

namespace XWire.Models
{
    public class ManagedServiceItem
    {
        public string ServiceName { get; set; }
        public string DisplayName { get; set; }
        public string EngineType { get; set; }
        public string Status { get; set; }
        public bool IsInstalled { get; set; }
        public bool IsRunning { get; set; }
    }

    public class NetworkAdapterInfo
    {
        public string Name { get; set; }
        public string Description { get; set; }
        public string Status { get; set; }
        public string CurrentDns { get; set; }

        public override string ToString()
        {
            return string.Format("{0} ({1})", Name, CurrentDns);
        }
    }

    public enum LogLevel
    {
        Info,
        Success,
        Warning,
        Error
    }

    public class LogEntry
    {
        public DateTime Timestamp { get; set; }
        public LogLevel Level { get; set; }
        public string Message { get; set; }

        public string Formatted
        {
            get
            {
                string tag = "INFO";
                if (Level == LogLevel.Success) tag = " OK ";
                else if (Level == LogLevel.Warning) tag = "WARN";
                else if (Level == LogLevel.Error) tag = "ERR ";
                return string.Format("[{0:HH:mm:ss}] [{1}] {2}", Timestamp, tag, Message);
            }
        }
    }
}
