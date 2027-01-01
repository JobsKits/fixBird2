# 脚本自述：
# - 名称：【Windows】部署.ps1；Created by Jobs on 2026年11月2日，星期一.
# - 用途：fzf选择本机受限穿透演示或正常服务器运行，构建当前维修工作台。
# - 范围：仅本项目独立运行目录、机器公共工具缓存与本次子进程；不改系统服务、PATH、防火墙或业务源码。
# - 显示：阶段耗时在交互终端原行刷新，行尾旋转。关窗提醒只在确认后显示一次。
# - 提示：正常入口先回车确认；Esc取消，子菜单左键返回；Ctrl+C停止本次服务和隧道。
# - 网页：启动成功后显示各端URL和离线二维码；fzf可打开公网／本机地址或扫码页，终端与服务保持运行。
# - 只读：-Check与-Plan不联网、不写入、不启动工具或服务；-Mode仅配合-Plan审阅。
[CmdletBinding()]
param(
    [switch]$Check,
    [switch]$Plan,
    [ValidateSet('private', 'lan', 'local', 'server')]
    [string]$Mode
)
# Jobs enter-choice emphasis is display-only; input and business decisions stay with callers.
# BEGIN JOBS_TERMINAL_STYLE_V1 - session-only colors; no profile or registry changes.
function New-JobsTerminalStyleState {
    if ($PSVersionTable.PSVersion.Major -lt 5) { return @{ JobsTerminalPlainFallback = $true; Before = @{} } }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or $Host.Name -ne 'ConsoleHost') { return $null }
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { return $null }
    if ((Test-Path Env:NO_COLOR) -or $env:TERM -ieq 'dumb' -or $env:PLAIN_OUTPUT -eq '1') { return $null }
    foreach ($key in [Environment]::GetEnvironmentVariables().Keys) {
        if ([string]$key -match '^(?i:SOURCE_?TREE)') { return $null }
    }
    if (-not ('Jobs.TerminalStyleV1.Native' -as [type])) {
        try {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
namespace Jobs.TerminalStyleV1 {
    public static class Native {
        [StructLayout(LayoutKind.Explicit, Size=20, CharSet=CharSet.Unicode)]
        public struct InputRecord {
            [FieldOffset(0)] public ushort Kind;
            [FieldOffset(4)] public int Down;
            [FieldOffset(8)] public ushort Repeat;
            [FieldOffset(10)] public ushort Key;
            [FieldOffset(12)] public ushort Scan;
            [FieldOffset(14)] public char Character;
            [FieldOffset(16)] public uint Modifiers;
        }
        [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
        [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
        [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint mode);
        [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint mode);
        [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, uint milliseconds);
        [DllImport("kernel32.dll")] static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint count);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool ReadConsoleInputW(IntPtr h, [Out] InputRecord[] records, uint count, out uint read);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool WriteConsoleInputW(IntPtr h, InputRecord[] records, uint count, out uint written);
        const string OwnerName = "JOBS_TERMINAL_STYLE_WINDOWS_OWNER";
        static readonly string[] Keys = { "10", "11", "4;0", "4;1", "4;2", "4;3", "4;4", "4;5", "4;6", "4;7", "4;8", "4;9", "4;10", "4;11", "4;12", "4;13", "4;14", "4;15" };
        static readonly string[] Hex = { "000000", "ff5f56", "5fd787", "ffd75f", "5fafff", "d787ff", "5fd7ff", "eeeeee", "9e9e9e", "ff8787", "87ffaf", "ffff87", "87bfff", "ffafff", "afffff", "ffffff" };
        static readonly Regex Reply = new Regex("\\x1b\\](?<key>10|11|4;[0-9]{1,2});(?<rgb>rgb:[0-9a-f]{1,4}/[0-9a-f]{1,4}/[0-9a-f]{1,4})(?:\\x07|\\x1b\\\\)", RegexOptions.IgnoreCase);
        public sealed class State {
            public IntPtr Input, Output;
            public uint OutputMode;
            public ConsoleColor Foreground, Background;
            public Dictionary<string,string> Original, Applied;
            public string Owner, PreviousOwner, Recovery;
            public bool Active, ModeChanged, Fallback;
            public Dictionary<string,string> EnvironmentBefore = new Dictionary<string,string>();
        }
        static string Escape(string key, string value) { return "\x1b]" + key + ";" + value + "\x07"; }
        static string Rgb(string hex) { return "rgb:" + hex.Substring(0,2) + "/" + hex.Substring(2,2) + "/" + hex.Substring(4,2); }
        static string Normal(string rgb) {
            string[] parts = rgb.Substring(4).Split('/');
            for (int n=0; n<3; n++) {
                int maximum = (1 << (4 * parts[n].Length)) - 1;
                int value = Convert.ToInt32(parts[n],16);
                parts[n] = ((value * 65535L + maximum/2) / maximum).ToString("x4");
            }
            return String.Join("/",parts);
        }
        // Preserve unrelated key/window records instead of consuming user input during color queries.
        static Dictionary<string,string> Query(State state) {
            uint pending;
            if (!GetNumberOfConsoleInputEvents(state.Input,out pending) || pending != 0) { return null; }
            StringBuilder commands = new StringBuilder();
            foreach (string key in Keys) { commands.Append(Escape(key,"?")); }
            Console.Write(commands.ToString());
            List<InputRecord> records = new List<InputRecord>();
            List<int> characterIndices = new List<int>();
            StringBuilder text = new StringBuilder();
            Dictionary<string,string> result = new Dictionary<string,string>();
            Stopwatch timer = Stopwatch.StartNew();
            try {
                while (timer.ElapsedMilliseconds < 600) {
                    if (result.Count == Keys.Length && GetNumberOfConsoleInputEvents(state.Input,out pending) && pending == 0) { break; }
                    if (WaitForSingleObject(state.Input,20) != 0) { continue; }
                    InputRecord[] item = new InputRecord[1]; uint read;
                    if (!ReadConsoleInputW(state.Input,item,1,out read) || read != 1) { break; }
                    int index = -1;
                    if (item[0].Kind == 1 && item[0].Character != '\0') {
                        if (item[0].Down != 0) { index = text.Length; text.Append(item[0].Character); }
                        else if (text.Length != 0 && text[text.Length-1] == item[0].Character) { index = text.Length-1; }
                    }
                    records.Add(item[0]); characterIndices.Add(index);
                    foreach (Match match in Reply.Matches(text.ToString())) {
                        string key = match.Groups["key"].Value;
                        if (Array.IndexOf(Keys,key) >= 0) { result[key] = match.Groups["rgb"].Value; }
                    }
                }
            } finally {
                bool[] used = new bool[text.Length];
                foreach (Match match in Reply.Matches(text.ToString())) {
                    for (int n=match.Index; n<match.Index+match.Length; n++) { used[n] = true; }
                }
                List<InputRecord> replay = new List<InputRecord>();
                for (int n=0; n<records.Count; n++) {
                    int index = characterIndices[n];
                    if (index < 0 || !used[index]) { replay.Add(records[n]); }
                }
                if (replay.Count != 0) {
                    uint written;
                    if (!WriteConsoleInputW(state.Input,replay.ToArray(),(uint)replay.Count,out written) || written != replay.Count) {
                        Console.Error.WriteLine("[Jobs] Could not replay terminal input; color protection is unavailable.");
                        result.Clear();
                    }
                }
            }
            return result.Count == Keys.Length ? result : null;
        }
        static void Plain(State state) {
            foreach (string key in new string[] { "NO_COLOR", "PLAIN_OUTPUT", "FORCE_COLOR", "CLICOLOR", "ANSI_COLORS_DISABLED" }) {
                state.EnvironmentBefore[key] = Environment.GetEnvironmentVariable(key);
                Environment.SetEnvironmentVariable(key, key == "FORCE_COLOR" || key == "CLICOLOR" ? "0" : "1");
            }
            state.Fallback = true;
        }
        public static void Enter(State state) {
            try {
                state.Input = GetStdHandle(-10); state.Output = GetStdHandle(-11);
                uint inputMode;
                if (!GetConsoleMode(state.Input,out inputMode) || !GetConsoleMode(state.Output,out state.OutputMode)) { Plain(state); return; }
                IntPtr window = GetConsoleWindow();
                if (window == IntPtr.Zero) { Plain(state); return; }
                string identity = window.ToInt64().ToString("x");
                state.PreviousOwner = Environment.GetEnvironmentVariable(OwnerName);
                if (!String.IsNullOrEmpty(state.PreviousOwner)) {
                    string[] owner = state.PreviousOwner.Split(':');
                    int pid; long started;
                    if (owner.Length == 3 && owner[0] == identity && Int32.TryParse(owner[1],out pid) && Int64.TryParse(owner[2],out started)) {
                        try { if (Process.GetProcessById(pid).StartTime.ToUniversalTime().Ticks == started) { return; } } catch {}
                    }
                }
                state.Foreground = Console.ForegroundColor; state.Background = Console.BackgroundColor;
                if ((state.OutputMode & 4) == 0) {
                    if (!SetConsoleMode(state.Output,state.OutputMode | 4)) { Plain(state); return; }
                    state.ModeChanged = true;
                }
                state.Original = Query(state);
                if (state.Original == null) { Restore(state); Plain(state); return; }
                state.Applied = new Dictionary<string,string>();
                state.Applied["10"] = "rgb:ff/ff/ff"; state.Applied["11"] = "rgb:00/00/00";
                for (int n=0; n<16; n++) { state.Applied["4;"+n] = Rgb(Hex[n]); }
                StringBuilder restore = new StringBuilder();
                foreach (string key in Keys) { restore.Append(Escape(key,state.Original[key])); }
                string encoded = Convert.ToBase64String(Encoding.UTF8.GetBytes(restore.ToString()));
                state.Recovery = Path.Combine(Path.GetTempPath(),"JobsTerminalStyle-"+Process.GetCurrentProcess().Id+"-"+Guid.NewGuid().ToString("N")+".ps1");
                string manual = "# Restore only the session colors saved by this Jobs script.\r\n"+
                    "if ([Console]::IsOutputRedirected) { throw 'Run in the original console.' }\r\n"+
                    "Add-Type -Namespace Jobs -Name RecoveryConsole -MemberDefinition '[System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern System.IntPtr GetStdHandle(int n); [System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern bool GetConsoleMode(System.IntPtr h, out uint m); [System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern bool SetConsoleMode(System.IntPtr h, uint m);'\r\n"+
                    "$h = [Jobs.RecoveryConsole]::GetStdHandle(-11); [uint32]$m = 0\r\n"+
                    "if (-not [Jobs.RecoveryConsole]::GetConsoleMode($h, [ref]$m)) { throw 'Run in the original console.' }\r\n"+
                    "try {\r\nif (-not [Jobs.RecoveryConsole]::SetConsoleMode($h, ($m -bor 4))) { throw 'Cannot enable terminal recovery.' }\r\n"+
                    "[Console]::Write([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('"+encoded+"')))\r\n"+
                    "[Console]::ForegroundColor = [ConsoleColor]"+((int)state.Foreground)+"\r\n"+
                    "[Console]::BackgroundColor = [ConsoleColor]"+((int)state.Background)+"\r\n"+
                    "[Console]::Write([string][char]27 + '[39;49m')\r\n"+
                    "} finally { [void][Jobs.RecoveryConsole]::SetConsoleMode($h, $m) }\r\n";
                File.WriteAllText(state.Recovery,manual,new UTF8Encoding(false));
                state.Owner = identity+":"+Process.GetCurrentProcess().Id+":"+Process.GetCurrentProcess().StartTime.ToUniversalTime().Ticks;
                Environment.SetEnvironmentVariable(OwnerName,state.Owner);
                state.Active = true;
                foreach (string key in Keys) { Console.Write(Escape(key,state.Applied[key])); }
                Console.ForegroundColor = ConsoleColor.White; Console.BackgroundColor = ConsoleColor.Black;
                Dictionary<string,string> check = Query(state);
                foreach (string key in Keys) {
                    if (check == null || Normal(check[key]) != Normal(state.Applied[key])) { Restore(state); Plain(state); return; }
                }
            } catch (Exception error) {
                Restore(state); Plain(state);
                Console.Error.WriteLine("[Jobs] Terminal style unavailable: " + error.Message);
            }
        }
        public static void Restore(State state) {
            if (state == null) { return; }
            try {
                if (state.Active) {
                    Dictionary<string,string> current = Query(state);
                    bool complete = current != null;
                    if (current != null) {
                        bool restoreForeground = Console.ForegroundColor == ConsoleColor.White && Normal(current["10"]) == Normal(state.Applied["10"]) && Normal(current["4;15"]) == Normal(state.Applied["4;15"]);
                        bool restoreBackground = Console.BackgroundColor == ConsoleColor.Black && Normal(current["11"]) == Normal(state.Applied["11"]) && Normal(current["4;0"]) == Normal(state.Applied["4;0"]);
                        foreach (string key in Keys) {
                            if (Normal(current[key]) == Normal(state.Applied[key])) { Console.Write(Escape(key,state.Original[key])); }
                            else if (Normal(current[key]) != Normal(state.Original[key])) {
                                complete = false; Console.Error.WriteLine("[Jobs] Kept a concurrent color change: " + key);
                            }
                        }
                        if (restoreForeground) { Console.ForegroundColor = state.Foreground; Console.Write("\x1b[39m"); }
                        if (restoreBackground) { Console.BackgroundColor = state.Background; Console.Write("\x1b[49m"); }
                    }
                    if (complete) {
                        Dictionary<string,string> check = Query(state);
                        foreach (string key in Keys) { if (check == null || Normal(check[key]) != Normal(state.Original[key])) { complete = false; } }
                    }
                    if (complete) { File.Delete(state.Recovery); }
                    else { Console.Error.WriteLine("[Jobs] Color restore needs review. Manual recovery: powershell -NoProfile -File \""+state.Recovery+"\""); }
                }
            } catch (Exception error) {
                Console.Error.WriteLine("[Jobs] Color restore failed: "+error.Message+"; recovery: "+state.Recovery);
            } finally {
                if (state.Owner != null && Environment.GetEnvironmentVariable(OwnerName) == state.Owner) { Environment.SetEnvironmentVariable(OwnerName,state.PreviousOwner); }
                state.Active = false;
                uint currentMode;
                if (state.ModeChanged && GetConsoleMode(state.Output,out currentMode) && currentMode == (state.OutputMode | 4)) { SetConsoleMode(state.Output,state.OutputMode); }
                state.ModeChanged = false;
                if (state.Fallback) {
                    foreach (KeyValuePair<string,string> pair in state.EnvironmentBefore) {
                        string applied = pair.Key == "FORCE_COLOR" || pair.Key == "CLICOLOR" ? "0" : "1";
                        if (Environment.GetEnvironmentVariable(pair.Key) == applied) { Environment.SetEnvironmentVariable(pair.Key,pair.Value); }
                    }
                    state.Fallback = false;
                }
            }
        }
    }
}
'@
        } catch {
            [Console]::Error.WriteLine('[Jobs] Terminal style setup failed; using plain output: ' + $_.Exception.Message)
            return @{ JobsTerminalPlainFallback = $true; Before = @{} }
        }
    }
    return New-Object Jobs.TerminalStyleV1.Native+State
}
# Guard setup is optional; failure keeps business behavior and the user's original terminal settings.
function Start-JobsTerminalStyle {
    param($State)
    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {
        foreach ($key in @('NO_COLOR', 'PLAIN_OUTPUT', 'FORCE_COLOR', 'CLICOLOR', 'ANSI_COLORS_DISABLED')) {
            $State.Before[$key] = [Environment]::GetEnvironmentVariable($key)
            [Environment]::SetEnvironmentVariable($key, $(if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }))
        }
        return
    }
    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Enter($State) }
}
# A finally block also runs for script exit and Ctrl+C; direct .NET calls avoid stopped pipelines.
function Stop-JobsTerminalStyle {
    param($State)
    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {
        foreach ($key in $State.Before.Keys) {
            $applied = if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }
            if ([Environment]::GetEnvironmentVariable($key) -ceq $applied) { [Environment]::SetEnvironmentVariable($key, $State.Before[$key]) }
        }
        return
    }
    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Restore($State) }
}
# END JOBS_TERMINAL_STYLE_V1

$__jobsTerminalStyleState = $null
try {
    if ($MyInvocation.InvocationName -ne '.') {
        $__jobsTerminalStyleState = New-JobsTerminalStyleState
        Start-JobsTerminalStyle $__jobsTerminalStyleState
    }
# BEGIN JOBS_TERMINAL_STYLE_ORIGINAL_BODY
# BEGIN JOBS_EMBEDDED_TOOLS
function Get-JobsDeployToolLock {
    return @'
tool	os	arch	version	filename	sha256	url	kind
cloudflared	darwin	amd64	2026.10.7	cloudflared-darwin-amd64.tgz	02f3edfd87684dd5b705607688e4eb4b323f6e777b81e7b3a85af556aa356848	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-darwin-amd64.tgz	tar.gz
cloudflared	darwin	arm64	2026.10.7	cloudflared-darwin-arm64.tgz	3586ccf397e98e5f437e60e7c307ca6ac463e110580503af8bb8e6f9ebf831bd	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-darwin-arm64.tgz	tar.gz
cloudflared	linux	amd64	2026.10.7	cloudflared-linux-amd64	1f99fb518b83dec2ba8d870a7cc991d82a77e6196295a3d2754ba17ab9f91872	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-linux-amd64	binary
cloudflared	linux	arm64	2026.10.7	cloudflared-linux-arm64	3df43aedc9ff291d1735b5cb576cb97e0b157488796db2e32b28aecabb445775	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-linux-arm64	binary
cloudflared	windows	amd64	2026.10.7	cloudflared-windows-amd64.exe	2493dbc168923bb3e59e5e7716f71deced92992eea9acd6e9d74f84ac7751343	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-windows-amd64.exe	binary
fzf	darwin	amd64	0.74.5	fzf-0.74.5-darwin_amd64.tar.gz	aca6cab692e6c069e724a43070a448e18586c7c0fdd1139f6d487ec1680599ed	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-darwin_amd64.tar.gz	tar.gz
fzf	darwin	arm64	0.74.5	fzf-0.74.5-darwin_arm64.tar.gz	ada808c7401b9949ce8842274ac16a6b6193fd32dcada396884a6a9a89e5985a	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-darwin_arm64.tar.gz	tar.gz
fzf	freebsd	amd64	0.74.5	fzf-0.74.5-freebsd_amd64.tar.gz	a1740d86e8e061d99d13925ba85432948d23d9cf9d0a9d0f7ab547931a2d6fdb	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-freebsd_amd64.tar.gz	tar.gz
fzf	linux	amd64	0.74.5	fzf-0.74.5-linux_amd64.tar.gz	d47d7f882972c7d674dbbba998ffa4116e68379616ffac7695d0671e9a722c5f	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-linux_amd64.tar.gz	tar.gz
fzf	linux	arm64	0.74.5	fzf-0.74.5-linux_arm64.tar.gz	cf058001da21724a469b714a29cf4aab9cbe860d218a0d6c1b5b661efad7784c	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-linux_arm64.tar.gz	tar.gz
fzf	windows	amd64	0.74.5	fzf-0.74.5-windows_amd64.zip	01f854ec8b9b47c99a7d78023638f7d2056cfb0af56b72dabd112032eed3993e	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-windows_amd64.zip	zip
fzf	windows	arm64	0.74.5	fzf-0.74.5-windows_arm64.zip	45d8f69b7660ac0c59118c9ccaccdea305d56fdd74a3599aa357cbb374ebd61e	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-windows_arm64.zip	zip
go	darwin	amd64	1.27.3	go1.27.3.darwin-amd64.tar.gz	b6f8e931e4ab497fcde6da8ae4499a58f9d258e55c8a80824a516eae5950a750	https://go.dev/dl/go1.27.3.darwin-amd64.tar.gz	tar.gz
go	darwin	arm64	1.27.3	go1.27.3.darwin-arm64.tar.gz	dd3908cf20959d798c1e06ebe5b72213f0505ce01373b40ce3110975a6cd99c2	https://go.dev/dl/go1.27.3.darwin-arm64.tar.gz	tar.gz
go	freebsd	amd64	1.27.3	go1.27.3.freebsd-amd64.tar.gz	c15c88d07d6b2d2db5df7b65d9b9c73d631ac4e787da04e2bef2a5b6952c2cbb	https://go.dev/dl/go1.27.3.freebsd-amd64.tar.gz	tar.gz
go	freebsd	arm64	1.27.3	go1.27.3.freebsd-arm64.tar.gz	cca2dd0aa1cf6df18df55762ee9fe6ee31c77ebcfc51e8c635d333e14aa9e2c1	https://go.dev/dl/go1.27.3.freebsd-arm64.tar.gz	tar.gz
go	linux	amd64	1.27.3	go1.27.3.linux-amd64.tar.gz	65efbc80fdc1fa2cd2631cad5b481777a68e8725f34e89f50fc6ac714e379b40	https://go.dev/dl/go1.27.3.linux-amd64.tar.gz	tar.gz
go	linux	arm64	1.27.3	go1.27.3.linux-arm64.tar.gz	a06e99309dbcbdca1a8ccd2282c3ee146e55930886e26b4f1193269587165f49	https://go.dev/dl/go1.27.3.linux-arm64.tar.gz	tar.gz
go	windows	amd64	1.27.3	go1.27.3.windows-amd64.zip	f26081f438319757f8a1b46d7d0b2c5ec7583d4038e485e0aa725cfde7885fff	https://go.dev/dl/go1.27.3.windows-amd64.zip	zip
go	windows	arm64	1.27.3	go1.27.3.windows-arm64.zip	c507872ff21f8a7cd3c1c217b059c6f7271a4a9d8e692810ef9dd3e1f601197c	https://go.dev/dl/go1.27.3.windows-arm64.zip	zip
'@
}

# 只向已有的本轮工作目录写入构建所需的源码与锁。
function Write-JobsDeploySources([string]$Directory) {
    $utf8 = [Text.UTF8Encoding]::new($false)
    foreach ($name in @('resolver-src','qr-src')) {
        $target = Join-Path $Directory $name
        if (Test-Path -LiteralPath $target) { throw "构建目录已占用：$target" }
        [void][IO.Directory]::CreateDirectory($target)
    }
    [IO.File]::WriteAllText((Join-Path $Directory 'bootstrap.tsv'), ((Get-JobsDeployToolLock).Replace("`r","") + "`n"), $utf8)
    $text = @'
module jobs.local/deployversions

go 1.24.0
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'resolver-src/go.mod'), ($text.Replace("`r","") + "`n"), $utf8)
    $text = @'
// Jobs · 只读解析官方稳定版本与资产摘要；安装和生命周期留在各平台入口。
package main

import (
	"bytes"
	"context"
	"crypto/x509"
	"encoding/csv"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const (
	goMetadataURL = "https://go.dev/dl/?mode=json"
	metadataLimit = 8 * 1024 * 1024
	queryTimeout  = 15 * time.Second
)

var (
	versionPattern    = regexp.MustCompile(`^(?:go|v)?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(?:\.(0|[1-9][0-9]*))?$`)
	shaPattern        = regexp.MustCompile(`^[0-9a-fA-F]{64}$`)
	manifestHeader    = []string{"tool", "os", "arch", "version", "filename", "sha256", "url", "kind"}
	errSourceRedirect = errors.New("官方元数据接口重定向，拒绝切换来源")
)

type retryableMetadataError struct{ err error }

func (e retryableMetadataError) Error() string { return e.err.Error() }
func (e retryableMetadataError) Unwrap() error { return e.err }

type releaseRecord struct {
	Tool, OS, Arch, Version, Filename, SHA256, URL, Kind string
}

func (r releaseRecord) fields() []string {
	return []string{r.Tool, r.OS, r.Arch, r.Version, r.Filename, r.SHA256, r.URL, r.Kind}
}

func unsupported(tool, platform, arch, version string) releaseRecord {
	return releaseRecord{tool, platform, arch, version, "-", "-", "-", "unsupported"}
}

func parseVersion(value string) ([3]uint64, error) {
	var result [3]uint64
	match := versionPattern.FindStringSubmatch(value)
	if match == nil {
		return result, errors.New("版本须为正式数字版本，例如 1.27.4、v0.75.0；不接受预发布或附加文字")
	}
	for i := range result {
		if match[i+1] == "" {
			continue
		}
		n, err := strconv.ParseUint(match[i+1], 10, 32)
		if err != nil {
			return result, errors.New("版本数字超出范围")
		}
		result[i] = n
	}
	return result, nil
}

func compareVersion(left, right string) (int, error) {
	a, err := parseVersion(left)
	if err != nil {
		return 0, err
	}
	b, err := parseVersion(right)
	if err != nil {
		return 0, err
	}
	for i := range a {
		if a[i] < b[i] {
			return -1, nil
		}
		if a[i] > b[i] {
			return 1, nil
		}
	}
	return 0, nil
}

func officialClient() *http.Client {
	transport := http.DefaultTransport.(*http.Transport).Clone()
	transport.DialContext = (&net.Dialer{Timeout: 5 * time.Second, KeepAlive: 30 * time.Second}).DialContext
	transport.TLSHandshakeTimeout = 5 * time.Second
	transport.ResponseHeaderTimeout = 8 * time.Second
	return &http.Client{
		Timeout:   queryTimeout,
		Transport: transport,
		CheckRedirect: func(_ *http.Request, _ []*http.Request) error {
			return errSourceRedirect
		},
	}
}

type versionResolver struct{ client *http.Client }

func (v versionResolver) readJSON(ctx context.Context, endpoint string, target any) error {
	request, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return err
	}
	request.Header.Set("User-Agent", "JobsDeployVersionResolver/1")
	request.Header.Set("Accept", "application/json")
	if strings.HasPrefix(endpoint, "https://api.github.com/") {
		request.Header.Set("Accept", "application/vnd.github+json")
		request.Header.Set("X-GitHub-Api-Version", "2022-11-28")
	}
	response, err := v.client.Do(request)
	if err != nil {
		var unknown x509.UnknownAuthorityError
		var invalid x509.CertificateInvalidError
		var hostname x509.HostnameError
		if errors.Is(err, errSourceRedirect) || errors.As(err, &unknown) || errors.As(err, &invalid) || errors.As(err, &hostname) {
			return fmt.Errorf("官方元数据来源或证书校验失败: %w", err)
		}
		return retryableMetadataError{fmt.Errorf("查询官方版本元数据暂时失败: %w", err)}
	}
	defer response.Body.Close()
	if response.StatusCode != http.StatusOK {
		err := fmt.Errorf("官方版本元数据返回 HTTP %d", response.StatusCode)
		if response.StatusCode == 429 || response.StatusCode >= 500 && response.StatusCode <= 599 || response.StatusCode == 403 && strings.HasPrefix(endpoint, "https://api.github.com/") && response.Header.Get("X-RateLimit-Remaining") == "0" {
			return retryableMetadataError{err}
		}
		return err
	}
	raw, err := io.ReadAll(io.LimitReader(response.Body, metadataLimit+1))
	if err != nil {
		return retryableMetadataError{fmt.Errorf("读取官方元数据暂时失败: %w", err)}
	}
	if len(raw) > metadataLimit {
		return errors.New("官方版本元数据超出大小限制")
	}
	decoder := json.NewDecoder(bytes.NewReader(raw))
	if err := decoder.Decode(target); err != nil {
		return errors.New("官方版本元数据不是有效 JSON")
	}
	var trailing any
	if err := decoder.Decode(&trailing); err != io.EOF {
		return errors.New("官方版本元数据含额外内容")
	}
	return nil
}

type goRelease struct {
	Version string `json:"version"`
	Stable  bool   `json:"stable"`
	Files   []struct {
		Filename string `json:"filename"`
		OS       string `json:"os"`
		Arch     string `json:"arch"`
		Version  string `json:"version"`
		SHA256   string `json:"sha256"`
		Kind     string `json:"kind"`
	} `json:"files"`
}

func (v versionResolver) resolveGo(ctx context.Context, platform, arch, minimum string) (releaseRecord, error) {
	var releases []goRelease
	if err := v.readJSON(ctx, goMetadataURL, &releases); err != nil {
		return releaseRecord{}, err
	}
	var latest *goRelease
	for i := range releases {
		candidate := &releases[i]
		if !candidate.Stable {
			continue
		}
		if !strings.HasPrefix(candidate.Version, "go") {
			return releaseRecord{}, errors.New("Go 正式版本缺少 go 前缀")
		}
		if _, err := parseVersion(candidate.Version); err != nil {
			return releaseRecord{}, fmt.Errorf("Go 正式版本标记无效: %w", err)
		}
		if latest == nil {
			latest = candidate
			continue
		}
		order, _ := compareVersion(candidate.Version, latest.Version)
		if order > 0 {
			latest = candidate
		} else if order == 0 {
			return releaseRecord{}, errors.New("Go 官方元数据含重复正式版本")
		}
	}
	if latest == nil {
		return releaseRecord{}, errors.New("Go 官方元数据没有正式稳定版")
	}
	version := strings.TrimPrefix(latest.Version, "go")
	if minimum != "" {
		order, err := compareVersion(version, minimum)
		if err != nil {
			return releaseRecord{}, err
		}
		if order < 0 {
			return releaseRecord{}, fmt.Errorf("最新 Go %s 低于项目要求 %s", version, minimum)
		}
	}
	result := unsupported("go", platform, arch, version)
	extension, kind := ".tar.gz", "tar.gz"
	if platform == "windows" {
		extension, kind = ".zip", "zip"
	}
	expected := "go" + version + "." + platform + "-" + arch + extension
	found := false
	for _, file := range latest.Files {
		if file.OS != platform || file.Arch != arch || file.Kind != "archive" {
			continue
		}
		if found || file.Filename != expected || file.Version != latest.Version || !shaPattern.MatchString(file.SHA256) {
			return releaseRecord{}, errors.New("Go 目标归档名称、版本或 SHA256 不符合官方合同")
		}
		found = true
		result = releaseRecord{"go", platform, arch, version, expected, strings.ToLower(file.SHA256), "https://go.dev/dl/" + expected, kind}
	}
	return result, nil
}

type githubRelease struct {
	Tag        string `json:"tag_name"`
	Draft      bool   `json:"draft"`
	Prerelease bool   `json:"prerelease"`
	Assets     []struct {
		Name   string `json:"name"`
		URL    string `json:"browser_download_url"`
		Digest string `json:"digest"`
	} `json:"assets"`
}

func githubTarget(tool, platform, arch, version string) (repo, tag, name, kind string) {
	if tool == "fzf" {
		extension := ".tar.gz"
		kind = "tar.gz"
		if platform == "windows" {
			extension, kind = ".zip", "zip"
		}
		return "junegunn/fzf", "v" + version, "fzf-" + version + "-" + platform + "_" + arch + extension, kind
	}
	name, kind = "cloudflared-"+platform+"-"+arch, "binary"
	if platform == "darwin" {
		name, kind = name+".tgz", "tar.gz"
	} else if platform == "windows" {
		name += ".exe"
	}
	return "cloudflare/cloudflared", version, name, kind
}

func (v versionResolver) resolveGitHub(ctx context.Context, tool, platform, arch, lockPath string) (releaseRecord, error) {
	repo, _, _, _ := githubTarget(tool, platform, arch, "0.0.0")
	var release githubRelease
	if err := v.readJSON(ctx, "https://api.github.com/repos/"+repo+"/releases/latest", &release); err != nil {
		return releaseRecord{}, err
	}
	if release.Draft || release.Prerelease {
		return releaseRecord{}, errors.New("GitHub latest 不是正式稳定发布")
	}
	version := release.Tag
	if tool == "fzf" {
		if !strings.HasPrefix(version, "v") {
			return releaseRecord{}, errors.New("fzf 正式版本标记须以 v 开头")
		}
		version = strings.TrimPrefix(version, "v")
	}
	if _, err := parseVersion(version); err != nil || strings.HasPrefix(version, "go") || strings.HasPrefix(version, "v") || strings.Count(version, ".") != 2 {
		return releaseRecord{}, errors.New("GitHub 正式版本标记不是三段数字版本")
	}
	_, tag, name, kind := githubTarget(tool, platform, arch, version)
	expectedURL := "https://github.com/" + repo + "/releases/download/" + tag + "/" + name
	result := unsupported(tool, platform, arch, version)
	found := false
	for _, asset := range release.Assets {
		if asset.Name != name {
			continue
		}
		if found || asset.URL != expectedURL {
			return releaseRecord{}, errors.New("GitHub 目标资产重复或下载地址不符合官方合同")
		}
		found = true
		result = releaseRecord{tool, platform, arch, version, name, "", expectedURL, kind}
		if asset.Digest == "" {
			digest, err := lockedDigest(lockPath, result)
			if err != nil {
				return releaseRecord{}, err
			}
			result.SHA256 = digest
		} else {
			if !strings.HasPrefix(asset.Digest, "sha256:") || !shaPattern.MatchString(strings.TrimPrefix(asset.Digest, "sha256:")) {
				return releaseRecord{}, errors.New("GitHub 目标资产没有有效 SHA256 digest")
			}
			result.SHA256 = strings.ToLower(strings.TrimPrefix(asset.Digest, "sha256:"))
		}
	}
	return result, nil
}

// 旧锁只能补同一最新发布、平台及资产的缺失摘要，不能回退版本。
func lockedDigest(path string, expected releaseRecord) (string, error) {
	if path == "" {
		return "", errors.New("最新官方资产缺少 digest，且未提供可精确匹配的受控锁清单")
	}
	file, err := os.Open(path)
	if err != nil {
		return "", fmt.Errorf("读取受控锁清单失败: %w", err)
	}
	defer file.Close()
	raw, err := io.ReadAll(io.LimitReader(file, 1024*1024+1))
	if err != nil || len(raw) > 1024*1024 {
		return "", errors.New("受控锁清单不可读或超出大小限制")
	}
	reader := csv.NewReader(bytes.NewReader(raw))
	reader.Comma = '\t'
	reader.FieldsPerRecord = 8
	header, err := reader.Read()
	if err != nil || strings.Join(header, "\t") != strings.Join(manifestHeader, "\t") {
		return "", errors.New("受控锁清单表头无效")
	}
	digest := ""
	for {
		fields, err := reader.Read()
		if err == io.EOF {
			break
		}
		if err != nil {
			return "", errors.New("受控锁清单 TSV 格式无效")
		}
		if fields[0] != expected.Tool || fields[1] != expected.OS || fields[2] != expected.Arch || fields[3] != expected.Version || fields[4] != expected.Filename || fields[6] != expected.URL || fields[7] != expected.Kind {
			continue
		}
		if digest != "" || !shaPattern.MatchString(fields[5]) {
			return "", errors.New("受控锁清单摘要无效或目标条目重复")
		}
		digest = strings.ToLower(fields[5])
	}
	if digest == "" {
		return "", errors.New("最新官方资产缺少 digest，受控锁清单没有同版本、平台、文件及URL的摘要")
	}
	return digest, nil
}

func run(args []string, out, errOut io.Writer, client *http.Client) int {
	flags := flag.NewFlagSet("deploy-versions", flag.ContinueOnError)
	flags.SetOutput(errOut)
	tool := flags.String("tool", "", "go、fzf 或 cloudflared")
	platform := flags.String("os", "", "darwin、linux、windows 或 freebsd")
	arch := flags.String("arch", "", "amd64 或 arm64")
	minimum := flags.String("minimum-go", "", "项目最低 Go 正式版本")
	lockPath := flags.String("locked-manifest", "", "仅补同版本资产缺失摘要的受控 TSV")
	installed := flags.String("compare", "", "比较已安装正式版本")
	latest := flags.String("at-least", "", "比较要求的正式版本")
	moduleReport := flags.Bool("module-report", false, "只读检查临时模块副本的可用更新")
	upgradeReport := flags.Bool("upgrade-module-report", false, "按报告更新和回归后端，发布源码模块锁")
	updateReport := flags.String("update-report", "", "本轮模块更新 TSV")
	tests := flags.String("external-tests", "", "后端外置 Go 回归目录")

	goBin := flags.String("go-bin", "", "调用方已验证的Go SDK绝对路径")
	moduleDir := flags.String("module-dir", "", "源码Go模块目录")
	modfile := flags.String("modfile", "", "模块外运行目录中的临时.mod副本")
	reportSeconds := flags.Int("timeout-seconds", 30, "只读模块检查时限，1—300秒")
	failure := func(err error) int {
		fmt.Fprintln(errOut, err)
		var retry retryableMetadataError
		if errors.As(err, &retry) {
			return 75
		}
		return 2
	}
	if err := flags.Parse(args); err != nil {
		return 2
	}
	if flags.NArg() != 0 {
		return failure(errors.New("不接受位置参数"))
	}
	if *upgradeReport {
		if *moduleReport || *goBin == "" || *moduleDir == "" || *modfile == "" || *updateReport == "" || *tests == "" ||
			*tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" || *installed != "" || *latest != "" {
			return failure(errors.New("模块更新参数不完整或互相冲突"))
		}
		if err := upgradeModuleReport(*goBin, *moduleDir, *modfile, *updateReport, *tests, out, errOut); err != nil {
			return failure(err)
		}
		fmt.Fprintln(out, "后端依赖已写入源码 go.mod 与 go.sum。")
		return 0
	}
	if *updateReport != "" || *tests != "" {
		return failure(errors.New("更新报告和测试路径须与 upgrade-module-report 一起使用"))
	}
	if *moduleReport {
		if *goBin == "" || *moduleDir == "" || *modfile == "" || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" || *installed != "" || *latest != "" {
			return failure(errors.New("module-report仅接受go-bin、module-dir、modfile及timeout-seconds"))
		}
		return runModuleReport(*goBin, *moduleDir, *modfile, *reportSeconds, out, errOut)
	}
	reportFlags := false
	flags.Visit(func(f *flag.Flag) {
		if f.Name == "go-bin" || f.Name == "module-dir" || f.Name == "modfile" || f.Name == "timeout-seconds" {
			reportFlags = true
		}
	})
	if reportFlags {
		return failure(errors.New("报告参数须与module-report模式一起使用"))
	}
	if *installed != "" || *latest != "" {
		if *installed == "" || *latest == "" || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" {
			return failure(errors.New("比较模式仅接受 --compare 与 --at-least"))
		}
		order, err := compareVersion(*installed, *latest)
		if err != nil {
			return failure(err)
		}
		if order >= 0 {
			fmt.Fprintln(out, "1")
		} else {
			fmt.Fprintln(out, "0")
			return 1
		}
		return 0
	}
	if *tool != "go" && *tool != "fzf" && *tool != "cloudflared" {
		return failure(errors.New("请选择受支持的 tool"))
	}
	if *platform != "darwin" && *platform != "linux" && *platform != "windows" && *platform != "freebsd" {
		return failure(errors.New("请选择受支持的 os"))
	}
	if *arch != "amd64" && *arch != "arm64" {
		return failure(errors.New("请选择受支持的 arch"))
	}
	if *minimum != "" {
		if *tool != "go" {
			return failure(errors.New("minimum-go 仅适用于 Go 查询"))
		}
		if _, err := parseVersion(*minimum); err != nil {
			return failure(err)
		}
	}
	if client == nil {
		client = officialClient()
	}
	ctx, cancel := context.WithTimeout(context.Background(), queryTimeout)
	defer cancel()
	resolver := versionResolver{client: client}
	var record releaseRecord
	var err error
	if *tool == "go" {
		record, err = resolver.resolveGo(ctx, *platform, *arch, *minimum)
	} else {
		record, err = resolver.resolveGitHub(ctx, *tool, *platform, *arch, *lockPath)
	}
	if err != nil {
		return failure(err)
	}
	fmt.Fprintln(out, strings.Join(record.fields(), "\t"))
	return 0
}

func main() { os.Exit(run(os.Args[1:], os.Stdout, os.Stderr, nil)) }
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'resolver-src/main.go'), ($text.Replace("`r","") + "`n"), $utf8)
    $text = @'
package main

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"syscall"
	"time"
)

const reportOutputLimit = 4 * 1024 * 1024

var reportField = regexp.MustCompile(`^[A-Za-z0-9][A-Za-z0-9._~+/-]*$`)

type sourceSnapshot struct {
	path   string
	info   os.FileInfo
	hash   [32]byte
	exists bool
}

func snapshotFile(path string, required bool) (sourceSnapshot, error) {
	result := sourceSnapshot{path: path}
	info, err := os.Lstat(path)
	if os.IsNotExist(err) && !required {
		return result, nil
	}
	if err != nil || !info.Mode().IsRegular() {
		return result, errors.New("模块清单必须是可读普通文件，不能是符号链接")
	}
	raw, err := os.ReadFile(path)
	if err != nil {
		return result, errors.New("无法读取模块清单")
	}
	result.info, result.hash, result.exists = info, sha256.Sum256(raw), true
	return result, nil
}
func unchanged(before sourceSnapshot) bool {
	after, err := snapshotFile(before.path, before.exists)
	return err == nil && before.exists == after.exists && before.hash == after.hash && (!before.exists || os.SameFile(before.info, after.info))
}
func withinDirectory(root, path string) bool {
	relative, err := filepath.Rel(root, path)
	return err == nil && (relative == "." || relative != ".." && !strings.HasPrefix(relative, ".."+string(filepath.Separator)) && !filepath.IsAbs(relative))
}
func validateReportPaths(goBin, moduleDir, modfile string) (string, string, string, []sourceSnapshot, error) {
	if !filepath.IsAbs(goBin) {
		return "", "", "", nil, errors.New("go-bin须为已验证SDK的绝对可执行路径")
	}
	sdk, err := filepath.EvalSymlinks(goBin)
	if err != nil {
		return "", "", "", nil, errors.New("Go SDK路径不可用")
	}
	info, err := os.Stat(sdk)
	if err != nil || !info.Mode().IsRegular() {
		return "", "", "", nil, errors.New("Go SDK必须为普通可执行文件")
	}
	module, err := filepath.Abs(moduleDir)
	if err != nil {
		return "", "", "", nil, errors.New("模块路径无效")
	}
	module, err = filepath.EvalSymlinks(module)
	if err != nil {
		return "", "", "", nil, errors.New("模块目录不存在")
	}
	info, err = os.Stat(module)
	if err != nil || !info.IsDir() {
		return "", "", "", nil, errors.New("模块目录不存在")
	}
	sourceMod, err := snapshotFile(filepath.Join(module, "go.mod"), true)
	if err != nil {
		return "", "", "", nil, err
	}
	sourceSum, err := snapshotFile(filepath.Join(module, "go.sum"), false)
	if err != nil {
		return "", "", "", nil, err
	}
	temporary, err := filepath.Abs(modfile)
	if err != nil || filepath.Ext(temporary) != ".mod" || filepath.Base(temporary) == "go.mod" {
		return "", "", "", nil, errors.New("modfile须为模块外运行目录中的临时.mod副本")
	}
	tempMod, err := snapshotFile(temporary, true)
	if err != nil {
		return "", "", "", nil, err
	}
	canonical, err := filepath.EvalSymlinks(temporary)
	if err != nil || withinDirectory(module, canonical) {
		return "", "", "", nil, errors.New("临时modfile不能位于源码模块内")
	}
	sumPath := strings.TrimSuffix(temporary, ".mod") + ".sum"
	tempSum, err := snapshotFile(sumPath, sourceSum.exists)
	if err != nil {
		return "", "", "", nil, err
	}
	if tempSum.exists {
		sumCanonical, err := filepath.EvalSymlinks(sumPath)
		if err != nil || withinDirectory(module, sumCanonical) {
			return "", "", "", nil, errors.New("临时sum不能指向源码模块")
		}
	}
	if tempMod.hash != sourceMod.hash || sourceSum.exists != tempSum.exists || sourceSum.hash != tempSum.hash {
		return "", "", "", nil, errors.New("临时modfile及sum须为当前源码清单的完整副本")
	}
	for _, temp := range []sourceSnapshot{tempMod, tempSum} {
		for _, source := range []sourceSnapshot{sourceMod, sourceSum} {
			if temp.exists && source.exists && os.SameFile(temp.info, source.info) {
				return "", "", "", nil, errors.New("临时模块副本不能与源码清单共用文件或硬链接")
			}
		}
	}
	return sdk, module, temporary, []sourceSnapshot{sourceMod, sourceSum}, nil
}

type limitedReportBuffer struct {
	bytes.Buffer
	overflow bool
}

func (b *limitedReportBuffer) Write(value []byte) (int, error) {
	if b.Len()+len(value) > reportOutputLimit {
		b.overflow = true
		return 0, errors.New("module report output limit")
	}
	return b.Buffer.Write(value)
}
func reportEnvironment() []string {
	result := []string{}
	for _, entry := range os.Environ() {
		key, _, _ := strings.Cut(entry, "=")
		if !strings.EqualFold(key, "GOWORK") && !strings.EqualFold(key, "GOTOOLCHAIN") {
			result = append(result, entry)
		}
	}
	return append(result, "GOWORK=off", "GOTOOLCHAIN=local")
}
func executeModuleReport(ctx context.Context, sdk, module, modfile string) ([]byte, error) {
	cmd := exec.Command(sdk, "list", "-m", "-u", "-json", "-mod=readonly", "-modfile="+modfile, "all")
	cmd.Dir = module
	cmd.Env = reportEnvironment()
	cmd.WaitDelay = time.Second
	var output, stderr limitedReportBuffer
	cmd.Stdout = &output
	cmd.Stderr = &stderr
	scope, err := newProcessScope(cmd)
	if err != nil {
		return nil, err
	}
	defer scope.close()
	if err = cmd.Start(); err != nil {
		return nil, errors.New("依赖检查未完成：无法启动已验证Go SDK")
	}
	if err = scope.attach(cmd); err != nil {
		_ = scope.kill(cmd)
		_ = cmd.Process.Kill()
		_ = cmd.Wait()
		return nil, err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	select {
	case err = <-done:
		if cleanupErr := scope.kill(cmd); cleanupErr != nil {
			return nil, cleanupErr
		}
		if err != nil || output.overflow || stderr.overflow {
			return nil, errors.New("依赖检查未完成：Go查询失败或输出超限；未修改已确认版本")
		}
	case <-ctx.Done():
		if err = scope.kill(cmd); err != nil {
			_ = cmd.Process.Kill()
			return nil, err
		}
		select {
		case <-done:
		case <-time.After(2 * time.Second):
			return nil, errors.New("依赖检查超时；子进程回收仍未完成")
		}
		if errors.Is(ctx.Err(), context.Canceled) {
			return nil, errors.New("依赖检查已中止：已停止本次Go及其子进程")
		}
		return nil, errors.New("依赖检查未完成：达到本次时限，已停止本次Go及其子进程")
	}
	return output.Bytes(), nil
}
func formatModuleReport(raw []byte) (string, error) {
	decoder := json.NewDecoder(bytes.NewReader(raw))
	rows := map[string]string{}
	count := 0
	for {
		var item struct {
			Path, Version string
			Main          bool
			Update        *struct{ Path, Version string }
			Error         *struct{ Err string }
		}
		err := decoder.Decode(&item)
		if err == io.EOF {
			break
		}
		if err != nil {
			return "", errors.New("依赖检查未完成：Go报告不是有效JSON")
		}
		count++
		if item.Error != nil {
			return "", errors.New("依赖检查未完成：部分模块查询失败")
		}
		if item.Main || item.Update == nil {
			continue
		}
		if !reportField.MatchString(item.Path) || !reportField.MatchString(item.Version) || !reportField.MatchString(item.Update.Version) || item.Update.Path != "" && item.Update.Path != item.Path {
			return "", errors.New("依赖检查未完成：模块报告字段无效")
		}
		if _, exists := rows[item.Path]; exists {
			return "", errors.New("依赖检查未完成：模块报告含重复记录")
		}
		rows[item.Path] = item.Path + "\t" + item.Version + "\t" + item.Update.Version + "\n"
	}
	if count == 0 {
		return "", errors.New("依赖检查未完成：Go未返回模块报告")
	}
	paths := make([]string, 0, len(rows))
	for path := range rows {
		paths = append(paths, path)
	}
	sort.Strings(paths)
	var result strings.Builder
	for _, path := range paths {
		result.WriteString(rows[path])
	}
	return result.String(), nil
}
func runModuleReport(goBin, moduleDir, modfile string, seconds int, out, stderr io.Writer) int {
	fail := func(message string, code int) int { fmt.Fprintln(stderr, message); return code }
	if seconds < 1 || seconds > 300 {
		return fail("报告时限须为1—300秒", 2)
	}
	sdk, module, temporary, snapshots, err := validateReportPaths(goBin, moduleDir, modfile)
	if err != nil {
		return fail(err.Error(), 2)
	}
	signalContext, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	ctx, cancel := context.WithTimeout(signalContext, time.Duration(seconds)*time.Second)
	defer cancel()
	raw, queryErr := executeModuleReport(ctx, sdk, module, temporary)
	for _, before := range snapshots {
		if !unchanged(before) {
			return fail("依赖检查未完成：源码mod/sum已变化，请核对；未自动恢复或提交", 2)
		}
	}
	if queryErr != nil {
		return fail(queryErr.Error(), 3)
	}
	report, err := formatModuleReport(raw)
	if err != nil {
		return fail(err.Error(), 3)
	}
	fmt.Fprint(out, report)
	return 0
}
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'resolver-src/module_report.go'), ($text.Replace("`r","") + "`n"), $utf8)
    $text = @'
// Created by Jobs on 2026年12月12日，星期六.
package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

var updateVersion = regexp.MustCompile(`^v[0-9][A-Za-z0-9.+-]*$`)

func moduleUpdateEnvironment() []string {
	var env []string
	for _, entry := range reportEnvironment() {
		name, _, _ := strings.Cut(entry, "=")
		if !strings.EqualFold(name, "GOFLAGS") && !strings.EqualFold(name, "GOROOT") && !strings.EqualFold(name, "GOTELEMETRY") && !strings.HasPrefix(strings.ToUpper(name), "WB_TEST_") {
			env = append(env, entry)
		}
	}
	return append(env, "GOFLAGS=-buildvcs=false", "GOTELEMETRY=off")
}

func moduleUpdateTargets(path string) ([]string, map[string]string, error) {
	raw, err := os.ReadFile(path)
	if err != nil || len(raw) == 0 || len(raw) > reportOutputLimit {
		return nil, nil, errors.New("无法读取非空的业务依赖更新报告")
	}
	var args []string
	wanted := make(map[string]string)
	for _, line := range strings.Split(strings.TrimSpace(string(raw)), "\n") {
		row := strings.Split(strings.TrimSuffix(line, "\r"), "\t")
		if len(row) != 3 || !reportField.MatchString(row[0]) || !updateVersion.MatchString(row[1]) || !updateVersion.MatchString(row[2]) || wanted[row[0]] != "" {
			return nil, nil, errors.New("业务依赖更新报告行无效")
		}
		wanted[row[0]] = row[2]
		args = append(args, row[0]+"@"+row[2])
	}
	return args, wanted, nil
}

func moduleZipProgress(cache string, wanted map[string]string) (int, int64) {
	var ready int
	var transferred int64
	for module, version := range wanted {
		escaped := strings.Builder{}
		for _, ch := range module + "/@v/" + version {
			if ch >= 'A' && ch <= 'Z' {
				escaped.WriteByte('!')
				ch += 'a' - 'A'
			}
			escaped.WriteRune(ch)
		}
		path := filepath.Join(cache, "cache", "download", filepath.FromSlash(escaped.String())+".zip")
		if _, err := os.Stat(path + "hash"); err == nil {
			if file, err := os.Stat(path); err == nil && file.Size() > 0 {
				ready++
				continue
			}
		}
		parts, _ := filepath.Glob(path + "*.tmp")
		for _, partial := range parts {
			if file, err := os.Stat(partial); err == nil && file.Mode().IsRegular() {
				transferred += file.Size()
			}
		}
	}
	return ready, transferred
}

func runModuleDownload(cmd *exec.Cmd, wanted map[string]string, progress io.Writer) error {
	probe := exec.Command(cmd.Path, "env", "GOMODCACHE")
	probe.Dir, probe.Env = cmd.Dir, cmd.Env
	cache, err := probe.Output()
	cacheDir := strings.TrimSpace(string(cache))
	if err != nil || !filepath.IsAbs(cacheDir) {
		return cmd.Run()
	}
	if err := cmd.Start(); err != nil {
		return err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	start := time.Now()
	ticker := time.NewTicker(4 * time.Second)
	defer ticker.Stop()
	for {
		select {
		case err := <-done:
			return err
		case <-ticker.C:
			ready, bytes := moduleZipProgress(cacheDir, wanted)
			fmt.Fprintf(progress, "后端依赖｜归档已缓存 %d/%d，下载中 %d 字节，已用 %d 秒\n",
				ready, len(wanted), bytes, int(time.Since(start).Seconds()))
		}
	}
}

// Repair's Go sources and regression tests live in separate project directories.
func prepareUpgradeTestOverlay(module, tests, destination string) error {
	if !filepath.IsAbs(tests) {
		return errors.New("后端测试目录须为绝对路径")
	}
	root, err := filepath.EvalSymlinks(tests)
	if err != nil {
		return err
	}
	overlay := struct{ Replace map[string]string }{Replace: make(map[string]string)}
	err = filepath.WalkDir(root, func(path string, entry fs.DirEntry, walkErr error) error {
		if walkErr != nil {
			return walkErr
		}
		if !strings.HasSuffix(entry.Name(), "_test.go") {
			return nil
		}
		if !entry.Type().IsRegular() {
			return errors.New("外置回归测试必须是普通文件")
		}
		relative, err := filepath.Rel(root, path)
		if err != nil {
			return err
		}
		virtual := filepath.Join(module, relative)
		if _, err := os.Lstat(virtual); !errors.Is(err, os.ErrNotExist) {
			return fmt.Errorf("回归测试虚拟路径已被占用：%s", relative)
		}
		overlay.Replace[virtual] = path
		return nil
	})
	if err != nil {
		return err
	}
	if len(overlay.Replace) == 0 {
		return errors.New("外置后端回归测试为空，未更新源码锁")
	}
	raw, err := json.Marshal(overlay)
	if err != nil {
		return err
	}
	return os.WriteFile(destination, raw, 0600)
}

func upgradeModuleReport(goBin, moduleDir, baseline, report, tests string, out, errOut io.Writer) error {
	sdk, source, baseline, _, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	pins, wanted, err := moduleUpdateTargets(report)
	if err != nil {
		return err
	}
	dir, err := os.MkdirTemp(filepath.Dir(baseline), "module-update-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)
	overlay := filepath.Join(dir, "overlay.json")
	if err := prepareUpgradeTestOverlay(source, tests, overlay); err != nil {
		return err
	}
	candidate := filepath.Join(dir, "candidate.mod")
	for _, ext := range []string{".mod", ".sum"} {
		from := strings.TrimSuffix(baseline, ".mod") + ext
		raw, err := os.ReadFile(from)
		if os.IsNotExist(err) && ext == ".sum" {
			continue
		}
		if err != nil {
			return err
		}
		if err := os.WriteFile(strings.TrimSuffix(candidate, ".mod")+ext, raw, 0600); err != nil {
			return err
		}
	}
	run := func(output io.Writer, args ...string) error {
		cmd := exec.Command(sdk, args...)
		cmd.Dir, cmd.Env, cmd.Stdout, cmd.Stderr = source, moduleUpdateEnvironment(), output, errOut
		return cmd.Run()
	}
	fmt.Fprintln(out, "按报告更新后端 Go 模块，显示归档下载和校验进度。")
	download := exec.Command(sdk, append([]string{"get", "-modfile=" + candidate}, pins...)...)
	download.Dir, download.Env = source, moduleUpdateEnvironment()
	download.Stdout, download.Stderr = errOut, errOut
	if err := runModuleDownload(download, wanted, out); err != nil {
		return err
	}
	var selected limitedReportBuffer
	if err := run(&selected, "list", "-m", "-mod=readonly", "-modfile="+candidate, "-f", "{{.Path}} {{.Version}}{{if .Replace}} replaced{{end}}", "all"); err != nil {
		return err
	}
	for _, line := range strings.Split(selected.String(), "\n") {
		row := strings.Fields(line)
		if len(row) == 2 && wanted[row[0]] == row[1] {
			delete(wanted, row[0])
		}
	}
	if len(wanted) != 0 {
		return errors.New("候选未解析到报告指定版本")
	}
	fmt.Fprintln(out, "核对候选版本通过，运行维修平台后端回归。")
	if err := run(out, "test", "-count=1", "-mod=readonly", "-modfile="+candidate, "-overlay="+overlay, "./..."); err != nil {
		return err
	}
	return publishModuleUpdate(sdk, source, baseline, candidate)
}

// Commit the pair under a single writer guard. Each rename is atomic. If the
// process is interrupted mid-commit, the retained guard carries the originals.
func publishModuleUpdate(goBin, moduleDir, baseline, candidate string) error {
	_, module, baseline, source, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	candidate, err = filepath.Abs(candidate)
	if err != nil || filepath.Ext(candidate) != ".mod" || candidate == baseline {
		return errors.New("候选模块清单路径无效")
	}
	guard := filepath.Join(module, ".repair-workbench-module-update")
	if err := os.Mkdir(guard, 0700); err != nil {
		return fmt.Errorf("无法取得源码锁更新的独占目录 %s: %w", guard, err)
	}
	keepGuard := false
	defer func() {
		if !keepGuard {
			_ = os.RemoveAll(guard)
		}
	}()
	compiled := []string{candidate, strings.TrimSuffix(candidate, ".mod") + ".sum"}
	updated := make([]sourceSnapshot, len(source))
	for i, file := range source {
		next, err := snapshotFile(compiled[i], file.exists)
		if err != nil {
			return err
		}
		if !next.exists {
			continue
		}
		canonical, err := filepath.EvalSymlinks(compiled[i])
		if err != nil || withinDirectory(module, canonical) || file.exists && os.SameFile(next.info, file.info) {
			return errors.New("候选必须是模块外的普通独立文件")
		}
		if !unchanged(file) || !unchanged(next) {
			return errors.New("准备期间模块锁发生变化")
		}
		mode := os.FileMode(0644)
		if file.exists {
			mode = file.info.Mode().Perm()
			data, err := os.ReadFile(file.path)
			if err != nil {
				return err
			}
			if err := os.WriteFile(filepath.Join(guard, filepath.Base(file.path)+".old"), data, mode); err != nil {
				return err
			}
		}
		data, err := os.ReadFile(compiled[i])
		if err != nil {
			return err
		}
		newPath := filepath.Join(guard, filepath.Base(file.path)+".new")
		if err := os.WriteFile(newPath, data, mode); err != nil {
			return err
		}
		newFile, err := snapshotFile(newPath, true)
		if err != nil || newFile.hash != next.hash {
			return errors.New("候选模块锁发生变化")
		}
		updated[i] = newFile
	}
	for _, file := range source {
		if !unchanged(file) {
			return errors.New("源码依赖锁已被其他操作修改，保留现有文件")
		}
	}
	var committed []int
	for i, file := range source {
		if !updated[i].exists {
			continue
		}
		err := errors.New("源码依赖锁在发布期间发生变化")
		if unchanged(file) {
			err = os.Rename(updated[i].path, file.path)
		}
		if err == nil {
			committed = append(committed, i)
			continue
		}
		for j := len(committed) - 1; j >= 0; j-- {
			prior := committed[j]
			previous := source[prior]
			replaced := updated[prior]
			replaced.path = previous.path
			if !unchanged(replaced) {
				keepGuard = true
				continue
			}
			var restoreErr error
			if previous.exists {
				restoreErr = os.Rename(filepath.Join(guard, filepath.Base(previous.path)+".old"), previous.path)
			} else {
				restoreErr = os.Remove(previous.path)
			}
			keepGuard = keepGuard || restoreErr != nil
		}
		if keepGuard {
			return fmt.Errorf("发布未完成，恢复材料保留于 %s: %w", guard, err)
		}
		return err
	}
	return nil
}
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'resolver-src/module_update.go'), ($text.Replace("`r","") + "`n"), $utf8)
    $text = @'
//go:build !windows

package main

import (
	"os/exec"
	"syscall"
)

type processScope struct{}

func newProcessScope(cmd *exec.Cmd) (*processScope, error) {
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
	return &processScope{}, nil
}
func (*processScope) attach(_ *exec.Cmd) error { return nil }
func (*processScope) kill(cmd *exec.Cmd) error {
	if cmd.Process == nil {
		return nil
	}
	err := syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL)
	if err == syscall.ESRCH {
		return nil
	}
	return err
}
func (*processScope) close() {}
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'resolver-src/process_unix.go'), ($text.Replace("`r","") + "`n"), $utf8)
    $text = @'
//go:build windows

package main

import (
	"errors"
	"os/exec"
	"syscall"
	"unsafe"
)

var (
	kernel32       = syscall.NewLazyDLL("kernel32.dll")
	createJob      = kernel32.NewProc("CreateJobObjectW")
	setJobInfo     = kernel32.NewProc("SetInformationJobObject")
	assignJob      = kernel32.NewProc("AssignProcessToJobObject")
	terminateJob   = kernel32.NewProc("TerminateJobObject")
	threadSnapshot = kernel32.NewProc("CreateToolhelp32Snapshot")
	threadFirst    = kernel32.NewProc("Thread32First")
	threadNext     = kernel32.NewProc("Thread32Next")
	openThread     = kernel32.NewProc("OpenThread")
	resumeThread   = kernel32.NewProc("ResumeThread")
)

type processScope struct{ job syscall.Handle }
type jobBasicLimits struct {
	ProcessTime, JobTime                 int64
	Flags                                uint32
	MinimumWorkingSet, MaximumWorkingSet uintptr
	ActiveProcesses                      uint32
	Affinity                             uintptr
	Priority, Scheduling                 uint32
}
type jobLimits struct {
	Basic                                                      jobBasicLimits
	IO                                                         [6]uint64
	ProcessMemory, JobMemory, PeakProcessMemory, PeakJobMemory uintptr
}
type threadEntry struct {
	Size, Usage, ID, Owner      uint32
	BasePriority, DeltaPriority int32
	Flags                       uint32
}

// 先以挂起态创建，再绑定独占Job；SDK不能抢在归属登记前派生进程。
func newProcessScope(cmd *exec.Cmd) (*processScope, error) {
	job, _, _ := createJob.Call(0, 0)
	if job == 0 {
		return nil, errors.New("无法创建本次依赖检查的Windows Job")
	}
	scope := &processScope{job: syscall.Handle(job)}
	limits := jobLimits{}
	limits.Basic.Flags = 0x2000 // KILL_ON_JOB_CLOSE
	ok, _, _ := setJobInfo.Call(job, 9, uintptr(unsafe.Pointer(&limits)), unsafe.Sizeof(limits))
	if ok == 0 {
		scope.close()
		return nil, errors.New("无法设置本次Windows Job回收边界")
	}
	cmd.SysProcAttr = &syscall.SysProcAttr{CreationFlags: 0x4 | 0x200} // CREATE_SUSPENDED | CREATE_NEW_PROCESS_GROUP
	return scope, nil
}
func (s *processScope) attach(cmd *exec.Cmd) error {
	handle, err := syscall.OpenProcess(0x100|0x1|0x1000, false, uint32(cmd.Process.Pid))
	if err != nil {
		return errors.New("无法核对本次Go检查进程")
	}
	defer syscall.CloseHandle(handle)
	ok, _, _ := assignJob.Call(uintptr(s.job), uintptr(handle))
	if ok == 0 {
		return errors.New("无法把本次Go检查绑定Windows Job")
	}
	snapshot, _, _ := threadSnapshot.Call(0x4, 0) // TH32CS_SNAPTHREAD
	if snapshot == ^uintptr(0) {
		return errors.New("无法定位本次挂起的Go检查线程")
	}
	defer syscall.CloseHandle(syscall.Handle(snapshot))
	entry := threadEntry{Size: uint32(unsafe.Sizeof(threadEntry{}))}
	ok, _, _ = threadFirst.Call(snapshot, uintptr(unsafe.Pointer(&entry)))
	resumed := false
	for ok != 0 {
		if entry.Owner == uint32(cmd.Process.Pid) {
			thread, _, _ := openThread.Call(0x2, 0, uintptr(entry.ID)) // THREAD_SUSPEND_RESUME
			if thread == 0 {
				return errors.New("无法打开本次Go检查线程")
			}
			count, _, _ := resumeThread.Call(thread)
			syscall.CloseHandle(syscall.Handle(thread))
			if uint32(count) == 0xffffffff {
				return errors.New("无法恢复本次Go检查线程")
			}
			resumed = true
		}
		entry.Size = uint32(unsafe.Sizeof(entry))
		ok, _, _ = threadNext.Call(snapshot, uintptr(unsafe.Pointer(&entry)))
	}
	if !resumed {
		return errors.New("未找到本次Go检查线程")
	}
	return nil
}
func (s *processScope) kill(_ *exec.Cmd) error {
	ok, _, _ := terminateJob.Call(uintptr(s.job), 1)
	if ok == 0 {
		return errors.New("本次Windows依赖检查进程树回收失败")
	}
	return nil
}
func (s *processScope) close() {
	if s.job != 0 {
		syscall.CloseHandle(s.job)
		s.job = 0
	}
}
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'resolver-src/process_windows.go'), ($text.Replace("`r","") + "`n"), $utf8)
    $text = @'
Copyright (c) 2014 Tom Harwood

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'qr-src/LICENSE-go-qrcode.txt'), ($text.Replace("`r","") + "`n"), $utf8)
    $text = @'
module jobs.local/deployqr

go 1.24.0

require github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'qr-src/go.mod'), ($text.Replace("`r","") + "`n"), $utf8)
    $text = @'
github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e h1:MRM5ITcdelLK2j1vwZ3Je0FKVCfqOLp5zO6trqMLYs0=
github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e/go.mod h1:XV66xRDqSt+GTGFMVlhk3ULuV0y9ZmzeVGR4mloJI3M=
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'qr-src/go.sum'), ($text.Replace("`r","") + "`n"), $utf8)
    $text = @'
// Deployment URL cards are generated locally; addresses never leave this process.
package main

import (
	"bytes"
	"flag"
	"fmt"
	"html/template"
	"image"
	"image/color"
	"image/png"
	"io"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"time"

	qrcode "github.com/skip2/go-qrcode"
)

type entries []string

func (e *entries) String() string     { return strings.Join(*e, ",") }
func (e *entries) Set(s string) error { *e = append(*e, s); return nil }

type card struct {
	Label, URL, SVG string
	Image           template.HTML
	Bitmap          [][]bool
}
type page struct {
	Title, Generated string
	Cards            []card
	Expired          bool
}

const pageHTML = `<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:;"><title>{{.Title}}</title><style>body{font:16px system-ui,sans-serif;background:#eef2f7;color:#172236;margin:0;padding:24px}main{max-width:940px;margin:auto}h1{font-size:26px}.cards{display:flex;flex-wrap:wrap;gap:24px}.card{background:white;border:1px solid #d5dce5;border-radius:16px;padding:24px;flex:1 1 300px;min-width:0}.qr{background:#fff;max-width:360px;margin:auto}.qr svg{width:100%;height:auto;display:block}a{color:#0759bd;overflow-wrap:anywhere}textarea{width:100%;box-sizing:border-box;min-height:72px;padding:12px;font:14px monospace;margin:16px 0}small{color:#48566b}.notice{border-left:4px solid #c56c00;padding:12px;background:#fff5de}</style><main><h1>{{.Title}}</h1>{{if .Expired}}<p class="notice">本次部署已结束，此页二维码已失效。请重新部署并使用新页面。</p>{{else}}<p class="notice">扫码打开对应入口，再按页面要求登录。二维码只包含下面的访问地址。临时地址仅在本次服务与隧道运行期间有效；重新部署后请使用新码。</p><div class="cards">{{range .Cards}}<section class="card"><h2>{{.Label}}</h2><div class="qr">{{.Image}}</div><textarea readonly aria-label="{{.Label}}完整地址">{{.URL}}</textarea><a href="{{.URL}}" rel="noreferrer">打开{{.Label}}</a> · <a href="{{.SVG}}" download>保存二维码 SVG</a></section>{{end}}</div>{{end}}<p><small>生成时间：{{.Generated}}。地址与二维码生成成功不代表公网验收通过；请用手机实际验证登录、写入与刷新重读。</small></p></main></html>`

// Reject credential-bearing or wildcard addresses before displaying or encoding anything.
func parseCard(raw string) (card, error) {
	label, address, ok := strings.Cut(raw, "|")
	if !ok || strings.TrimSpace(label) == "" || strings.ContainsAny(raw, "\r\n\t\x1b") {
		return card{}, fmt.Errorf("入口必须为 标题|完整HTTP地址，不能含控制字符")
	}
	u, err := url.Parse(address)
	if err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Hostname() == "" || u.Opaque != "" {
		return card{}, fmt.Errorf("入口必须为完整HTTP或HTTPS地址")
	}
	if u.User != nil {
		return card{}, fmt.Errorf("入口不能含账户凭据")
	}
	query, err := url.ParseQuery(u.RawQuery)
	if err != nil {
		return card{}, fmt.Errorf("入口查询参数无效")
	}
	fragment, _ := url.ParseQuery(u.Fragment)
	for _, fields := range []url.Values{query, fragment} {
		for key := range fields {
			switch strings.ToLower(key) {
			case "token", "access_token", "refresh_token", "password", "passwd", "secret", "api_key", "apikey", "authorization", "credential", "session", "sessionid", "code", "signature", "sig":
				return card{}, fmt.Errorf("入口不能含认证或签名参数")
			}
		}
	}
	if u.Hostname() == "0.0.0.0" || u.Hostname() == "::" {
		return card{}, fmt.Errorf("监听通配地址不能作为访问入口")
	}
	qr, err := qrcode.New(address, qrcode.Medium)
	if err != nil {
		return card{}, fmt.Errorf("二维码内容过长或无法编码")
	}
	return card{Label: label, URL: address, Bitmap: qr.Bitmap()}, nil
}

// Keep the encoder's four-module quiet zone and use integer-aligned black cells.
func svgFor(c card) string {
	n := len(c.Bitmap)
	var b strings.Builder
	fmt.Fprintf(&b, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" shape-rendering="crispEdges" role="img" aria-label="访问二维码"><rect width="100%%" height="100%%" fill="white"/><path fill="black" d="`, n, n, n*8, n*8)
	for y, row := range c.Bitmap {
		for x, dark := range row {
			if dark {
				fmt.Fprintf(&b, "M%d %dh1v1h-1z", x, y)
			}
		}
	}
	b.WriteString(`"/></svg>`)
	return b.String()
}

// Only owned ordinary output files may be atomically replaced.
func writeOutput(dir, name string, data []byte) error {
	destination := filepath.Join(dir, name)
	if st, err := os.Lstat(destination); err == nil && !st.Mode().IsRegular() {
		return fmt.Errorf("拒绝替换非普通输出文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".qr-*")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	if _, err = tmp.Write(data); err != nil {
		tmp.Close()
		return err
	}
	if err = tmp.Close(); err != nil {
		return err
	}
	return os.Rename(tmp.Name(), destination)
}

// ANSI fixes the foreground/background; narrow and plain terminals use the local page.
func terminalCard(out io.Writer, c card, width int, ansi bool) {
	fmt.Fprintf(out, "\n%s\n%s\n", c.Label, c.URL)
	_, noColor := os.LookupEnv("NO_COLOR")
	if !ansi || noColor || width < len(c.Bitmap)+2 {
		fmt.Fprintln(out, "终端未显示方块码，请打开下方本地二维码页面。")
		return
	}
	for y := 0; y < len(c.Bitmap); y += 2 {
		fmt.Fprint(out, "\x1b[30;47m")
		for x := range c.Bitmap[y] {
			top := c.Bitmap[y][x]
			bottom := y+1 < len(c.Bitmap) && c.Bitmap[y+1][x]
			switch {
			case top && bottom:
				fmt.Fprint(out, "█")
			case top:
				fmt.Fprint(out, "▀")
			case bottom:
				fmt.Fprint(out, "▄")
			default:
				fmt.Fprint(out, " ")
			}
		}
		fmt.Fprintln(out, "\x1b[0m")
	}
}

func run(args []string, out io.Writer) error {
	fs := flag.NewFlagSet("deployqr", flag.ContinueOnError)
	fs.SetOutput(io.Discard)
	var values entries
	dir := fs.String("output-dir", "", "本次运行独占的输出目录")
	title := fs.String("title", "部署访问入口", "页面标题")
	width := fs.Int("terminal-width", 0, "终端列数；0仅生成文件")
	ansi := fs.Bool("ansi", false, "终端允许黑白ANSI二维码")
	expire := fs.Bool("expire", false, "将本次页面标记失效")
	fs.Var(&values, "entry", "入口标题|完整URL，可重复")
	if err := fs.Parse(args); err != nil {
		return fmt.Errorf("二维码参数无效")
	}
	if *dir == "" || fs.NArg() != 0 || (!*expire && len(values) == 0) {
		return fmt.Errorf("需要 --output-dir 和至少一个 --entry")
	}
	var cards []card
	for _, raw := range values {
		c, err := parseCard(raw)
		if err != nil {
			return err
		}
		cards = append(cards, c)
	}
	// Validate before writing; do not follow a symlink output directory.
	if st, err := os.Lstat(*dir); err == nil && (!st.IsDir() || st.Mode()&os.ModeSymlink != 0) {
		return fmt.Errorf("二维码目录不能为符号链接或文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	if err := os.MkdirAll(*dir, 0700); err != nil {
		return err
	}
	for i := range cards {
		cards[i].SVG = fmt.Sprintf("%02d.svg", i+1)
		cards[i].Image = template.HTML(svgFor(cards[i]))
		if err := writeOutput(*dir, cards[i].SVG, []byte(cards[i].Image)); err != nil {
			return err
		}
		n := len(cards[i].Bitmap) * 8
		img := image.NewGray(image.Rect(0, 0, n, n))
		for y := 0; y < n; y++ {
			for x := 0; x < n; x++ {
				shade := color.Gray{Y: 255}
				if cards[i].Bitmap[y/8][x/8] {
					shade.Y = 0
				}
				img.SetGray(x, y, shade)
			}
		}
		var raster bytes.Buffer
		if err := png.Encode(&raster, img); err != nil {
			return err
		}
		if err := writeOutput(*dir, fmt.Sprintf("%02d.png", i+1), raster.Bytes()); err != nil {
			return err
		}
	}
	t, err := template.New("page").Parse(pageHTML)
	if err != nil {
		return err
	}
	var b bytes.Buffer
	if err := t.Execute(&b, page{Title: *title, Generated: time.Now().Format(time.RFC3339), Cards: cards, Expired: *expire}); err != nil {
		return err
	}
	if err := writeOutput(*dir, "index.html", b.Bytes()); err != nil {
		return err
	}
	if !*expire {
		for _, c := range cards {
			terminalCard(out, c, *width, *ansi)
		}
		abs, _ := filepath.Abs(filepath.Join(*dir, "index.html"))
		fmt.Fprintf(out, "\n本地二维码页面（浏览器打开）：\n%s\n", abs)
	}
	return nil
}
func main() {
	if err := run(os.Args[1:], os.Stdout); err != nil {
		fmt.Fprintln(os.Stderr, "二维码未生成：", err)
		os.Exit(1)
	}
}
'@
    [IO.File]::WriteAllText((Join-Path $Directory 'qr-src/main.go'), ($text.Replace("`r","") + "`n"), $utf8)
}
# END JOBS_EMBEDDED_TOOLS
# Keep control sequences out of redirected output and PowerShell information records.
function Test-JobsEnterChoiceColor {
    if ($null -ne [Environment]::GetEnvironmentVariable('NO_COLOR', 'Process') -or
        $env:TERM -ieq 'dumb' -or
        ($env:OS -ne 'Windows_NT' -and -not $env:TERM) -or
        $env:PLAIN_OUTPUT -eq '1' -or $env:IS_SOURCETREE_RUNTIME -eq '1') { return $false }
    if ($Host.Name -cne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
        return $false
    }
    foreach ($name in [Environment]::GetEnvironmentVariables('Process').Keys) {
        if ($name -match '^(SOURCETREE|SOURCE_TREE)') { return $false }
    }
    return $true
}

function Write-JobsEnterChoiceText {
    param([Parameter(Position=0)][string]$Text, [switch]$NoNewline)
    if (-not (Test-JobsEnterChoiceColor)) {
        if ($Host.Name -ne 'ConsoleHost') {
            Write-Host $Text -NoNewline:$NoNewline
        } elseif ($NoNewline) {
            [Console]::Write($Text)
        } else {
            [Console]::WriteLine($Text)
        }
        return
    }
    $capability = $Host.UI.PSObject.Properties['SupportsVirtualTerminal']
    if ($null -ne $capability -and [bool]$capability.Value) {
        $escape = [string][char]27
        [Console]::Write($escape + '[1;31m' + $Text + $escape + '[0m')
        if (-not $NoNewline) { [Console]::WriteLine() }
    } else {
        Write-Host $Text -ForegroundColor Red -NoNewline:$NoNewline
    }
}

# Read-Host retains its original input mode, cancellation and result type.
function Read-JobsEnterChoiceHost {
    [CmdletBinding()]
    param([Parameter(Position=0)][string]$Prompt, [switch]$AsSecureString, [switch]$MaskInput)
    if ($Host.Name -ne 'ConsoleHost' -or -not $Prompt) {
        return (Read-Host @PSBoundParameters)
    }
    Write-JobsEnterChoiceText ($Prompt + ': ') -NoNewline
    $null = $PSBoundParameters.Remove('Prompt')
    return (Read-Host @PSBoundParameters)
}



Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$script:EntryPath = $PSCommandPath
# 从自身逐级发现完整工程，包装层数或调用目录变化不会改变工程归属。
function Find-RepairProjectRoot {
    param([string]$Start)
    $cursor = [IO.Path]::GetFullPath($Start)
    while ($cursor) {
        if ((Test-Path -LiteralPath (Join-Path $cursor '项目代码/服务端代码/后端代码/go.mod') -PathType Leaf)) { return $cursor }
        $parent = [IO.Path]::GetDirectoryName($cursor)
        if ($parent -eq $cursor) { break }
        $cursor = $parent
    }
    throw '找不到本入口所属完整维修工程，请保留源码与部署锁清单。'
}
$script:ProjectRoot = Find-RepairProjectRoot $PSScriptRoot
$script:EnvironmentRoot = $null
$script:RuntimeRoot = $null
$script:IsolatedLocalStorage = $false
$script:RunDirectory = $null
$script:LogFile = $null
$script:ActiveProgress = $null
$script:Session = $null
$script:DeployLock = $null
$script:StopSignal = $null
$script:ReplacedByDeployment = $false
$script:ToolArch = $null
$script:Selection = $null
$script:LocalCaDirectory = $null
$script:LanAddress = $null
$script:LanUrl = $null
$script:DeploymentClock = $null
$script:AllowedMail = $null
$script:PublicDemo = $false
$script:AppEnvironment = @{}
$script:Backend = $null
$script:Tunnel = $null
$script:FzfExecutable = $null
$script:DependencyResolver = $null
$script:BrowserMenu = $null
$script:BrowserMenuPaused = $false
$script:BrowserItems = @()
$script:QrBinary = $null
$script:QrPage = $null
$script:QrGeneration = 0
$script:ProjectCacheRoot = $null
$script:Receipt = $null
$script:ReceiptDirectory = $null
$script:MissingParents = @()

# 只读解析目标机架构，不把64位模拟器当作ARM64原生工具。
function Get-TargetArchitecture {
    $native = [Environment]::GetEnvironmentVariable('PROCESSOR_ARCHITEW6432')
    if ([string]::IsNullOrWhiteSpace($native)) {
        $native = [Environment]::GetEnvironmentVariable('PROCESSOR_ARCHITECTURE')
    }
    switch -Regex ($native) {
        '^(ARM64|aarch64)$' { return 'arm64' }
        '^(AMD64|x86_64)$' { return 'amd64' }
        default { throw '当前入口仅支持Windows amd64或arm64，未识别架构不自动猜测。' }
    }
}
# 从脚本位置解析完整工程，所有相对配置均以工程根为基准。
function Resolve-ProjectPath {
    param([string]$Value)
    if ([IO.Path]::IsPathRooted($Value)) {
        return [IO.Path]::GetFullPath($Value)
    }
    return [IO.Path]::GetFullPath((Join-Path $script:ProjectRoot $Value))
}
# 以工程和显式 Runtime 基准定位独立的 Windows LAN 实例。
function Get-DeploymentPathId {
    param([string]$Path)
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($Path.ToLowerInvariant())
        return ([BitConverter]::ToString($hasher.ComputeHash($bytes))).Replace('-', '').Substring(0, 16).ToLowerInvariant()
    } finally {
        $hasher.Dispose()
    }
}
# 串行化同一 Runtime 的启动、反部署和归零交接，不删除操作锁。
function Enter-RepairHandoff {
    $runtimeId = Get-DeploymentPathId $script:RuntimeRoot
    $mutex = if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        [Threading.Mutex]::new($false, ('Global\JobsRepairWorkbench-Handoff-' + $runtimeId))
    } else {
        # 文件/CLI夹具可在其他系统运行；交互部署和反部署入口仍仅限 Windows。
        [Threading.Mutex]::new($false)
    }
    try {
        try { $acquired = $mutex.WaitOne(30000) }
        catch [Threading.AbandonedMutexException] { $acquired = $true }
        if (-not $acquired) { throw '另一轮启动、反部署或归零正在交接，请稍后重试。' }
        return $mutex
    } catch {
        $mutex.Dispose()
        throw
    }
}

function Exit-RepairHandoff {
    param([Threading.Mutex]$Mutex)
    if (-not $Mutex) { return }
    try { $Mutex.ReleaseMutex() }
    finally { $Mutex.Dispose() }
}

# 以现行 OS 独占锁验证旧操作是否真的结束。
function Test-RepairOperationLockFree {
    $path = Join-Path $script:RuntimeRoot 'windows-deploy.lock'
    Assert-NoReparsePoint $path
    if (-not (Test-Path -LiteralPath $path)) { return $true }
    try {
        $probe = [IO.File]::Open($path, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
        $probe.Dispose()
        return $true
    } catch [IO.IOException] {
        return $false
    } catch [UnauthorizedAccessException] {
        return $false
    }
}

function Get-RepairAccountSid {
    $account = [Security.Principal.WindowsIdentity]::GetCurrent()
    try { return $account.User }
    finally { $account.Dispose() }
}

function Open-RepairStopSignal {
    param([string]$Name)
    return [Threading.EventWaitHandle]::OpenExisting($Name)
}

# 只发送给收据中已核验的旧部署入口；Windows Job Object 仍由旧入口负责清理。
function Request-RepairDeploymentStop {
    param([string]$ReceiptPath, [string]$ExpectedCache, [string]$ExpectedEntry)
    Assert-NoReparsePoint $ReceiptPath
    if (-not (Test-Path -LiteralPath $ReceiptPath -PathType Leaf)) { throw '旧操作锁没有配套部署记录，保留现场。' }
    $receipt = Get-Content -LiteralPath $ReceiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($receipt.schema -ne 1 -or $receipt.project -cne $script:ProjectRoot -or
        $receipt.runtime -cne $script:RuntimeRoot -or $receipt.projectCache -cne $ExpectedCache -or
        $receipt.PSObject.Properties.Name -contains 'undo' -or
        $receipt.PSObject.Properties.Name -notcontains 'runner') {
        throw '旧操作锁属于反部署、其它项目或未知操作，未停止任何进程。'
    }
    $runner = $receipt.runner
    # 已运行的旧部署仍登记改名前的本项目入口。
    $legacyEntry = Join-Path $script:ProjectRoot '部署\Windows\Deployment\【Windows】部署.ps1\【Windows】部署.ps1'
    if ($runner.runId -cnotmatch '^[a-f0-9]{32}$' -or $runner.started -cnotmatch '^\d+$' -or
        ($runner.entry -cne $ExpectedEntry -and $runner.entry -cne $legacyEntry) -or $runner.sid -cne (Get-RepairAccountSid).Value -or
        [int]$runner.pid -le 0 -or [int]$runner.pid -eq $PID -or
        -not [IO.Path]::IsPathRooted([string]$runner.executable)) {
        throw '旧部署入口身份不完整或不属于当前项目，保留现场。'
    }

    $owner = Get-Process -Id ([int]$runner.pid) -ErrorAction SilentlyContinue
    $children = @()
    try {
        if (-not $owner) {
            if (Test-RepairOperationLockFree) { return $false }
            throw '旧部署入口已退出，但仍有未知操作持锁，保留现场。'
        }
        $null = $owner.Handle
        if ($owner.StartTime.ToUniversalTime().Ticks.ToString() -cne $runner.started -or
            $owner.MainModule.FileName -ine $runner.executable) {
            throw '旧部署入口 PID 身份发生变化，未停止任何进程。'
        }
        $roles = @{}
        $pids = @{}
        foreach ($row in @($receipt.processes)) {
            if ($row.role -cnotin @('backend','tunnel') -or $roles.ContainsKey($row.role) -or
                [int]$row.pid -le 0 -or [int]$row.pid -in @($PID,[int]$runner.pid) -or $pids.ContainsKey([int]$row.pid) -or
                $row.started -cnotmatch '^\d+$' -or -not [IO.Path]::IsPathRooted([string]$row.executable) -or
                ($row.role -ceq 'backend' -and $row.executable -ine $receipt.binary)) {
                throw '旧子进程的身份记录不完整，未停止任何进程。'
            }
            $roles[$row.role] = $true
            $pids[[int]$row.pid] = $true
            $child = Get-Process -Id ([int]$row.pid) -ErrorAction SilentlyContinue
            if (-not $child) { continue }
            $children += $child
            $null = $child.Handle
            if ($child.StartTime.ToUniversalTime().Ticks.ToString() -cne $row.started -or
                $child.MainModule.FileName -ine $row.executable) {
                throw '旧子进程 PID 身份发生变化，未停止任何进程。'
            }
        }

        $eventName = 'Global\JobsRepairWorkbench-Stop-' + $runner.runId
        try { $stop = Open-RepairStopSignal $eventName }
        catch [Threading.WaitHandleCannotBeOpenedException] {
            if (Test-RepairOperationLockFree) { return $false }
            throw '旧入口不存在对应的交接信号，保留原会话。'
        }
        try {
            if (-not $stop.Set()) { throw '无法向已核验的旧入口发送停止请求。' }
        } finally { $stop.Dispose() }

        Write-Host '已通知旧部署，等待进程和操作锁释放。'
        $deadline = [DateTime]::UtcNow.AddSeconds(45)
        do {
            $running = @($children | Where-Object { -not $_.HasExited })
            if (Test-RepairOperationLockFree) {
                if (-not $running.Count) { return $true }
            }
            Start-Sleep -Milliseconds 100
        } while ([DateTime]::UtcNow -lt $deadline)
        throw '已请求原部署正常停止，但锁或旧子进程未在规定时间内释放；未强制结束进程。'
    } finally {
        if ($owner) { $owner.Dispose() }
        foreach ($child in $children) { $child.Dispose() }
    }
}

# 记录本轮部署入口的身份和仅供下一轮使用的停止信号。
function Initialize-DeploymentRunner {
    $owner = [Diagnostics.Process]::GetCurrentProcess()
    $runId = [Guid]::NewGuid().ToString('N')
    try {
        $created = $false
        $sid = Get-RepairAccountSid
        $name = 'Global\JobsRepairWorkbench-Stop-' + $runId
        if ($PSVersionTable.PSEdition -eq 'Core') { Add-Type -AssemblyName System.Threading.AccessControl }
        $access = New-Object Security.AccessControl.EventWaitHandleSecurity
        $access.SetOwner($sid)
        $access.SetAccessRuleProtection($true, $false)
        $access.AddAccessRule([Security.AccessControl.EventWaitHandleAccessRule]::new($sid, 'FullControl', 'Allow'))
        if ($PSVersionTable.PSEdition -eq 'Core') {
            $script:StopSignal = [Threading.EventWaitHandleAcl]::Create($false, 'ManualReset', $name, [ref]$created, $access)
        } else {
            $script:StopSignal = [Threading.EventWaitHandle]::new($false, 'ManualReset', $name, [ref]$created, $access)
        }
        if (-not $created) { throw '本轮部署交接信号不唯一。' }
        $runner = [pscustomobject]@{
            runId = $runId
            entry = $script:EntryPath
            sid = $sid.Value
            pid = $owner.Id
            started = $owner.StartTime.ToUniversalTime().Ticks.ToString()
            executable = $owner.MainModule.FileName
        }
        $script:Receipt | Add-Member -MemberType NoteProperty -Name runner -Value $runner -Force
        Save-DeploymentReceipt
    } finally { $owner.Dispose() }
}

function Assert-DeploymentContinue {
    if ($script:StopSignal -and $script:StopSignal.WaitOne(0)) {
        $script:ReplacedByDeployment = $true
        Write-DeployLog '已收到同一实例的交接请求；清理本次进程并封存原点。'
        throw [OperationCanceledException]::new('当前部署收到交接请求。')
    }
}

function Stop-PreviousDeployment {
    if (Test-RepairOperationLockFree) { return }
    $receiptPath = Join-Path $script:RuntimeRoot 'deploy-state-Windows\receipt.json'
    if (Request-RepairDeploymentStop $receiptPath $script:ProjectCacheRoot $script:EntryPath) {
        Write-DeployLog '已停止同一实例的旧部署并释放操作锁；本轮后续取消或失败时不会自动恢复旧服务。'
    }
}

# 仅解析当前用户机器目录，检查和计划不创建任何文件。
function Initialize-StoragePaths {
    param([switch]$Lan, [string]$RunMode)
    $base = $env:LOCALAPPDATA
    if ([string]::IsNullOrWhiteSpace($base)) { $base = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'AppData\Local' }
    $environment = $env:WB_ENV_ROOT
    if ([string]::IsNullOrWhiteSpace($environment)) { $environment = Join-Path $base 'JobsSoftwareEnvironments' }
    $runtime = $env:WB_RUNTIME_DIR
    if ([string]::IsNullOrWhiteSpace($runtime)) { $runtime = Join-Path $base 'JobsSoftwareProjects\RepairWorkbench\Runtime' }
    $script:EnvironmentRoot = Resolve-ProjectPath $environment
    $script:RuntimeRoot = Resolve-ProjectPath $runtime
    $script:IsolatedLocalStorage = [bool]$Lan
    if (-not $Lan -and -not $env:WB_RUNTIME_DIR -and $RunMode -in @('private','local')) {
        $receiptPath = Join-Path $script:RuntimeRoot 'deploy-state-Windows\receipt.json'
        Assert-NoReparsePoint $receiptPath
        if (Test-Path -LiteralPath $receiptPath -PathType Leaf) {
            $registered = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($registered.schema -ne 1 -or $registered.runtime -cne $script:RuntimeRoot -or
                -not [IO.Path]::IsPathRooted([string]$registered.project)) { throw '默认原点记录异常；保留原部署。' }
            $script:IsolatedLocalStorage = $registered.project -ine $script:ProjectRoot
        }
    }
    $projectId = Get-DeploymentPathId $script:ProjectRoot
    $cacheId = $projectId
    if ($script:IsolatedLocalStorage) {
        $suffix = '-LAN-' + $projectId
        $runtimeBase = $script:RuntimeRoot.TrimEnd('\', '/')
        if ($runtimeBase -ieq [IO.Path]::GetPathRoot($script:RuntimeRoot).TrimEnd('\', '/')) { throw 'LAN Runtime 基准不能是磁盘根目录。' }
        $cacheId += '-lan-' + (Get-DeploymentPathId $runtimeBase)
        $script:RuntimeRoot = $runtimeBase + $suffix
    }
    $script:ProjectCacheRoot = Join-Path $script:EnvironmentRoot ('Projects\RepairWorkbench\' + $cacheId)
    if ($script:EnvironmentRoot -eq $script:ProjectRoot -or $script:EnvironmentRoot.StartsWith($script:ProjectRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw '公共工具环境不能位于项目源码目录。'
    }
}
# 只读检查源码和锁清单，不创建运行目录或执行候选工具。
function Test-DeploymentLayout {
    foreach ($relative in @('项目代码\服务端代码\后端代码\go.mod', '项目代码\服务端代码\后端代码\cmd\workbench\main.go', '项目代码\大前端代码\PC／Web端代码\Web\维修工作台\index.html')) {
        if (-not (Test-Path -LiteralPath (Join-Path $script:ProjectRoot $relative) -PathType Leaf)) {
            throw "缺少工程文件：$relative；请保留完整项目。"
        }
    }
    $rows = @((Get-JobsDeployToolLock) | ConvertFrom-Csv -Delimiter ([char]9))
    if ($rows.Count -eq 0) { throw '工具锁清单为空。' }
    $seen = @{}
    foreach ($row in $rows) {
        if ($row.tool -notin @('fzf', 'go', 'cloudflared') -or $row.os -notin @('windows', 'darwin', 'linux', 'freebsd') -or $row.arch -notin @('amd64', 'arm64') -or $row.kind -notin @('zip', 'tar.gz', 'binary')) {
            throw '工具锁清单含未知工具、平台、架构或归档格式。'
        }
        if ($row.sha256 -notmatch '^[a-fA-F0-9]{64}$' -or $row.url -notmatch '^https://' -or $row.filename -match '[/\\:]' -or $row.version -notmatch '^\d+\.\d+\.\d+$') {
            throw '工具锁清单含无效摘要或非HTTPS地址。'
        }
        $key = $row.tool + '/' + $row.os + '/' + $row.arch
        if ($seen.ContainsKey($key)) { throw '工具锁清单含重复平台资产，拒绝不确定选择。' }
        $seen[$key] = $true
    }
    return $rows
}
# 输出不执行的计划，允许在非交互环境审阅。
function Show-ReadOnlyPlan {
    param([object[]]$Rows, [string]$SelectedMode)
    $hostWindows = $env:OS -eq 'Windows_NT'
    $architecture = 'unknown'
    try { $architecture = Get-TargetArchitecture } catch { }
    [ordered]@{
        checkOnly = $true
        project = $script:ProjectRoot
        environmentRoot = $script:EnvironmentRoot
        runtimeRoot = $script:RuntimeRoot
        hostIsWindows = $hostWindows
        targetArchitecture = $architecture
        mode = $(if ($SelectedMode) { $SelectedMode } else { 'interactive-fzf-required' })
        listen = $(if ($env:WB_ADDR) { $env:WB_ADDR } else { '127.0.0.1:8098' })
        build = '项目代码/服务端代码/后端代码: go build ./cmd/workbench'
        projectCacheRoot = $script:ProjectCacheRoot
        defaultStorage = $(if ($script:IsolatedLocalStorage) { '独立 LAN 合成资料；PostgreSQL 19 专用数据库，不继承外部配置' } else { 'PostgreSQL 19.x；从私有 postgres.dsn 读取' })
        localAccess = 'Web 调试优先提供经确认的 Tunnel；可另选本机／模拟器或同一 Wi-Fi 真机 HTTPS'
        browserMenu = '启动后fzf选择本次公网或本机地址，默认浏览器打开后可继续选择；Esc收起保留服务，回车再选；Ctrl+C停止本次进程'
        tools = @($Rows | Where-Object { $_.os -eq 'windows' -and $_.arch -eq $architecture } | Select-Object tool, version, filename, sha256)
        localNativeTunnelDownloadAvailable = $architecture -eq 'amd64'
        arm64LocalRequirement = '仅可复用明确提供且健康的原生ARM64 cloudflared；不下载x64替代'
        sideEffects = 'none: 不联网、不写配置或日志、不执行版本探针、不启动进程'
    } | ConvertTo-Json -Depth 5
}
function Test-JobsDeployUrlColor {
    param([Collections.IDictionary]$Capabilities = $null)
    if ($null -eq $Capabilities) {
        try {
            $environment = [Environment]::GetEnvironmentVariables('Process')
            $Capabilities = @{ HostName = $Host.Name; InputRedirected = [Console]::IsInputRedirected; OutputRedirected = [Console]::IsOutputRedirected;
                               ErrorRedirected = [Console]::IsErrorRedirected; NoColorPresent = $environment.Contains('NO_COLOR');
                               PlainOutput = $env:PLAIN_OUTPUT; Term = $env:TERM; Windows = ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT); VirtualTerminal = $false; SourceTree = ($env:IS_SOURCETREE_RUNTIME -eq '1') }
            if ($null -ne $Host.UI.PSObject.Properties['SupportsVirtualTerminal']) { $Capabilities.VirtualTerminal = $Host.UI.SupportsVirtualTerminal }
            foreach ($key in $environment.Keys) { if ([string]$key -match '^(?i:SOURCE_?TREE)') { $Capabilities.SourceTree = $true; break } }
        } catch { return $false }
    }
    return ($Capabilities.HostName -eq 'ConsoleHost' -and -not $Capabilities.InputRedirected -and -not $Capabilities.OutputRedirected -and
            -not $Capabilities.ErrorRedirected -and -not $Capabilities.NoColorPresent -and $Capabilities.PlainOutput -ne '1' -and
            $Capabilities.Term -ine 'dumb' -and (-not [string]::IsNullOrEmpty($Capabilities.Term) -or ($Capabilities.Contains('Windows') -and $Capabilities.Windows)) -and -not $Capabilities.SourceTree -and $Capabilities.VirtualTerminal)
}
# 仅用于终端URL展示，不改变调用者数据。
function Get-JobsUrlRanges {
    param([string]$Text)
    $pattern = '[A-Za-z][A-Za-z0-9+.-]*://[^\s<>"''\x1b]+'
    $punctuation = '，。；：！？、（）【】《》「」『』“”‘’｜'
    $offset = 0
    while ($offset -lt $Text.Length) {
        $match = [regex]::Match($Text.Substring($offset), $pattern)
        if (-not $match.Success) { break }
        $start = $offset + $match.Index
        $url = $match.Value
        foreach ($mark in $punctuation.ToCharArray()) {
            $at = $url.IndexOf($mark)
            if ($at -ge 0) { $url = $url.Substring(0, $at) }
        }
        while ($url.Length) {
            $last = $url.Substring($url.Length - 1, 1)
            $unmatched = $false
            foreach ($pair in @(@('(', ')'), @('[', ']'), @('{', '}'))) {
                if ($last -eq $pair[1] -and ([regex]::Matches($url, [regex]::Escape($pair[1]))).Count -gt ([regex]::Matches($url, [regex]::Escape($pair[0]))).Count) { $unmatched = $true }
            }
            if ('. , ; : ! ?'.Split(' ') -contains $last -or $unmatched) { $url = $url.Substring(0, $url.Length - 1) }
            else { break }
        }
        [pscustomobject]@{ Start = $start; End = $start + $url.Length }
        $offset = $start + $url.Length
    }
}
# 仅用于终端URL展示，不改变调用者数据。
function Format-JobsUrlText {
    param([AllowEmptyString()][string]$Text, [switch]$Color)
    $control = '\x1b\][^\x1b\x07]*(?:\x07|\x1b\\)|\x1b\[[0-?]*[ -/]*[@-~]'
    $sgr = '\x1b\[[0-9;:]*m'
    $value = [regex]::Replace($Text, $control, {
        param($match)
        if ($Color -and $match.Value -match ('^' + $sgr + '$')) { return $match.Value }
        return ''
    })
    if (-not $Color) { return $value }
    $styles = @{}; $visible = New-Object Text.StringBuilder; $offset = 0
    foreach ($match in [regex]::Matches($value, $sgr)) {
        [void]$visible.Append($value.Substring($offset, $match.Index - $offset))
        $index = $visible.Length
        if (-not $styles.ContainsKey($index)) { $styles[$index] = '' }
        $styles[$index] += $match.Value
        $offset = $match.Index + $match.Length
    }
    [void]$visible.Append($value.Substring($offset))
    $plain = $visible.ToString(); $starts = @{}; $ends = @{}
    # 仅在显示层为退出码数字着色，保留原样式和纯文本日志。
    $exitStarts = @{}; $exitEnds = @{}
    foreach ($match in [regex]::Matches($plain, '(?i)(?:退出[码碼]|exit[ -]?code)[ \t]*(?:[：:=为][ \t]*)?([+-]?[0-9]+)(?![0-9]|\.[0-9]|[a-z_])')) {
        $number = $match.Groups[1]
        $exitStarts[$number.Index] = if ($number.Value -match '^[+-]?0+$') { '[1;32m' } else { '[1;31m' }
        $exitEnds[$number.Index + $number.Length - 1] = $true
    }
    foreach ($range in @(Get-JobsUrlRanges $plain)) { $starts[$range.Start] = $true; $ends[$range.End - 1] = $true }
    $escape = [string][char]27; $active = ''; $inUrl = $false; $output = New-Object Text.StringBuilder
    for ($index = 0; $index -le $plain.Length; $index++) {
        if ($styles.ContainsKey($index)) {
            $tokens = $styles[$index]; [void]$output.Append($tokens)
            foreach ($match in [regex]::Matches($tokens, $sgr)) {
                $token = $match.Value; $code = $token.Substring(2, $token.Length - 3)
                $fields = $code.Split(';'); $reset = $code -eq ''
                for ($item = 0; $item -lt $fields.Count; $item++) {
                    if ($fields[$item] -eq '0') { $reset = $true }
                    if (@('38', '48', '58') -contains $fields[$item] -and $item + 1 -lt $fields.Count) {
                        if ($fields[$item + 1] -eq '2') { $item += 4 }
                        elseif ($fields[$item + 1] -eq '5') { $item += 2 }
                    }
                }
                if ($reset) { $active = '' }
                $active += $token
            }
            if ($inUrl) { [void]$output.Append($escape + '[32;4m') }
        }
        if ($index -eq $plain.Length) { break }
        if ($starts.ContainsKey($index)) { [void]$output.Append($escape + '[32;4m'); $inUrl = $true }
        if (!$inUrl -and $exitStarts.ContainsKey($index)) { [void]$output.Append($escape + $exitStarts[$index]) }
        [void]$output.Append($plain[$index])
        if (!$inUrl -and $exitEnds.ContainsKey($index)) { [void]$output.Append($escape + '[0m' + $active) }
        if ($ends.ContainsKey($index)) { [void]$output.Append($escape + '[0m' + $active); $inUrl = $false }
    }
    return $output.ToString()
}
# 仅用于终端URL展示，不改变调用者数据。

# 脱敏后同步写终端与本次日志，不记录邮箱、令牌或数据库连接串。
function Write-DeployLog {
    param([string]$Message, [string]$Level = 'INFO', [switch]$Emphasize)
    Stop-WaitProgress
    $safe = [regex]::Replace($Message, '(?i)(https?://)[^/\s|]+@', '$1[凭据已隐藏]@')
    $safe = [regex]::Replace($safe, '(?i)[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}', '[邮箱已隐藏]')
    $safe = [regex]::Replace($safe, '(?i)(password|authtoken|token|secret|dsn)\s*[=:]\s*\S+', '$1=[已隐藏]')
    $line = ('[{0}] {1}' -f $Level, $safe)
    $plain = Format-JobsUrlText $line
    if (Test-JobsDeployUrlColor) {
        $escape = [string][char]27
        $style = if ($Emphasize -or $Level -eq 'ERROR') { $escape + '[1;31m' }
                 elseif ($Level -eq 'SUCCESS') { $escape + '[1;32m' }
                 else { '' }
        [Console]::WriteLine((Format-JobsUrlText ($style + $line + $escape + '[0m') -Color))
    } else {
        Write-Host $plain
    }
    if ($script:LogFile) {
        [IO.File]::AppendAllText($script:LogFile, $plain + [Environment]::NewLine, (New-Object Text.UTF8Encoding($false)))
    }
}
# 在任何写入前显示用途并等待回车，EOF与非交互输入均不作为同意。
function Confirm-Introduction {
    $introStyle = @{}
    if (Test-JobsEnterChoiceColor) {
        $introStyle.ForegroundColor = 'Green'
    }
    Write-Host @introStyle '================ Windows维修工作台部署 ================'
    Write-Host @introStyle '本地可用 Web 调试、回环或同一 Wi-Fi。服务器模式仅运行后端。'
    Write-Host @introStyle '准备本项目实例及所需工具。公网访问验证邮箱，公开演示只用合成数据并另行确认 PUBLIC。'
    Write-Host @introStyle 'Ctrl+C 停止本轮后端与隧道，保留数据、密钥和备份。'
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
        throw '正常入口需要交互终端；自动检查请使用-Check或-Plan。'
    }
    do {
        Write-JobsEnterChoiceText '按回车继续，Ctrl+C 取消。' -NoNewline
        $answer = [Console]::ReadLine()
        if ($null -eq $answer) { return $false }
    } until ($answer.Length -eq 0)
    return $true
}
# 拒绝缓存、产物或锁路径中的链接，避免写到工程外部。
function Assert-NoReparsePoint {
    param([string]$Path)
    $cursor = [IO.Path]::GetFullPath($Path)
    while ($cursor) {
        if (Test-Path -LiteralPath $cursor) {
            $item = Get-Item -LiteralPath $cursor -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "拒绝链接或重解析路径：$cursor"
            }
        }
        $parent = [IO.Path]::GetDirectoryName($cursor)
        if ($parent -eq $cursor) { break }
        $cursor = $parent
    }
}
# 把本次运行资料的访问范围限定为当前Windows账户。
function Protect-PrivateDirectory {
    param([string]$Path)
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent().User
    $acl = New-Object Security.AccessControl.DirectorySecurity
    $acl.SetOwner($identity)
    $acl.SetAccessRuleProtection($true, $false)
    $rule = New-Object Security.AccessControl.FileSystemAccessRule($identity, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')
    $acl.AddAccessRule($rule)
    Set-Acl -LiteralPath $Path -AclObject $acl
}
# 初始化本项目用户目录日志与独占部署锁，不触碰已有业务存储。
function Test-RetainedLanStorage {
    param([string]$Data, [string]$Key)
    $cacheId = Split-Path $script:ProjectCacheRoot -Leaf
    $historyPath = Join-Path ([IO.Path]::GetDirectoryName($script:RuntimeRoot)) ('UndeploymentBackups\Windows-' + $cacheId + '.json')
    Assert-NoReparsePoint $historyPath
    if (-not (Test-Path -LiteralPath $historyPath -PathType Leaf)) { return $false }
    $history = Get-Content -LiteralPath $historyPath -Raw -Encoding UTF8 | ConvertFrom-Json
    return ($history.PSObject.Properties.Name -contains 'retainedLan' -and
        $history.complete -eq $true -and $history.project -ceq $script:ProjectRoot -and $history.runtime -ceq $script:RuntimeRoot -and
        $history.retainedLan.projectCache -ceq $script:ProjectCacheRoot -and
        $history.retainedLan.data -ceq $Data -and $history.retainedLan.key -ceq $Key)
}

function Initialize-RunDirectory {
    $runtime = $script:RuntimeRoot
    Assert-NoReparsePoint $runtime
    if ($script:IsolatedLocalStorage) {
        $data = Join-Path $runtime 'data'
        $key = Join-Path $runtime 'keys\storage.key'
        $receipt = Join-Path $runtime 'deploy-state-Windows\receipt.json'
        foreach ($path in @($data, $key, $receipt)) { Assert-NoReparsePoint $path }
        if (-not (Test-Path -LiteralPath $receipt -PathType Leaf) -and ((Test-Path -LiteralPath $data) -or (Test-Path -LiteralPath $key)) -and
            -not (Test-RetainedLanStorage $data $key)) {
            throw '发现没有原点记录的 LAN 数据或密钥，保留原样，停止启动。'
        }
    }
    $initialRuntime = Test-Path -LiteralPath $runtime
    $initialLock = Test-Path -LiteralPath (Join-Path $runtime 'windows-deploy.lock')
    foreach ($start in @($runtime, $script:ProjectCacheRoot)) {
        $cursor = $start
        while ($cursor -and -not (Test-Path -LiteralPath $cursor)) { $script:MissingParents += $cursor; $cursor = [IO.Path]::GetDirectoryName($cursor) }
    }
    $null = New-Item -ItemType Directory -Force -Path $runtime
    $lockPath = Join-Path $runtime 'windows-deploy.lock'
    Assert-NoReparsePoint $lockPath
    try {
        $script:DeployLock = New-Object IO.FileStream($lockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    } catch {
        throw '本工程已有Windows部署入口在运行，或锁文件无法访问；不停止其它实例。'
    }
    Initialize-DeploymentReceipt $initialRuntime $initialLock
    $script:RunDirectory = Join-Path $runtime ('windows-deploy\' + (Get-Date -Format 'yyyy.MM.dd HH-mm-ss-fff') + '-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    Assert-NoReparsePoint $script:RunDirectory
    Register-DeploymentArtifact $script:RunDirectory
    $null = New-Item -ItemType Directory -Force -Path $script:RunDirectory
    Protect-PrivateDirectory $script:RunDirectory
    $script:LogFile = Join-Path $script:RunDirectory 'deployment.log'
    Write-DeployLog '运行资料仅当前账户可读；所有子进程输出在写入前脱敏。'
    Write-DeployLog ("日志：" + $script:LogFile)
}
# 对文件和目录逐文件计算摘要，拒绝链接及并发内容变化后的盲目回滚。
function Get-DeploymentFingerprint {
    param([string]$Path)
    Assert-NoReparsePoint $Path
    if (-not (Test-Path -LiteralPath $Path)) { return 'absent' }
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item.PSIsContainer) { return 'file:' + (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
    $records = @('directory')
    foreach ($child in @(Get-ChildItem -LiteralPath $Path -Force -Recurse | Sort-Object FullName)) {
        Assert-NoReparsePoint $child.FullName
        $relative = $child.FullName.Substring($Path.TrimEnd('\', '/').Length).Replace('\', '/')
        if ($child.PSIsContainer) { $records += 'd:' + $relative }
        else { $records += 'f:' + $relative + ':' + (Get-FileHash -LiteralPath $child.FullName -Algorithm SHA256).Hash }
    }
    $hash = [Security.Cryptography.SHA256]::Create()
    try { return 'tree:' + ([BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes(($records -join "`n"))))).Replace('-', '') }
    finally { $hash.Dispose() }
}
# 原子保存最小部署凭据，目录ACL限制当前账户，禁止日志输出连接串。
function Save-DeploymentReceipt {
    if (-not $script:Receipt) { return }
    $file = Join-Path $script:ReceiptDirectory 'receipt.json'
    $temporary = Join-Path $script:ReceiptDirectory ('receipt-' + [Guid]::NewGuid().ToString('N') + '.tmp')
    [IO.File]::WriteAllText($temporary, ($script:Receipt | ConvertTo-Json -Depth 12), (New-Object Text.UTF8Encoding($false)))
    Move-Item -LiteralPath $temporary -Destination $file -Force
}
# 首次部署保存原点，多次部署沿用同一记录，不能把后来的状态冒充原始环境。
function Initialize-DeploymentReceipt {
    param([bool]$InitialRuntime, [bool]$InitialLock)
    $script:ReceiptDirectory = Join-Path $script:RuntimeRoot 'deploy-state-Windows'
    Assert-NoReparsePoint $script:ReceiptDirectory
    $file = Join-Path $script:ReceiptDirectory 'receipt.json'
    if (Test-Path -LiteralPath $file) {
        try {
            $script:Receipt = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($script:Receipt.schema -ne 1 -or $script:Receipt.project -cne $script:ProjectRoot -or $script:Receipt.runtime -cne $script:RuntimeRoot -or $script:Receipt.projectCache -cne $script:ProjectCacheRoot) {
                throw '已有部署原点记录与当前工程或目录不符，拒绝覆盖。'
            }
            if ($script:Receipt.PSObject.Properties.Name -contains 'undo') { throw '反部署已开始，请先完成原点恢复，不覆盖活动记录。' }
            if (-not $script:Receipt.finalized) { throw '上次部署记录未封存，请先核对失败现场，不覆盖恢复依据。' }
            foreach ($row in @($script:Receipt.artifacts)) {
                $full = [IO.Path]::GetFullPath([string]$row.path)
                $sessionRoot = Join-Path $script:RuntimeRoot 'windows-deploy'
                $caDirectory = Join-Path $script:RuntimeRoot 'local-https-ca'
                if ($full -cne $row.path -or ($full -cne $script:ProjectCacheRoot -and $full -cne $caDirectory -and [IO.Path]::GetDirectoryName($full) -cne $sessionRoot)) { throw '已有原点产物越界，拒绝部署。' }
                if ((Get-DeploymentFingerprint $full) -cne $row.after) { throw '已有部署产物发生后续修改，先核对原点记录。' }
                if ($row.before -eq 'existing') {
                    if ($row.backup -notmatch '^previous/[a-f0-9]{32}$' -or (Get-DeploymentFingerprint (Join-Path $script:ReceiptDirectory $row.backup)) -cne $row.beforeHash) { throw '已有原点副本无效，拒绝覆盖。' }
                }
            }
            $script:Receipt.finalized = $false
            Save-DeploymentReceipt
            return
        } catch {
            $script:Receipt = $null
            throw
        }
    }
    if (Test-Path -LiteralPath $script:ReceiptDirectory) { throw '部署原点目录不完整，保留现场并停止。' }
    $null = New-Item -ItemType Directory -Path $script:ReceiptDirectory
    Protect-PrivateDirectory $script:ReceiptDirectory
    $script:Receipt = [pscustomobject]@{ schema = 1; project = $script:ProjectRoot; runtime = $script:RuntimeRoot; projectCache = $script:ProjectCacheRoot; initialRuntime = $InitialRuntime; initialLock = $InitialLock; missingParents = $script:MissingParents; artifacts = @(); processes = @(); config = @{}; binary = ''; dataExisted = $true; keyExisted = $true; finalized = $false }
    Save-DeploymentReceipt
    Register-DeploymentArtifact $script:ProjectCacheRoot
}
# 在首次写入前保存当前路径，所有可撤回产物限定到本项目Runtime或专属缓存。
function Register-DeploymentArtifact {
    param([string]$Path)
    if (-not $script:Receipt) { return }
    $Path = [IO.Path]::GetFullPath($Path)
    foreach ($row in @($script:Receipt.artifacts)) { if ($row.path -ceq $Path) { return } }
    Assert-NoReparsePoint $Path
    $exists = Test-Path -LiteralPath $Path
    $beforeHash = Get-DeploymentFingerprint $Path
    $cursor = [IO.Path]::GetDirectoryName($Path)
    while ($cursor -and -not (Test-Path -LiteralPath $cursor)) { $script:Receipt.missingParents = @($script:Receipt.missingParents) + $cursor; $cursor = [IO.Path]::GetDirectoryName($cursor) }
    $relative = ''
    if ($exists) {
        $relative = 'previous/' + [Guid]::NewGuid().ToString('N')
        $backup = Join-Path $script:ReceiptDirectory $relative
        $null = New-Item -ItemType Directory -Force -Path ([IO.Path]::GetDirectoryName($backup))
        Copy-Item -LiteralPath $Path -Destination $backup -Recurse -Force
        if ((Get-DeploymentFingerprint $Path) -cne $beforeHash -or (Get-DeploymentFingerprint $backup) -cne $beforeHash) { throw '部署前原点副本校验失败或源发生变化，停止写入。' }
    }
    $row = [pscustomobject]@{ path = $Path; before = $(if ($exists) { 'existing' } else { 'absent' }); beforeHash = $beforeHash; backup = $relative; after = $beforeHash }
    $script:Receipt.artifacts = @($script:Receipt.artifacts) + $row
    Save-DeploymentReceipt
}
# 记录进程创建时间与实际程序位置，反部署拒绝PID复用和同名进程。
function Register-DeploymentProcess {
    param([Diagnostics.Process]$Process, [string]$Role)
    $script:Receipt.processes = @($script:Receipt.processes | Where-Object { $_.role -ne $Role }) + [pscustomobject]@{ role = $Role; pid = $Process.Id; started = $Process.StartTime.ToUniversalTime().Ticks.ToString(); executable = $Process.MainModule.FileName }
    Save-DeploymentReceipt
}
# 保存实际子进程的必要数据配置，不转储整个环境，密钥/连接资料只进私有记录。
function Save-DeploymentConfiguration {
    $configuration = @{}
    foreach ($name in @('WB_DATA_DIR', 'WB_KEY_FILE', 'WB_TIDB_DSN', 'WB_REQUIRE_DB_TLS', 'WB_STORAGE_MODE', 'WB_POSTGRES_DSN_FILE', 'WB_PROJECT_ROOT', 'WB_RUNTIME_DIR')) {
        $configuration[$name] = [string]$script:AppEnvironment[$name]
    }
    if (@($script:Receipt.config.PSObject.Properties).Count -eq 0 -or $script:Receipt.config -is [hashtable] -and $script:Receipt.config.Count -eq 0) {
        $script:Receipt.dataExisted = Test-Path -LiteralPath $configuration.WB_DATA_DIR
        $script:Receipt.keyExisted = Test-Path -LiteralPath $configuration.WB_KEY_FILE
    } else {
        foreach ($name in @('WB_DATA_DIR', 'WB_KEY_FILE', 'WB_TIDB_DSN', 'WB_STORAGE_MODE', 'WB_POSTGRES_DSN_FILE')) {
            if ([string]$script:Receipt.config.$name -cne [string]$configuration[$name]) { throw '数据/密钥/存储路线改变；先按原部署清单反部署，不能覆盖最初原点。' }
        }
    }
    $script:Receipt.config = $configuration
    foreach ($start in @($configuration.WB_DATA_DIR, [IO.Path]::GetDirectoryName($configuration.WB_KEY_FILE))) {
        $cursor = $start
        while ($cursor -and -not (Test-Path -LiteralPath $cursor)) { $script:Receipt.missingParents = @($script:Receipt.missingParents) + $cursor; $cursor = [IO.Path]::GetDirectoryName($cursor) }
    }
    Save-DeploymentReceipt
}
# 会话结束才封存产物摘要，反部署检查任何后续修改并保留冲突文件。
function Complete-DeploymentReceipt {
    if (-not $script:Receipt) { return }
    foreach ($row in @($script:Receipt.artifacts)) { $row.after = Get-DeploymentFingerprint $row.path }
    $script:Receipt.finalized = $true
    Save-DeploymentReceipt
}
# 导入原生进程管理器，Job Object保证仅回收本次启动的进程树。
function Initialize-OwnedProcessSession {
    if ($script:Session) { return }
    if (-not ('JobsRepairDeploySession' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Text;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
// 独立计时，阻塞的网络读操作也能刷新。释放后不允许迟到的回调覆盖终端。
public sealed class JobsRepairProgress : IDisposable {
    readonly object gate = new object();
    readonly Stopwatch elapsed = Stopwatch.StartNew();
    readonly string stage;
    readonly System.Threading.Timer timer;
    int frame;
    bool closed;
    long bytes = -1, total;
    public JobsRepairProgress(string name) {
        stage = name;
        timer = new System.Threading.Timer(Render, null, 200, 200);
    }
    public void Report(long current, long length) {
        lock (gate) { bytes = current; total = length; }
    }
    void Render(object ignored) {
        lock (gate) {
            if (closed) return;
            try {
                int width = Console.WindowWidth;
                if (width <= 1) return;
                string tail = (elapsed.ElapsedMilliseconds / 1000) + "s " + "|/-\\"[frame++ % 4];
                string size = bytes < 0 ? "" : bytes + " B ";
                if (total > 0 && total >= bytes) {
                    size = bytes + "/" + total + " B " + (int)(100.0 * bytes / total) + "% ";
                }
                string line = "进行中｜" + stage + "｜" + size + "已用 " + tail;
                if (Encoding.UTF8.GetByteCount(line) >= width) line = size + tail;
                if (line.Length >= width) line = tail;
                if (line.Length >= width) line = tail.Substring(tail.Length - 1);
                Console.Write("\r\x1b[2K" + line);
            } catch (IOException) { }
        }
    }
    public void Dispose() {
        lock (gate) {
            if (closed) return;
            closed = true;
            timer.Dispose();
            if (frame > 0) {
                try { Console.Write("\r\x1b[2K"); } catch (IOException) { }
            }
        }
    }
}

public sealed class JobsRepairDeploySession : IDisposable {
    [StructLayout(LayoutKind.Sequential)] struct Basic {
        public long A, B; public uint Flags; public UIntPtr Min, Max;
        public uint Active; public UIntPtr Affinity; public uint Priority, Scheduling;
    }
    [StructLayout(LayoutKind.Sequential)] struct Io {
        public ulong A, B, C, D, E, F;
    }
    [StructLayout(LayoutKind.Sequential)] struct Extended {
        public Basic Basic; public Io Io;
        public UIntPtr ProcessMemory, JobMemory, PeakProcess, PeakJob;
    }
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    static extern IntPtr CreateJobObject(IntPtr attributes, string name);
    [DllImport("kernel32.dll", SetLastError=true)]
    static extern bool SetInformationJobObject(IntPtr job, int info, IntPtr data, uint size);
    [DllImport("kernel32.dll", SetLastError=true)]
    static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
    [DllImport("kernel32.dll", SetLastError=true)]
    static extern bool TerminateJobObject(IntPtr job, uint code);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr value);
    IntPtr job;
    readonly List<Process> owned = new List<Process>();
    readonly Dictionary<Process,System.Threading.ManualResetEvent[]> drained = new Dictionary<Process,System.Threading.ManualResetEvent[]>();
    readonly object gate = new object();
    Exception logError;
    public JobsRepairDeploySession() {
        job = CreateJobObject(IntPtr.Zero, null);
        if(job == IntPtr.Zero) throw new InvalidOperationException("Cannot create deployment Job Object.");
        Extended value = new Extended(); value.Basic.Flags = 0x2000;
        int size = Marshal.SizeOf(typeof(Extended));
        IntPtr data = Marshal.AllocHGlobal(size);
        try {
            Marshal.StructureToPtr(value, data, false);
            if(!SetInformationJobObject(job, 9, data, (uint)size)) throw new InvalidOperationException("Cannot configure deployment Job Object.");
        } catch { CloseHandle(job); job=IntPtr.Zero; throw; }
        finally { Marshal.FreeHGlobal(data); }
    }
    public static string Quote(string value) {
        StringBuilder result = new StringBuilder("\""); int slashes=0;
        foreach(char ch in value) {
            if(ch=='\\') { slashes++; continue; }
            if(ch=='"') { result.Append('\\', slashes*2+1); result.Append(ch); slashes=0; continue; }
            result.Append('\\', slashes); slashes=0; result.Append(ch);
        }
        result.Append('\\', slashes*2); result.Append('"'); return result.ToString();
    }
    static string Safe(string value) {
        string output=Regex.Replace(value, @"(?i)(https?://)[^/\s|]+@", "$1[凭据已隐藏]@");
        output=Regex.Replace(output, @"(?i)[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}", "[邮箱已隐藏]");
        output=Regex.Replace(output, @"(?i)(password|authtoken|token|secret|dsn)\s*[=:]\s*\S+", "$1=[已隐藏]");
        output=Regex.Replace(output, @"(https?://[^\s?]+)\?[^\s]+", "$1?[参数已隐藏]");
        return output;
    }
    void Write(string path, string value) {
        if(value==null) return;
        lock(gate) {
            try { File.AppendAllText(path, Safe(value)+Environment.NewLine, new UTF8Encoding(false)); }
            catch(Exception error) { if(logError==null) logError=error; }
        }
    }
    public void CheckLogHealth() {
        lock(gate) { if(logError!=null) throw new IOException("Deployment output log cannot be written; stopping owned processes.",logError); }
    }
    static void Signal(System.Threading.ManualResetEvent handle) {
        try { handle.Set(); } catch(ObjectDisposedException) {}
    }
    public Process Start(string file, string[] args, string directory, Dictionary<string,string> environment, string output) {
        CheckLogHealth();
        ProcessStartInfo info = new ProcessStartInfo(file);
        List<string> quoted=new List<string>();
        foreach(string arg in args) quoted.Add(Quote(arg));
        info.Arguments=String.Join(" ", quoted.ToArray());
        info.WorkingDirectory=directory; info.UseShellExecute=false; info.CreateNoWindow=true;
        info.RedirectStandardOutput=true; info.RedirectStandardError=true;
        info.StandardOutputEncoding=new UTF8Encoding(false); info.StandardErrorEncoding=new UTF8Encoding(false);
        foreach(KeyValuePair<string,string> pair in environment) {
            if(pair.Value==null) info.EnvironmentVariables.Remove(pair.Key);
            else info.EnvironmentVariables[pair.Key]=pair.Value;
        }
        Process process=new Process(); process.StartInfo=info;
        System.Threading.ManualResetEvent[] eof = {
            new System.Threading.ManualResetEvent(false), new System.Threading.ManualResetEvent(false)
        };
        process.OutputDataReceived+=(sender,eventArgs)=> { if(eventArgs.Data==null) Signal(eof[0]); else Write(output,eventArgs.Data); };
        process.ErrorDataReceived+=(sender,eventArgs)=> { if(eventArgs.Data==null) Signal(eof[1]); else Write(output,eventArgs.Data); };
        if(!process.Start()) throw new InvalidOperationException("Cannot start owned process.");
        if(!AssignProcessToJobObject(job,process.Handle)) {
            try { process.Kill(); process.WaitForExit(2000); } catch {}
            foreach(System.Threading.ManualResetEvent handle in eof) handle.Dispose();
            process.Dispose();
            throw new InvalidOperationException("Cannot assign owned process to deployment Job Object; stopped without process-name fallback.");
        }
        owned.Add(process);
        drained.Add(process,eof);
        process.BeginOutputReadLine(); process.BeginErrorReadLine();
        return process;
    }
    public bool FlushOutput(Process process, int milliseconds) {
        CheckLogHealth();
        System.Threading.ManualResetEvent[] eof;
        if(!drained.TryGetValue(process,out eof)) return false;
        DateTime deadline=DateTime.UtcNow.AddMilliseconds(milliseconds);
        foreach(System.Threading.ManualResetEvent handle in eof) {
            int remaining=Math.Max(0,(int)(deadline-DateTime.UtcNow).TotalMilliseconds);
            if(!handle.WaitOne(remaining)) return false;
        }
        CheckLogHealth();
        return true;
    }
    // fzf inherits the current console for its UI; only choices and results are redirected.
    public Process StartMenu(string file, string[] args, string directory, Dictionary<string,string> environment, string input, string output) {
        CheckLogHealth();
        ProcessStartInfo info = new ProcessStartInfo(file);
        List<string> quoted=new List<string>();
        foreach(string arg in args) quoted.Add(Quote(arg));
        info.Arguments=String.Join(" ", quoted.ToArray());
        info.WorkingDirectory=directory; info.UseShellExecute=false; info.CreateNoWindow=false;
        info.RedirectStandardInput=true; info.RedirectStandardOutput=true;
        info.StandardOutputEncoding=new UTF8Encoding(false);
        foreach(KeyValuePair<string,string> pair in environment) {
            if(pair.Value==null) info.EnvironmentVariables.Remove(pair.Key);
            else info.EnvironmentVariables[pair.Key]=pair.Value;
        }
        Process process=new Process(); process.StartInfo=info;
        System.Threading.ManualResetEvent[] eof = {
            new System.Threading.ManualResetEvent(false), new System.Threading.ManualResetEvent(true)
        };
        process.OutputDataReceived+=(sender,eventArgs)=> { if(eventArgs.Data==null) Signal(eof[0]); else Write(output,eventArgs.Data); };
        if(!process.Start()) throw new InvalidOperationException("Cannot start browser menu.");
        if(!AssignProcessToJobObject(job,process.Handle)) {
            try { process.Kill(); process.WaitForExit(2000); } catch {}
            foreach(System.Threading.ManualResetEvent handle in eof) handle.Dispose();
            process.Dispose();
            throw new InvalidOperationException("Cannot assign browser menu to this deployment Job Object.");
        }
        owned.Add(process); drained.Add(process,eof);
        process.BeginOutputReadLine();
        byte[] choices=File.ReadAllBytes(input);
        process.StandardInput.BaseStream.Write(choices,0,choices.Length);
        process.StandardInput.BaseStream.Flush(); process.StandardInput.Close();
        return process;
    }
    public void ReleaseMenu(Process process) {
        if(!process.HasExited || !FlushOutput(process,2000)) throw new IOException("Browser menu output was not fully received.");
        System.Threading.ManualResetEvent[] eof;
        if(drained.TryGetValue(process,out eof)) {
            foreach(System.Threading.ManualResetEvent handle in eof) handle.Dispose();
            drained.Remove(process);
        }
        owned.Remove(process); process.Dispose();
    }
    public void Dispose() {
        if(job==IntPtr.Zero) return;
        foreach(Process process in owned) {
            try { if(!process.HasExited) process.CloseMainWindow(); } catch {}
        }
        DateTime deadline=DateTime.UtcNow.AddSeconds(2);
        while(DateTime.UtcNow<deadline) {
            bool running=false;
            foreach(Process process in owned) {
                try { if(!process.HasExited) running=true; } catch {}
            }
            if(!running) break;
            System.Threading.Thread.Sleep(50);
        }
        TerminateJobObject(job,130);
        CloseHandle(job); job=IntPtr.Zero;
        foreach(Process process in owned) {
            try { process.WaitForExit(2000); FlushOutput(process,2000); process.Dispose(); } catch {}
        }
        foreach(System.Threading.ManualResetEvent[] eof in drained.Values) {
            foreach(System.Threading.ManualResetEvent handle in eof) handle.Dispose();
        }
        drained.Clear();
        owned.Clear();
    }
}
'@
    }
    $script:Session = New-Object JobsRepairDeploySession
}
# 以原生参数引用与受控环境启动属于本次的子进程。
function Start-OwnedProcess {
    param([string]$File, [string[]]$Arguments, [hashtable]$Environment = @{}, [string]$LogName = 'process.log')
    $variables = New-Object 'Collections.Generic.Dictionary[string,string]'
    foreach ($key in $Environment.Keys) { $variables.Add([string]$key, $Environment[$key]) }
    $path = Join-Path $script:RunDirectory $LogName
    return $script:Session.Start($File, $Arguments, $script:ProjectRoot, $variables, $path)
}
# 获取工具的锁定资产并验证其官方来源。
function Get-LockedAsset {
    param([object[]]$Rows, [string]$Tool)
    $matches = @($Rows | Where-Object { $_.tool -eq $Tool -and $_.os -eq 'windows' -and $_.arch -eq $script:ToolArch })
    if ($matches.Count -ne 1) { throw "未提供 $Tool / windows / $($script:ToolArch) 的锁定成品，不使用其它架构冒充支持。" }
    $asset = $matches[0]
    $expected = if ($Tool -eq 'go') { 'https://go.dev/dl/' + $asset.filename } else {
        $repo = if ($Tool -eq 'fzf') { 'junegunn/fzf' } else { 'cloudflare/cloudflared' }
        $tag = if ($Tool -eq 'fzf') { 'v' + $asset.version } else { $asset.version }
        'https://github.com/' + $repo + '/releases/download/' + $tag + '/' + $asset.filename
    }
    if ($asset.url -cne $expected -or $asset.filename -match '[/\\:]') { throw '工具锁清单来源不符合官方固定版本路径。' }
    return $asset
}
# 下载至独立暂存文件，任何HTTP错误或超时均不采用部分产物。
# 仅保留出口地区，不输出公网 IP。沿用当前进程已有代理。
function Get-JobsPublicRegion([string]$Curl) {
    if ($env:JOBS_DOWNLOAD_REGION) {
        $requested = $env:JOBS_DOWNLOAD_REGION.ToUpperInvariant()
        if ($requested -in @('CN','OVERSEAS')) { return $requested }
        return 'unknown'
    }
    if (!$Curl) { return 'unknown' }
    try {
        $lines = @(& $Curl -q -sf --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 'https://www.cloudflare.com/cdn-cgi/trace' 2>$null | Where-Object { $_ -clike 'loc=*' })
        if ($LASTEXITCODE -eq 0 -and $lines.Count -eq 1 -and $lines[0] -cmatch '^loc=([A-Z]{2})$' -and $Matches[1] -cne 'XX') { return $Matches[1] }
    } catch [Management.Automation.PipelineStoppedException] { throw }
      catch [OperationCanceledException] { throw }
      catch {}
    return 'unknown'
}

# 仅明确大陆可自动使用大陆镜像。镜像持续低速时按实际传输速率选路。
function Get-JobsPublicOrder([string]$Region, [string]$Official, [string]$Mirror, [long]$DirectRate, [long]$MirrorRate) {
    if ($Region -cne 'CN' -or $MirrorRate -le 0) { return $Official }
    if ($MirrorRate -ge 131072 -or $MirrorRate -gt $DirectRate) { return $Mirror, $Official }
    return $Official, $Mirror
}

# 上轮下载失败后，不能把旧出口选出的大陆地址带到新网络。
function Test-JobsMainlandRetry {
    if (![Environment]::SystemDirectory) { return $false }
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    return [IO.File]::Exists($curl) -and (Get-JobsPublicRegion $curl) -ceq 'CN'
}

# 只认可目标文件开头 64 KiB 的 HTTPS 206 响应。拒绝登录页、HTML 拦截、忽略 Range 的大文件。
function Measure-JobsArchiveRate([string]$Curl, [string]$Url) {
    $file = [IO.Path]::GetTempFileName()
    try {
        $stats = & $Curl -q -sfL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 --range 0-65535 --max-filesize 65536 --output $file --write-out '%{http_code} %{speed_download}' $Url 2>$null
        if ($LASTEXITCODE -ne 0 -or $stats -notmatch '^206 ([0-9]+)(?:\.[0-9]+)?$') { return 0 }
        $rate = [long]$Matches[1]
        $body = [IO.File]::ReadAllBytes($file)
        if ($body.Length -ne 65536) { return 0 }
        if ($Url.EndsWith('.exe')) {
            if ($body[0] -ne 77 -or $body[1] -ne 90) { return 0 }
        } elseif ([BitConverter]::ToUInt32($body,0) -ne 0x04034b50) { return 0 }
        return $rate
    } catch [Management.Automation.PipelineStoppedException] { throw }
      catch [OperationCanceledException] { throw }
      catch { return 0 }
    finally { [IO.File]::Delete($file) }
}

# 只重排已锁定版本和摘要的公开归档。私有地址、非标准参数和其他发布站保持原样。
function Get-JobsArchiveRoutes([string]$Url, [string]$Sha256) {
    if ($Sha256 -notmatch '^[A-Fa-f0-9]{64}$') { return $Url }
    if ($Url -cmatch '^https://go\.dev/dl/(go[0-9]+\.[0-9]+\.[0-9]+\.windows-(?:amd64|arm64)\.zip)$') {
        $other = 'https://mirrors.aliyun.com/golang/' + $Matches[1]
    } elseif ($Url -cmatch '^https://nodejs\.org/dist/(v[0-9]+\.[0-9]+\.[0-9]+/(?:win-(?:x64|arm64)/node\.exe|node-v[0-9]+\.[0-9]+\.[0-9]+-win-(?:x64|arm64)\.zip))$') {
        $other = 'https://cdn.npmmirror.com/binaries/node/' + $Matches[1]
    } else { return $Url }
    if (![Environment]::SystemDirectory) { return $Url }
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    if (![IO.File]::Exists($curl)) { return $Url }
    $region = Get-JobsPublicRegion $curl
    $directRate = Measure-JobsArchiveRate $curl $Url
    if ($region -cne 'CN') { return $Url }
    $mirrorRate = Measure-JobsArchiveRate $curl $other
    if (!$mirrorRate) { return $Url }
    return Get-JobsPublicOrder $region $Url $other $directRate $mirrorRate
}

# 只测固定公共模块。Go 自己按竖线顺序回退，继续使用原项目 go.sum 和校验数据库。
function Get-JobsDefaultGoProxy {
    $official = 'https://proxy.golang.org'
    $mirror = 'https://goproxy.cn'
    $fallback = "$official|direct"
    if (![Environment]::SystemDirectory) { return $fallback }
    $curl = Join-Path ([Environment]::SystemDirectory) 'curl.exe'
    if (![IO.File]::Exists($curl)) { return $fallback }
    $region = Get-JobsPublicRegion $curl
    $sample = '/golang.org/x/text/@v/v0.20.0.zip'
    $directRate = Measure-JobsArchiveRate $curl ($official+$sample)
    if ($region -cne 'CN') { return $fallback }
    $mirrorRate = Measure-JobsArchiveRate $curl ($mirror+$sample)
    $order = @(Get-JobsPublicOrder $region $official $mirror $directRate $mirrorRate)
    return ($order -join '|') + '|direct'
}

function Save-VerifiedDownloadOnce {
    param([object]$Asset, [string]$Destination, [string]$Source = $Asset.url, [switch]$CanFallback)
    Write-DeployLog ("来源｜" + $Asset.tool + ' windows/' + $Asset.arch + ' ' + $Asset.version)
    Write-DeployLog ("下载｜" + $Source)
    Write-DeployLog ("目标｜" + $Destination)
    Write-DeployLog ("SHA256｜" + $Asset.sha256)
    $oldProtocol = [Net.ServicePointManager]::SecurityProtocol
    $response = $null
    $inputStream = $null
    $outputStream = $null
    $progress = Start-WaitProgress ('下载 ' + $Asset.tool)
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $request = [Net.HttpWebRequest]::Create($Source)
        $request.Timeout = 30000
        $request.ReadWriteTimeout = 30000
        $request.UserAgent = 'Jobs-Repair-Deployment'
        $response = $request.GetResponse()
        if ($response.ResponseUri.Scheme -ne 'https') { throw '下载重定向离开HTTPS，已拒绝。' }
        $inputStream = $response.GetResponseStream()
        $outputStream = New-Object IO.FileStream($Destination, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        $buffer = New-Object byte[] 65536
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $window = [Diagnostics.Stopwatch]::StartNew()
        $previous = 0L
        while (($read = $inputStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
            Assert-DeploymentContinue
            if ($CanFallback -and $window.Elapsed.TotalSeconds -ge 20) {
                if (($outputStream.Position - $previous) / $window.Elapsed.TotalSeconds -lt 131072) {
                    throw [TimeoutException]::new('当前归档线路持续低速，停止后换源。')
                }
                $previous = $outputStream.Position
                $window.Restart()
            }
            if ($timer.Elapsed.TotalSeconds -gt 180) { throw (New-Object TimeoutException -ArgumentList '本次下载超过180秒，不使用未完成文件。') }
            $outputStream.Write($buffer, 0, $read)
            if ($progress) { $progress.Report($outputStream.Position, $response.ContentLength) }
        }
    } finally {
        Stop-WaitProgress $progress
        if ($outputStream) { $outputStream.Dispose() }
        if ($inputStream) { $inputStream.Dispose() }
        if ($response) { $response.Dispose() }
        [Net.ServicePointManager]::SecurityProtocol = $oldProtocol
    }
    $actual = (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash
    if ($actual -ine $Asset.sha256) { throw '下载产物SHA256与锁清单不符，拒绝解压和执行。' }
}
# 网络故障持续退避；权限、来源、摘要或本机写入错误不重试。
function Save-VerifiedDownload {
    param([object]$Asset, [string]$Destination)
    Assert-NoReparsePoint $Destination
    if (Test-Path -LiteralPath $Destination) { throw '下载暂存目标已存在，拒绝覆盖。' }
    $routes = @(Get-JobsArchiveRoutes $Asset.url $Asset.sha256)
    $attempt = 0
    $delay = 1
    while ($true) {
        Assert-DeploymentContinue
        if ($attempt -gt 0 -and $routes.Count -gt 1 -and !(Test-JobsMainlandRetry)) { $routes = @($Asset.url) }
        $canFallback = $attempt + 1 -lt $routes.Count
        try { Save-VerifiedDownloadOnce $Asset $Destination $routes[$attempt % $routes.Count] -CanFallback:$canFallback; return }
        catch {
            $retry = $false
            $exception = $_.Exception
            while ($exception) {
                if ($exception -is [TimeoutException]) { $retry = $true }
                if ($exception -is [Net.WebException]) {
                    if ($exception.Status -in @([Net.WebExceptionStatus]::Timeout,[Net.WebExceptionStatus]::ConnectFailure,[Net.WebExceptionStatus]::NameResolutionFailure,[Net.WebExceptionStatus]::ReceiveFailure,[Net.WebExceptionStatus]::SendFailure,[Net.WebExceptionStatus]::ConnectionClosed,[Net.WebExceptionStatus]::KeepAliveFailure)) { $retry = $true }
                    if ($exception.Response -is [Net.HttpWebResponse]) {
                        $status = [int]$exception.Response.StatusCode
                        if ($canFallback -and $status -in @(403,404)) { $retry = $true }
                        if ($status -eq 408 -or $status -eq 429 -or $status -ge 500 -and $status -le 599 -or $status -eq 403 -and $exception.Response.Headers['X-RateLimit-Remaining'] -eq '0') { $retry = $true }
                    }
                }
                if ($exception -is [Net.Sockets.SocketException] -and $exception.SocketErrorCode -in @([Net.Sockets.SocketError]::TimedOut,[Net.Sockets.SocketError]::ConnectionReset,[Net.Sockets.SocketError]::ConnectionAborted,[Net.Sockets.SocketError]::NetworkDown,[Net.Sockets.SocketError]::NetworkUnreachable)) { $retry = $true }
                $exception = $exception.InnerException
            }
            if (-not $retry -or $Asset.tool -eq 'cloudflared') { throw }
            $attempt++
            if (Test-Path -LiteralPath $Destination -PathType Leaf) { Assert-NoReparsePoint $Destination; Remove-Item -LiteralPath $Destination -Force }
            Write-DeployLog ("官方归档暂未获取完成；${delay}秒后继续，Ctrl+C可取消。") 'WARN'
            $progress = Start-WaitProgress '等待重试'
            try { Start-Sleep -Seconds $delay } finally { Stop-WaitProgress $progress }
            $delay = [Math]::Min(15, $delay * 2)
        }
    }
}
# 仅解压已验摘要的安全相对路径，拒绝绝对路径、父级跳转及链接。
function Expand-VerifiedZip {
    param([string]$Archive, [string]$Destination, [string]$Tool)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        foreach ($entry in $zip.Entries) {
            $name = $entry.FullName.Replace('\', '/')
            $modeType = ($entry.ExternalAttributes -shr 16) -band 61440
            if ($name -match '(^/|^[A-Za-z]:|(^|/)\.\.(/|$)|:)' -or $modeType -eq 40960) {
                throw '归档包含路径跳转、绝对路径或符号链接，已拒绝。'
            }
            if (($Tool -eq 'fzf' -and $name -ne 'fzf.exe') -or ($Tool -eq 'go' -and $name -notmatch '^go/')) {
                throw '归档目录与预期工具布局不符，已拒绝。'
            }
            $target = [IO.Path]::GetFullPath((Join-Path $Destination $name))
            $prefix = [IO.Path]::GetFullPath($Destination).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
            if (-not $target.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw '归档路径逃逸。' }
            if ($name.EndsWith('/')) {
                $null = New-Item -ItemType Directory -Force -Path $target
            } else {
                $null = New-Item -ItemType Directory -Force -Path ([IO.Path]::GetDirectoryName($target))
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $target, $false)
            }
        }
    } finally { $zip.Dispose() }
}
# 检查已存在的原生工具，损坏或版本条件不满足时不视为健康。
function Get-ToolProbeEnvironment {
    param([string]$Tool)
    $variables = @{}
    if ($Tool -eq 'fzf') {
        foreach ($key in @('FZF_DEFAULT_OPTS', 'FZF_DEFAULT_OPTS_FILE', 'FZF_DEFAULT_COMMAND')) { $variables[$key] = $null }
    }
    if ($Tool -eq 'go') {
        $variables['GOTOOLCHAIN'] = 'local'
        $variables['GOTELEMETRY'] = 'off'
        $variables['GOROOT'] = $null
    }
    if ($Tool -eq 'cloudflared') {
        foreach ($key in [Environment]::GetEnvironmentVariables('Process').Keys) {
            if ([string]$key -match '^TUNNEL_') { $variables[[string]$key] = $null }
        }
    }
    return $variables
}
# 读取PE机器类型，不把模拟执行的x64程序标为ARM64原生支持。
function Test-NativeExecutable {
    param([string]$Path)
    $stream = $null
    $reader = $null
    try {
        $stream = [IO.File]::OpenRead($Path)
        $reader = New-Object IO.BinaryReader($stream)
        if ($stream.Length -lt 64 -or $reader.ReadUInt16() -ne 23117) { return $false }
        $stream.Position = 60
        $peOffset = $reader.ReadInt32()
        if ($peOffset -lt 64 -or $peOffset -gt $stream.Length - 6) { return $false }
        $stream.Position = $peOffset
        if ($reader.ReadUInt32() -ne 17744) { return $false }
        $machine = $reader.ReadUInt16()
        return ($script:ToolArch -eq 'amd64' -and $machine -eq 34404) -or ($script:ToolArch -eq 'arm64' -and $machine -eq 43620)
    } catch { return $false }
    finally {
        if ($reader) { $reader.Dispose() } elseif ($stream) { $stream.Dispose() }
    }
}
# 健康探针只运行明确原生可执行文件，所有等待均有上限。
function Test-ToolHealth {
    param([string]$Path, [string]$Tool)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    if ([IO.Path]::GetExtension($Path) -ine '.exe') { return $false }
    if (-not (Test-NativeExecutable $Path)) { return $false }
    try {
        $flag = if ($Tool -eq 'go') { 'version' } else { '--version' }
        $logName = 'health-' + $Tool + '-' + [Guid]::NewGuid().ToString('N') + '.log'
        $probeEnvironment = Get-ToolProbeEnvironment $Tool
        $process = Start-OwnedProcess $Path @($flag) $probeEnvironment $logName
        if (-not $process.WaitForExit(5000)) {
            $process.Kill()
            $null = $process.WaitForExit(2000)
            return $false
        }
        if ($process.ExitCode -ne 0 -or -not $script:Session.FlushOutput($process, 2000)) { return $false }
        $outputPath = Join-Path $script:RunDirectory $logName
        $version = if (Test-Path -LiteralPath $outputPath -PathType Leaf) { [IO.File]::ReadAllText($outputPath).Trim() } else { '' }
        switch ($Tool) {
            'go' { return $version -match 'go1\.(\d+)(?:\.|[a-z ])' -and [int]$Matches[1] -ge 26 }
            'fzf' { return $version -match '^(\d+)\.(\d+)\.' -and ([int]$Matches[1] -gt 0 -or [int]$Matches[2] -ge 74) }
            'cloudflared' {
                if ($version -notmatch '^cloudflared version \d+\.\d+\.\d+') { return $false }
                $helpName = 'health-cloudflared-help-' + [Guid]::NewGuid().ToString('N') + '.log'
                $helpProcess = Start-OwnedProcess $Path @('tunnel', '--help') $probeEnvironment $helpName
                if (-not $helpProcess.WaitForExit(5000)) {
                    $helpProcess.Kill()
                    $null = $helpProcess.WaitForExit(2000)
                    return $false
                }
                if ($helpProcess.ExitCode -ne 0 -or -not $script:Session.FlushOutput($helpProcess, 2000)) { return $false }
                $helpPath = Join-Path $script:RunDirectory $helpName
                if (-not (Test-Path -LiteralPath $helpPath -PathType Leaf)) { return $false }
                $helpText = [IO.File]::ReadAllText($helpPath)
                return $helpText.Contains('--url') -and $helpText.Contains('--no-autoupdate') -and $helpText.Contains('--config') -and $helpText.Contains('--origin-ca-pool') -and $helpText.Contains('--origin-server-name') -and ($script:PublicDemo -or $helpText.Contains('--allowed-mail'))
            }
        }
    } catch { return $false }
    return $false
}
# 优先复用显式配置与PATH健康工具，缺失后仅写工程内缓存。
function Ensure-DeploymentTool {
    param([object[]]$Rows, [string]$Tool, [object]$RequiredAsset = $null)
    if ($RequiredAsset) { $asset = $RequiredAsset } else {
    $explicitName = switch ($Tool) { 'go' { 'GO_BIN' } 'fzf' { 'WB_FZF_BIN' } 'cloudflared' { 'WB_CLOUDFLARED_BIN' } }
    $explicit = [Environment]::GetEnvironmentVariable($explicitName)
    if ($explicit) {
        $candidate = Resolve-ProjectPath $explicit
        if (-not (Test-ToolHealth $candidate $Tool)) { throw "$explicitName 指定的工具不可用或版本不匹配，请修正该配置。" }
        Write-DeployLog ("复用健康工具｜" + $Tool + '（显式配置）')
        return $candidate
    }
    $command = Get-Command ($Tool + '.exe') -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command -and (Test-ToolHealth $command.Source $Tool)) {
        Write-DeployLog ("复用健康工具｜" + $Tool + '（PATH）')
        return $command.Source
    }
    if ($Tool -eq 'go') {
        $goRoot = Join-Path $script:EnvironmentRoot 'Go'
        if (Test-Path -LiteralPath $goRoot -PathType Container) {
            foreach ($versionRoot in @(Get-ChildItem -LiteralPath $goRoot -Directory -Filter 'go*' | Sort-Object Name -Descending)) {
                $bundled = Join-Path $versionRoot.FullName ('Windows-' + $script:ToolArch + '\go\bin\go.exe')
                if (Test-ToolHealth $bundled 'go') { return $bundled }
            }
        }
    }
    $asset = Get-LockedAsset $Rows $Tool
    }
    $toolDirectory = @{ go = 'Go'; fzf = 'Fzf'; cloudflared = 'Cloudflared' }[$Tool]
    $versionDirectory = $(if ($Tool -eq 'go') { 'go' + $asset.version } else { $asset.version })
    $sharedCache = Join-Path $script:EnvironmentRoot ($toolDirectory + '\' + $versionDirectory + '\Windows-' + $script:ToolArch)
    $cache = Join-Path $script:ProjectCacheRoot ('Tools\' + $toolDirectory + '\' + $versionDirectory + '\Windows-' + $script:ToolArch)
    Assert-NoReparsePoint $cache
    $relativeExe = if ($Tool -eq 'go') { 'go\bin\go.exe' } elseif ($Tool -eq 'fzf') { 'fzf.exe' } else { 'cloudflared.exe' }
    $sharedExecutable = Join-Path $sharedCache $relativeExe
    if ((Test-ToolHealth $sharedExecutable $Tool) -and (-not $RequiredAsset -or (Test-DeploymentToolVersion $sharedExecutable $Tool $asset.version))) { return $sharedExecutable }
    $executable = Join-Path $cache $relativeExe
    $stamp = Join-Path $cache 'artifact.sha256'
    $binaryStamp = Join-Path $cache 'executable.sha256'
    if ((Test-Path -LiteralPath $stamp -PathType Leaf) -and (Test-Path -LiteralPath $binaryStamp -PathType Leaf) -and (Test-Path -LiteralPath $executable -PathType Leaf)) {
        Assert-NoReparsePoint $executable
        $recorded = [IO.File]::ReadAllText($stamp).Trim()
        $recordedBinary = [IO.File]::ReadAllText($binaryStamp).Trim()
        if ($recorded -ieq $asset.sha256 -and $recordedBinary -ieq (Get-FileHash -LiteralPath $executable -Algorithm SHA256).Hash -and (Test-ToolHealth $executable $Tool) -and (-not $RequiredAsset -or (Test-DeploymentToolVersion $executable $Tool $asset.version))) {
            Write-DeployLog ("复用已校验缓存｜" + $Tool + ' ' + $asset.version)
            return $executable
        }
    }
    $downloads = Join-Path $script:ProjectCacheRoot 'Downloads'
    Assert-NoReparsePoint $downloads
    $workspace = Join-Path $downloads ($Tool + '-' + $asset.version + '-Windows-' + $script:ToolArch + '-' + [Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Force -Path $workspace
    $staging = Join-Path $workspace 'Extract'
    $null = New-Item -ItemType Directory -Path $staging
    $archive = Join-Path $workspace $asset.filename
    Save-VerifiedDownload $asset $archive
    if ($asset.kind -eq 'zip') { Expand-VerifiedZip $archive $staging $Tool }
    elseif ($asset.kind -eq 'binary') { Copy-Item -LiteralPath $archive -Destination (Join-Path $staging $relativeExe) }
    else { throw 'Windows工具归档类型不受支持。' }
    $stagedExe = Join-Path $staging $relativeExe
    if (-not (Test-ToolHealth $stagedExe $Tool) -or ($RequiredAsset -and -not (Test-DeploymentToolVersion $stagedExe $Tool $asset.version))) { throw "下载校验成功但 $Tool 运行复检失败；停止下游操作。" }
    [IO.File]::WriteAllText((Join-Path $staging 'artifact.sha256'), $asset.sha256)
    [IO.File]::WriteAllText((Join-Path $staging 'executable.sha256'), (Get-FileHash -LiteralPath $stagedExe -Algorithm SHA256).Hash)
    $null = New-Item -ItemType Directory -Force -Path ([IO.Path]::GetDirectoryName($cache))
    if (Test-Path -LiteralPath $cache) {
        Move-Item -LiteralPath $cache -Destination ($cache + '.invalid-' + [Guid]::NewGuid().ToString('N'))
    }
    Move-Item -LiteralPath $staging -Destination $cache
    Write-DeployLog ("工具就绪｜" + $Tool + ' ' + $asset.version + '，官方来源与SHA256校验通过。') 'SUCCESS'
    return $executable
}
# 使用本次Job Object启动解析器/探针，输出只保留在本轮私有日志。
function Invoke-DependencyCapture {
    param([string]$File, [string[]]$Arguments, [hashtable]$Environment = @{}, [int]$TimeoutSeconds = 90, [int]$TimeoutCode = 75)
    $name = 'dependency-' + [Guid]::NewGuid().ToString('N') + '.log'
    $process = Start-OwnedProcess $File $Arguments $Environment $name
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $progress = Start-WaitProgress '等待依赖查询或工具探针'
    try {
        while (-not $process.WaitForExit(250)) {
            Assert-DeploymentContinue
            if ($clock.Elapsed.TotalSeconds -ge $TimeoutSeconds) {
                $process.Kill()
                $null = $process.WaitForExit(2000)
                return [pscustomobject]@{ code = $TimeoutCode; text = '本次依赖查询/工具探针超时。' }
            }
        }
    } finally { Stop-WaitProgress $progress }
    if (-not $script:Session.FlushOutput($process, 2000)) { throw '依赖查询日志无法完整封存。' }
    return [pscustomobject]@{ code = $process.ExitCode; text = [IO.File]::ReadAllText((Join-Path $script:RunDirectory $name)).TrimEnd([char[]]"`r`n") }
}
# 原源码锁只读，查询与构建使用本轮普通文件副本。
function New-ModuleManifestCopy {
    param([string]$Source, [string]$Name)
    $directory = Join-Path $script:RunDirectory ('module-manifests\' + $Name)
    Assert-NoReparsePoint $directory
    $null = New-Item -ItemType Directory -Force -Path $directory
    $original = Join-Path $Source 'go.mod'
    if (-not (Test-Path -LiteralPath $original -PathType Leaf)) { throw '缺少源模块go.mod。' }
    Copy-Item -LiteralPath $original -Destination (Join-Path $directory 'module.mod') -Force
    if (Test-Path -LiteralPath (Join-Path $Source 'go.sum') -PathType Leaf) { Copy-Item -LiteralPath (Join-Path $Source 'go.sum') -Destination (Join-Path $directory 'module.sum') -Force }
    return (Join-Path $directory 'module.mod')
}
# 标准库解析器由引导Go构建；只读检查和计划不会进入此步骤。
function Initialize-DependencyResolver {
    param([string]$Go)
    Write-JobsDeploySources $script:RunDirectory
    $source = Join-Path $script:RunDirectory 'resolver-src'
    $modfile = New-ModuleManifestCopy $source 'resolver'
    $script:DependencyResolver = Join-Path $script:RunDirectory 'dependency-versions.exe'
    $environment = @{}
    foreach ($key in $script:AppEnvironment.Keys) { $environment[$key] = $script:AppEnvironment[$key] }
    $environment['GOWORK'] = 'off'
    Write-DeployLog '准备本轮官方稳定版本解析器；不修改源码或全局工具。'
    $process = Start-OwnedProcess $Go @('-C', $source, 'build', '-mod=readonly', '-buildvcs=false', ('-modfile=' + $modfile), '-o', $script:DependencyResolver, '.') $environment 'dependency-build.log'
    Wait-OwnedBuild $process
    if (-not (Test-Path -LiteralPath $script:DependencyResolver -PathType Leaf)) { throw '版本解析器未生成。' }
}
# 提取实际稳定版号，不把开发版或预发布版算作达标。
function Get-DeploymentToolVersion {
    param([string]$Path, [string]$Tool)
    $flag = if ($Tool -eq 'go') { 'version' } else { '--version' }
    $reply = Invoke-DependencyCapture $Path @($flag) (Get-ToolProbeEnvironment $Tool) 8
    if ($reply.code -ne 0) { return '' }
    $pattern = switch ($Tool) {
        'go' { '^go version go(\d+\.\d+(?:\.\d+)?)(?:\s|$)' }
        'fzf' { '^(\d+\.\d+(?:\.\d+)?)(?:\s|$)' }
        'cloudflared' { '^cloudflared version (\d+\.\d+(?:\.\d+)?)(?:\s|$)' }
    }
    if ($reply.text -match $pattern) { return $Matches[1] }
    return ''
}
# >=与旧版是正常比较结果，非法输入或解析器故障才停止。
function Test-DependencyVersionAtLeast {
    param([string]$Installed, [string]$Target)
    $reply = Invoke-DependencyCapture $script:DependencyResolver @('--compare', $Installed, '--at-least', $Target)
    if ($reply.code -eq 0 -and $reply.text -ceq '1') { return $true }
    if ($reply.code -eq 1 -and $reply.text -ceq '0') { return $false }
    throw '无法可靠比较工具版本，停止部署。'
}
# 功能和实际稳定版本都满足官方目标才复用候选工具。
function Test-DeploymentToolVersion {
    param([string]$Path, [string]$Tool, [string]$Target)
    if (-not (Test-ToolHealth $Path $Tool)) { return $false }
    $version = Get-DeploymentToolVersion $Path $Tool
    return $version -and (Test-DependencyVersionAtLeast $version $Target)
}
# 每次正常部署查官方最新稳定发行版，仅75类网络故障持续退避。
function Get-OfficialDependencyAsset {
    param([string]$Tool)
    $delay = 1
    $arguments = @('--tool', $Tool, '--os', 'windows', '--arch', $script:ToolArch, '--locked-manifest', (Join-Path $script:RunDirectory 'bootstrap.tsv'))
    if ($Tool -eq 'go') { $arguments += @('--minimum-go', '1.26.0') }
    while ($true) {
        $reply = Invoke-DependencyCapture $script:DependencyResolver $arguments
        if ($reply.code -eq 0) { break }
        if ($reply.code -ne 75) { throw ("官方$Tool 版本/摘要无法确认，停止部署。" + $reply.text) }
        if ($Tool -eq 'cloudflared') { throw 'Cloudflare 稳定版本查询暂未完成；本轮保留本机入口。' }
        Write-DeployLog ("官方$Tool 查询暂未完成；${delay}秒后继续，Ctrl+C可取消。") 'WARN'
        $progress = Start-WaitProgress '等待重试'
        try { Start-Sleep -Seconds $delay } finally { Stop-WaitProgress $progress }
        $delay = [Math]::Min(15, $delay * 2)
    }
    $fields = $reply.text.Split([char]9)
    if ($fields.Length -ne 8 -or $reply.text.Contains("`n") -or $fields[0] -cne $Tool -or $fields[1] -cne 'windows' -or $fields[2] -cne $script:ToolArch -or $fields[3] -notmatch '^\d+\.\d+(?:\.\d+)?$') { throw '官方资产解析行无效或平台架构不匹配。' }
    $asset = [pscustomobject]@{ tool=$fields[0]; os=$fields[1]; arch=$fields[2]; version=$fields[3]; filename=$fields[4]; sha256=$fields[5]; url=$fields[6]; kind=$fields[7] }
    if ($asset.kind -eq 'unsupported') {
        if ($asset.filename -cne '-' -or $asset.sha256 -cne '-' -or $asset.url -cne '-') { throw '不支持的平台资产返回格式异常。' }
    } else {
        $repo = if ($Tool -eq 'fzf') { 'junegunn/fzf' } else { 'cloudflare/cloudflared' }
        $tag = if ($Tool -eq 'fzf') { 'v' + $asset.version } else { $asset.version }
        $expected = if ($Tool -eq 'go') { 'https://go.dev/dl/' + $asset.filename } else { 'https://github.com/' + $repo + '/releases/download/' + $tag + '/' + $asset.filename }
        if ($asset.url -cne $expected -or $asset.sha256 -notmatch '^[a-fA-F0-9]{64}$' -or $asset.filename -match '[/\\:]' -or $asset.kind -notin @('zip','binary')) { throw '官方资产来源、摘要或归档格式不匹配。' }
    }
    return $asset
}
# 从显式、PATH和全部版本缓存择新，不覆盖显式或系统工具。
function Resolve-LatestDeploymentTool {
    param([object[]]$Rows, [string]$Tool)
    $asset = Get-OfficialDependencyAsset $Tool
    $explicitName = switch ($Tool) { 'go' { 'GO_BIN' } 'fzf' { 'WB_FZF_BIN' } 'cloudflared' { 'WB_CLOUDFLARED_BIN' } }
    $explicit = [Environment]::GetEnvironmentVariable($explicitName)
    $command = Get-Command ($Tool + '.exe') -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $initial = if ($explicit) { Resolve-ProjectPath $explicit } elseif ($command) { $command.Source } else { '' }
    $current = if ($initial -and (Test-NativeExecutable $initial)) { Get-DeploymentToolVersion $initial $Tool } else { '' }
    Write-DeployLog ("工具版本｜$Tool｜当前 " + $(if ($current) { $current } else { '未安装或不可识别' }) + '｜官方稳定目标 ' + $asset.version)
    if ($Tool -eq 'cloudflared' -and $explicit -and $asset.kind -ne 'unsupported' -and -not (Test-DeploymentToolVersion $initial $Tool $asset.version)) {
        Write-DeployLog ("显式 cloudflared 未通过版本或能力检查，保留原文件并尝试使用受管稳定版本｜$initial") 'WARN'
        $explicit = ''
    }
    $selected = ''; $selectedVersion = ''
    if ($explicit) {
        if (-not (Test-DeploymentToolVersion $initial $Tool $asset.version)) { throw "显式$Tool 未达到官方稳定目标$($asset.version)或功能不兼容；请更新显式配置，原文件保留。" }
        $selected = $initial
    } else {
        if ($asset.kind -eq 'unsupported') { throw "官方$Tool $($asset.version)未提供windows/$($script:ToolArch)成品；仅可显式指定匹配的原生新版工具。" }
        $directory = @{ go='Go'; fzf='Fzf'; cloudflared='Cloudflared' }[$Tool]
        $relative = if ($Tool -eq 'go') { 'go\bin\go.exe' } else { $Tool + '.exe' }
        $candidates = @()
        if ($command) { $candidates += $command.Source }
        if ($Tool -eq 'fzf' -and $script:FzfExecutable) { $candidates += $script:FzfExecutable }
        foreach ($base in @((Join-Path $script:EnvironmentRoot $directory), (Join-Path $script:ProjectCacheRoot ('Tools\' + $directory)))) {
            if (Test-Path -LiteralPath $base -PathType Container) {
                foreach ($versionRoot in @(Get-ChildItem -LiteralPath $base -Directory)) { $candidates += Join-Path $versionRoot.FullName ('Windows-' + $script:ToolArch + '\' + $relative) }
            }
        }
        foreach ($candidate in $candidates) {
            if (-not (Test-DeploymentToolVersion $candidate $Tool $asset.version)) { continue }
            if ($candidate.StartsWith($script:ProjectCacheRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
                $cacheRoot = if ($Tool -eq 'go') { [IO.Path]::GetDirectoryName([IO.Path]::GetDirectoryName([IO.Path]::GetDirectoryName($candidate))) } else { [IO.Path]::GetDirectoryName($candidate) }
                $stamp = Join-Path $cacheRoot 'executable.sha256'
                if (-not (Test-Path -LiteralPath $stamp -PathType Leaf) -or [IO.File]::ReadAllText($stamp).Trim() -ine (Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash) { continue }
            }
            $version = Get-DeploymentToolVersion $candidate $Tool
            if (-not $selected -or (Test-DependencyVersionAtLeast $version $selectedVersion)) { $selected=$candidate; $selectedVersion=$version }
        }
        if (-not $selected) { $selected = Ensure-DeploymentTool $Rows $Tool $asset }
        if (-not (Test-DeploymentToolVersion $selected $Tool $asset.version)) { throw "$Tool 采用版本复检未达到官方目标。" }
    }
    $version = Get-DeploymentToolVersion $selected $Tool
    Write-DeployLog ("采用工具｜$Tool $version｜$selected")
    return $selected
}
# 业务库仅检查当前模块路径，超时或查询失败不伪称已是最新。
function Test-BusinessModuleUpdates {
    param([string]$Go)
    $seconds = 30
    if ($env:WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS) {
        if ($env:WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS -notmatch '^\d+$') { throw 'WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS须为1..300秒。' }
        $seconds = [int]$env:WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS
    }
    if ($seconds -lt 1 -or $seconds -gt 300) { throw '业务依赖检查超时须为1..300秒。' }
    foreach ($entry in @(@('backend','项目代码\服务端代码\后端代码'), @('qr','qr-src'))) {
        $source = if ($entry[0] -eq 'qr') { Join-Path $script:RunDirectory $entry[1] } else { Join-Path $script:ProjectRoot $entry[1] }
        $modfile = New-ModuleManifestCopy $source ($entry[0] + '-check')
        $environment = Get-ModuleBuildEnvironment $Go
        Write-DeployLog ("业务依赖检查｜$($entry[0])｜最多${seconds}秒，仅检查当前模块路径；源码锁保持不变。")
        $reply = Invoke-DependencyCapture $script:DependencyResolver @('--module-report','--go-bin',$Go,'--module-dir',$source,'--modfile',$modfile,'--timeout-seconds',([string]$seconds)) $environment ($seconds + 8) 3
        if ($reply.code -eq 0) {
            if ($reply.text) { Write-DeployLog ('业务库可更新｜' + $entry[0] + '｜需单独升级与回归：' + [Environment]::NewLine + $reply.text) 'WARN' }
            else { Write-DeployLog ('业务依赖检查完成｜' + $entry[0] + '当前模块路径未报告更新；未检查换路径的新主版本。') }
        } elseif ($reply.code -eq 3) { Write-DeployLog ('业务依赖检查未完成或超时｜' + $entry[0] + '｜按现有锁构建，不视为已确认最新。' + $reply.text) 'WARN' }
        elseif ($reply.code -ge 128) { throw (New-Object OperationCanceledException -ArgumentList '已取消本次业务依赖检查。') }
        else { throw ('业务依赖检查参数、路径或源码锁校验失败，停止核对。' + $reply.text) }
    }
}
# 保留显式模块源含空值/off；用户Go配置存在时不擅自覆盖。
function Get-ModuleBuildEnvironment {
    param([string]$Go)
    $environment = @{}
    foreach ($key in $script:AppEnvironment.Keys) { $environment[$key] = $script:AppEnvironment[$key] }
    $environment['GOWORK'] = 'off'
    if (Test-Path Env:GOPROXY) { $environment['GOPROXY'] = $env:GOPROXY; return $environment }
    $reply = Invoke-DependencyCapture $Go @('env','GOPROXY','GOENV') $environment 8
    if ($reply.code -ne 0) { throw '无法读取Go模块下载源配置。' }
    $values = $reply.text -split '\r?\n'
    if ($values.Length -lt 2) { throw 'Go模块来源配置不完整。' }
    $configured = $values[1] -ne 'off' -and (Test-Path -LiteralPath $values[1] -PathType Leaf) -and (Select-String -LiteralPath $values[1] -Pattern '^GOPROXY=' -Quiet)
    if (-not $configured -and $values[0] -ceq 'https://proxy.golang.org,direct') { $environment['GOPROXY'] = Get-JobsDefaultGoProxy }
    return $environment
}

# 临时隔离fzf默认参数与编码，严格返回内部ID或取消。
function Invoke-DeploymentMenu {
    param([string]$Fzf, [string[]]$Items, [string[]]$AllowedIds, [string]$Header, [switch]$CanGoBack)
    $names = @('FZF_DEFAULT_OPTS', 'FZF_DEFAULT_OPTS_FILE', 'FZF_DEFAULT_COMMAND')
    $saved = @{}
    $oldOutput = $OutputEncoding
    $oldConsole = [Console]::OutputEncoding
    try {
        foreach ($name in $names) {
            $saved[$name] = [Environment]::GetEnvironmentVariable($name)
            [Environment]::SetEnvironmentVariable($name, $null, 'Process')
        }
        $OutputEncoding = New-Object Text.UTF8Encoding($false)
        [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
        if ($CanGoBack) { $Header += '；← 回到上一页配置' }
        $options = @('--layout=reverse', '--border', '--no-multi', '--no-sort', '--delimiter=|', '--with-nth=2', '--prompt=部署> ', '--bind=up:up,down:down,esc:abort,ctrl-c:abort', ('--header=' + $Header))
        if ($CanGoBack) { $options += '--expect=left,shift-left,alt-left,ctrl-left,ctrl-shift-left,alt-shift-left,ctrl-alt-left,ctrl-alt-shift-left' }
        $result = @($Items | & $Fzf @options)
        $code = $LASTEXITCODE
        $nonempty = @($result | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
        if ($CanGoBack -and $code -in @(0, 1) -and $nonempty.Count -gt 0 -and $nonempty[0] -cmatch '^(?:(?:ctrl|alt|shift)-)*left$') {
            if ($nonempty.Count -gt 2 -or ($nonempty.Count -eq 2 -and $Items -cnotcontains $nonempty[1])) { throw 'fzf返回非法返回结果，已停止。' }
            Clear-JobsConfigPendingInput
            return 'back'
        }
        if ($code -eq 130 -or ($code -eq 1 -and $nonempty.Count -eq 0)) { return 'cancel' }
        if ($code -ne 0) { throw "fzf选择失败，退出码$code；没有启动部署。" }
        if ($nonempty.Count -ne 1 -or $Items -cnotcontains $nonempty[0]) { throw 'fzf返回空或非法选择，已停止。' }
        $id = $nonempty[0].Split('|')[0]
        if ($AllowedIds -cnotcontains $id) { throw 'fzf返回未识别模式，已停止。' }
        return $id
    } finally {
        foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process') }
        $OutputEncoding = $oldOutput
        [Console]::OutputEncoding = $oldConsole
    }
}
# 通过二级选择确定公网范围，返回根菜单时不启动或构建业务。
# 退页前消费当前窗口排队的重复按键和回车。
function Clear-JobsConfigPendingInput {
    if ([Console]::IsInputRedirected) { return }
    $maximum = [System.Diagnostics.Stopwatch]::StartNew()
    $idle = [System.Diagnostics.Stopwatch]::StartNew()
    while ($idle.ElapsedMilliseconds -lt 180 -and $maximum.ElapsedMilliseconds -lt 1500) {
        if ([Console]::KeyAvailable) {
            $null = [Console]::ReadKey($true)
            $idle.Restart()
        } else {
            Start-Sleep -Milliseconds 10
        }
    }
    if ($idle.ElapsedMilliseconds -lt 180) { throw [OperationCanceledException]::new('返回时终端仍持续收到按键，本轮配置已取消。') }
}

function Read-JobsConfigChoice([string]$Prompt, [switch]$AllowBack) {
    if (!$AllowBack -or [Console]::IsInputRedirected) {
        Write-JobsEnterChoiceText $Prompt -NoNewline
        return @{ Back = $false; Answer = [Console]::ReadLine() }
    }
    Write-JobsEnterChoiceText "$Prompt（← 回到上一页配置）" -NoNewline
    $answer = [Text.StringBuilder]::new()
    while ($true) {
        $key = [Console]::ReadKey($true)
        switch ($key.Key) {
            LeftArrow {
                Clear-JobsConfigPendingInput
                Write-Host ''
                return @{ Back = $true; Answer = $null }
            }
            Enter { Write-Host ''; return @{ Back = $false; Answer = $answer.ToString() } }
            Backspace {
                if ($answer.Length -gt 0) {
                    $answer.Length--
                    [Console]::Write("`b `b")
                }
            }
            Escape { Write-Host ''; return @{ Back = $false; Answer = $null } }
            default {
                if (![char]::IsControl($key.KeyChar)) {
                    [void]$answer.Append($key.KeyChar)
                    [Console]::Write($key.KeyChar)
                }
            }
        }
    }
}

function Select-DeploymentMode {
    param([string]$Fzf, [string]$Page = 'mode')
    while ($true) {
        switch ($Page) {
            mode {
                $option = Invoke-DeploymentMenu $Fzf @('local|本地部署', 'server|正常服务器部署（回环服务，无隧道）') @('local', 'server') '↑/↓ 选择，回车确认；Esc取消' -CanGoBack
                if ($option -eq 'back') {
                    if (-not (Confirm-Introduction)) { return $false }
                    continue
                }
                if ($option -eq 'cancel') { return $false }
                if ($option -eq 'server') {
                    $script:Selection = 'server'
                    $script:DeploymentPreviousPage = 'mode'
                    return $true
                }
                $Page = 'scope'
            }
            scope {
                $option = Invoke-DeploymentMenu $Fzf @('tunnel|Web 调试（Tunnel，直接使用可信 HTTPS）', 'private|仅本机／模拟器', 'lan|局域网真机联调（同一 Wi-Fi，无穿透）') @('tunnel', 'private', 'lan') '浏览器免导入项目 CA 请选 Tunnel；本机／同网入口可单独使用。Esc取消。' -CanGoBack
                if ($option -eq 'back') { $Page = 'mode'; continue }
                if ($option -eq 'cancel') { return $false }
                if ($option -eq 'private') {
                    $script:Selection = 'private'
                    $script:DeploymentPreviousPage = 'scope'
                    return $true
                }
                $Page = $option
            }
            lan {
                $lan = Confirm-LanAccess $Fzf
                if ($lan -eq 'back') { $Page = 'scope'; continue }
                if ($lan -eq 'cancel') { return $false }
                $script:Selection = 'lan'
                $script:DeploymentPreviousPage = 'lan'
                return $true
            }
            tunnel {
                if ($script:ToolArch -ne 'amd64') {
                    Write-DeployLog '当前锁清单没有Windows ARM64原生cloudflared；仅可复用已提供的健康原生客户端，缺少可用工具时保留本机 HTTPS，不使用 x64 替代。' 'WARN'
                }
                $accessHeader = "浏览器访问需要允许的邮箱接收验证码。公开演示不验证邮箱，仅使用合成数据。`nEsc取消。"
                $access = Invoke-DeploymentMenu $Fzf @('mail|浏览器访问（指定邮箱收验证码）', 'public|公开演示／App联调（隧道不验证邮箱）') @('mail', 'public') $accessHeader -CanGoBack
                if ($access -eq 'back') { $Page = 'scope'; continue }
                if ($access -eq 'cancel') { return $false }
                $Page = $access
            }
            public {
                Write-Host '已选择公开演示／App联调：隧道不验证邮箱，任何取得链接的人都能到达服务入口。只允许合成资料。'
                $approval = Read-JobsConfigChoice '确认公开联调请输入全大写 PUBLIC；其它输入取消：' -AllowBack
                if ($approval.Back) { $Page = 'tunnel'; continue }
                if ($approval.Answer -cne 'PUBLIC') { return $false }
                $script:PublicDemo = $true
                $script:AllowedMail = $null
                $script:Selection = 'local'
                $script:DeploymentPreviousPage = 'public'
                return $true
            }
            mail {
                Write-Host '已选择浏览器访问：邮箱只用于公网入口身份验证，与维修业务无关。'
                Write-Host '访问者打开HTTPS链接后，输入允许的邮箱，再收取并填写一次性验证码才能进入。'
                Write-Host '原生App/API无法完成网页验证码；联调请选择公开演示。'
                $mail = $env:WB_TUNNEL_ALLOWED_MAIL
                if ([string]::IsNullOrWhiteSpace($mail)) {
                    $approval = Read-JobsConfigChoice '输入允许访问者的邮箱（本人或受邀者，多个用英文逗号分隔）；空行取消：' -AllowBack
                    if ($approval.Back) { $Page = 'tunnel'; continue }
                    $mail = $approval.Answer
                }
                $emails = @()
                if ($null -ne $mail) { $emails = @($mail.Split(',') | ForEach-Object { $_.Trim() }) }
                if ($emails.Count -eq 0 -or @($emails | Where-Object { $_ -notmatch '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' }).Count -gt 0) {
                    Write-DeployLog '邮箱为空或格式无效，取消本次部署。' 'WARN'
                    return $false
                }
                $script:AllowedMail = (@($emails | Select-Object -Unique) -join ',')
                $script:PublicDemo = $false
                $script:Selection = 'local'
                $script:DeploymentPreviousPage = if ($env:WB_TUNNEL_ALLOWED_MAIL) { 'tunnel' } else { 'mail' }
                return $true
            }
        }
    }
}

# 查询活动 Wi-Fi 接口的单播 IPv4，避免误选有线、VPN 或虚拟网卡。
function Get-ActiveWifiAddresses {
    foreach ($adapter in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($adapter.NetworkInterfaceType -ne [Net.NetworkInformation.NetworkInterfaceType]::Wireless80211 -or
            $adapter.OperationalStatus -ne [Net.NetworkInformation.OperationalStatus]::Up) { continue }
        foreach ($entry in $adapter.GetIPProperties().UnicastAddresses) {
            if ($entry.Address.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork) {
                [pscustomobject]@{ name = $adapter.Name; address = $entry.Address }
            }
        }
    }
}

# 局域网只绑定系统已分配的地址，网络配置保持原样。
function Confirm-LanAccess {
    param([string]$Fzf)
    $choices = @()
    foreach ($interface in @(Get-ActiveWifiAddresses)) {
        $address = $interface.address
        $bytes = $address.GetAddressBytes()
        if ($bytes[0] -eq 10 -or ($bytes[0] -eq 172 -and $bytes[1] -ge 16 -and $bytes[1] -le 31) -or ($bytes[0] -eq 192 -and $bytes[1] -eq 168)) {
            $choices += $address.ToString() + '|' + ($interface.name -replace '[|\r\n]', ' ') + '｜' + $address.ToString()
        }
    }
    if (-not $choices.Count) { throw '没有活动的私有 IPv4；请先连接与手机相同的 Wi-Fi。' }
    $addresses = @($choices | ForEach-Object { $_.Split('|')[0] })
    while ($true) {
        $ip = if ($choices.Count -eq 1) { $addresses[0] } else {
            Invoke-DeploymentMenu $Fzf $choices $addresses '选择与手机接入同一可信 Wi-Fi 的地址；Esc取消。' -CanGoBack
        }
        if ($ip -in @('cancel', 'back')) { return $ip }
        $original = $env:WB_ADDR
        if (-not $original) { $original = '127.0.0.1:8098' }
        if ($original -notmatch '^(127\.0\.0\.1|localhost|\[::1\]):([0-9]{1,5})$') { throw 'WB_ADDR只允许回环主机及有效端口。' }
        $port = [int]$Matches[2]
        if ($port -lt 1 -or $port -gt 65535) { throw '端口必须在1..65535。' }
        $script:LanAddress = $ip + ':' + $port
        $script:LanUrl = 'https://' + $script:LanAddress
        Write-DeployLog ("同一 Wi-Fi 真机联调｜" + $script:LanUrl + '｜仅使用合成测试资料，无穿透。') 'INFO' -Emphasize
        Initialize-StoragePaths -Lan
        Write-DeployLog ('局域网资料：' + $script:RuntimeRoot + '；独立 PostgreSQL 19 数据库及资料，使用本运行目录的 postgres.dsn。')
        $approval = Read-JobsConfigChoice '已了解局域网访问范围，按回车继续；其它输入取消：' -AllowBack
        if ($approval.Back) {
            if ($choices.Count -gt 1) { continue }
            return 'back'
        }
        if ($approval.Answer -ceq '') { return 'accepted' }
        return 'cancel'
    }
}
# 配置本次子进程环境，不修改调用者环境或现有数据。
function Set-WorkbenchEnvironment {
    $defaults = @{
        WB_ADDR = '127.0.0.1:8098'
        WB_DATA_DIR = (Join-Path $script:RuntimeRoot 'data')
        WB_PROJECT_ROOT = $script:ProjectRoot
        WB_RUNTIME_DIR = $script:RuntimeRoot
        WB_WEB_DIR = '项目代码\大前端代码\PC／Web端代码\Web\维修工作台'
        WB_ADMIN_DIR = '项目代码\大前端代码\后台管理端\Web'
        WB_ADMIN_FLUTTER_DIR = '项目代码\大前端代码\后台管理端\Flutter\Dist\Web'
        WB_CLIENT_FLUTTER_DIR = '项目代码\大前端代码\移动端代码\Flutter\Dist\Web'
        WB_ADMIN_CONTRACT_DIR = '项目代码\大前端代码\后台管理端\共享契约'
    }
    $lan = $script:IsolatedLocalStorage
    foreach ($key in $defaults.Keys) {
        $value = $defaults[$key]
        if (-not $lan -or $key -notin @('WB_RUNTIME_DIR', 'WB_PROJECT_ROOT', 'WB_DATA_DIR')) {
            $configured = [Environment]::GetEnvironmentVariable($key)
            if (-not [string]::IsNullOrWhiteSpace($configured)) { $value = $configured }
        }
        if ($key -ne 'WB_ADDR') { $value = Resolve-ProjectPath $value }
        $script:AppEnvironment[$key] = $value
    }
    $keyFile = if ($lan) { '' } else { $env:WB_KEY_FILE }
    if ([string]::IsNullOrWhiteSpace($keyFile)) {
        $keyFile = Join-Path ([IO.Path]::GetDirectoryName($script:AppEnvironment.WB_DATA_DIR)) 'keys\storage.key'
    }
    $script:AppEnvironment['WB_KEY_FILE'] = Resolve-ProjectPath $keyFile
    foreach ($key in @('WB_BACKUP_DIR', 'WB_BACKUP_INTERVAL_MINUTES', 'WB_TIDB_DSN', 'WB_REQUIRE_DB_TLS')) {
        if ($lan) {
            $script:AppEnvironment[$key] = $null
        } else {
            $value = [Environment]::GetEnvironmentVariable($key)
            if ($value -and $key -eq 'WB_BACKUP_DIR') { $value = Resolve-ProjectPath $value }
            $script:AppEnvironment[$key] = $value
        }
    }
    if ($lan) {
        Assert-NoReparsePoint $script:AppEnvironment.WB_DATA_DIR
        Assert-NoReparsePoint $script:AppEnvironment.WB_KEY_FILE
    }
    $postgresFile = if ($lan) { '' } else { $env:WB_POSTGRES_DSN_FILE }
    if (-not $postgresFile) { $postgresFile = Join-Path $script:RuntimeRoot 'postgres.dsn' }
    if (-not [IO.Path]::IsPathRooted($postgresFile)) { throw 'WB_POSTGRES_DSN_FILE 必须是绝对文件路径。' }
    $script:AppEnvironment['WB_POSTGRES_DSN_FILE'] = [IO.Path]::GetFullPath($postgresFile)
    $script:AppEnvironment['WB_STORAGE_MODE'] = 'postgres'
    $address = $script:AppEnvironment.WB_ADDR
    if ($address -notmatch '^(127\.0\.0\.1|localhost|\[::1\]):([0-9]{1,5})$') { throw 'WB_ADDR只允许回环主机及有效端口。' }
    $port = [int]$Matches[2]
    if ($port -lt 1 -or $port -gt 65535) { throw '端口必须在1..65535。' }
    $script:AppEnvironment['GOOS'] = 'windows'
    $script:AppEnvironment['GOARCH'] = $script:ToolArch
    $script:AppEnvironment['GOTOOLCHAIN'] = 'local'
    $script:AppEnvironment['GOTELEMETRY'] = 'off'
    $script:AppEnvironment['GOMODCACHE'] = Join-Path $script:ProjectCacheRoot 'GoCache\Modules'
    $script:AppEnvironment['GOCACHE'] = Join-Path $script:ProjectCacheRoot 'GoCache\Build'
    $script:AppEnvironment['GOPATH'] = Join-Path $script:ProjectCacheRoot 'GoCache\Path'
    $script:AppEnvironment['GOROOT'] = $null
    foreach ($key in @('WB_LOCAL_TLS_CERT', 'WB_LOCAL_TLS_KEY', 'WB_LAN_ADDR', 'WB_LAN_TLS_CERT', 'WB_LAN_TLS_KEY')) { $script:AppEnvironment[$key] = $null }
    if (-not (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue)) {
        throw '缺少Windows NetTCPIP/Get-NetTCPConnection，无法核实监听进程归属；停止部署。'
    }
}
# 端口已有监听时停止，不复用旧服务，也不按进程名关闭它。
function Assert-ListeningPortFree {
    $address = $script:AppEnvironment.WB_ADDR
    $port = [int]($address -replace '^.*:', '')
    $listeners = @([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners() | Where-Object { $_.Port -eq $port })
    if ($listeners.Count -gt 0) { throw "端口$port已有监听，请确认已有程序并选择其它回环端口；本入口没有停止它。" }
}
# 外层健康检查或隧道等待已取得状态行时，内层探针保持静默。
function Start-WaitProgress {
    param([string]$Stage)
    if ($script:ActiveProgress -or -not (Test-JobsDeployUrlColor) -or -not ('JobsRepairProgress' -as [type])) { return }
    $script:ActiveProgress = [JobsRepairProgress]::new($Stage)
    return $script:ActiveProgress
}
function Stop-WaitProgress {
    param([object]$Owner)
    if ($PSBoundParameters.ContainsKey('Owner') -and -not [object]::ReferenceEquals($Owner, $script:ActiveProgress)) { return }
    if ($script:ActiveProgress) {
        $script:ActiveProgress.Dispose()
        $script:ActiveProgress = $null
    }
}
function Complete-DeployTiming {
    if ($script:DeploymentClock) {
        Write-DeployLog ('本轮部署用时 ' + [int][Math]::Floor($script:DeploymentClock.Elapsed.TotalSeconds) + ' 秒。') 'INFO' -Emphasize
        $script:DeploymentClock = $null
    }
}
# 等待本次构建结束，失败不使用旧产物，及时保留退出状态。
function Wait-OwnedBuild {
    param([Diagnostics.Process]$Process, [string]$Stage = '编译维修工作台')
    $deadline = [DateTime]::UtcNow.AddMinutes(10)
    $clock = [Diagnostics.Stopwatch]::StartNew()
    Write-DeployLog ('开始｜' + $Stage + '；Ctrl+C 取消本轮。')
    $progress = Start-WaitProgress $Stage
    try {
        while (-not $Process.HasExited) {
            Assert-DeploymentContinue
            if ([DateTime]::UtcNow -gt $deadline) { throw '构建超过10分钟，停止本次进程树；不会启动旧产物。' }
            Start-Sleep -Milliseconds 150
        }
    } finally { Stop-WaitProgress $progress }
    $null = $Process.WaitForExit(2000)
    $script:Session.CheckLogHealth()
    if ($Process.ExitCode -ne 0) { throw "Go构建失败，退出码$($Process.ExitCode)；查看本次脱敏build.log，不启动旧产物。" }
    Write-DeployLog ('完成｜' + $Stage + '｜用时 ' + [int][Math]::Floor($clock.Elapsed.TotalSeconds) + ' 秒。') 'SUCCESS'
}
# 构建当前源码至本次运行目录，成功后才启动。
function Build-Workbench {
    param([string]$Go)
    $binary = Join-Path $script:RunDirectory 'workbench.exe'
    $buildEnvironment = Get-ModuleBuildEnvironment $Go
    Write-DeployLog '正在按源码依赖锁构建；模块源仅对子进程有效，不修改全局Go配置。'
    $source = Join-Path $script:ProjectRoot '项目代码\服务端代码\后端代码'
    $modfile = New-ModuleManifestCopy $source 'backend-build'
    $arguments = @('-C', $source, 'build', '-mod=readonly', '-buildvcs=false', ('-modfile=' + $modfile), '-o', $binary, './cmd/workbench')
    $process = Start-OwnedProcess $Go $arguments $buildEnvironment 'build.log'
    Wait-OwnedBuild $process
    if (-not (Test-Path -LiteralPath $binary -PathType Leaf)) { throw '构建退出成功但没有本次程序，停止。' }
    return $binary
}
function Get-LocalUrl {
    $scheme = if ($script:Selection -in @('private', 'lan', 'local')) { 'https' } else { 'http' }
    return $scheme + '://' + $script:AppEnvironment.WB_ADDR
}
function Test-LocalHttpsHealth {
    param([string]$Url, [int]$TimeoutSeconds)
    $ca = Join-Path $script:LocalCaDirectory 'root-ca.pem'
    $curl = (Get-Command curl.exe -CommandType Application -ErrorAction Stop).Source
    $arguments = @('--disable', '--noproxy', '*', '--fail', '--silent', '--show-error', '--connect-timeout', '1', '--max-time', [string]$TimeoutSeconds, '--cacert', $ca, '--output', 'NUL', '--write-out', '%{http_code}', $Url)
    $result = Invoke-DependencyCapture $curl $arguments @{} ($TimeoutSeconds + 4)
    return $result.code -eq 0 -and $result.text.Trim() -ceq '200'
}
function Test-WorkbenchUrl {
    param([string]$Url, [int]$TimeoutSeconds)
    if ($script:LocalCaDirectory) { return (Test-LocalHttpsHealth $Url $TimeoutSeconds) }
    $response = Invoke-WebRequest -UseBasicParsing -Uri $Url -TimeoutSec $TimeoutSeconds -MaximumRedirection 0 -ErrorAction Stop
    return $response.StatusCode -eq 200
}
function Confirm-PublicPages {
    param([string]$Base)
    foreach ($route in @('/', '/admin/', '/website/')) {
        if (-not (Test-WorkbenchUrl ($Base + $route) 5)) {
            throw "网页访问检查失败｜$Base$route"
        }
    }
}
# 健康成功仍须核实监听归本次进程所有，拒绝旧服务误应答。
function Wait-WorkbenchHealth {
    param([Diagnostics.Process]$Process)
    $port = [int]($script:AppEnvironment.WB_ADDR -replace '^.*:', '')
    $url = (Get-LocalUrl) + '/api/v38/healthz'
    $deadline = [DateTime]::UtcNow.AddSeconds(30)
    $ready = $false
    Write-DeployLog '开始｜启动后端与健康检查；Ctrl+C 取消本轮。'
    $progress = Start-WaitProgress '等待后端健康'
    try {
        while ([DateTime]::UtcNow -lt $deadline) {
            Assert-DeploymentContinue
            if ($Process.HasExited) {
                $null = $Process.WaitForExit(2000)
                throw "本次后端在健康前退出，退出码$($Process.ExitCode)；没有启动穿透。"
            }
            try {
                $healthy = Test-WorkbenchUrl $url 2
                $owners = @(Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess)
                if ($healthy -and $owners -contains $Process.Id -and -not $Process.HasExited) {
                    $ready = $true
                    break
                }
            } catch { }
            Start-Sleep -Milliseconds 250
        }
    } finally { Stop-WaitProgress $progress }
    if (-not $ready -or $Process.HasExited) {
        throw '30秒内未确认本次后端健康，拒绝启动公网隧道。'
    }
    Confirm-PublicPages (Get-LocalUrl)
    Write-DeployLog '本次后端与工作台、管理端和项目官网检查通过，监听PID已核对。' 'SUCCESS'
}
function Initialize-LocalTls {
    param([string]$Binary)
    if ($script:Selection -eq 'server') { return }
    if (-not (Get-Command curl.exe -CommandType Application -ErrorAction SilentlyContinue)) { throw '严格核对本地 HTTPS 需要系统 curl.exe。' }
    $directory = Join-Path $script:RunDirectory 'lan-tls'
    $script:LocalCaDirectory = Join-Path $script:RuntimeRoot 'local-https-ca'
    Assert-NoReparsePoint $script:LocalCaDirectory
    $separator = [IO.Path]::DirectorySeparatorChar
    foreach ($protected in @($script:AppEnvironment.WB_DATA_DIR, $script:AppEnvironment.WB_KEY_FILE)) {
        $target = $protected.TrimEnd('\', '/')
        Assert-NoReparsePoint $target
        if ($target -ieq $script:LocalCaDirectory -or $target.StartsWith($script:LocalCaDirectory + $separator, [StringComparison]::OrdinalIgnoreCase) -or
            $script:LocalCaDirectory.StartsWith($target + $separator, [StringComparison]::OrdinalIgnoreCase)) {
            throw '本地 HTTPS 证书目录与业务资料路径重叠。'
        }
    }
    Register-DeploymentArtifact $script:LocalCaDirectory
    $caSource = $script:LocalCaDirectory
    if (-not (Test-Path -LiteralPath $caSource)) {
        # 首次签发先继承本轮私有 ACL，再将显式保护的根证书目录移入持久位置。
        $caSource = Join-Path $script:RunDirectory 'local-ca.pending'
    }
    $arguments = @('-prepare-lan-tls', $directory, '-local-ca-dir', $caSource)
    if ($script:LanAddress) { $arguments += @('-lan-ip', $script:LanAddress.Split(':')[0]) }
    $result = Invoke-DependencyCapture $Binary $arguments @{} 15
    if ($result.code -ne 0) { throw ('生成本轮本地 HTTPS 证书失败。' + $result.text) }
    if ($caSource -cne $script:LocalCaDirectory) {
        Protect-PrivateDirectory $caSource
        [IO.Directory]::Move($caSource, $script:LocalCaDirectory)
    }
    $script:AppEnvironment.WB_LOCAL_TLS_CERT = Join-Path $directory 'server.pem'
    $script:AppEnvironment.WB_LOCAL_TLS_KEY = Join-Path $directory 'server.key'
    if ($script:LanAddress) {
        $script:AppEnvironment.WB_LAN_ADDR = $script:LanAddress
        $script:AppEnvironment.WB_LAN_TLS_CERT = $script:AppEnvironment.WB_LOCAL_TLS_CERT
        $script:AppEnvironment.WB_LAN_TLS_KEY = $script:AppEnvironment.WB_LOCAL_TLS_KEY
    }
}
function Clear-LocalPrivateKey {
    if (-not $script:RunDirectory) { return }
    $key = Join-Path $script:RunDirectory 'lan-tls\server.key'
    if (Test-Path -LiteralPath $key -PathType Leaf) { Remove-Item -LiteralPath $key -Force -ErrorAction Stop }
}
function Confirm-LanHealth {
    if (-not $script:LanUrl) { return }
    if (-not (Test-LocalHttpsHealth ($script:LanUrl + '/api/v38/healthz') 5) -or $script:Backend.HasExited) {
        throw '局域网 HTTPS 健康未通过，未发布手机地址。'
    }
    $parts = $script:LanAddress.Split(':')
    $owners = @(Get-NetTCPConnection -State Listen -LocalAddress $parts[0] -LocalPort ([int]$parts[1]) -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess)
    if ($owners -notcontains $script:Backend.Id) { throw '局域网 HTTPS 监听归属不匹配，未发布手机地址。' }
    Confirm-PublicPages $script:LanUrl
    Write-DeployLog '局域网 HTTPS 健康通过；仅当前同网地址，无隧道。' 'SUCCESS'
}
# 使用部署已准备的Go构建独立锁定模块，二维码辅助失败不阻止业务启动。
function Build-AccessQr {
    param([string]$Go)
    try {
        $binary = Join-Path $script:RunDirectory 'qr-access.exe'
        $source = Join-Path $script:RunDirectory 'qr-src'
        $environment = Get-ModuleBuildEnvironment $Go
        $modfile = New-ModuleManifestCopy $source 'qr-build'
        Write-DeployLog '二维码依赖来源｜github.com/skip2/go-qrcode；固定版本与校验见脚本内嵌的 go.mod、go.sum。'
        $process = Start-OwnedProcess $Go @('-C', $source, 'build', '-mod=readonly', '-buildvcs=false', ('-modfile=' + $modfile), '-o', $binary, '.') $environment 'qr-build.log'
        Wait-OwnedBuild $process '构建离线二维码工具'
        if (-not (Test-Path -LiteralPath $binary -PathType Leaf)) { throw '未生成二维码工具。' }
        $script:QrBinary = $binary
    } catch {
        $script:QrBinary = $null
        Write-DeployLog '二维码工具构建失败；保留完整URL，后端和隧道继续按原流程运行，详见qr-build.log。' 'WARN'
    }
}
# 使旧二维码页失效，退出或地址变化后不能继续当作有效入口。
function Expire-AccessQr {
    if ($script:QrPage -and $script:QrBinary) {
        try {
            $null = & $script:QrBinary --expire --output-dir ([IO.Path]::GetDirectoryName($script:QrPage)) 2>&1
            if ($LASTEXITCODE -ne 0) { throw '失效标记失败。' }
        } catch { Write-DeployLog '旧二维码页失效标记失败，请停止使用之前的码。' 'WARN' }
    }
    $script:QrPage = $null
}
# 原文URL与二维码使用相同入口，终端不足宽时打开本地HTML或SVG扫码。
function Show-AccessQr {
    param([string]$PublicAddress)
    Expire-AccessQr
    $base = $PublicAddress.TrimEnd('/')
    if ($base) {
        Write-DeployLog ('公网地址｜用户／工程师工作台｜' + $base + '/')
        Write-DeployLog ('公网地址｜管理端｜' + $base + '/admin/')
        Write-DeployLog ('公网地址｜项目官网｜' + $base + '/website/')
    }
    if ($script:LanUrl) {
        Write-DeployLog ('手机调试设置 → 服务地址｜' + $script:LanUrl) 'INFO' -Emphasize
        Write-DeployLog ('同一 Wi-Fi｜用户／工程师工作台｜' + $script:LanUrl + '/')
        Write-DeployLog ('同一 Wi-Fi｜管理端｜' + $script:LanUrl + '/admin/')
        Write-DeployLog ('同一 Wi-Fi｜项目官网｜' + $script:LanUrl + '/website/')
        Write-DeployLog 'iPhone：设置 → 通用 → 关于本机 → 证书信任设置；Debug App 登录页齿轮 → 服务地址 → 保存连接设置。'
    }
    $local = Get-LocalUrl
    Write-DeployLog ('仅本机地址｜用户／工程师工作台｜' + $local + '/')
    Write-DeployLog ('仅本机地址｜管理端｜' + $local + '/admin/；手机不可通过回环地址访问。')
    if ($local.StartsWith('https://', [StringComparison]::Ordinal)) {
        Write-DeployLog ('仅本机地址｜项目官网｜' + $local + '/website/')
    } else {
        Write-DeployLog '服务器官网使用部署方配置的正式 HTTPS 代理地址。'
    }
    if ($script:LocalCaDirectory -and -not $base) {
        $publicCa = Join-Path $script:RunDirectory 'lan-tls\root-ca.cer'
        Write-DeployLog ('直接打开本机或局域网 HTTPS 时，请信任本部署专用根证书｜' + $publicCa)
        Write-DeployLog ('根证书 SHA-256｜' + (Get-FileHash -LiteralPath $publicCa -Algorithm SHA256).Hash)
    }
    if (-not $script:QrBinary -or (-not $base -and -not $script:LanUrl)) { return }
    try {
        $script:QrGeneration += 1
        $output = Join-Path $script:RunDirectory ('access-qr-' + $script:QrGeneration)
        $arguments = @('--output-dir', $output, '--title', '维修平台访问入口')
        if ($base) { $arguments += @('--entry', ('公网｜用户／工程师工作台|' + $base + '/'), '--entry', ('公网｜管理端|' + $base + '/admin/'), '--entry', ('公网｜项目官网|' + $base + '/website/')) }
        if ($script:LanUrl) { $arguments += @('--entry', ('同一 Wi-Fi｜用户／工程师工作台|' + $script:LanUrl + '/'), '--entry', ('同一 Wi-Fi｜管理端|' + $script:LanUrl + '/admin/'), '--entry', ('同一 Wi-Fi｜项目官网|' + $script:LanUrl + '/website/')) }
        $width = 0
        if (-not [Console]::IsOutputRedirected -and -not (Test-Path Env:NO_COLOR) -and $env:TERM -ne 'dumb' -and $Host.UI.PSObject.Properties['SupportsVirtualTerminal'] -and $Host.UI.SupportsVirtualTerminal) {
            try { $width = [Console]::WindowWidth } catch { $width = 0 }
            $arguments += '--ansi'
        }
        $arguments += @('--terminal-width', [string]$width)
        $lines = @(& $script:QrBinary @arguments 2>&1)
        if ($LASTEXITCODE -ne 0) { throw '二维码工具返回失败。' }
        foreach ($line in $lines) {
            if (Test-JobsDeployUrlColor) { [Console]::WriteLine((Format-JobsUrlText ([string]$line) -Color)) }
            else { Write-Host (Format-JobsUrlText ([string]$line)) }
            $plain = Format-JobsUrlText ([string]$line)
            [IO.File]::AppendAllText($script:LogFile, $plain + [Environment]::NewLine, (New-Object Text.UTF8Encoding($false)))
        }
        $page = Join-Path $output 'index.html'
        if (-not (Test-Path -LiteralPath $page -PathType Leaf)) { throw '二维码页面不存在。' }
        $script:QrPage = $page
        Write-DeployLog ('扫码页面｜' + $page + '；终端显示不完整时，用菜单打开此页；页面内SVG可离线查看。')
    } catch {
        $script:QrPage = $null
        Write-DeployLog '二维码生成失败；保留完整URL，服务继续运行，请勿使用之前的码。' 'WARN'
    }
}

# 只展示已脱敏日志中本次生成的实际HTTPS地址。
# 公信 HTTPS 必须由系统证书链通过；邮箱门禁留给实际浏览器验证。
function Test-QuickTunnelEntry {
    param([string]$Address)
    $curl = Join-Path $env:SystemRoot 'System32/curl.exe'
    $environment = @{ CURL_CA_BUNDLE = $null; SSL_CERT_FILE = $null; SSL_CERT_DIR = $null }
    $options = @('--disable', '--proto', '=https', '--noproxy', '*', '--silent', '--show-error', '--connect-timeout', '2', '--max-time', '5')
    if (-not $script:PublicDemo) {
        $reply = Invoke-DependencyCapture $curl ($options + @('--output', 'NUL', '--write-out', '%{http_code}', ($Address + '/website/'))) $environment 9
        return $reply.code -eq 0 -and $reply.text.Trim() -in @('200','301','302','303','307','308')
    }
    foreach ($route in @('/', '/admin/', '/website/')) {
        $reply = Invoke-DependencyCapture $curl ($options + @('--fail', '--output', 'NUL', '--write-out', '%{http_code}', ($Address + $route))) $environment 9
        if ($reply.code -ne 0 -or $reply.text.Trim() -cne '200') { return $false }
    }
    $health = Invoke-DependencyCapture $curl ($options + @('--fail', ($Address + '/api/v38/healthz'))) $environment 9
    return $health.code -eq 0 -and $health.text -cmatch '"status"\s*:\s*"ok"' -and $health.text -cmatch '"mode"\s*:\s*"synthetic_demo"'
}
function Show-QuickTunnelAddress {
    $path = Join-Path $script:RunDirectory 'tunnel.log'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    $tail = (Get-Content -LiteralPath $path -Encoding UTF8 -Tail 80) -join [Environment]::NewLine
    $matches = [regex]::Matches($tail, 'https://[a-zA-Z0-9-]+\.trycloudflare\.com')
    if ($matches.Count -gt 0) { return $matches[$matches.Count - 1].Value }
    return $null
}
# 以当前控制台运行地址选择器，主循环继续监控本次服务。
function Start-BrowserMenu {
    param([string]$PublicAddress)
    $script:BrowserItems = @()
    if ($PublicAddress) {
        $script:BrowserItems += 'public|公网｜用户／工程师工作台｜' + $PublicAddress + '/'
        $script:BrowserItems += 'public-admin|公网｜管理端｜' + $PublicAddress + '/admin/'
        $script:BrowserItems += 'public-website|公网｜项目官网｜' + $PublicAddress + '/website/'
    }
    if ($script:LanUrl) {
        $script:BrowserItems += 'lan|同一 Wi-Fi｜用户／工程师工作台｜' + $script:LanUrl + '/'
        $script:BrowserItems += 'lan-admin|同一 Wi-Fi｜管理端｜' + $script:LanUrl + '/admin/'
        $script:BrowserItems += 'lan-website|同一 Wi-Fi｜项目官网｜' + $script:LanUrl + '/website/'
    }
    $local = Get-LocalUrl
    $script:BrowserItems += 'local|本机｜用户／工程师工作台｜' + $local + '/'
    $script:BrowserItems += 'local-admin|本机管理端｜' + $local + '/admin/'
    if ($local.StartsWith('https://', [StringComparison]::Ordinal)) {
        $script:BrowserItems += 'local-website|本机项目官网｜' + $local + '/website/'
    }
    if ($script:QrPage) { $script:BrowserItems += 'qr|打开扫码页面（各端二维码与原始URL）' }
    $script:BrowserItems += 'pause|收起菜单（服务继续运行，回车再选）'
    $inputPath = Join-Path $script:RunDirectory 'browser-links.txt'
    $outputPath = Join-Path $script:RunDirectory 'browser-selection.txt'
    [IO.File]::WriteAllLines($inputPath, [string[]]$script:BrowserItems, (New-Object Text.UTF8Encoding($false)))
    [IO.File]::WriteAllText($outputPath, '', (New-Object Text.UTF8Encoding($false)))
    $header = "回车：用默认浏览器打开；打开后可继续选择。`n本机地址只供这台电脑访问。"
    if ($PublicAddress) {
        $header += $(if ($script:PublicDemo) { '公网地址已公开，仅用合成数据。' } else { '公网地址需先完成邮箱验证码。' })
    }
    $header += "`nEsc收起菜单，服务继续；回车重新打开。Ctrl+C停止服务。"
    $options = @('--layout=reverse', '--border', '--no-multi', '--delimiter=|', '--with-nth=2', '--prompt=打开网页> ', '--expect=esc,ctrl-c', ('--header=' + $header))
    $variables = New-Object 'Collections.Generic.Dictionary[string,string]'
    foreach ($name in @('FZF_DEFAULT_OPTS', 'FZF_DEFAULT_OPTS_FILE', 'FZF_DEFAULT_COMMAND')) { $variables.Add($name, $null) }
    $script:BrowserMenu = $script:Session.StartMenu($script:FzfExecutable, $options, $script:ProjectRoot, $variables, $inputPath, $outputPath)
}
# 取消只收起菜单；打开请求失败仍保留服务及后续选择。
function Complete-BrowserMenu {
    param([string]$PublicAddress)
    $process = $script:BrowserMenu
    $null = $process.WaitForExit(2000)
    if (-not $script:Session.FlushOutput($process, 2000)) { throw '网页菜单输出未在时限内完成，停止本次会话。' }
    $code = $process.ExitCode
    $script:Session.ReleaseMenu($process)
    $script:BrowserMenu = $null
    $text = [IO.File]::ReadAllText((Join-Path $script:RunDirectory 'browser-selection.txt'), [Text.Encoding]::UTF8)
    $lines = @($text -split '\r?\n')
    $key = $lines[0]
    if ($key -eq 'ctrl-c') { throw (New-Object OperationCanceledException('已停止本次菜单、后端和隧道，保留数据。')) }
    if ($key -eq 'esc' -or $code -in @(1, 130) -or [string]::IsNullOrEmpty($text)) {
        $script:BrowserMenuPaused = $true
        Write-DeployLog '网页菜单已收起，服务继续运行；在原终端按回车重新选择，Ctrl+C停止。'
        return
    }
    if ($code -ne 0 -or $key -ne '' -or $lines.Count -lt 2 -or $script:BrowserItems -cnotcontains $lines[1]) {
        $script:BrowserMenuPaused = $true
        Write-DeployLog ("网页选择器退出或返回无效结果（退出码$code），没有打开网页；服务继续运行，回车重试。") 'WARN'
        return
    }
    $choice = $lines[1].Split('|')[0]
    if ($choice -eq 'pause') {
        $script:BrowserMenuPaused = $true
        Write-DeployLog '网页菜单已收起，服务继续运行；在原终端按回车重新选择，Ctrl+C停止。'
        return
    }
    $url = switch ($choice) {
        'public' { $PublicAddress + '/' }
        'public-admin' { $PublicAddress + '/admin/' }
        'public-website' { $PublicAddress + '/website/' }
        'lan' { $script:LanUrl + '/' }
        'lan-admin' { $script:LanUrl + '/admin/' }
        'lan-website' { $script:LanUrl + '/website/' }
        'local' { (Get-LocalUrl) + '/' }
        'local-admin' { (Get-LocalUrl) + '/admin/' }
        'local-website' { (Get-LocalUrl) + '/website/' }
        'qr' { $script:QrPage }
    }
    Open-DeploymentPage $url
}
# 服务就绪使用实例 CA；自动打开还须通过部署机的默认信任链。
function Open-DeploymentWebsite {
    param([string]$VerifiedTunnelAddress)
    if (![Environment]::UserInteractive -or $env:SSH_CONNECTION) { return }
    if ($VerifiedTunnelAddress) {
        Open-DeploymentPage ($VerifiedTunnelAddress + '/website/')
        return
    }
    $url = (Get-LocalUrl) + '/website/'
    if (!$url.StartsWith('https://', [StringComparison]::Ordinal)) { return }
    try {
        $curl = Join-Path $env:SystemRoot 'System32/curl.exe'
        $arguments = @('--disable', '--proto', '=https', '--noproxy', '*', '--fail', '--silent', '--show-error',
                       '--connect-timeout', '2', '--max-time', '5', '--output', 'NUL', '--write-out', '%{http_code}', $url)
        $environment = @{ CURL_CA_BUNDLE = $null; SSL_CERT_FILE = $null; SSL_CERT_DIR = $null }
        $result = Invoke-DependencyCapture $curl $arguments $environment 9
        if ($result.code -eq 0 -and $result.text.Trim() -ceq '200') {
            Open-DeploymentPage $url
            return
        }
    } catch [OperationCanceledException] {
        throw
    } catch {
        # 探测失败保留已通过健康检查的服务及后续菜单。
    }
    Write-DeployLog ('浏览器信任尚未验证；首次访问请核对上方调试 CA 指纹，按浏览器说明信任后，从菜单打开：' + $url) 'WARN'
}
function Open-DeploymentPage([string]$Url) {
    try {
        Start-Process -FilePath $Url -ErrorAction Stop
        Write-DeployLog ('已交给默认浏览器打开：' + $Url + '；可继续选择其它地址。')
    } catch {
        Write-DeployLog ('未能打开网页：' + $Url + '；服务继续运行，可复制地址或在菜单中重选。') 'WARN'
    }
}
# 监测服务与异步网页菜单，服务退出由finally回收本次进程树。
# 撤销本轮公网入口与旧二维码，保留通过健康检查的本机服务。
function Disable-FailedTunnel {
    param([string]$Reason)
    Stop-WaitProgress
    if ($script:Tunnel) {
        if (-not $script:Tunnel.HasExited) { $script:Tunnel.Kill() }
        if (-not $script:Tunnel.WaitForExit(2000)) { throw '穿透进程未能安全退出，停止本次会话。' }
        $script:Tunnel = $null
    }
    if ($script:BrowserMenu) {
        if (-not $script:BrowserMenu.HasExited) { $script:BrowserMenu.Kill() }
        $null = $script:BrowserMenu.WaitForExit(2000)
        $script:Session.ReleaseMenu($script:BrowserMenu)
        $script:BrowserMenu = $null
    }
    Show-AccessQr ''
    Write-DeployLog ('公网穿透不可用｜' + $Reason + '；本机服务继续运行。查看 tunnel.log，可先使用本机地址，重新部署可重试穿透。') 'WARN'
    Complete-DeployTiming
}

function Watch-Deployment {
    $shownAddress = $null
    $timeout = 45
    if ($script:Tunnel -and $env:WB_TUNNEL_START_TIMEOUT_SECONDS) {
        $parsed = 0
        if (-not [int]::TryParse($env:WB_TUNNEL_START_TIMEOUT_SECONDS, [ref]$parsed) -or $parsed -lt 5 -or $parsed -gt 300) {
            throw 'WB_TUNNEL_START_TIMEOUT_SECONDS必须是5..300秒的整数。'
        }
        $timeout = $parsed
    }
    $addressDeadline = [DateTime]::UtcNow.AddSeconds($timeout)
    if ($script:Tunnel) { $null = Start-WaitProgress '等待 Tunnel HTTPS 和入口检查' }
    while ($true) {
        Assert-DeploymentContinue
        $script:Session.CheckLogHealth()
        if ($script:Backend.HasExited) {
            $null = $script:Backend.WaitForExit(2000)
            throw "本次后端已退出，退出码$($script:Backend.ExitCode)；停止本次隧道。"
        }
        if ($script:Tunnel) {
            if ($script:Tunnel.HasExited) {
                $null = $script:Tunnel.WaitForExit(2000)
                Disable-FailedTunnel "穿透进程已退出（退出码$($script:Tunnel.ExitCode)）"
                $shownAddress = $null
                continue
            }
            $currentAddress = Show-QuickTunnelAddress
            if ($currentAddress -and $currentAddress -cne $shownAddress -and (Test-QuickTunnelEntry $currentAddress)) {
                if ($script:BrowserMenu) {
                    try { if (-not $script:BrowserMenu.HasExited) { $script:BrowserMenu.Kill() }; $null = $script:BrowserMenu.WaitForExit(2000) } catch { }
                    $script:Session.ReleaseMenu($script:BrowserMenu)
                    $script:BrowserMenu = $null
                }
                $shownAddress = $currentAddress
                $entryStatus = if ($script:PublicDemo) { 'Tunnel 公信 HTTPS、网页和健康 API 通过' } else { 'Tunnel 公信 HTTPS 和邮箱入口通过；完成验证码后验收业务网页' }
                Write-DeployLog ($entryStatus + '｜' + $shownAddress) 'SUCCESS'
                Show-AccessQr $shownAddress
                Complete-DeployTiming
                Open-DeploymentWebsite $shownAddress
                Write-DeployLog '随机地址会变化；先用手机移动网络完成真实登录、写操作、刷新重读及文件权限验证。'
            }
            if (-not $shownAddress -and [DateTime]::UtcNow -gt $addressDeadline) {
                Disable-FailedTunnel "$timeout 秒内未取得通过公信 HTTPS 核验的入口"
                $shownAddress = $null
                continue
            }
        }
        if (-not $script:Tunnel -or $shownAddress) {
            if ($script:BrowserMenu) {
                if ($script:BrowserMenu.HasExited) { Complete-BrowserMenu $shownAddress }
            } elseif ($script:BrowserMenuPaused) {
                if (-not [Console]::IsInputRedirected -and [Console]::KeyAvailable) {
                    $pressed = [Console]::ReadKey($true)
                    if ($pressed.Key -eq [ConsoleKey]::Enter) { $script:BrowserMenuPaused = $false }
                }
            } else {
                Start-BrowserMenu $shownAddress
            }
        }
        Start-Sleep -Milliseconds 250
    }
}
# 确保两模式都只运行本次新程序；local在确认健康后再创建隧道。
function Start-SelectedDeployment {
    param([object[]]$Rows)
    Assert-DeploymentContinue
    $script:DeploymentClock = [Diagnostics.Stopwatch]::StartNew()
    Write-DeployLog '开始｜准备部署工具与业务依赖；Ctrl+C 取消本轮。'
    Save-DeploymentConfiguration
    Assert-ListeningPortFree
    Initialize-OwnedProcessSession
    $bootstrapGo = Ensure-DeploymentTool $Rows 'go'
    Initialize-DependencyResolver $bootstrapGo
    $go = Resolve-LatestDeploymentTool $Rows 'go'
    $script:FzfExecutable = Resolve-LatestDeploymentTool $Rows 'fzf'
    if ($script:Receipt.PSObject.Properties.Name -contains 'runner') {
        $selector = [pscustomobject]@{
            path = $script:FzfExecutable
            sha256 = (Get-FileHash -LiteralPath $script:FzfExecutable -Algorithm SHA256).Hash
        }
        $script:Receipt.runner | Add-Member -MemberType NoteProperty -Name selector -Value $selector -Force
        Save-DeploymentReceipt
    }
    Assert-DeploymentContinue
    Test-BusinessModuleUpdates $go
    $binary = Build-Workbench $go
    if ($script:Selection -in @('lan', 'local')) { Build-AccessQr $go }
    Initialize-LocalTls $binary
    $script:Receipt.binary = $binary
    Save-DeploymentReceipt
    Assert-DeploymentContinue
    Assert-ListeningPortFree
    $postgresDigest = ''
    $postgresArguments = @()
    $backendEnvironment = $script:AppEnvironment
    if ($script:AppEnvironment['WB_STORAGE_MODE'] -ceq 'postgres') {
        $dsn = $script:AppEnvironment.WB_POSTGRES_DSN_FILE
        Assert-NoReparsePoint $dsn
        $postgresDigest = (Get-FileHash -LiteralPath $dsn -Algorithm SHA256).Hash
        $backendEnvironment = $script:AppEnvironment.Clone()
        $backendEnvironment['WB_EXPECTED_POSTGRES_DSN_SHA256'] = $postgresDigest
        $postgresArguments = @('-verify-postgres-dsn')
    }
    $script:Backend = Start-OwnedProcess $binary $postgresArguments $backendEnvironment 'backend.log'
    Register-DeploymentProcess $script:Backend 'backend'
    Wait-WorkbenchHealth $script:Backend
    Confirm-LanHealth
    if ($postgresDigest) {
        $script:Receipt | Add-Member -NotePropertyName postgresDsnSHA256 -NotePropertyValue $postgresDigest -Force
        Save-DeploymentReceipt
    }
    Clear-LocalPrivateKey
    if ($script:Selection -eq 'local') {
        try {
            $curl = Join-Path $env:SystemRoot 'System32/curl.exe'
            $ca = Join-Path $script:LocalCaDirectory 'root-ca.pem'
            $origin = Get-LocalUrl
            $healthArguments = @('--disable', '--proto', '=https', '--noproxy', '*', '--fail', '--silent', '--show-error', '--connect-timeout', '2', '--max-time', '5', '--cacert', $ca, ($origin + '/api/v38/healthz'))
            $health = Invoke-DependencyCapture $curl $healthArguments @{} 9
            if ($health.code -ne 0 -or $health.text -cnotmatch '"mode"\s*:\s*"synthetic_demo"') { throw '回环服务未报告合成演示模式。' }
            Write-DeployLog '开始｜核对与准备 Cloudflare Tunnel 工具'
            $cloudflared = Resolve-LatestDeploymentTool $Rows 'cloudflared'
            Write-DeployLog '完成｜Cloudflare Tunnel 官方版本和实际能力通过' 'SUCCESS'
            $configFile = Join-Path $script:RunDirectory 'quick-empty.yml'
            [IO.File]::WriteAllText($configFile, '{}' + [Environment]::NewLine, (New-Object Text.UTF8Encoding($false)))
            $arguments = @('tunnel', '--config', $configFile, '--no-autoupdate', '--url', (Get-LocalUrl), '--origin-ca-pool', $ca, '--origin-server-name', 'localhost')
            if (-not $script:PublicDemo) { $arguments += @('--allowed-mail', $script:AllowedMail) }
            $script:Tunnel = Start-OwnedProcess $cloudflared $arguments (Get-ToolProbeEnvironment 'cloudflared') 'tunnel.log'
            Register-DeploymentProcess $script:Tunnel 'tunnel'
            Write-DeployLog $(if ($script:PublicDemo) { '已按PUBLIC确认启用合成数据公开联调；禁止真实资料。' } else { '已启用邮箱PIN受限浏览器演示；原生App不适用。' })
        } catch [OperationCanceledException] {
            throw
        } catch {
            Disable-FailedTunnel ('穿透准备或启动失败；保留已有工具：' + $_.Exception.Message)
        }
    } else {
        Show-AccessQr ''
        Complete-DeployTiming
        if ($script:Selection -ne 'lan') { Write-DeployLog '本轮未创建隧道，仅回环运行。' }
    }
    Write-DeployLog '停止按 Ctrl+C；本机后端或部署入口异常退出时回收本轮进程，保留数据和密钥。'
    if (-not $script:Tunnel) { Open-DeploymentWebsite }
    Watch-Deployment
}
# 清理仅属于本次的进程句柄与独占锁，不删除数据或修改其它部署。
function Clear-OwnedDeployment {
    Stop-WaitProgress
    try {
        Expire-AccessQr
        if ($script:Session) { $script:Session.Dispose() }
    } finally {
        try { Clear-LocalPrivateKey } catch { Write-Warning '本轮临时 TLS 私钥未能删除；保留会话目录供核对。' }
        Complete-DeployTiming
        $script:Session = $null
        $script:BrowserMenu = $null
        $script:BrowserItems = @()
        $script:BrowserMenuPaused = $false
        $script:AllowedMail = $null
        try { Complete-DeploymentReceipt }
        finally {
            if ($script:StopSignal) { $script:StopSignal.Dispose(); $script:StopSignal = $null }
            if ($script:DeployLock) {
                try { $script:DeployLock.Dispose() }
                finally { $script:DeployLock = $null }
            }
        }
    }
}
# 模式确认前只用本次私有临时目录准备选择器。
function Select-DeploymentModeWithBootstrap {
    param([object[]]$Rows)
    $temporary = Join-Path ([IO.Path]::GetTempPath()) ('JobsRepairWorkbench-chooser-' + [Guid]::NewGuid().ToString('N'))
    $previousCache = $script:ProjectCacheRoot
    $created = $false
    try {
        Assert-NoReparsePoint $temporary
        $null = New-Item -ItemType Directory -Path $temporary
        $created = $true
        Protect-PrivateDirectory $temporary
        $script:RunDirectory = $temporary
        $script:ProjectCacheRoot = Join-Path $temporary 'Cache'
        Initialize-OwnedProcessSession
        $fzf = Ensure-DeploymentTool $Rows 'fzf'
        $page = 'mode'
        while (Select-DeploymentMode $fzf $page) {
            $approval = Read-JobsConfigChoice '部署前是否执行数据库数据归零？直接回车跳过，输入任意字符后回车执行：' -AllowBack
            if ($approval.Back) { $page = $script:DeploymentPreviousPage; continue }
            if ($null -eq $approval.Answer) { throw [OperationCanceledException]::new('终端输入已结束，取消本轮部署。') }
            $script:DeploymentResetRequested = $approval.Answer -cne ''
            return $true
        }
        return $false
    } finally {
        try { if ($script:Session) { $script:Session.Dispose() } }
        finally {
            $script:Session = $null
            $script:RunDirectory = $null
            $script:ProjectCacheRoot = $previousCache
            if ($created) {
                Assert-NoReparsePoint $temporary
                Remove-Item -LiteralPath $temporary -Recurse -Force
            }
        }
    }
}

function Assert-SelectedPostgresStorage {
    if ($script:AppEnvironment.WB_TIDB_DSN) { throw '当前仍配置 TiDB，请按迁移说明准备独立 PostgreSQL 19 运行目录。' }
    $config = $script:AppEnvironment.WB_POSTGRES_DSN_FILE
    Assert-NoReparsePoint $config
    if (-not (Test-Path -LiteralPath $config -PathType Leaf)) { throw '当前运行目录缺私有 PostgreSQL 19 连接文件 postgres.dsn。' }
    $receiptPath = Join-Path $script:RuntimeRoot 'deploy-state-Windows\receipt.json'
    Assert-NoReparsePoint $receiptPath
    if (Test-Path -LiteralPath $receiptPath -PathType Leaf) {
        $previous = (Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json).config
        $mode = $previous.PSObject.Properties['WB_STORAGE_MODE']
        $file = $previous.PSObject.Properties['WB_POSTGRES_DSN_FILE']
        if (-not $mode -or $mode.Value -cne 'postgres' -or -not $file -or $file.Value -cne $config) {
            throw '原实例存储与本轮 PostgreSQL 配置不同，请先迁移到独立运行目录。'
        }
    }
}

function Invoke-DatabaseResetBeforeDeployment {
    if (-not $script:DeploymentResetRequested) { return }

    $directory = Join-Path $script:RuntimeRoot 'deploy-state-Windows'
    Assert-NoReparsePoint $directory
    if (-not (Test-Path -LiteralPath $directory)) {
        Write-Host '当前实例尚未登记部署，跳过数据库归零。'
        return
    }
    $receiptPath = Join-Path $directory 'receipt.json'
    Assert-NoReparsePoint $receiptPath
    if (-not (Test-Path -LiteralPath $receiptPath -PathType Leaf)) { throw '部署原点不完整，保留旧数据。' }
    $receiptHash = (Get-FileHash -LiteralPath $receiptPath -Algorithm SHA256).Hash
    $receipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($name in @('WB_DATA_DIR', 'WB_KEY_FILE', 'WB_TIDB_DSN', 'WB_REQUIRE_DB_TLS', 'WB_STORAGE_MODE', 'WB_POSTGRES_DSN_FILE')) {
        if ([string]$receipt.config.$name -cne [string]$script:AppEnvironment[$name]) { throw '已登记存储和本次部署配置不同，保留旧数据。' }
    }
    if ((Get-FileHash -LiteralPath $receiptPath -Algorithm SHA256).Hash -cne $receiptHash) { throw '部署原点已变化，保留旧数据。' }
    $worker = Join-Path $script:ProjectRoot '部署\Windows\反部署\【Windows】反部署.ps1\【Windows】反部署.ps1'
    & $worker -ResetDatabase -Lan:$script:IsolatedLocalStorage -ExpectedResetReceiptHash $receiptHash
    if (-not $?) { throw '数据库归零失败，停止部署。' }
}

# 编排只读检查、自述选择和实际部署，所有失败均保留非零退出。
function Invoke-RepairDeployment {
    param([switch]$CheckOnly, [switch]$PlanOnly, [string]$ReviewMode)
    if ($CheckOnly -and $PlanOnly) { throw '-Check与-Plan不能同时使用。' }
    if ($ReviewMode -and -not $PlanOnly) { throw '-Mode仅允许配合-Plan审阅，不能绕过fzf启动服务。' }
    Initialize-StoragePaths -Lan:($ReviewMode -eq 'lan') -RunMode $ReviewMode
    $rows = @(Test-DeploymentLayout)
    if ($CheckOnly -or $PlanOnly) {
        Show-ReadOnlyPlan $rows $ReviewMode
        return
    }
    if ($env:OS -ne 'Windows_NT') { throw '此入口仅在Windows原生PowerShell 5.1或更新版本执行；当前系统可只运行-Check/-Plan。' }
    if (-not (Confirm-Introduction)) { Write-Host '已取消，没有启动后端或隧道。'; return }
    try {
        $script:ToolArch = Get-TargetArchitecture
        if (-not (Select-DeploymentModeWithBootstrap $rows)) { Write-DeployLog '已取消，没有构建或启动业务。'; return }
        Initialize-StoragePaths -Lan:($script:Selection -eq 'lan') -RunMode $script:Selection
        if ($script:IsolatedLocalStorage -and $script:Selection -ne 'lan') {
            Write-DeployLog ('默认运行资料属于另一项目路径。本轮使用独立合成资料：' + $script:RuntimeRoot)
        }
        Set-WorkbenchEnvironment
        Assert-SelectedPostgresStorage
        $handoff = Enter-RepairHandoff
        try {
            Invoke-DatabaseResetBeforeDeployment
            Stop-PreviousDeployment
            Initialize-RunDirectory
            Write-DeployLog '关闭此运行终端，服务将结束' 'WARN' -Emphasize
            Initialize-DeploymentRunner
        } finally {
            Exit-RepairHandoff $handoff
        }
        Start-SelectedDeployment $rows
    } catch {
        if ($_.Exception -is [OperationCanceledException] -and $script:ReplacedByDeployment) { return }
        Write-DeployLog $_.Exception.Message 'ERROR'
        throw
    } finally {
        Clear-OwnedDeployment
    }
}
# 脚本直启统一出口；点载仅供隔离验证，不隐式运行。
if ($MyInvocation.InvocationName -ne '.') {
    try {
        Invoke-RepairDeployment -CheckOnly:$Check -PlanOnly:$Plan -ReviewMode $Mode
    } catch {
        if (-not $script:Receipt -or -not $script:Receipt.finalized) { Write-DeployLog $_.Exception.Message 'ERROR' }
        else { Write-Host '部署未完成；已封存当前原点，请查看本次脱敏日志并使用反部署入口核对。' }
        if ($_.Exception -is [OperationCanceledException]) { exit 130 }
        exit 1
    }
}

# END JOBS_TERMINAL_STYLE_ORIGINAL_BODY
} finally {
    Stop-JobsTerminalStyle $__jobsTerminalStyleState
}
