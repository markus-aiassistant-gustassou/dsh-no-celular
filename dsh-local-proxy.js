// Proxy local do DSH para o celular.
// Escuta em 127.0.0.1:3080 e encaminha para o DSH Web em 127.0.0.1:3079.
// Cuida sozinho da sessão (token do log) e aceita a navegação aberta por outro app.
'use strict';

const fs = require('fs');
const http = require('http');

const BASE = '/data/data/com.termux/files/home';
const WEB_LOG = BASE + '/dsh-web.log';
const DSH_HOST = '127.0.0.1';
const DSH_PORT = 3079;
const PROXY_PORT = 3080;
const PUBLIC_AUTHORITY = '127.0.0.1:' + PROXY_PORT;

let sessionCookie = null;
let sessionBusy = null;

function log(...args) {
  console.log(new Date().toISOString(), ...args);
}

function readToken() {
  const text = fs.readFileSync(WEB_LOG, 'utf8');
  const matches = [...text.matchAll(/http:\/\/127\.0\.0\.1:\d+\/\?token=([A-Za-z0-9._~-]+)/g)];
  if (matches.length === 0) throw new Error('token não encontrado em ' + WEB_LOG);
  return matches[matches.length - 1][1];
}

function acquireSession() {
  return new Promise((resolve, reject) => {
    let token;
    try {
      token = readToken();
    } catch (error) {
      reject(error);
      return;
    }
    const req = http.request({
      host: DSH_HOST,
      port: DSH_PORT,
      path: '/?token=' + encodeURIComponent(token),
      method: 'GET',
      headers: { host: PUBLIC_AUTHORITY },
    }, (res) => {
      const cookies = res.headers['set-cookie'] || [];
      res.resume();
      const cookie = cookies.map((value) => String(value).split(';')[0])
        .find((value) => value.startsWith('dsh-auth-'));
      if (cookie && (res.statusCode === 200 || res.statusCode === 303 || res.statusCode === 302)) {
        sessionCookie = cookie;
        resolve(cookie);
      } else {
        reject(new Error('troca de token recusada: HTTP ' + res.statusCode + (cookie ? '' : ' sem cookie')));
      }
    });
    req.on('error', reject);
    req.setTimeout(10000, () => req.destroy(new Error('tempo esgotado ao trocar o token')));
    req.end();
  });
}

async function ensureSession() {
  if (sessionCookie) return sessionCookie;
  if (!sessionBusy) {
    sessionBusy = acquireSession().finally(() => { sessionBusy = null; });
  }
  return sessionBusy;
}

function forwardHeaders(req, cookie, forUpgrade) {
  const headers = {};
  for (const [name, value] of Object.entries(req.headers)) {
    const lower = name.toLowerCase();
    if (lower === 'host' || lower === 'cookie') continue;
    if (!forUpgrade && (lower === 'connection' || lower === 'keep-alive' || lower === 'proxy-connection')) continue;
    headers[lower] = value;
  }
  headers.host = PUBLIC_AUTHORITY;
  headers.cookie = cookie;
  // O DSH recusa qualquer requisição marcada como cross-site. Quando o
  // navegador é aberto a partir de outro app (Termux, por exemplo), o Chrome
  // marca a navegação assim; removemos essa marca antes de repassar.
  if (headers['sec-fetch-site'] === 'cross-site') delete headers['sec-fetch-site'];
  return headers;
}

const server = http.createServer(async (req, res) => {
  try {
    const cookie = await ensureSession();
    const headers = forwardHeaders(req, cookie, false);
    const upstream = http.request({
      host: DSH_HOST,
      port: DSH_PORT,
      path: req.url,
      method: req.method,
      headers,
    }, (upRes) => {
      if (upRes.statusCode === 401 && (req.method === 'GET' || req.method === 'HEAD')) {
        upRes.resume();
        sessionCookie = null;
        ensureSession().then((newCookie) => {
          const retry = http.request({
            host: DSH_HOST,
            port: DSH_PORT,
            path: req.url,
            method: req.method,
            headers: forwardHeaders(req, newCookie, false),
          }, (retryRes) => {
            const outHeaders = { ...retryRes.headers };
            delete outHeaders['set-cookie'];
            res.writeHead(retryRes.statusCode, retryRes.statusMessage, outHeaders);
            retryRes.pipe(res);
          });
          retry.on('error', (error) => {
            log('erro na nova tentativa:', error.message);
            if (!res.headersSent) { res.writeHead(502); res.end('erro ao falar com o DSH'); } else res.destroy();
          });
          retry.end();
        }).catch((error) => {
          log('erro ao renovar sessão:', error.message);
          if (!res.headersSent) { res.writeHead(502); res.end('erro ao renovar a sessão do DSH'); }
        });
        return;
      }
      const outHeaders = { ...upRes.headers };
      delete outHeaders['set-cookie'];
      res.writeHead(upRes.statusCode, upRes.statusMessage, outHeaders);
      upRes.pipe(res);
    });
    upstream.on('error', (error) => {
      log('erro no pedido', req.method, req.url, error.message);
      if (!res.headersSent) { res.writeHead(502); res.end('erro ao falar com o DSH'); }
      else res.destroy();
    });
    if (req.method === 'GET' || req.method === 'HEAD') upstream.end();
    else req.pipe(upstream);
  } catch (error) {
    log('erro no proxy:', error.message);
    if (!res.headersSent) { res.writeHead(502); res.end('erro no proxy local do DSH'); }
    else res.destroy();
  }
});

server.on('upgrade', (req, clientSocket, head) => {
  ensureSession().then((cookie) => {
    const headers = forwardHeaders(req, cookie, true);
    const upstream = http.request({
      host: DSH_HOST,
      port: DSH_PORT,
      path: req.url,
      method: 'GET',
      headers,
    });
    upstream.on('upgrade', (upRes, upSocket, upHead) => {
      let responseHead = 'HTTP/1.1 ' + upRes.statusCode + ' ' + (upRes.statusMessage || 'Switching Protocols') + '\r\n';
      for (let i = 0; i < upRes.rawHeaders.length; i += 2) {
        responseHead += upRes.rawHeaders[i] + ': ' + upRes.rawHeaders[i + 1] + '\r\n';
      }
      responseHead += '\r\n';
      clientSocket.write(responseHead);
      if (upHead && upHead.length > 0) clientSocket.write(upHead);
      if (head && head.length > 0) upSocket.write(head);
      upSocket.on('error', () => clientSocket.destroy());
      clientSocket.on('error', () => upSocket.destroy());
      upSocket.on('close', () => clientSocket.destroy());
      clientSocket.on('close', () => upSocket.destroy());
      upSocket.pipe(clientSocket);
      clientSocket.pipe(upSocket);
    });
    upstream.on('response', (upRes) => {
      let body = '';
      upRes.on('data', (chunk) => { body += chunk; });
      upRes.on('end', () => {
        if (!clientSocket.destroyed) {
          clientSocket.end('HTTP/1.1 ' + upRes.statusCode + ' ' + (upRes.statusMessage || 'Erro') + '\r\nConnection: close\r\n\r\n' + body);
        }
      });
    });
    upstream.on('error', (error) => {
      log('erro no upgrade:', error.message);
      if (!clientSocket.destroyed) clientSocket.end('HTTP/1.1 502 Bad Gateway\r\nConnection: close\r\n\r\n');
    });
    upstream.end();
  }).catch((error) => {
    log('erro ao preparar upgrade:', error.message);
    if (!clientSocket.destroyed) clientSocket.end('HTTP/1.1 503 Service Unavailable\r\nConnection: close\r\n\r\n');
  });
});

server.requestTimeout = 0;
server.headersTimeout = 60000;
server.keepAliveTimeout = 65000;

server.on('error', (error) => {
  log('proxy não subiu:', error.message);
  process.exit(1);
});

server.listen(PROXY_PORT, '127.0.0.1', () => {
  log('proxy em http://' + PUBLIC_AUTHORITY + '/');
});
