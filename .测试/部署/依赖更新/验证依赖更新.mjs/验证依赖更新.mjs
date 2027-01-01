#!/usr/bin/env node
// Jobs：仅用临时工程、假工具与显式提供的真实解析器验证Shell五平台依赖更新；不联网、不安装SDK。
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { spawn, spawnSync } from 'node:child_process';
const here=path.dirname(fileURLToPath(import.meta.url)), project=path.resolve(here,'../../../..');
const resolverIndex=process.argv.indexOf('--resolver');
if(!process.argv.includes('--run')||resolverIndex<0||!process.argv[resolverIndex+1]){console.log('用途：隔离检查官方latest采用、取消与源码锁保护。执行：node 验证依赖更新.mjs --run --resolver <已构建解析器>');process.exit(0)}
const realResolver=path.resolve(process.argv[resolverIndex+1]);assert.ok(fs.statSync(realResolver).isFile());
const scratch=fs.mkdtempSync(path.join(os.tmpdir(),'repair-dependency-check-'));
const hash=file=>crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
const quote=value=>"'"+String(value).replaceAll("'","'\\''")+"'";
const sleep=ms=>new Promise(resolve=>setTimeout(resolve,ms));
let total=0;
const write=(file,body,mode=0o600)=>{fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,body,{mode});fs.chmodSync(file,mode)};
const goBody=version=>`#!/bin/sh
printf '%s\\n' "$*" >> "$WB_TEST_GO_CALLS"
case "$1" in
 version) echo 'go version go${version} fixture/fixture';;
 env) case "$2" in GOPROXY) printf '%s\\n' 'https://proxy.golang.org,direct';; GOENV) printf '%s\\n' off;; *) exit 91;; esac;;
 list)
  case "$WB_TEST_MODULE_MODE" in
   fail) exit 29;;
   hang) /bin/sleep 300 & echo $! > "$WB_TEST_HANG_PID"; wait; exit 0;;
   drift) printf '%s\\n' '// changed during query' >> "$WB_TEST_MODULE_SOURCE/go.mod";;
  esac
  cat "$WB_TEST_MODULE_JSON";;
 build)
  out=''; mod=''; readonly=0
  while [ "$#" -gt 0 ]; do case "$1" in -o) out="$2"; shift;; -modfile=*) mod="$1";; -mod=readonly) readonly=1;; esac; shift; done
  [ "$readonly" = 1 ] && [ -n "$mod" ] && [ "$GOWORK" = off ] || exit 92
  cp "$WB_TEST_REAL_RESOLVER" "$out"; chmod +x "$out";;
 *) exit 93;;
esac
`;
const fzfBody=version=>`#!/bin/sh
case "$1" in --version) echo '${version} (fixture)';; --help) echo '--expect';; *) exit 90;; esac
`;
const cloudBody=version=>`#!/bin/sh
case "$1" in --version) echo 'cloudflared version ${version}';; *) echo '--url --config --no-autoupdate --origin-ca-pool --origin-server-name --allowed-mail';; esac
`;
const fakeResolver=`#!/bin/sh
if [ "$1" = --compare ] || [ "$1" = --module-report ]; then exec "$WB_TEST_REAL_RESOLVER" "$@"; fi
tool=''; platform=''; arch=''; minimum=0
while [ "$#" -gt 0 ]; do case "$1" in --tool) tool="$2"; shift;; --os) platform="$2"; shift;; --arch) arch="$2"; shift;; --minimum-go) minimum=1; shift;; --locked-manifest) shift;; *) exit 2;; esac; shift; done
[ "$minimum" = 0 ] || [ "$tool" = go ] || exit 2
printf '%s\\n' "$tool" >> "$WB_TEST_META_CALLS"
case "$WB_TEST_META_MODE" in
 invalid) echo 'invalid fixture metadata' >&2; exit 2;;
 forever) echo 'retryable fixture network' >&2; exit 75;;
 once) if [ ! -f "$WB_TEST_RETRY_STAMP" ]; then touch "$WB_TEST_RETRY_STAMP"; exit 75; fi;;
 unsupported) printf '%s\\t%s\\t%s\\t1.27.4\\t-\\t-\\t-\\tunsupported\\n' "$tool" "$platform" "$arch"; exit 0;;
esac
awk -F '\\t' -v t="$tool" -v o="$platform" -v a="$arch" '$1==t&&$2==o&&$3==a{print}' "$WB_TEST_ASSET_ROWS"
`;
const fakeCurl=`#!/bin/sh
printf '%s\\n' called >> "$WB_TEST_CURL_CALLS"
out=''; url=''
while [ "$#" -gt 0 ]; do case "$1" in --output) out="$2"; shift;; --write-out|--max-time|--connect-timeout|--continue-at) shift;; https://*) url="$1";; esac; shift; done
case "$WB_TEST_CURL_MODE" in
 hang) echo $$ > "$WB_TEST_CURL_PID"; exec /bin/sleep 300;;
 once) if [ ! -f "$WB_TEST_CURL_RETRY" ]; then touch "$WB_TEST_CURL_RETRY"; printf 503; exit 22; fi;;
 bad) printf broken > "$out"; printf 200; exit 0;;
esac
name=$(basename "$url")
cp "$WB_TEST_ASSET_ROOT/$name" "$out" || exit 23
printf 200
`;
const platforms=[['MacOS','darwin','MacOS','/bin/zsh'],['Ubuntu','linux','Linux','/bin/bash'],['Debian','linux','Linux','/bin/bash'],['RockyLinux','linux','Linux','/bin/bash'],['AlibabaCloudLinux','linux','Linux','/bin/bash']];
function fixture(platform,label){
 const [system,goos,display,shell]=platform, base=path.join(scratch,system+'-'+label), source=path.join(base,'project'),run=path.join(base,'run'),envroot=path.join(base,'environment'),cache=path.join(envroot,'Projects','RepairWorkbench','fixture'),bin=path.join(base,'bin'),assets=path.join(base,'assets');
 const native=path.join(project,'部署',system,'部署',system==='MacOS'?'【MacOS】启动维修工作台.command':'【Linux】部署维修工作台.sh',system==='MacOS'?'【MacOS】启动维修工作台.command':'【Linux】部署维修工作台.sh');
 const content=fs.readFileSync(native,'utf8');assert.ok(content.trimEnd().endsWith('main "$@"'));
 write(path.join(base,'native-functions.sh'),content.replace(/main "\$@"\s*$/,''));
 fs.mkdirSync(run,{recursive:true});fs.mkdirSync(cache,{recursive:true});
 for(const name of ['backend','qr']){write(path.join(source,name,'go.mod'),'module example.test/'+name+'\n\ngo 1.24.0\n');write(path.join(source,name,'go.sum'),'example.test/locked v1.0.0 h1:fixture\n')}
 write(path.join(bin,'uname'),'#!/bin/sh\ncase "$1" in -s) echo '+(goos==='darwin'?'Darwin':'Linux')+';; -m) echo arm64;; *) echo fixture;; esac\n',0o700);write(path.join(bin,'go'),goBody('1.27.4'),0o700);write(path.join(bin,'fzf'),fzfBody('0.75.0'),0o700);write(path.join(bin,'cloudflared'),cloudBody('2026.11.0'),0o700);write(path.join(bin,'curl'),fakeCurl,0o700);write(path.join(base,'resolver'),fakeResolver,0o700);
 const moduleJson=path.join(base,'modules.json');write(moduleJson,JSON.stringify({Path:'example.test/library',Version:'v1.0.0',Update:{Path:'example.test/library',Version:'v1.1.0'}})+'\n');
 const rows=[];
 for(const [tool,version,filename,kind] of [['go','1.27.4',`go1.27.4.${goos}-arm64.tar.gz`,'tar.gz'],['fzf','0.75.0',`fzf-0.75.0-${goos}_arm64.tar.gz`,'tar.gz'],['cloudflared','2026.11.0',`cloudflared-${goos}-arm64`,'binary']]){
  const file=path.join(assets,filename);
  if(kind==='binary')write(file,cloudBody(version),0o700);else{const packed=path.join(base,'pack-'+tool),relative=tool==='go'?'go/bin/go':'fzf';write(path.join(packed,relative),tool==='go'?goBody(version):fzfBody(version),0o700);fs.mkdirSync(assets,{recursive:true});const tar=spawnSync('/usr/bin/tar',['-czf',file,'-C',packed,tool==='go'?'go':'fzf']);assert.equal(tar.status,0)}
  const url=tool==='go'?'https://go.dev/dl/'+filename:`https://github.com/${tool==='fzf'?'junegunn/fzf':'cloudflare/cloudflared'}/releases/download/${tool==='fzf'?'v':''}${version}/${filename}`;
  rows.push([tool,goos,'arm64',version,filename,hash(file),url,kind].join('\t'));
 }
 const rowFile=path.join(base,'rows.tsv');write(rowFile,rows.join('\n')+'\n');write(path.join(base,'test-lock.tsv'),'tool\tos\tarch\tversion\tfilename\tsha256\turl\tkind\n'+rows.join('\n')+'\n');
 const environment={...process.env,PATH:bin+':/usr/bin:/bin:/usr/sbin:/sbin',NO_COLOR:'1',WB_TEST_REAL_RESOLVER:realResolver,WB_TEST_META_MODE:'ok',WB_TEST_MODULE_MODE:'ok',WB_TEST_CURL_MODE:'ok',WB_TEST_META_CALLS:path.join(base,'meta-calls'),WB_TEST_GO_CALLS:path.join(base,'go-calls'),WB_TEST_CURL_CALLS:path.join(base,'curl-calls'),WB_TEST_META_ROOT:base,WB_TEST_RETRY_STAMP:path.join(base,'retry-stamp'),WB_TEST_CURL_RETRY:path.join(base,'curl-retry'),WB_TEST_CURL_PID:path.join(base,'curl.pid'),WB_TEST_ASSET_ROWS:rowFile,WB_TEST_ASSET_ROOT:assets,WB_TEST_MODULE_JSON:moduleJson,WB_TEST_MODULE_SOURCE:path.join(source,'backend'),WB_TEST_HANG_PID:path.join(base,'module-child.pid')};
 for(const key of ['GO_BIN','WB_FZF_BIN','WB_CLOUDFLARED_BIN','GOROOT','WB_ENV_ROOT','WB_RUNTIME_DIR'])delete environment[key];
 const prefix=`source ${quote(path.join(base,'native-functions.sh'))}\n${system==='MacOS'?'setopt NO_NOMATCH':'set +e'}\njobs_deploy_tool_lock() { cat ${quote(path.join(base,'test-lock.tsv'))}; }\nPROJECT_DIR=${quote(source)}\nRUN_DIR=${quote(run)}\nENV_ROOT=${quote(envroot)}\nPROJECT_ENV_DIR=${quote(cache)}\nRUNTIME_ROOT=${quote(path.join(base,'runtime'))}\nPLATFORM_OS=${quote(goos)}\nPLATFORM_ARCH=arm64\nPLATFORM_LABEL=${quote(display)}\nLOG_FILE=${quote(path.join(base,'deploy.log'))}\nDEPENDENCY_RESOLVER=${quote(path.join(base,'resolver'))}\nGO_EXECUTABLE=${quote(path.join(bin,'go'))}\nFZF_EXECUTABLE=${quote(path.join(bin,'fzf'))}\nOUTPUT_COLOR=0\nDEPLOY_MODE=server\nmkdir -p "$RUN_DIR"\ntrap 'exit 143' TERM\ntrap 'exit 130' INT\n${system==='MacOS'?'':"trap 'cleanup' EXIT"}\n`;
 return{base,source,run,cache,envroot,bin,environment,shell,native,display,prefix,exec(body,extra={}){const file=path.join(base,'case.sh');write(file,prefix+body+'\n');return spawnSync(shell,shell.endsWith('zsh')?['-f',file]:['--noprofile','--norc',file],{env:{...environment,...extra},encoding:'utf8',timeout:20000})},spawn(body,extra={}){const file=path.join(base,'case.sh');write(file,prefix+body+'\n');return spawn(shell,shell.endsWith('zsh')?['-f',file]:['--noprofile','--norc',file],{env:{...environment,...extra},stdio:['ignore','pipe','pipe']})}};
}
function check(result,label,expected=0){assert.equal(result.status,expected,label+'\n'+result.stdout+'\n'+result.stderr);total++;console.log('PASS '+label)}
async function waitFile(file){for(let i=0;i<200;i++){if(fs.existsSync(file))return;await sleep(20)}throw Error('marker timeout '+file)}
async function cancelCase(f,body,marker,extra){const child=f.spawn(body,extra);let output='';child.stdout.on('data',s=>output+=s);child.stderr.on('data',s=>output+=s);try{await waitFile(marker);child.kill('SIGTERM');const result=await new Promise((resolve,reject)=>{const timer=setTimeout(()=>reject(Error('cancel timeout '+output)),12000);child.on('exit',(code,signal)=>{clearTimeout(timer);resolve({code,signal})})});assert.equal(result.code,143,output);const workerFile=path.join(f.run,'dependency-workers.tsv');if(fs.existsSync(workerFile))for(const line of fs.readFileSync(workerFile,'utf8').trim().split('\n')){const [pid,...identity]=line.split('\t');const actual=spawnSync('/bin/ps',['-p',pid,'-o','lstart=','-o','command='],{encoding:'utf8'}).stdout.trimEnd();assert.notEqual(actual,identity.join('\t'),'owned worker remains '+pid)}if(fs.existsSync(f.environment.WB_TEST_CURL_PID)){const pid=fs.readFileSync(f.environment.WB_TEST_CURL_PID,'utf8').trim();assert.equal(spawnSync('/bin/ps',['-p',pid,'-o','pid='],{encoding:'utf8'}).stdout.trim(),'','download child remains')}total++;console.log('PASS '+path.basename(f.base)+' cancels without next build or owned worker')}finally{if(child.exitCode===null)child.kill('SIGKILL')}}
// 用临时脚本加载实际部署函数。伪终端只在 macOS 宿主执行，不触发部署或终端配色接管。
function checkStageProgress(platform) {
  const f = fixture(platform, 'progress');
  const source = fs.readFileSync(f.native, 'utf8');
  assert.equal(source.split('关闭此运行终端，服务将结束').length - 1, 1);
  const plain = f.exec('run_deploy_stage 静态测试 sleep 0.3');
  check(plain, platform[0] + ' static output keeps only stage boundaries');
  assert.doesNotMatch(plain.stdout + plain.stderr, /\r|\x1b|进行中/);
  if (process.platform !== 'darwin') return;

  const probe = path.join(f.base, 'progress.sh');
  const env = {...f.environment, TERM: 'xterm-256color', LC_ALL: 'C'};
  delete env.NO_COLOR;
  delete env.PLAIN_OUTPUT;
  delete env.IS_SOURCETREE_RUNTIME;
  write(probe, f.prefix + String.raw`
stty rows 30 cols 160
if jobs_prompt_color_ready; then OUTPUT_COLOR=1; fi
stage_probe() {
  printf '后端依赖｜归档已缓存 1/4，下载中 123 字节，已用 0 秒\n' | deploy_stage_output
  sleep 1.4
  log_message '1;33' '测试告警'
  stty cols 18
  sleep 0.6
  return 17
}
run_deploy_stage 单行核验 stage_probe || printf 'stage-result=%s\n' "$?"
[ -z "$DEPLOY_STAGE_PID" ] && [ -z "$DEPLOY_STAGE_INFO" ] && printf 'timer-clean\n'
RUN_DIR=''
`);
  const run = overrides => spawnSync('/usr/bin/script', ['-q', '/dev/null', f.shell, probe], {
    encoding: 'utf8', env: {...env, ...overrides}, timeout: 10000, stdio: ['ignore', 'pipe', 'pipe']
  });
  const active = run({});
  check(active, platform[0] + ' PTY rotates, narrows, clears and preserves failed exit');
  const frames = [...active.stdout.matchAll(/\r\x1b\[2K进行中｜单行核验｜1\/4，下载中 123 字节｜已用 (\d+) 秒 ([|\/\\-])(?=\r)/g)];
  assert.deepEqual(frames.slice(0, 4).map(match => match[2]), ['|', '/', '-', '\\'], active.stdout);
  assert.ok(frames.some(match => Number(match[1]) >= 1), active.stdout);
  assert.match(active.stdout, /测试告警[\s\S]*\r\x1b\[2K\d+s [|\/\\-]\r/, active.stdout);
  assert.match(active.stdout, /stage-result=17\r\ntimer-clean/);
  assert.doesNotMatch(fs.readFileSync(path.join(f.base, 'deploy.log'), 'utf8'), /\r|\x1b|进行中/);
  if (platform[0] === 'MacOS') {
    const disabled = run({NO_COLOR: ''});
    check(disabled, 'empty NO_COLOR disables all progress frames');
    assert.doesNotMatch(disabled.stdout, /\x1b|进行中/);
  }
  if (['MacOS', 'Ubuntu'].includes(platform[0])) {
    write(probe, f.prefix + String.raw`
stty rows 30 cols 160
OUTPUT_COLOR=1
target_file="$RUN_DIR/transfer"
printf '12345' > "$target_file.part"
run_dependency_command "$RUN_DIR/output" /bin/sleep 0.8
start_deploy_stage_timer '取消测试' "$SECONDS"
sleep 0.6
kill -TERM "$$"
`);
    const cancelled = run({});
    check(cancelled, platform[0] + ' PTY reports partial bytes and cleans up on TERM', 143);
    assert.match(cancelled.stdout, /进行中｜等待工具与依赖｜5 B｜已用 \d+ 秒 [|\/\\-]/);
    assert.match(cancelled.stdout, /进行中｜取消测试｜已用 \d+ 秒 [|\/\\-]\r\x1b\[2K/);
    assert.ok(!fs.readdirSync(f.run).some(name => name.startsWith('active-progress.')));
    assert.equal(fs.readFileSync(path.join(f.run, 'output'), 'utf8'), '');
  }
}

// 不执行 Windows 命令。按 PowerShell 写文件规则还原 LF，再对比所有平台的内嵌源码和引导清单。
function checkEmbeddedTools() {
  let baseline;
  for (const [system] of [...platforms, ['Windows']]) {
    for (const action of ['部署', '反部署']) {
      const directory = path.join(project, '部署', system, action);
      const packages = fs.readdirSync(directory).filter(name => /[.](command|ps1|sh)$/.test(name) && fs.statSync(path.join(directory, name)).isDirectory());
      assert.equal(packages.length, 1, directory);
      const script = fs.readFileSync(path.join(directory, packages[0], packages[0]), 'utf8').replaceAll('\r\n', '\n');
      assert.doesNotMatch(script, /公共组件|deploy-tools\.lock\.tsv/);
      const source = script.split('# BEGIN JOBS_EMBEDDED_TOOLS\n')[1].split('# END JOBS_EMBEDDED_TOOLS')[0];
      const files = {};
      if (system === 'Windows') {
        files.lock = source.match(/return @'\n([\s\S]*?)^'@/m)[1];
        for (const [, data, name] of source.matchAll(/\$text = @'\n([\s\S]*?)^'@\n.*?Join-Path \$Directory '([^']+)'/gm)) {
          files[name] = data;
        }
      } else {
        files.lock = source.match(/<<'JOBS_DEPLOY_LOCK'\n([\s\S]*?)^JOBS_DEPLOY_LOCK$/m)[1];
        for (const [, name, , data] of source.matchAll(/cat > "\$1\/([^"]+)" <<'(JOBS_SOURCE_\d+)'[^\n]*\n([\s\S]*?)^\2$/gm)) {
          files[name] = data;
        }
      }
      if (action === '部署') {
        assert.ok(files['resolver-src/main.go'] && files['qr-src/main.go'] && files['qr-src/LICENSE-go-qrcode.txt']);
        baseline ??= files;
        assert.deepEqual(files, baseline, system + ' 内嵌工具不一致');
      } else {
        assert.equal(files.lock, baseline.lock, system + ' 归零工具清单不一致');
      }
    }
    total++;
    console.log('PASS ' + system + ' 内嵌源码、许可证和工具清单一致');
  }
}
try{
 checkEmbeddedTools();
 for(const platform of platforms) checkStageProgress(platform);
 for(const platform of platforms){
  const name=platform[0];
  let f=fixture(platform,'reuse');
  write(path.join(f.bin,'go'),goBody('1.24.9'),0o700);
  for(const version of ['1.27.9','1.27.10'])write(path.join(f.envroot,'Go','go'+version,f.display+'-arm64','go/bin/go'),goBody(version),0o700);
  let r=f.exec('resolve_latest_tool go\nprintf "%s" "$GO_EXECUTABLE" > "$RUN_DIR/selected"');check(r,name+' chooses highest semantic cache over old PATH');assert.ok(fs.readFileSync(path.join(f.run,'selected'),'utf8').includes('go1.27.10'));
  f=fixture(platform,'explicit-old');write(path.join(f.bin,'go'),goBody('1.24.9'),0o700);const before=hash(path.join(f.bin,'go'));r=f.exec('resolve_latest_tool go\nprintf build > "$RUN_DIR/built"',{GO_BIN:path.join(f.bin,'go')});assert.notEqual(r.status,0);assert.equal(hash(path.join(f.bin,'go')),before);assert.ok(!fs.existsSync(path.join(f.run,'built')));total++;console.log('PASS '+name+' preserves and rejects explicit old SDK');
  f=fixture(platform,'download');if(name==='MacOS')fs.unlinkSync(path.join(f.bin,'fzf'));else write(path.join(f.bin,'fzf'),fzfBody('0.74.5'),0o700);r=f.exec('dependency_retry_wait() { printf retry >> "$RUN_DIR/retries"; }\nresolve_latest_tool fzf\nprintf "%s" "$FZF_EXECUTABLE" > "$RUN_DIR/selected"',{WB_TEST_META_MODE:'once',WB_TEST_CURL_MODE:'once'});check(r,name+' retries transient metadata/download and adopts verified latest');assert.ok(fs.readFileSync(path.join(f.run,'selected'),'utf8').includes('/Tools/Fzf/0.75.0/'));assert.equal(fs.readFileSync(f.environment.WB_TEST_CURL_CALLS,'utf8').trim().split('\n').length,2);
  f=fixture(platform,'digest');if(name==='MacOS')fs.unlinkSync(path.join(f.bin,'fzf'));else write(path.join(f.bin,'fzf'),fzfBody('0.74.5'),0o700);r=f.exec('resolve_latest_tool fzf\nprintf build > "$RUN_DIR/built"',{WB_TEST_CURL_MODE:'bad'});assert.notEqual(r.status,0);assert.ok(!fs.existsSync(path.join(f.run,'built')));assert.equal(fs.readFileSync(f.environment.WB_TEST_CURL_CALLS,'utf8').trim().split('\n').length,1);total++;console.log('PASS '+name+' rejects digest error without retry or stale build');
  f=fixture(platform,'unsupported');r=f.exec('resolve_latest_tool go\nprintf build > "$RUN_DIR/built"',{WB_TEST_META_MODE:'unsupported'});assert.notEqual(r.status,0);assert.ok(!fs.existsSync(path.join(f.run,'built')));r=f.exec('resolve_latest_tool go',{WB_TEST_META_MODE:'unsupported',GO_BIN:path.join(f.bin,'go')});check(r,name+' unsupported asset requires matching explicit healthy tool');
  f=fixture(platform,'modes');r=f.exec('prepare_latest_tools');check(r,name+' queries only selected-mode tools');assert.deepEqual(fs.readFileSync(f.environment.WB_TEST_META_CALLS,'utf8').trim().split('\n'),['go','fzf']);
  f=fixture(platform,'local-mode');
  r=f.exec('DEPLOY_MODE=local\nprepare_latest_tools\nprepare_tunnel_tool && printf "%s" "$CLOUDFLARED_EXECUTABLE" > "$RUN_DIR/selected"');
  check(r,name+' prepares and hands off the healthy stable tunnel tool in the optional phase');
  assert.deepEqual(fs.readFileSync(f.environment.WB_TEST_META_CALLS,'utf8').trim().split('\n'),['go','fzf','cloudflared']);
  assert.equal(fs.readFileSync(path.join(f.run,'selected'),'utf8'),path.join(f.bin,'cloudflared'));

  f=fixture(platform,'cloud-install');
  fs.unlinkSync(path.join(f.bin,'cloudflared'));
  r=f.exec('prepare_tunnel_tool && printf "%s" "$CLOUDFLARED_EXECUTABLE" > "$RUN_DIR/selected"');
  check(r,name+' installs a missing verified cloudflared');
  assert.ok(fs.readFileSync(path.join(f.run,'selected'),'utf8').includes('/Tools/Cloudflared/2026.11.0/'));

  if(name==='MacOS') {
    f=fixture(platform,'healthy-old-no-consent');
    const oldGo=path.join(f.bin,'go');
    const oldFzf=path.join(f.bin,'fzf');
    write(oldGo,goBody('1.26.9'),0o700);
    write(oldFzf,fzfBody('0.74.5'),0o700);
    r=f.exec('prepare_latest_tools\nprintf "%s\\n%s\\n" "$GO_EXECUTABLE" "$FZF_EXECUTABLE" > "$RUN_DIR/selected"',{GO_BIN:oldGo,WB_FZF_BIN:oldFzf});
    check(r,name+' retains explicit healthy old Go and fzf without interactive authorization');
    assert.deepEqual(fs.readFileSync(path.join(f.run,'selected'),'utf8').trim().split('\n'),[oldGo,oldFzf]);
    assert.ok(!fs.existsSync(f.environment.WB_TEST_CURL_CALLS));
    r=f.exec('offer_tool_upgrade() { return 0; }\nprepare_latest_tools\nprintf "%s\\n%s\\n" "$GO_EXECUTABLE" "$FZF_EXECUTABLE" > "$RUN_DIR/selected"',{GO_BIN:oldGo,WB_FZF_BIN:oldFzf});
    check(r,name+' deliberate Go and fzf updates use verified cache destinations');
    const selected=fs.readFileSync(path.join(f.run,'selected'),'utf8').trim().split('\n');
    assert.ok(selected[0].includes('/Tools/Go/go1.27.4/'));
    assert.ok(selected[1].includes('/Tools/Fzf/0.75.0/'));
    assert.ok(fs.existsSync(oldGo)&&fs.existsSync(oldFzf));
  }

  f=fixture(platform,'cloud-upgrade');
  const oldCloud=path.join(f.bin,'cloudflared');
  write(oldCloud,cloudBody('2026.10.0'),0o700);
  const oldCloudDigest=hash(oldCloud);
  const consent = name==='MacOS' ? 'offer_tool_upgrade() { return 0; }\n' : '';
  r=f.exec(consent+'prepare_tunnel_tool && printf "%s" "$CLOUDFLARED_EXECUTABLE" > "$RUN_DIR/selected"',{WB_CLOUDFLARED_BIN:oldCloud});
  check(r,name+' adopts verified update without modifying the explicitly selected old copy');
  assert.ok(fs.readFileSync(path.join(f.run,'selected'),'utf8').includes('/Tools/Cloudflared/2026.11.0/'));
  assert.equal(hash(oldCloud),oldCloudDigest);

  f=fixture(platform,'cloud-fallback');
  if(name==='MacOS')fs.unlinkSync(path.join(f.bin,'cloudflared'));
  r=f.exec([
    'DEPLOY_MODE=local',
    `printf '%s\\n' '{"mode":"synthetic_demo"}' > "$RUN_DIR/health.json"`,
    'disable_failed_tunnel() { printf "fallback\\n" > "$RUN_DIR/fallback"; }',
    'start_tunnel',
    '[ -z "$TUNNEL_PID" ] && [ -f "$RUN_DIR/fallback" ]',
  ].join('\n'),{WB_TEST_META_MODE:'forever'});
  check(r,name+' retries no failed optional networking call and retains the local path');
  assert.equal(fs.readFileSync(f.environment.WB_TEST_META_CALLS,'utf8').trim(),'cloudflared');
  f=fixture(platform,'cloud-capability');
  const explicitCloud=path.join(f.bin,'cloudflared');
  write(explicitCloud,cloudBody('2026.11.0').replace(' --allowed-mail',''),0o700);
  if(name!=='MacOS'){
    r=f.exec('PUBLIC_TUNNEL=0\nresolve_latest_tool cloudflared\nprintf "%s" "$CLOUDFLARED_EXECUTABLE" > "$RUN_DIR/selected"',{WB_CLOUDFLARED_BIN:explicitCloud});
    check(r,name+' private tunnel adopts a verified tool with allowed-mail support');
    assert.ok(fs.readFileSync(path.join(f.run,'selected'),'utf8').includes('/Tools/Cloudflared/2026.11.0/'));
  }
  r=f.exec('PUBLIC_TUNNEL=1\nresolve_latest_tool cloudflared\nprintf "%s" "$CLOUDFLARED_EXECUTABLE" > "$RUN_DIR/selected"',{WB_CLOUDFLARED_BIN:explicitCloud});
  check(r,name+' public tunnel retains its existing capability scope');
  assert.equal(fs.readFileSync(path.join(f.run,'selected'),'utf8'),explicitCloud);
  f=fixture(platform,'invalid-metadata');r=f.exec('resolve_latest_tool go\nprintf build > "$RUN_DIR/built"',{WB_TEST_META_MODE:'invalid'});assert.notEqual(r.status,0);assert.ok(!fs.existsSync(path.join(f.run,'built')));assert.equal(fs.readFileSync(f.environment.WB_TEST_META_CALLS,'utf8').trim().split('\n').length,1);total++;console.log('PASS '+name+' metadata validation failure stops without stale fallback');
  f=fixture(platform,'locked-build');const buildSource=path.join(f.source,'项目代码/服务端代码/后端代码');write(path.join(buildSource,'go.mod'),'module fixture\n\ngo 1.24.0\n');write(path.join(buildSource,'go.sum'),'fixture v1.0.0 h1:fixture\n');const buildMod=hash(path.join(buildSource,'go.mod')),buildSum=hash(path.join(buildSource,'go.sum'));r=f.exec('WORKBENCH_BINARY="$RUNTIME_ROOT/workbench"\nmkdir -p "$RUNTIME_ROOT"\nbuild_workbench');check(r,name+' build uses readonly external module copy with workspace off');assert.equal(hash(path.join(buildSource,'go.mod')),buildMod);assert.equal(hash(path.join(buildSource,'go.sum')),buildSum);
  f=fixture(platform,'report');const sourceMod=hash(path.join(f.source,'backend/go.mod')),sourceSum=hash(path.join(f.source,'backend/go.sum'));r=f.exec('DEPENDENCY_RESOLVER="$WB_TEST_REAL_RESOLVER"\ncheck_module_updates backend "$PROJECT_DIR/backend"\nprintf build > "$RUN_DIR/built"');check(r,name+' real helper reports current module updates using external copy');assert.ok(r.stdout.includes('example.test/library v1.0.0 -> v1.1.0'));assert.equal(hash(path.join(f.source,'backend/go.mod')),sourceMod);assert.equal(hash(path.join(f.source,'backend/go.sum')),sourceSum);
  r=f.exec('DEPENDENCY_RESOLVER="$WB_TEST_REAL_RESOLVER"\ncheck_module_updates backend "$PROJECT_DIR/backend"\nprintf build > "$RUN_DIR/after-failure"',{WB_TEST_MODULE_MODE:'fail'});check(r,name+' module query failure is explicitly incomplete, locked build remains allowed');assert.ok(r.stdout.includes('未完成'));
  r=f.exec('DEPENDENCY_RESOLVER="$WB_TEST_REAL_RESOLVER"\ncheck_module_updates backend "$PROJECT_DIR/backend"\nprintf build > "$RUN_DIR/after-timeout"',{WB_TEST_MODULE_MODE:'hang',WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS:'1'});check(r,name+' real helper bounds optional query and reaps child tree');assert.ok(r.stdout.includes('超时'));const hanging=fs.readFileSync(f.environment.WB_TEST_HANG_PID,'utf8').trim();assert.equal(spawnSync('/bin/ps',['-p',hanging,'-o','pid='],{encoding:'utf8'}).stdout.trim(),'');
  r=f.exec('DEPENDENCY_RESOLVER="$WB_TEST_REAL_RESOLVER"\ncheck_module_updates backend "$PROJECT_DIR/backend"\nprintf build > "$RUN_DIR/after-drift"',{WB_TEST_MODULE_MODE:'drift'});assert.notEqual(r.status,0);assert.ok(!fs.existsSync(path.join(f.run,'after-drift')));total++;console.log('PASS '+name+' source drift blocks next build');
  f=fixture(platform,'cancel-metadata');await cancelCase(f,'resolve_latest_tool go\nprintf build > "$RUN_DIR/built"',f.environment.WB_TEST_META_CALLS,{WB_TEST_META_MODE:'forever'});assert.ok(!fs.existsSync(path.join(f.run,'built')));
  f=fixture(platform,'cancel-download');if(name==='MacOS')fs.unlinkSync(path.join(f.bin,'fzf'));else write(path.join(f.bin,'fzf'),fzfBody('0.74.5'),0o700);await cancelCase(f,'resolve_latest_tool fzf\nprintf build > "$RUN_DIR/built"',f.environment.WB_TEST_CURL_PID,{WB_TEST_CURL_MODE:'hang'});assert.ok(!fs.existsSync(path.join(f.run,'built')));
  f=fixture(platform,'readonly');for(const option of ['--check','--plan']){const environment={...f.environment,WB_ENV_ROOT:path.join(f.base,'read-environment'),WB_RUNTIME_DIR:path.join(f.base,'read-runtime')};r=f.exec('PROJECT_DIR='+quote(project)+'\nSCRIPT_PATH='+quote(f.native)+'\nCHECK_MODE='+(option==='--check'?'1':'0')+'\nPLAN_MODE='+(option==='--plan'?'1':'0')+'\ndetect_platform() { PLATFORM_OS='+platform[1]+'; PLATFORM_ARCH=arm64; }\nhandle_readonly_modes');check(r,name+' simulated target '+option+' has no resolver/download/write');assert.ok(!fs.existsSync(path.join(f.run,'module-manifests')));r=spawnSync(f.shell,f.shell.endsWith('zsh')?['-f',f.native,option]:['--noprofile','--norc',f.native,option],{env:environment,encoding:'utf8',timeout:10000});assert.ok(r.status===0||(r.status===1&&/当前平台不匹配|发行版不匹配/.test(r.stdout+r.stderr)),r.stdout+r.stderr);assert.ok(!fs.existsSync(environment.WB_ENV_ROOT));assert.ok(!fs.existsSync(environment.WB_RUNTIME_DIR));assert.ok(!fs.existsSync(f.environment.WB_TEST_META_CALLS))}
 }
 fs.writeFileSync(path.join(scratch,'result.json'),JSON.stringify({passed:total,failed:0},null,2));console.log(JSON.stringify({passed:total,failed:0,scratch}));
}catch(error){console.error(error.stack);console.error('保留隔离夹具：'+scratch);process.exitCode=1}
