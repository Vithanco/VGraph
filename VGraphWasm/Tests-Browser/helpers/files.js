// Files made here, so that a test can say what is in them.

import { deflateSync, deflateRawSync, crc32 } from 'node:zlib';

// Noise, so that `bytes` is about how large the file gets.
export function png(width, height, noisy = false) {
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type), data]);
    const length = Buffer.alloc(4);
    length.writeUInt32BE(data.length);
    const crc = Buffer.alloc(4);
    crc.writeUInt32BE(crc32(body));
    return Buffer.concat([length, body, crc]);
  };
  const header = Buffer.from([0, 0, 0, 0, 0, 0, 0, 0, 8, 2, 0, 0, 0]);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  let seed = 1;
  const rows = Buffer.alloc(height * (width * 3 + 1));
  if (noisy) for (let i = 0; i < rows.length; i++) rows[i] = i % (width * 3 + 1) ? (seed = (seed * 48271) % 2147483647) & 255 : 0;
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk('IHDR', header), chunk('IDAT', deflateSync(rows)), chunk('IEND', Buffer.alloc(0)),
  ]);
}

// Compressed, as Finder and `zip` do it and VGraph does not.
export function zip(files) {
  const number = (value, count) => Buffer.from(Array.from({ length: count }, (_, i) => Math.floor(value / 256 ** i) & 255));
  const parts = [];
  const directory = [];
  let start = 0;
  for (const [path, content] of Object.entries(files)) {
    const contents = Buffer.from(content);
    const packed = deflateRawSync(contents);
    const common = Buffer.concat([
      number(20, 2), number(0x0800, 2), number(8, 2), number(0x210000, 4), number(crc32(contents), 4),
      number(packed.length, 4), number(contents.length, 4), number(Buffer.byteLength(path), 2), number(0, 2),
    ]);
    const file = Buffer.concat([number(0x04034b50, 4), common, Buffer.from(path), packed]);
    directory.push(number(0x02014b50, 4), number(20, 2), common, Buffer.alloc(10), number(start, 4), Buffer.from(path));
    parts.push(file);
    start += file.length;
  }
  const entries = Buffer.concat(directory);
  const count = number(Object.keys(files).length, 2);
  return Buffer.concat([...parts, entries, number(0x06054b50, 4), Buffer.alloc(4), count, count, number(entries.length, 4), number(start, 4), Buffer.alloc(2)]);
}
