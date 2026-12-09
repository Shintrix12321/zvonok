// Ключи для Web Push (VAPID). Их можно сгенерировать один раз
// и держать в секрете. Публичный ключ отдаётся в /api/vapid.
// Чтобы включить push: node tool/generate_vapid.js > tool/vapid.json
// и передать ZVONOK_VAPID_PUBLIC / ZVONOK_VAPID_PRIVATE при запуске сервера.
const crypto = require('crypto');

const { privateKey, publicKey } = crypto.generateKeyPairSync('ec', {
  namedCurve: 'prime256v1',
});

const raw = publicKey.export({ format: 'der', type: 'spki' });
// Последние 65 байт DER — несжатая точка (0x04 || X || Y).
const point = raw.subarray(raw.length - 65);
const base64 = (buffer) => buffer.toString('base64url');

const privateJwk = privateKey.export({ format: 'jwk' });

console.log(
  JSON.stringify(
    {
      publicKey: base64(point),
      privateKey: privateJwk.d,
      x: privateJwk.x,
      y: privateJwk.y,
    },
    null,
    2,
  ),
);
