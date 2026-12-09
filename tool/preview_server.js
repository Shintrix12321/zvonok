// Сервер «Звонка»: раздаёт web-версию, проксирует сайт колледжа
// и следит за расписанием групп — чтобы присылать push-уведомления
// даже когда приложение закрыто (телефон, браузер, PWA на iPhone).
//
// Запуск: node tool/preview_server.js build/web 8123
const http = require('http');
const fs = require('fs');
const path = require('path');
let WebSocketServer = null;
try {
  ({ WebSocketServer } = require('ws'));
} catch (_) {
  console.log('Пакет ws не установлен — живые события отключены (npm i ws).');
}

const root = process.argv[2] || path.join(__dirname, '..', 'build', 'web');
const port = Number(process.argv[3] || 8123);
const publicUrl = process.env.ZVONOK_URL || `http://localhost:${port}`;

// VAPID-ключи для Web Push. На проде подставь свои (web-push generate-vapid-keys).
const VAPID_PUBLIC = process.env.ZVONOK_VAPID_PUBLIC || '';
const VAPID_PRIVATE = process.env.ZVONOK_VAPID_PRIVATE || '';

const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.webp': 'image/webp',
  '.ico': 'image/x-icon',
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.map': 'application/json; charset=utf-8',
};

// ---------------------------------------------------------------- данные
const dataDir = path.join(__dirname, '..', 'data');
const stateFile = path.join(dataDir, 'state.json');
fs.mkdirSync(dataDir, { recursive: true });

let state = { groups: {}, subscriptions: [] };
try {
  state = { ...state, ...JSON.parse(fs.readFileSync(stateFile, 'utf8')) };
} catch (_) {
  // Первый запуск.
}

let saveTimer = null;
function save() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => {
    fs.writeFileSync(stateFile, JSON.stringify(state, null, 2), 'utf8');
  }, 300);
}

function readJson(req) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.on('data', (chunk) => {
      body += chunk;
      if (body.length > 200000) {
        reject(new Error('too large'));
        req.destroy();
      }
    });
    req.on('end', () => {
      try {
        resolve(body ? JSON.parse(body) : {});
      } catch (error) {
        reject(error);
      }
    });
    req.on('error', reject);
  });
}

function sendJson(res, status, data) {
  res.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'access-control-allow-origin': '*',
    'cache-control': 'no-store',
  });
  res.end(JSON.stringify(data));
}

// ------------------------------------------------------- опрос расписания
const ishnk = (pathname) =>
  new Promise((resolve, reject) => {
    const request = http.request(
      {
        hostname: 'www.ishnk.ru',
        port: 80,
        path: pathname,
        method: 'GET',
        headers: { accept: 'text/html', 'user-agent': 'Zvonok/0.1' },
      },
      (response) => {
        const chunks = [];
        response.on('data', (chunk) => chunks.push(chunk));
        response.on('end', () =>
          resolve(Buffer.concat(chunks).toString('utf8')),
        );
      },
    );
    request.setTimeout(20000, () => request.destroy(new Error('timeout')));
    request.on('error', reject);
    request.end();
  });

function dateOnly(date) {
  const pad = (value) => String(value).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

/** Считает «отпечаток» расписания: пары, аудитории и преподаватели. */
function fingerprint(html) {
  const cards = html.split('class="card myCard"').slice(1);
  return cards
    .map((card) =>
      card
        .replace(/<[^>]+>/g, ' ')
        .replace(/&nbsp;/g, ' ')
        .replace(/\s+/g, ' ')
        .trim(),
    )
    .join(' | ')
    .slice(0, 4000);
}

async function checkGroup(groupId) {
  const today = new Date();
  const html = await ishnk(`/2025/site/schedule/group/${groupId}/${dateOnly(today)}`);
  const print = fingerprint(html);
  const empty =
    /не опубликовано/i.test(html) ||
    /Страничка не найдена/i.test(html) ||
    print.length < 20;
  const previous = state.groups[groupId];
  const changed = !previous || previous.print !== print;
  state.groups[groupId] = {
    print,
    empty,
    checkedAt: today.toISOString(),
    name: previous?.name || `Группа ${groupId}`,
  };
  save();
  return { changed, empty, first: !previous };
}

let wsClients = new Set();

function broadcast(payload) {
  const text = JSON.stringify(payload);
  for (const client of wsClients) {
    try {
      client.send(text);
    } catch (_) {
      wsClients.delete(client);
    }
  }
}

async function pollLoop() {
  const groups = Object.keys(state.groups);
  for (const groupId of groups) {
    try {
      const result = await checkGroup(groupId);
      if (result.changed && !result.empty) {
        broadcast({
          type: 'schedule',
          group: state.groups[groupId].name,
          first: result.first,
        });
        console.log(`Новое расписание: ${state.groups[groupId].name}`);
      }
    } catch (error) {
      console.log(`Группа ${groupId}: ${error.message}`);
    }
    await new Promise((resolve) => setTimeout(resolve, 1500));
  }
  setTimeout(pollLoop, 60 * 1000);
}

// ------------------------------------------------------------------ сервер
const server = http.createServer(async (req, res) => {
  const parsed = new URL(req.url || '/', `http://localhost:${port}`);
  const url = decodeURIComponent(parsed.pathname);

  // API «Звонка».
  if (url === '/api/vapid') {
    sendJson(res, 200, { key: VAPID_PUBLIC });
    return;
  }
  if (url === '/api/status') {
    sendJson(res, 200, {
      ok: true,
      push: Boolean(VAPID_PUBLIC),
      groups: Object.keys(state.groups).length,
      subscriptions: state.subscriptions.length,
      url: publicUrl,
    });
    return;
  }
  if (url === '/api/watch' && req.method === 'POST') {
    try {
      const body = await readJson(req);
      const id = String(body.groupId || '');
      if (!/^\d+$/.test(id)) {
        sendJson(res, 400, { error: 'bad group' });
        return;
      }
      const isNew = !state.groups[id];
      if (isNew) {
        state.groups[id] = { name: body.name || id, print: '' };
      } else if (body.name) {
        state.groups[id].name = body.name;
      }
      save();
      const result = await checkGroup(id);
      sendJson(res, 200, { ok: true, ...result });
    } catch (error) {
      sendJson(res, 400, { error: error.message });
    }
    return;
  }
  if (url === '/api/subscribe' && req.method === 'POST') {
    try {
      const body = await readJson(req);
      if (!body || !body.endpoint) {
        sendJson(res, 400, { error: 'no endpoint' });
        return;
      }
      const exists = state.subscriptions.some(
        (item) => item.endpoint === body.endpoint,
      );
      if (!exists) state.subscriptions.push(body);
      save();
      sendJson(res, 200, { ok: true, count: state.subscriptions.length });
    } catch (error) {
      sendJson(res, 400, { error: error.message });
    }
    return;
  }

  // Прокси сайта колледжа (обходим CORS и HTTP).
  if (url.startsWith('/api/ishnk/')) {
    const targetPath = '/2025' + url.slice('/api/ishnk'.length) + parsed.search;
    const proxy = http.request(
      {
        hostname: 'www.ishnk.ru',
        port: 80,
        path: targetPath,
        method: req.method,
        headers: {
          ...req.headers,
          host: 'www.ishnk.ru',
          'x-requested-with': 'XMLHttpRequest',
        },
      },
      (upstream) => {
        res.writeHead(upstream.statusCode || 502, {
          ...upstream.headers,
          'access-control-allow-origin': '*',
          'cache-control': 'no-store',
        });
        upstream.pipe(res);
      },
    );
    proxy.on('error', (error) => {
      res.writeHead(502, { 'content-type': 'text/plain; charset=utf-8' });
      res.end('Сайт колледжа недоступен: ' + error.message);
    });
    req.pipe(proxy);
    return;
  }

  // Статика web-версии.
  let file = path.join(root, url === '/' ? '/index.html' : url);
  if (!file.startsWith(root)) {
    res.writeHead(403);
    res.end('403');
    return;
  }
  if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) {
    file = path.join(root, 'index.html');
  }
  fs.readFile(file, (error, data) => {
    if (error) {
      res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' });
      res.end('404');
      return;
    }
    const ext = path.extname(file).toLowerCase();
    res.writeHead(200, {
      'content-type': types[ext] || 'application/octet-stream',
      'cache-control': 'no-store',
    });
    res.end(data);
  });
});

// Живые уведомления, пока открыта вкладка (без push-сервера).
if (WebSocketServer) {
  const wss = new WebSocketServer({ server, path: '/api/ws' });
  wss.on('connection', (socket) => {
    wsClients.add(socket);
    socket.on('close', () => wsClients.delete(socket));
  });
}

server.listen(port, () => {
  console.log(`Звонок: ${publicUrl}`);
  console.log(
    VAPID_PUBLIC
      ? 'Web Push включён'
      : 'Web Push выключен (нет ZVONOK_VAPID_PUBLIC)',
  );
  setTimeout(pollLoop, 5000);
});
