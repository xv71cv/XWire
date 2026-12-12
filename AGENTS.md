# XWire Engineering Guide

Developer: `xv71cv`  
Engineering workflow follows [JohnCrickett/ai-assisted-engineering](https://github.com/JohnCrickett/ai-assisted-engineering): lean context, atomic changes, pure testable logic, and strict deterministic feedback loops.

## Architecture
- `src/Models/`: Pure data structures (`AppConfig`, `Presets`, `ServiceInfo`).
- `src/Services/`: Single-responsibility Windows services (`WireSockEngine`, `DpiEngines`, `DnsManager`, `ServiceManager`, `DiscordRepairService`, `GitHubDownloader`, `ProcessHelper`, `Logger`, `Localization`).
- `src/UI/`: Native matte dark WPF shell (`Theme`, `MainWindow`, and 6 pages under `src/UI/Pages/`).
- `tests/XWireTests.cs`: Deterministic unit tests covering config, WireSock, ProxiFyre, hosts parsing, and localization parity.
- `Assets/`: Brand logo (`xwire-logo.png`, embedded as `XWire.Logo.png`) and multi-resolution icon (`XWire.ico`).

## Constraints
- Target compiler: Windows built-in `.NET Framework 4.x` `csc.exe` (C# 5 syntax only).
- Build gate: `/warn:4 /warnaserror+ /codepage:65001`.
- UI rules: Native Windows 11 matte palette (`#18181B`, `#1F1F23`, solid `#2563EB`), `Segoe MDL2 Assets` icons, zero emojis, zero neon gradients.
- Scope: WireSock + WARP, GoodbyeDPI, ByeDPI + ProxiFyre, DNS & DoH, Discord Repair, Services & Logs. (Zapret intentionally excluded.)

## Deterministic Verification
Run on every change:
```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```
This builds `Assets\XWire.ico`, compiles `dist\XWire.exe` with warnings-as-errors, compiles and executes `XWireTests.exe`, and runs `XWire.exe --smoke-test`.
