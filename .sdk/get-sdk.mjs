// Flutter SDK 下载+校验+解压（Node OpenSSL TLS，绕开 schannel 凭据问题）
import fs from 'node:fs';
import crypto from 'node:crypto';
import { pipeline } from 'node:stream/promises';
import { spawnSync } from 'node:child_process';

const URL = 'https://storage.flutter-io.cn/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.3-stable.zip';
const SHA = '83e0f5179acbef95a2f01db609753820296834fb7b4e15907a425726fb9963b3';
const ZIP = '.sdk/flutter.zip';

fs.mkdirSync('.sdk', { recursive: true });
console.log('downloading', URL);
const res = await fetch(URL, { redirect: 'follow' });
if (!res.ok) { console.error('HTTP', res.status); process.exit(1); }
const hash = crypto.createHash('sha256');
const out = fs.createWriteStream(ZIP);
for await (const chunk of res.body) { hash.update(chunk); out.write(chunk); }
await new Promise((r, j) => { out.end(r); out.on('error', j); });
const digest = hash.digest('hex');
if (digest !== SHA) { console.error('SHA256 MISMATCH', digest); process.exit(2); }
console.log('sha256 ok, extracting...');
const tar = spawnSync('tar', ['-xf', ZIP, '-C', '.sdk'], { stdio: 'inherit' });
if (tar.status !== 0) process.exit(3);
fs.rmSync(ZIP);
const env = { ...process.env, PUB_HOSTED_URL: 'https://pub.flutter-io.cn', FLUTTER_STORAGE_BASE_URL: 'https://storage.flutter-io.cn' };
const ver = spawnSync('.sdk\\flutter\\bin\\flutter.bat', ['--version'], { stdio: 'inherit', env, shell: true });
if (ver.status !== 0) process.exit(4);
spawnSync('.sdk\\flutter\\bin\\flutter.bat', ['config', '--no-analytics'], { stdio: 'inherit', env, shell: true });
console.log('SDK_READY');
