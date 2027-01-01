// 用途：隔离验证各系统真实部署二维码函数；仅写临时目录，不连接服务、隧道或浏览器。
// 显式传 --run 开始；使用 GO_BIN 指定健康Go；测试只读取已下载依赖（GOPROXY=off）。
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../../..');
console.log('访问二维码隔离验证：临时生成真实HTML/SVG/PNG，加载各平台部署函数；不连接业务、隧道或真实浏览器。');
if (process.argv.length !== 3 || process.argv[2] !== '--run') {
  console.log('执行：GO_BIN=已核验Go路径 node 验证访问二维码.mjs --run；Ctrl+C取消。');
  process.exit(0);
}
const temp = fs.mkdtempSync(path.join(fs.realpathSync(os.tmpdir()), 'repair-qr-check-'));
let count = 0;
const go = process.env.GO_BIN || 'go';
function execute(file, args, environment = {}) {
  const result = spawnSync(file, args, { encoding: 'utf8', timeout: 90000, env: { ...process.env, ...environment } });
  if (result.error || result.status !== 0) throw new Error(`${file}: ${result.error || result.status}\n${result.stdout}\n${result.stderr}`);
  return result.stdout;
}
try {
  const binary = path.join(temp, process.platform === 'win32' ? 'deployqr.exe' : 'deployqr');
  const impl = path.join(root, '部署/MacOS/部署/【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command');
  const qr = path.join(temp, 'qr-src');
  fs.mkdirSync(qr);
  const source = fs.readFileSync(impl, 'utf8');
  for (const [, name, , body] of source.matchAll(/cat > "\$1\/qr-src\/([\w.-]+)" <<'(JOBS_SOURCE_\d+)' [^\n]*\n([\s\S]*?)^\2$/gm)) {
    if (['go.mod', 'go.sum', 'main.go', 'LICENSE-go-qrcode.txt'].includes(name)) fs.writeFileSync(path.join(qr, name), body);
  }
  execute(go, ['-C', qr, 'build', '-mod=readonly', '-o', binary, '.'], { GOPROXY: 'off', GOTOOLCHAIN: 'local' });
  console.log('PASS locked-tool-build (GOPROXY=off)'); count++;
  for (const system of ['MacOS', 'Ubuntu', 'Debian', 'RockyLinux', 'AlibabaCloudLinux']) {
    const mac = system === 'MacOS';
    const filename = mac ? '【MacOS】启动维修工作台.command' : '【Linux】部署维修工作台.sh';
    const sourcePath = path.join(root, '部署', system, '部署', filename, filename);
    const source = fs.readFileSync(sourcePath, 'utf8');
    if (!source.trimEnd().endsWith('main "$@"')) throw new Error('入口结构变化，拒绝执行部署。');
    const functions = path.join(temp, `${system}-functions`);
    fs.writeFileSync(functions, source.replace(/main "\$@"\s*$/, ''));
    const runDir = path.join(temp, system, '中文 空格会话'); fs.mkdirSync(runDir, { recursive: true });
    const fixture = path.join(temp, `${system}-fixture`);
    fs.writeFileSync(fixture, `source "$SOURCE"
RUN_DIR="$CASE_ROOT"
LOG_FILE="$RUN_DIR/deploy.log"
: > "$LOG_FILE"
QR_BINARY="$QR_TOOL"
WB_ADDR=127.0.0.1:18198
DEPLOY_MODE=local
LOCAL_URL=https://$WB_ADDR
PUBLIC_URL=https://fixture-a.trycloudflare.com
OUTPUT_COLOR=0
show_access_qr
first="$QR_PAGE"
[ -f "$first" ] || exit 10
grep -F 'https://fixture-a.trycloudflare.com/admin/' "$first" >/dev/null || exit 11
${mac ? `[ "$(grep -Fxc 'https://fixture-a.trycloudflare.com/admin/' "$LOG_FILE")" = 1 ] &&
[ "$(grep -Fc 'https://fixture-a.trycloudflare.com/admin/' "$LOG_FILE")" = 1 ] || exit 30` : ''}
if grep -F '127.0.0.1' "$first" >/dev/null; then exit 12; fi
PUBLIC_URL=https://fixture-b.trycloudflare.com
show_access_qr
[ "$first" != "$QR_PAGE" ] || exit 13
grep -F '已失效' "$first" >/dev/null || exit 14
grep -F 'https://fixture-b.trycloudflare.com/admin/' "$QR_PAGE" >/dev/null || exit 15
# 真实菜单函数映射扫码页面；替身不打开浏览器。
fixture_fzf() { cat > "$RUN_DIR/menu-input"; printf '\\nqr\\t打开扫码页面（各端二维码与原始URL）\\n'; }
open() { printf '%s' "$1" > "$RUN_DIR/opened"; }
xdg-open() { printf '%s' "$1" > "$RUN_DIR/opened"; }
export DISPLAY=fixture
FZF_EXECUTABLE=fixture_fzf
start_browser_menu
handle_browser_menu_result
for retry in 1 2 3 4 5; do [ -f "$RUN_DIR/opened" ] && break; sleep 0.1; done
[ "$(cat "$RUN_DIR/opened")" = "$QR_PAGE" ] || exit 16
# 辅助失败仍返回成功，后端进程保持；旧二维码页先失效。
sleep 20 &
API_PID=$!
QR_BINARY=/usr/bin/false
show_access_qr
kill -0 "$API_PID" || exit 17
[ -z "$QR_PAGE" ] || exit 18
kill -TERM "$API_PID"; wait "$API_PID" 2>/dev/null || true; API_PID=''
QR_BINARY="$QR_TOOL"
PUBLIC_URL=''
show_access_qr
[ -z "$QR_PAGE" ] && [ ! -d "$RUN_DIR/access-qr-4" ] || exit 19
start_browser_menu
handle_browser_menu_result
grep -F "$(printf 'local\\t本机｜')" "$RUN_DIR/menu-input" >/dev/null &&
grep -F "https://$WB_ADDR/" "$RUN_DIR/menu-input" >/dev/null || exit 20
if grep -F '打开扫码页面' "$RUN_DIR/menu-input" >/dev/null; then exit 21; fi
# 会话已由原部署原点清单纳管，辅助产物无需新增删除边界。
grep -F 'session' "$SOURCE" >/dev/null || exit 22
# 非TTY日志不得残留ANSI。
LC_ALL=C awk 'index($0,sprintf("%c",27)){exit 1}' "$LOG_FILE" || exit 23
# 局域网二维码、菜单和手机调试基址必须共享同一个实际地址。
LAN_URL=https://192.168.1.78:18198
show_access_qr
grep -F "$LAN_URL/admin/" "$QR_PAGE" >/dev/null || exit 24
${mac ? `grep -Fx '同一 Wi-Fi｜用户／工程师工作台及手机调试地址' "$LOG_FILE" >/dev/null && grep -Fx "$LAN_URL/" "$LOG_FILE" >/dev/null` : `grep -F "手机调试设置 → 服务地址｜$LAN_URL" "$LOG_FILE" >/dev/null`} || exit 25
fixture_fzf() { cat > "$RUN_DIR/menu-input"; printf '\\nlan-admin\\t同一 Wi-Fi\\n'; }
start_browser_menu
handle_browser_menu_result
[ "$(cat "$RUN_DIR/opened")" = "$LAN_URL/admin/" ] || exit 26
grep -F "$LAN_URL/" "$RUN_DIR/menu-input" >/dev/null || exit 27
if grep -F '公网地址' "$RUN_DIR/menu-input" >/dev/null; then exit 28; fi
if grep -F '127.0.0.1' "$QR_PAGE" >/dev/null; then exit 29; fi
expire_access_qr
RUN_DIR=''
`);
    execute(mac ? '/bin/zsh' : '/bin/bash', [fixture], { SOURCE: functions, CASE_ROOT: runDir, QR_TOOL: binary });
    console.log(`PASS ${system}: URL/card/menu/update/expiry/failure/plain-log`); count++;
    if (mac && process.platform === 'darwin') {
      // 用系统图像识别解码实际PNG，避免只验证页面文案却遗漏码内地址。
      const decodePNG = (generation) => JSON.parse(execute('/usr/bin/osascript', ['-l', 'JavaScript', '-e', `
ObjC.import('AppKit');
ObjC.import('CoreImage');
function run(argv) {
  var detector = $.CIDetector.detectorOfTypeContextOptions($.CIDetectorTypeQRCode, $.CIContext.contextWithOptions($.NSDictionary.dictionary), $({CIDetectorAccuracy: 'CIDetectorAccuracyHigh'}));
  var result = [];
  for (var name of ['01.png', '02.png']) {
    var image = $.CIImage.imageWithContentsOfURL($.NSURL.fileURLWithPath(argv[0] + '/' + name));
    var features = detector.featuresInImage(image);
    if (Number(features.count) !== 1) throw new Error('PNG必须能解出唯一二维码：' + name);
    result.push(ObjC.unwrap(features.objectAtIndex(0).messageString));
  }
  return JSON.stringify(result);
}`, path.join(runDir, `access-qr-${generation}`)]));
      const decoded = decodePNG(2);
      const expected = ['https://fixture-b.trycloudflare.com/', 'https://fixture-b.trycloudflare.com/admin/'];
      if (JSON.stringify(decoded) !== JSON.stringify(expected)) throw new Error(`MacOS二维码内容错误：${JSON.stringify(decoded)}`);
      console.log('PASS MacOS: actual-PNG-decode/public/frontend/admin'); count++;
      const lan = decodePNG(4);
      const expectedLAN = ['https://192.168.1.78:18198/', 'https://192.168.1.78:18198/admin/'];
      if (JSON.stringify(lan) !== JSON.stringify(expectedLAN)) throw new Error(`MacOS局域网二维码内容错误：${JSON.stringify(lan)}`);
      console.log('PASS MacOS: actual-PNG-decode/LAN/frontend/admin'); count++;
    }
  }
  const ps = path.join(temp, 'windows-fixture.ps1');
  fs.writeFileSync(ps, `Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$tokens=$null; $errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($env:PS_SOURCE,[ref]$tokens,[ref]$errors)
if ($errors) { throw '部署脚本解析失败。' }
# 只提取二维码实际需要的函数，兼容入口外层的终端配色try/finally；不执行初始化或部署。
foreach ($name in @('Get-JobsUrlRanges', 'Format-JobsUrlText', 'Test-JobsDeployUrlColor', 'Stop-WaitProgress', 'Write-DeployLog', 'Get-LocalUrl', 'Expire-AccessQr', 'Show-AccessQr')) {
    $matches = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $true))
    if ($matches.Count -ne 1) { throw ('二维码函数缺失或重复：' + $name) }
    . ([scriptblock]::Create($matches[0].Extent.Text))
}
$script:ActiveProgress=$null; $script:QrBinary=$env:QR_TOOL; $script:QrPage=$null; $script:QrGeneration=0
$script:LanUrl=$null; $script:LocalCaDirectory=$null; $script:Selection='local'
$script:RunDirectory=$env:CASE_ROOT; $script:AppEnvironment=@{WB_ADDR='127.0.0.1:18198'}
$script:LogFile=Join-Path $script:RunDirectory 'deploy.log'
Show-AccessQr 'https://fixture-a.trycloudflare.com'
$first=$script:QrPage
if (-not $first -or -not (Test-Path $first)) { throw '第一轮页面未生成。' }
Show-AccessQr 'https://fixture-b.trycloudflare.com'
if ($first -eq $script:QrPage -or (Get-Content $first -Raw) -notmatch '已失效') { throw '旧页未失效。' }
if ((Get-Content $script:QrPage -Raw) -notmatch 'https://fixture-b.trycloudflare.com/admin/') { throw '管理端URL错误。' }
Expire-AccessQr
if ($script:QrPage) { throw '失效后仍提供菜单入口。' }
$script:QrBinary='/usr/bin/false'
Show-AccessQr 'https://fixture-c.trycloudflare.com'
if ($script:QrPage) { throw '失败时保留旧入口。' }
$script:QrBinary=$env:QR_TOOL
Show-AccessQr ''
if ($script:QrPage) { throw '仅回环不应生成二维码。' }
$script:LanUrl='https://192.168.1.78:18198'
Show-AccessQr ''
$lanPage = Get-Content $script:QrPage -Raw
if ($lanPage -notmatch 'https://192\.168\.1\.78:18198/admin/' -or $lanPage -match '127\.0\.0\.1') { throw '局域网二维码地址错误或包含回环。' }
`);
  const windowsSource = path.join(root, '部署/Windows/部署/【Windows】部署.ps1/【Windows】部署.ps1');
  const windowsDir = path.join(temp, 'Windows'); fs.mkdirSync(windowsDir);
  execute(process.env.PWSH_BIN || 'pwsh', ['-NoProfile', '-File', ps], { PS_SOURCE: windowsSource, QR_TOOL: binary, CASE_ROOT: windowsDir, NO_COLOR: '1' });
  console.log('PASS Windows: actual-render/update/expiry/failure/no-loopback/LAN'); count++;
  console.log(`通过 ${count} 组；未执行目标系统原生部署或手机公网验收。`);
  fs.rmSync(temp, { recursive: true });
} catch (error) {
  console.error(`失败：${error.message}\n夹具保留：${temp}`); process.exitCode = 1;
}
