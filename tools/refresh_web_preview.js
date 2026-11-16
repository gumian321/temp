// Rebuild the saved Godot project before starting or reusing the LAN preview.
const fs = require('fs');
const path = require('path');
const os = require('os');
const http = require('http');
const crypto = require('crypto');
const {spawn, spawnSync} = require('child_process');

const root = path.resolve(__dirname);
const project = path.resolve(root, '..', '..');
const artifacts = path.join(project, 'artifacts');
const serverFile = path.join(root, 'preview.js');
const lockFile = path.join(root, '.centipede-web-build.lock');
const stopFile = path.join(root, '.centipede-web-stop.json');
const packageId = crypto.createHash('sha256').update(root.toLowerCase()).digest('hex');
const serviceName = 'centipede-web-preview-v3';
const port = 8766;
const files = [
  'index.pck', 'index.wasm', 'index.js', 'index.audio.worklet.js',
  'index.audio.position.worklet.js', 'index.png', 'index.icon.png',
  'index.apple-touch-icon.png', 'index.html'
];
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));

function stopRevision() {
  try {
    const stat = fs.lstatSync(stopFile);
    if (!stat.isFile() || stat.isSymbolicLink()) throw new Error('关闭状态文件不是普通文件');
    const value = JSON.parse(fs.readFileSync(stopFile, 'utf8'));
    if (value.owner !== serviceName || value.packageId !== packageId || !/^[0-9a-f]{32}$/.test(value.token)) throw new Error('关闭状态文件不属于此预览');
    return value.token;
  } catch (error) { if (error.code === 'ENOENT') return ''; throw error; }
}

function signalStop() {
  stopRevision();
  const token = crypto.randomBytes(16).toString('hex');
  const temporary = `${stopFile}.${token}.tmp`;
  try {
    fs.writeFileSync(temporary, JSON.stringify({owner:serviceName, packageId, token}), {mode:0o600, flag:'wx'});
    fs.renameSync(temporary, stopFile);
  } finally { try { fs.unlinkSync(temporary); } catch (_) {} }
}

function readLock() {
  try {
    const stat = fs.lstatSync(lockFile);
    if (!stat.isFile() || stat.isSymbolicLink()) return null;
    return JSON.parse(fs.readFileSync(lockFile, 'utf8'));
  } catch (_) { return null; }
}

async function acquireLock() {
  const token = crypto.randomBytes(16).toString('hex');
  const deadline = Date.now() + 10 * 60 * 1000;
  let announced = false;
  while (true) {
    try {
      const fd = fs.openSync(lockFile, 'wx', 0o600);
      try { fs.writeFileSync(fd, JSON.stringify({owner:serviceName, packageId, pid:process.pid, token})); }
      catch (error) { try { fs.unlinkSync(lockFile); } catch (_) {} throw error; }
      finally { fs.closeSync(fd); }
      const release = () => {
        const current = readLock();
        if (current && current.owner === serviceName && current.packageId === packageId && current.pid === process.pid && current.token === token) {
          try { fs.unlinkSync(lockFile); } catch (_) {}
        }
      };
      process.once('exit', release);
      return release;
    } catch (error) {
      if (error.code !== 'EEXIST') throw error;
      const current = readLock();
      if (current && current.owner === serviceName && current.packageId === packageId && Number.isInteger(current.pid)) {
        let alive = true;
        try { process.kill(current.pid, 0); } catch (e) { if (e.code === 'ESRCH') alive = false; }
        if (!alive) {
          const confirm = readLock();
          if (confirm && confirm.pid === current.pid && confirm.token === current.token) {
            try { fs.unlinkSync(lockFile); } catch (_) {}
            continue;
          }
        }
      }
      if (!announced) { console.log('已有导出或关闭操作正在进行，等待其完成……'); announced = true; }
      if (Date.now() >= deadline) throw new Error('等待其他操作超时，请检查是否有导出窗口仍在运行');
      await wait(250);
    }
  }
}

function ensureProject() {
  for (const file of ['project.godot', 'export_presets.cfg']) {
    if (!fs.existsSync(path.join(project, file))) throw new Error('找不到 Godot 项目；请在项目的 artifacts/Centipede-Web 目录中启动');
  }
  if (!fs.existsSync(serverFile)) throw new Error('找不到预览服务器 preview.js');
  const artifactsReal = fs.realpathSync(artifacts);
  const projectReal = fs.realpathSync(project);
  if (path.dirname(artifactsReal).toLowerCase() !== projectReal.toLowerCase()) throw new Error('项目的 artifacts 目录位置不符合预期');
  return artifactsReal;
}

function findGodot() {
  const explicit = process.env.GODOT_EXECUTABLE;
  let executable = explicit || 'D:\\godot\\Godot_v4.6.3-stable_win64.exe';
  if (!explicit && !fs.existsSync(executable)) {
    for (const name of ['godot4', 'godot']) {
      const result = spawnSync('where.exe', [name], {encoding:'utf8', windowsHide:true});
      if (result.status === 0 && result.stdout.trim()) { executable = result.stdout.trim().split(/\r?\n/)[0]; break; }
    }
  }
  if (!fs.existsSync(executable)) throw new Error(`找不到 Godot 4.6.3：${executable}。可设置 GODOT_EXECUTABLE 指向 Godot 程序`);
  const version = spawnSync(executable, ['--version'], {encoding:'utf8', windowsHide:true, timeout:15000});
  if (version.error || version.status !== 0 || !/^4\.6\.3(?:\.|\s|$)/.test(version.stdout.trim())) {
    throw new Error('自动导出需要 Godot 4.6.3，请检查 GODOT_EXECUTABLE 或 D:\\godot 下的程序');
  }
  return executable;
}

// Detect edits saved during an export so a mixed snapshot is never published.
function sourceSnapshot() {
  const excluded = new Set(['.git', '.godot', 'artifacts', 'distribution', 'docs', 'tests', 'tools']);
  const records = [];
  function visit(dir, relative) {
    for (const entry of fs.readdirSync(dir, {withFileTypes:true})) {
      if (!relative && excluded.has(entry.name)) continue;
      const name = relative ? `${relative}/${entry.name}` : entry.name;
      const full = path.join(dir, entry.name);
      const stat = fs.lstatSync(full);
      if (stat.isSymbolicLink()) records.push(`${name}\0link\0${fs.readlinkSync(full)}`);
      else if (stat.isDirectory()) visit(full, name);
      else if (stat.isFile()) records.push(`${name}\0${stat.size}\0${stat.mtimeMs}`);
    }
  }
  visit(project, '');
  records.sort();
  return crypto.createHash('sha256').update(records.join('\n')).digest('hex');
}

function createStage(artifactsReal) {
  const stage = fs.mkdtempSync(path.join(artifactsReal, '.centipede-web-export-'));
  const resolved = fs.realpathSync(stage);
  if (path.dirname(resolved).toLowerCase() !== artifactsReal.toLowerCase()) throw new Error('临时导出目录位置不符合预期');
  return resolved;
}

function cleanStage(stage, artifactsReal) {
  if (!stage || !fs.existsSync(stage)) return;
  const resolved = fs.realpathSync(stage);
  if (resolved.toLowerCase() !== stage.toLowerCase() || path.dirname(resolved).toLowerCase() !== artifactsReal.toLowerCase() || !path.basename(resolved).startsWith('.centipede-web-export-')) {
    throw new Error('拒绝清理位置异常的临时导出目录');
  }
  for (const entry of fs.readdirSync(resolved, {withFileTypes:true})) {
    if (!entry.isFile() || entry.isSymbolicLink()) throw new Error(`临时目录含有意外条目，保留在 ${resolved}`);
  }
  for (const entry of fs.readdirSync(resolved)) fs.unlinkSync(path.join(resolved, entry));
  fs.rmdirSync(resolved);
}

function exportProject(godot, stage) {
  return new Promise((resolve, reject) => {
    const child = spawn(godot, ['--headless', '--quiet', '--path', project, '--export-release', 'Web', path.join(stage, 'index.html')], {
      cwd:project, windowsHide:true, stdio:['ignore', 'pipe', 'pipe']
    });
    const errors = [];
    function takeLine(line) {
      const clean = line.replace(/\x1b\[[0-9;]*m/g, '').trim();
      if (!/SCRIPT ERROR|PARSE ERROR|ERROR:|Failed to load script/i.test(clean)) return;
      // These sandbox-specific editor-setting/certificate messages do not affect an offline export.
      if (/Failed to read the root certificate store|Cannot save file .*editor_settings-4\.6\.tres|Error saving editor settings/i.test(clean)) return;
      if (errors.length < 12) errors.push(clean);
    }
    for (const stream of [child.stdout, child.stderr]) {
      let buffered = '';
      stream.setEncoding('utf8');
      stream.on('data', chunk => {
        buffered += chunk;
        const lines = buffered.split(/\r?\n/);
        buffered = lines.pop();
        for (const line of lines) takeLine(line);
        if (buffered.length > 65536) buffered = buffered.slice(-65536);
      });
      stream.on('end', () => { if (buffered) takeLine(buffered); });
    }
    child.on('error', error => reject(new Error(`无法运行 Godot：${error.message}`)));
    child.on('close', code => {
      if (code !== 0 || errors.length) {
        const detail = errors.length ? `\n${errors.join('\n')}` : `（退出代码 ${code}）`;
        reject(new Error(`Godot 导出失败${detail}`));
      } else resolve();
    });
  });
}

function validatePackage(directory) {
  for (const name of files) {
    const stat = fs.lstatSync(path.join(directory, name));
    if (!stat.isFile() || stat.isSymbolicLink() || !stat.size) throw new Error(`导出文件无效：${name}`);
  }
  const html = fs.readFileSync(path.join(directory, 'index.html'), 'utf8');
  const config = html.match(/const GODOT_CONFIG\s*=\s*(\{[^\r\n]*\});/);
  if (!config) throw new Error('导出的首页缺少游戏配置');
  const sizes = JSON.parse(config[1]).fileSizes;
  for (const name of ['index.pck', 'index.wasm']) {
    if (!sizes || sizes[name] !== fs.statSync(path.join(directory, name)).size) throw new Error(`导出文件大小不匹配：${name}`);
    const fd = fs.openSync(path.join(directory, name), 'r');
    const magic = Buffer.alloc(4);
    try { fs.readSync(fd, magic, 0, 4, 0); } finally { fs.closeSync(fd); }
    const expected = name.endsWith('.pck') ? Buffer.from('GDPC') : Buffer.from([0, 97, 115, 109]);
    if (!magic.equals(expected)) throw new Error(`导出文件格式不正确：${name}`);
  }
}

function sameFile(a, b) {
  const aStat = fs.statSync(a), bStat = fs.statSync(b);
  if (aStat.size !== bStat.size) return false;
  const fdA = fs.openSync(a, 'r'), fdB = fs.openSync(b, 'r');
  const bufA = Buffer.allocUnsafe(1024 * 1024), bufB = Buffer.allocUnsafe(1024 * 1024);
  try {
    while (true) {
      const aRead = fs.readSync(fdA, bufA, 0, bufA.length, null);
      const bRead = fs.readSync(fdB, bufB, 0, bufB.length, null);
      if (aRead !== bRead || !bufA.subarray(0, aRead).equals(bufB.subarray(0, bRead))) return false;
      if (!aRead) return true;
    }
  } finally { fs.closeSync(fdA); fs.closeSync(fdB); }
}

function publish(stage) {
  const changed = [];
  function rollback() {
    const problems = [];
    for (const item of changed.slice().reverse()) {
      try {
        if (item.installed && fs.existsSync(item.destination)) fs.unlinkSync(item.destination);
        else if (fs.existsSync(item.destination)) throw new Error('目标文件在替换期间被其他程序创建');
        if (item.hadOriginal) fs.renameSync(item.backup, item.destination);
      } catch (error) { problems.push(`${item.name}: ${error.message}`); }
    }
    if (problems.length) throw new Error(`还原旧包未完成，请保留临时目录 ${stage}：${problems.join('；')}`);
  }
  try {
    for (const name of files) {
      const source = path.join(stage, name), destination = path.join(root, name);
      let hadOriginal = false;
      try {
        const stat = fs.lstatSync(destination);
        if (!stat.isFile() || stat.isSymbolicLink()) throw new Error(`现有文件不是普通文件：${name}`);
        hadOriginal = true;
      } catch (error) { if (error.code !== 'ENOENT') throw error; }
      if (hadOriginal && sameFile(source, destination)) continue;
      const backup = path.join(stage, `.previous-${name}`);
      if (hadOriginal) fs.renameSync(destination, backup);
      const item = {name, destination, backup, hadOriginal, installed:false};
      changed.push(item);
      fs.renameSync(source, destination);
      item.installed = true;
    }
    validatePackage(root);
    return {rollback};
  } catch (error) {
    try { rollback(); } catch (rollbackError) { error.preserveStage = true; throw new Error(`${error.message}\n${rollbackError.message}`, {cause:error}); }
    throw error;
  }
}

function health() {
  return new Promise(resolve => {
    const req = http.get({host:'127.0.0.1', port, path:'/__centipede_preview__/health', timeout:1000}, res => {
      let data = '';
      res.setEncoding('utf8');
      res.on('data', chunk => { data += chunk; if (data.length > 4096) req.destroy(); });
      res.on('end', () => {
        try { const value = JSON.parse(data); resolve(res.statusCode === 200 && value.service === serviceName && value.packageId === packageId); }
        catch (_) { resolve(false); }
      });
    });
    req.on('timeout', () => req.destroy());
    req.on('error', () => resolve(false));
  });
}

async function ensureServer() {
  if (await health()) { console.log('已复用正在运行的局域网服务。'); return; }
  const child = spawn(process.execPath, [serverFile, '--no-open'], {cwd:root, detached:true, stdio:'ignore', windowsHide:true});
  let spawnError = null;
  child.on('error', error => { spawnError = error; });
  child.unref();
  const deadline = Date.now() + 15000;
  while (Date.now() < deadline) {
    if (await health()) { console.log('局域网服务已启动。'); return; }
    if (spawnError || child.exitCode !== null) break;
    await wait(200);
  }
  throw new Error('无法启动 8766 端口上的预览服务，请检查端口是否被占用、Node.js 和 OpenSSL 是否可用');
}

function printAddresses() {
  console.log(`本机地址：http://127.0.0.1:${port}/`);
  let found = false;
  for (const [name, entries] of Object.entries(os.networkInterfaces())) {
    for (const entry of entries || []) if (entry.family === 'IPv4' && !entry.internal) {
      found = true;
      console.log(`局域网地址（${name}）：https://${entry.address}:${port}/`);
    }
  }
  if (found) console.log('局域网首次访问若出现自签名证书提示，请确认地址后在浏览器中继续。');
  else console.log('未找到局域网 IPv4 地址，请检查网络连接。');
  console.log('已打开旧页面的同事需要刷新页面，才能加载新版本。');
}

function openBrowser() {
  if (process.env.CENTIPEDE_PREVIEW_NO_OPEN === '1' || process.argv.includes('--no-open') || process.platform !== 'win32') return;
  const url = `http://127.0.0.1:${port}/?v=${Date.now()}`;
  const child = spawn('rundll32.exe', ['url.dll,FileProtocolHandler', url], {detached:true, stdio:'ignore', windowsHide:true});
  child.on('error', () => console.log('无法自动打开浏览器，请手动访问上面的本机地址。'));
  child.unref();
}

async function run() {
  const stopping = process.argv[2] === 'stop';
  const startedAtRevision = stopping ? null : stopRevision();
  if (stopping) signalStop();
  const release = await acquireLock();
  let stage, artifactsReal, preserveStage = false;
  try {
    if (stopping) {
      const stop = spawnSync(process.execPath, [serverFile, 'stop'], {cwd:root, stdio:'inherit', windowsHide:true});
      if (stop.error || stop.status !== 0) throw new Error('未能关闭预览服务');
      return;
    }
    if (stopRevision() !== startedAtRevision) {
      console.log('启动已被关闭操作取消。');
      process.exitCode = 2;
      return;
    }
    artifactsReal = ensureProject();
    const godot = findGodot();
    for (let attempt = 1; attempt <= 3; attempt++) {
      stage = createStage(artifactsReal);
      const before = sourceSnapshot();
      console.log(`正在导出已保存的最新 H5${attempt > 1 ? `（第 ${attempt} 次）` : ''}……`);
      await exportProject(godot, stage);
      validatePackage(stage);
      if (before === sourceSnapshot()) break;
      cleanStage(stage, artifactsReal);
      stage = null;
      if (attempt === 3) throw new Error('导出期间项目文件持续变化，请保存完毕后重试');
      console.log('检测到导出期间项目有新修改，正在重新导出……');
    }
    if (stopRevision() !== startedAtRevision) {
      console.log('启动已被关闭操作取消，保留原来的预览包。');
      process.exitCode = 2;
      return;
    }
    console.log('导出完成，正在更新预览文件……');
    let transaction;
    try {
      transaction = publish(stage);
      await ensureServer();
    } catch (error) {
      if (error.preserveStage || error.cause?.preserveStage) preserveStage = true;
      if (transaction) {
        try { transaction.rollback(); }
        catch (rollbackError) { preserveStage = true; throw new Error(`${error.message}\n${rollbackError.message}`); }
      }
      throw error;
    }
    console.log('最新 H5 已就绪。');
    printAddresses();
    openBrowser();
  } finally {
    if (stage && !preserveStage) {
      try { cleanStage(stage, artifactsReal); }
      catch (error) { console.error(`临时文件未清理：${error.message}`); }
    }
    release();
  }
}

run().catch(error => { console.error(`操作失败：${error.message}`); process.exitCode = 1; });
