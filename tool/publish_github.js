// Загрузка проекта «Звонок» на GitHub одним запуском.
//
// 1. Создай токен: github.com → Settings → Developer settings →
//    Personal access tokens → Fine-grained tokens → Generate new token.
//    Repository access: All repositories (или выбери свой),
//    Permissions → Contents: Read and write. Скопируй токен.
// 2. В PowerShell:
//      $env:GITHUB_TOKEN = "вставь_токен"
//      node tool/publish_github.js
// 3. Скрипт создаст репозиторий `zvonok`, загрузит файлы и выведет ссылку.

const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const token = process.env.GITHUB_TOKEN || process.argv[2];
const repoName = process.env.GITHUB_REPO || 'zvonok';
const root = path.resolve(__dirname, '..');

if (!token) {
  console.error('Нет токена. Задай $env:GITHUB_TOKEN или передай его аргументом.');
  process.exit(1);
}

const api = 'https://api.github.com';

async function call(method, url, body) {
  const response = await fetch(api + url, {
    method,
    headers: {
      Authorization: `Bearer ${token}`,
      Accept: 'application/vnd.github+json',
      'User-Agent': 'zvonok-publisher',
      'Content-Type': 'application/json',
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await response.text();
  let data = null;
  try {
    data = text ? JSON.parse(text) : null;
  } catch (_) {
    data = text;
  }
  if (!response.ok) {
    const message = data && data.message ? data.message : response.status;
    throw new Error(`${method} ${url}: ${message}`);
  }
  return data;
}

/**
 * Заливает файлы через Contents API: git push требует права «Contents: write»,
 * а у токена только они и есть — это надёжнее и не зависит от git.
 */
async function uploadTree(owner, repo) {
  const skip = new Set(['.git', 'build', '.dart_tool', 'node_modules', 'data', '.gradle']);
  const files = [];
  const walk = (dir) => {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      if (skip.has(entry.name)) continue;
      const full = path.join(dir, entry.name);
      const rel = path.relative(root, full).replace(/\\/g, '/');
      // Workflows загружает сам скрипт через отдельный шаг (нужны права Workflows).
      if (rel.startsWith('.github/workflows/')) continue;
      if (entry.isDirectory()) {
        walk(full);
      } else if (
        entry.name !== 'local.properties' &&
        entry.name !== '.flutter-plugins-dependencies' &&
        !/\.log$/.test(entry.name)
      ) {
        files.push({ full, rel });
      }
    }
  };
  walk(root);
  console.log(`Файлов к загрузке: ${files.length}`);

  for (const file of files) {
    const content = fs.readFileSync(file.full).toString('base64');
    const encodedPath = file.rel.split('/').map(encodeURIComponent).join('/');
    let sha = null;
    try {
      const existing = await call('GET', `/repos/${owner}/${repo}/contents/${encodedPath}`);
      sha = existing && existing.sha ? existing.sha : null;
    } catch (_) {
      sha = null;
    }
    await call('PUT', `/repos/${owner}/${repo}/contents/${encodedPath}`, {
      message: sha ? `Обновление: ${file.rel}` : `Добавление: ${file.rel}`,
      content,
      sha: sha || undefined,
      branch: 'main',
    });
    process.stdout.write('.');
  }
  console.log('\nЗагружено.');
}

function git(args, options = {}) {
  const candidates = [
    'C:\\Program Files\\Git\\cmd\\git.exe',
    'git',
  ];
  let lastError = null;
  for (const candidate of candidates) {
    try {
      return execFileSync(candidate, args, {
        cwd: root,
        encoding: 'utf8',
        stdio: options.inherit ? 'inherit' : 'pipe',
        env: { ...process.env, GIT_TERMINAL_PROMPT: '0' },
      });
    } catch (error) {
      lastError = error;
      if (error.code === 'ENOENT') continue;
      throw error;
    }
  }
  throw lastError;
}

(async () => {
  const user = await call('GET', '/user');
  console.log(`Пользователь: ${user.login}`);

  let repo;
  try {
    repo = await call('GET', `/repos/${user.login}/${repoName}`);
    console.log(`Репозиторий уже есть: ${repo.html_url}`);
  } catch (error) {
    if (!/Not Found/.test(error.message)) throw error;
    repo = await call('POST', '/user/repos', {
      name: repoName,
      description: 'Звонок — расписание колледжа (Flutter, веб, виджеты)',
      private: false,
      has_issues: true,
      auto_init: false,
    });
    console.log(`Создан репозиторий: ${repo.html_url}`);
  }

  try {
    const branch = await call('GET', `/repos/${user.login}/${repoName}/branches/main`);
    if (branch && branch.name === 'main') {
      console.log('Ветка main уже есть — обновляю только изменившиеся файлы.');
    }
  } catch (_) {
    // Первый запуск: ветки ещё нет.
  }
  await uploadTree(user.login, repoName);

  // Workflow-файлы GitHub не даёт менять вместе с остальными файлами.
  const workflows = [
    '.github/workflows/publish.yml',
    '.github/workflows/sync-data.yml',
  ];
  for (const rel of workflows) {
    try {
      let sha;
      try {
        const current = await call(
          'GET',
          `/repos/${user.login}/${repoName}/contents/${rel}`,
        );
        sha = current.sha;
      } catch (_) {
        sha = null;
      }
      const content = fs.readFileSync(path.join(root, rel)).toString('base64');
      await call('PUT', `/repos/${user.login}/${repoName}/contents/${rel}`, {
        message: `Workflow ${path.basename(rel)}`,
        content,
        sha: sha || undefined,
        branch: 'main',
      });
      console.log(`Workflow ${rel} обновлён.`);
    } catch (error) {
      console.log(`Workflow ${rel} не загружен (${error.message}).`);
    }
  }

  // Включаем GitHub Pages из Actions.
  try {
    await call('POST', `/repos/${user.login}/${repoName}/pages`, {
      build_type: 'workflow',
    });
  } catch (error) {
    console.log(`Pages: ${error.message}`);
  }

  const site = `https://${user.login.toLowerCase()}.github.io/${repoName}/`;
  console.log('');
  console.log('Готово. Через 1–2 минуты (вкладка Actions) сайт будет здесь:');
  console.log(site);
})().catch((error) => {
  console.error('Ошибка:', error.message);
  process.exit(1);
});
