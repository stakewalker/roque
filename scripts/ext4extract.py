#!/usr/bin/env python3
"""Le arquivos de imagem ext4 sem root (lib ext4 pura).
Uso:
  ext4extract.py IMG OFFSET_SECTORES ls PREFIXO
  ext4extract.py IMG OFFSET_SECTORES cat CAMINHO
  ext4extract.py IMG OFFSET_SECTORES get DESTINO CAMINHO [CAMINHO...]
  ext4extract.py IMG OFFSET_SECTORES du PREFIXO
"""
import os, sys
import ext4


def walk(vol, path, prefix=''):
    d = vol.root if path == '/' else vol.inode_at(path)
    for e, t in d.opendir():
        n = e.name_str
        if n in ('.', '..'):
            continue
        p = f'{prefix}/{n}'
        yield p, t
        if 'DIR' in str(t):
            try:
                yield from walk(vol, p, p)
            except Exception:
                pass


def resolve(vol, src):
    for _ in range(8):
        o = vol.inode_at(src)
        if hasattr(o, 'readlink'):
            try:
                tgt = o.readlink()
                tgt = tgt.decode() if isinstance(tgt, bytes) else tgt
                if not tgt.startswith('/'):
                    tgt = os.path.dirname(src) + '/' + tgt
                src = tgt
                continue
            except Exception:
                break
        break
    return vol.inode_at(src)


def main():
    img, off, cmd = sys.argv[1], int(sys.argv[2]) * 512, sys.argv[3]
    if cmd == 'ls':
        want = sys.argv[4]
        with open(img, 'rb') as f:
            vol = ext4.Volume(f, offset=off)
            for p, t in walk(vol, '/'):
                if p.startswith(want):
                    print(p)
    elif cmd == 'cat':
        with open(img, 'rb') as f:
            vol = ext4.Volume(f, offset=off)
            sys.stdout.buffer.write(resolve(vol, sys.argv[4]).open().read())
    elif cmd == 'du':
        total, n = 0, 0
        with open(img, 'rb') as f:
            vol = ext4.Volume(f, offset=off)
            for p, t in walk(vol, '/'):
                if p.startswith(sys.argv[4]) and 'LINK' not in str(t) and 'DIR' not in str(t):
                    try:
                        total += vol.inode_at(p).i_size
                        n += 1
                    except Exception:
                        pass
        print(f'{n} files, {total // 1024 // 1024} MiB')
    elif cmd == 'get':
        import shutil
        dstroot = sys.argv[4]
        with open(img, 'rb') as f:
            vol = ext4.Volume(f, offset=off)
            for src in sys.argv[5:]:
                o0 = resolve(vol, src)
                if 'DIR' in type(o0).__name__.upper():
                    for p, t in walk(vol, src, src):
                        if 'DIR' in str(t) or 'LINK' in str(t):
                            continue
                        try:
                            dst = os.path.join(dstroot, p.lstrip('/'))
                            os.makedirs(os.path.dirname(dst), exist_ok=True)
                            with open(dst, 'wb') as out:
                                shutil.copyfileobj(resolve(vol, p).open(), out)
                        except Exception as ex:
                            print('FAIL', p, ex)
                    print('OKDIR', src)
                    continue
                dst = os.path.join(dstroot, src.lstrip('/'))
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                with open(dst, 'wb') as out:
                    shutil.copyfileobj(o0.open(), out)
                print('OK', dst, os.path.getsize(dst))


if __name__ == '__main__':
    main()
