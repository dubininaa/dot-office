from pathlib import Path
import struct
def chunk(tag, data):
    return tag.encode('ascii') + struct.pack('>I',len(data)+8) + data
parts = []
for size, tags in [(16,['icp4','ic11']),(32,['icp5','ic12']),(128,['ic07','ic13']),(256,['ic08','ic14']),(512,['ic09','ic10'])]:
    for tag, suffix in zip(tags, ['', '@2x']):
        parts.append(chunk(tag,Path(f'.build/Dot.iconset/icon_{size}x{size}{suffix}.png').read_bytes()))
Path('.build/Dot.icns').write_bytes(chunk('icns',b''.join(parts)))
