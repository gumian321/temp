// One fixed port serves local HTTP and LAN HTTPS for this exported game.
const http = require('http');
const https = require('https');
const net = require('net');
const fs = require('fs');
const path = require('path');
const os = require('os');
const crypto = require('crypto');
const {Duplex} = require('stream');
const {spawn, execFile, execFileSync} = require('child_process');

const root = path.resolve(__dirname);
const port = 8766;
const serviceName = 'centipede-web-preview-v3';
const previousService = 'centipede-web-preview-v2';
const tlsOwner = 'centipede-preview-local-cert-v1';
const packageId = crypto.createHash('sha256').update(root.toLowerCase()).digest('hex');
const statePath = path.join(root, '.centipede-preview-server.json');
const tlsPath = path.join(root, '.centipede-preview-tls.json');
const lockPath = path.join(root, '.centipede-preview-start.lock');
const healthPath = '/__centipede_preview__/health';
const stopPath = '/__centipede_preview__/stop';
const allowedFiles = new Set([
  'index.html', 'index.js', 'index.wasm', 'index.pck', 'index.png',
  'index.audio.worklet.js', 'index.audio.position.worklet.js',
  'index.icon.png', 'index.apple-touch-icon.png'
]);
const mime = {
  '.html':'text/html; charset=utf-8', '.js':'application/javascript; charset=utf-8',
  '.wasm':'application/wasm', '.pck':'application/octet-stream', '.png':'image/png'
};

function lanInterfaces() {
  const result = [];
  for (const [name, entries] of Object.entries(os.networkInterfaces())) {
    for (const entry of entries || []) {
      if (entry.family === 'IPv4' && !entry.internal) result.push({name, address:entry.address});
    }
  }
  return result;
}

function printAddresses() {
  console.log(`本机地址：http://127.0.0.1:${port}/`);
  const interfaces = lanInterfaces();
  for (const entry of interfaces) console.log(`局域网地址（${entry.name}）：https://${entry.address}:${port}/`);
  if (!interfaces.length) console.log('没有找到局域网 IPv4 地址，请检查网络连接。');
  else console.log('局域网使用自签名证书，首次访问时请在浏览器警告页选择“高级”并继续。');
}

function openBrowser() {
  if (process.argv.includes('--no-open') || process.env.CENTIPEDE_PREVIEW_NO_OPEN === '1' || process.platform !== 'win32') return;
  const child = spawn('rundll32.exe', ['url.dll,FileProtocolHandler', `http://127.0.0.1:${port}/`], {
    detached:true, stdio:'ignore', windowsHide:true
  });
  child.on('error', () => console.log('无法自动打开浏览器，请手动访问上面的本机地址。'));
  child.unref();
}

function requestLocal(method, route, headers = {}, targetPort = port) {
  return new Promise((resolve, reject) => {
    const req = http.request({host:'127.0.0.1', port:targetPort, method, path:route, headers, timeout:3000}, res => {
      let body = '';
      res.setEncoding('utf8');
      res.on('data', chunk => { body += chunk; if (body.length > 4096) req.destroy(new Error('Unexpected response')); });
      res.on('end', () => resolve({status:res.statusCode, body}));
    });
    req.on('timeout', () => req.destroy(new Error('Timed out')));
    req.on('error', reject);
    req.end();
  });
}

function probePort(targetPort = port) {
  return new Promise((resolve, reject) => {
    const socket = net.createConnection({host:'127.0.0.1', port:targetPort});
    socket.setTimeout(1500);
    socket.once('connect', () => { socket.destroy(); resolve(true); });
    socket.once('timeout', () => socket.destroy(new Error('端口检查超时')));
    socket.once('error', error => error.code === 'ECONNREFUSED' ? resolve(false) : reject(error));
  });
}

function windowsListeners(targetPort = port) {
  return new Promise((resolve, reject) => {
    execFile('netstat.exe', ['-ano','-p','TCP'], {timeout:5000, windowsHide:true}, (error, output) => {
      if (error) { reject(error); return; }
      const listeners = [];
      for (const line of output.split(/\r?\n/)) {
        const parts = line.trim().split(/\s+/);
        if (parts[0] === 'TCP' && parts[1]?.endsWith(`:${targetPort}`) && parts[3] === 'LISTENING') {
          listeners.push({address:parts[1], pid:Number(parts[4])});
        }
      }
      resolve(listeners);
    });
  });
}

async function reuseOrReportConflict() {
  try {
    const result = await requestLocal('GET', healthPath);
    const active = JSON.parse(result.body);
    if (result.status !== 200 || active.service !== serviceName || active.packageId !== packageId) throw new Error('not this preview');
    console.log('此游戏的服务已经运行，继续使用原服务。');
    printAddresses();
    openBrowser();
  } catch (_) {
    console.error(`端口 ${port} 已被其他程序或旧版预览占用。请先关闭占用该端口的程序；不会终止或覆盖现有服务。`);
    process.exitCode = 1;
  }
}

function readOwnedJson(file) {
  try {
    const stat = fs.lstatSync(file);
    if (!stat.isFile() || stat.isSymbolicLink()) return null;
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (_) { return null; }
}

function existsIncludingLink(file) {
  try { fs.lstatSync(file); return true; }
  catch (error) { if (error.code === 'ENOENT') return false; throw error; }
}

function readState() {
  const state = readOwnedJson(statePath);
  if (!state || ![serviceName,previousService].includes(state.service) || state.packageId !== packageId || !/^[0-9a-f]{64}$/.test(state.token)) return null;
  if (state.port === undefined) state.port = 8765;
  if (!Number.isInteger(state.port) || state.port < 1 || state.port > 65535) return null;
  return state;
}

async function stopServer() {
  const state = readState();
  if (!state) { console.log('没有找到此目录启动的局域网服务。'); return; }
  try {
    const health = await requestLocal('GET', healthPath, {}, state.port);
    const active = JSON.parse(health.body);
    if (health.status !== 200 || active.service !== state.service || active.packageId !== packageId) throw new Error('端口上的服务不是此游戏的预览服务');
    const result = await requestLocal('POST', stopPath, {'X-Centipede-Token':state.token}, state.port);
    if (result.status !== 200) throw new Error(`服务拒绝停止请求 (${result.status})`);
    const deadline = Date.now() + 5000;
    while (await probePort(state.port)) {
      if (Date.now() >= deadline) throw new Error('服务未能及时退出');
      await new Promise(resolve => setTimeout(resolve, 100));
    }
    console.log('局域网体验服务已关闭。');
  } catch (error) {
    console.error(`未能关闭服务：${error.message}。没有终止其他程序。`);
    process.exitCode = 1;
  }
}

async function acquireStartLock() {
  const token = crypto.randomBytes(16).toString('hex');
  const deadline = Date.now() + 15000;
  while (true) {
    try {
      const descriptor = fs.openSync(lockPath, 'wx', 0o600);
      try { fs.writeFileSync(descriptor, JSON.stringify({service:serviceName, packageId, pid:process.pid, token, created:Date.now()})); }
      finally { fs.closeSync(descriptor); }
      const release = () => {
        const lock = readOwnedJson(lockPath);
        if (lock && lock.service === serviceName && lock.packageId === packageId && lock.pid === process.pid && lock.token === token) {
          try { fs.unlinkSync(lockPath); } catch (_) {}
        }
      };
      process.once('exit', release);
      return release;
    } catch (error) {
      if (error.code !== 'EEXIST') throw error;
      const lock = readOwnedJson(lockPath);
      if (lock && lock.service === serviceName && lock.packageId === packageId && Number.isInteger(lock.pid) && Date.now() - Number(lock.created) > 15000) {
        let alive = true;
        try { process.kill(lock.pid, 0); } catch (checkError) { if (checkError.code === 'ESRCH') alive = false; }
        if (!alive) {
          const current = readOwnedJson(lockPath);
          if (current && current.token === lock.token && current.pid === lock.pid) {
            try { fs.unlinkSync(lockPath); } catch (_) {}
            continue;
          }
        }
      }
      if (Date.now() >= deadline) throw new Error('另一个启动操作尚未完成，请稍后重试');
      await new Promise(resolve => setTimeout(resolve, 200));
    }
  }
}

function ensureCertificate() {
  const addresses = [...new Set(['127.0.0.1', ...lanInterfaces().map(item => item.address)])].sort();
  const saved = readOwnedJson(tlsPath);
  if (existsIncludingLink(tlsPath) && (!saved || saved.owner !== tlsOwner)) throw new Error('证书文件不是本程序创建的文件');
  if (saved) {
    try {
      const certificate = new crypto.X509Certificate(saved.certificate);
      const fromKey = crypto.createPublicKey(crypto.createPrivateKey(saved.privateKey)).export({type:'spki',format:'der'});
      const fromCert = certificate.publicKey.export({type:'spki',format:'der'});
      if (fromKey.equals(fromCert) && Date.parse(certificate.validTo) > Date.now() + 30*86400000 && certificate.checkHost('localhost') && addresses.every(ip => certificate.checkIP(ip))) {
        return {key:saved.privateKey, cert:saved.certificate};
      }
    } catch (_) { /* Regenerate a damaged or out-of-date certificate owned by this program. */ }
  }
  console.log('正在生成局域网 HTTPS 证书……');
  const suffix = `${process.pid}-${crypto.randomBytes(6).toString('hex')}`;
  const keyTemp = path.join(root, `.centipede-preview-${suffix}.key.tmp`);
  const certTemp = path.join(root, `.centipede-preview-${suffix}.cert.tmp`);
  const jsonTemp = path.join(root, `.centipede-preview-${suffix}.json.tmp`);
  try {
    const san = ['DNS:localhost', ...addresses.map(ip => `IP:${ip}`)].join(',');
    execFileSync(process.platform === 'win32' ? 'openssl.exe' : 'openssl', [
      'req','-x509','-newkey','rsa:2048','-nodes','-keyout',keyTemp,'-out',certTemp,
      '-days','365','-sha256','-subj','/CN=Centipede-LAN-Preview',
      '-addext',`subjectAltName=${san}`,'-addext','extendedKeyUsage=serverAuth'
    ], {windowsHide:true, timeout:20000, stdio:'pipe'});
    const record = {owner:tlsOwner, privateKey:fs.readFileSync(keyTemp,'utf8'), certificate:fs.readFileSync(certTemp,'utf8')};
    fs.writeFileSync(jsonTemp, JSON.stringify(record), {mode:0o600, flag:'wx'});
    fs.renameSync(jsonTemp, tlsPath);
    return {key:record.privateKey, cert:record.certificate};
  } catch (error) {
    throw new Error(`无法生成局域网证书（需要 OpenSSL）：${error.message}`);
  } finally {
    for (const file of [keyTemp,certTemp,jsonTemp]) { try { fs.unlinkSync(file); } catch (_) {} }
  }
}

function loopback(address) {
  return address === '127.0.0.1' || address === '::1' || address === '::ffff:127.0.0.1';
}

async function startServer() {
  let releaseLock;
  try {
    releaseLock = await acquireStartLock();
    const previous = readState();
    if (previous && previous.port !== port) {
      if (process.platform === 'win32') {
        const listeners = await windowsListeners(previous.port);
        if (listeners.some(item => item.pid === previous.pid)) throw new Error(`旧版游戏服务仍在端口 ${previous.port} 运行，请先双击“关闭服务器.cmd”`);
      } else {
        try {
          const health = await requestLocal('GET', healthPath, {}, previous.port);
          const active = JSON.parse(health.body);
          if (health.status === 200 && active.service === previous.service && active.packageId === packageId) throw new Error(`旧版游戏服务仍在端口 ${previous.port} 运行，请先关闭`);
        } catch (error) {
          if (error.message.includes('旧版游戏服务仍在')) throw error;
          if (error.code !== 'ECONNREFUSED' && !(error instanceof SyntaxError)) throw error;
        }
      }
    }
    const occupied = process.platform === 'win32' ? (await windowsListeners()).length > 0 : await probePort();
    if (occupied) { releaseLock(); await reuseOrReportConflict(); return; }
    const tlsOptions = ensureCertificate();
    const token = crypto.randomBytes(32).toString('hex');
    const sockets = new Set();
    let shuttingDown = false;
    let ready = false;
    const cleanup = () => {
      const state = readState();
      if (state && state.service === serviceName && state.token === token && state.pid === process.pid) {
        try { fs.unlinkSync(statePath); } catch (_) {}
      }
      releaseLock();
    };

    function handler(request, response) {
      let pathname;
      try { pathname = decodeURIComponent(new URL(request.url, 'http://localhost').pathname); }
      catch (_) { response.writeHead(400); response.end(); return; }
      if (pathname === healthPath && request.method === 'GET') {
        response.writeHead(ready ? 200 : 503, {'Content-Type':'application/json', 'Cache-Control':'no-store'});
        response.end(JSON.stringify({service:serviceName, packageId}));
        return;
      }
      if (pathname === stopPath && request.method === 'POST') {
        const supplied = request.headers['x-centipede-token'];
        const valid = typeof supplied === 'string' && /^[0-9a-f]{64}$/.test(supplied) && crypto.timingSafeEqual(Buffer.from(supplied), Buffer.from(token));
        if (!loopback(request.socket.remoteAddress) || !valid) { response.writeHead(403); response.end(); return; }
        response.writeHead(200, {'Content-Type':'text/plain; charset=utf-8'});
        response.end('OK', () => shutdown());
        return;
      }
      if (request.method !== 'GET' && request.method !== 'HEAD') { response.writeHead(405); response.end(); return; }
      if (!request.socket.encrypted && !loopback(request.socket.remoteAddress)) {
        const addresses = lanInterfaces().map(item => item.address);
        const requestedHost = (request.headers.host || '').split(':')[0];
        const target = addresses.includes(requestedHost) ? requestedHost : addresses[0];
        if (!target) { response.writeHead(503); response.end(); return; }
        response.writeHead(307, {'Location':`https://${target}:${port}${request.url}`, 'Cache-Control':'no-store'});
        response.end();
        return;
      }
      const name = pathname === '/' ? 'index.html' : pathname.slice(1);
      if (!allowedFiles.has(name)) { response.writeHead(404); response.end(); return; }
      const file = path.join(root, name);
      fs.lstat(file, (error, stat) => {
        if (error || !stat.isFile() || stat.isSymbolicLink()) { response.writeHead(404); response.end(); return; }
        response.writeHead(200, {
          'Content-Type':mime[path.extname(name).toLowerCase()] || 'application/octet-stream',
          'Content-Length':stat.size, 'Cache-Control':'no-cache'
        });
        if (request.method === 'HEAD') response.end();
        else fs.createReadStream(file).on('error', () => response.destroy()).pipe(response);
      });
    }

    const plainServer = http.createServer(handler);
    const secureServer = https.createServer(tlsOptions, handler);
    secureServer.on('tlsClientError', () => {});
    const server = net.createServer({pauseOnConnect:true}, socket => {
      sockets.add(socket);
      socket.on('close', () => sockets.delete(socket));
      socket.on('error', () => {});
      socket.setTimeout(10000, () => socket.destroy());
      socket.once('data', first => {
        socket.setTimeout(0);
        socket.pause();
        if (first[0] === 22) {
          // TLS reads through a Duplex so the already-read ClientHello is replayed
          // to Node's TLS implementation before subsequent network data.
          const bridge = new Duplex({
            read() { socket.resume(); },
            write(chunk, encoding, callback) { socket.write(chunk, encoding, callback); },
            final(callback) { socket.end(callback); },
            destroy(error, callback) { socket.destroy(); callback(error); }
          });
          for (const property of ['remoteAddress','remotePort','localAddress','localPort']) {
            Object.defineProperty(bridge, property, {get:() => socket[property]});
          }
          for (const method of ['setTimeout','setNoDelay','setKeepAlive']) {
            bridge[method] = (...args) => { socket[method](...args); return bridge; };
          }
          socket.on('data', chunk => { if (!bridge.destroyed && !bridge.push(chunk)) socket.pause(); });
          socket.on('end', () => bridge.push(null));
          socket.on('error', error => bridge.destroy(error));
          socket.on('close', () => bridge.destroy());
          secureServer.emit('connection', bridge);
          bridge.push(first);
        } else {
          socket.unshift(first);
          plainServer.emit('connection', socket);
        }
        socket.resume();
      });
      socket.resume();
    });

    function shutdown() {
      if (shuttingDown) return;
      shuttingDown = true;
      if (server.listening) server.close(cleanup); else cleanup();
      const timer = setTimeout(() => { for (const socket of sockets) socket.destroy(); }, 1500);
      timer.unref();
    }

    process.on('exit', cleanup);
    process.on('SIGINT', shutdown);
    process.on('SIGTERM', shutdown);
    server.on('error', async error => {
      releaseLock();
      if (error.code === 'EADDRINUSE') await reuseOrReportConflict();
      else { console.error(`无法启动服务：${error.message}`); process.exitCode = 1; }
    });
    server.listen(port, '0.0.0.0', async () => {
      try {
        if (process.platform === 'win32') {
          const listeners = await windowsListeners();
          if (!listeners.some(item => item.pid === process.pid) || listeners.some(item => item.pid !== process.pid)) throw new Error('端口被其他程序同时占用');
        }
        if (existsIncludingLink(statePath) && !readState()) throw new Error('服务状态文件不是本程序创建的文件');
        fs.writeFileSync(statePath, JSON.stringify({service:serviceName, packageId, port, pid:process.pid, token}), {mode:0o600});
        ready = true;
        releaseLock();
      } catch (error) {
        console.error(`无法完成服务启动：${error.message}`);
        process.exitCode = 1;
        shutdown();
        return;
      }
      console.log('局域网体验服务已启动；重复启动会继续使用此服务。');
      printAddresses();
      console.log('保持此窗口打开；也可双击“关闭服务器.cmd”停止。');
      openBrowser();
    });
  } catch (error) {
    if (releaseLock) releaseLock();
    console.error(`无法启动服务：${error.message}`);
    process.exitCode = 1;
  }
}

if (process.argv[2] === 'stop') stopServer();
else startServer();
