import sys,struct,zlib,hashlib,re
def ff_data(path):
    b=open(path,'rb').read(); assert b[:8]==b'IWffu100'
    return zlib.decompressobj().decompress(b[12:])
def shaders(data):
    """D3D9 SM2/3 bytecode blobs: version token FFFE/FFFF xx yy ... end token 0000FFFF"""
    out=[]
    for m in re.finditer(rb'[\x00\x01\x02\x03][\x02\x03]\xfe\xff|[\x00\x01\x02\x03][\x02\x03]\xff\xff',data):
        s=m.start()
        if s%4: continue
        e=s+4
        while e+4<=len(data):
            tok=struct.unpack_from('<I',data,e)[0]
            if tok==0x0000FFFF: out.append(data[s:e+4]); break
            if (tok&0xFFFF)==0xFFFE:  # comment token, skip
                e+=4+4*((tok>>16)&0x7FFF); continue
            e+=4
            if e-s>200000: break
    return out
def pack_keys(path):
    d=open(path,'rb').read(); n=struct.unpack_from('<I',d,8)[0]
    return set(m.group(0).decode() for m in re.finditer(rb'[0-9a-f]{64}',d[:0x80178]))
if __name__=='__main__':
    keys=set()
    for p in sys.argv[2:]: keys|=pack_keys(p)
    sh={hashlib.sha256(s).hexdigest():s for s in shaders(ff_data(sys.argv[1]))}
    hit=sum(h in keys for h in sh)
    print(f'{sys.argv[1]}: {len(sh)} unique shaders, {hit} in pack(s) ({len(keys)} keys)')
