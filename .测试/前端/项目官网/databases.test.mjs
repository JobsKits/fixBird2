import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const read = path => readFile(new URL('../../../' + path, import.meta.url), 'utf8');
const home = await readFile(new URL('../../../.官网/index.html', import.meta.url), 'utf8');
const report = home.match(/<section\b[^>]*id="databases"[^>]*>([\s\S]*?)<\/section>/)?.[1];

test('官网首页直接提供数据库报告和各客户端的本地存储说明', () => {
  assert.match(home, /<nav\b[^>]*>[\s\S]*?<a href="#databases">数据库与版本<\/a>/);
  assert.ok(report);
  for (const name of ['Web', 'H5', '管理后台', 'iOS', 'MacOS', 'Android', '鸿蒙', '微信小程序', 'Windows', 'Flutter']) {
    assert.ok(report.includes(name), name);
  }
  for (const storage of ['localStorage', 'UserDefaults', 'SharedPreferences', 'ArkData Preferences', 'wx', 'preferences.json']) {
    assert.ok(report.includes(storage), storage);
  }
});

test('数据库主版本与 Go 驱动版本符合启动约束和模块声明', async () => {
  const source = await read('项目代码/服务端代码/后端代码/internal/workbench/storage_postgres.go');
  const mod = await read('项目代码/服务端代码/后端代码/go.mod');
  const major = source.match(/number\s*\/\s*10000\s*!=\s*(\d+)/)?.[1];
  const driver = mod.match(/github\.com\/jackc\/(pgx\/v\d+)\s+v(\S+)/);
  assert.ok(major && driver);
  assert.ok(report.includes(`PostgreSQL ${major}.x`));
  assert.ok(report.includes(`${driver[1]} ${driver[2]}`));
});

test('Flutter 两端的偏好插件版本分别核对各自锁文件', async () => {
  for (const client of ['移动端代码', '后台管理端']) {
    const lock = await read(`项目代码/大前端代码/${client}/Flutter/pubspec.lock`);
    const entry = lock.match(/^  shared_preferences:\r?\n(?:    .+\r?\n)+/m)?.[0];
    const version = entry?.match(/^    version: "([^"]+)"/m)?.[1];
    assert.ok(version && report.includes(`shared_preferences ${version}`), client);
  }
});
