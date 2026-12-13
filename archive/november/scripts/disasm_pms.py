import zipfile, struct

with zipfile.ZipFile('/mnt/data/port-oxygenos13-rmx3357/extracted_partitions/system_extracted/system/framework/services.jar') as z:
    dex = z.read('classes2.dex')

string_ids_size, string_ids_off = struct.unpack_from('<II', dex, 56)
type_ids_size, type_ids_off = struct.unpack_from('<II', dex, 64)
method_ids_size, method_ids_off = struct.unpack_from('<II', dex, 88)

def get_str(idx):
    off = struct.unpack_from('<I', dex, string_ids_off + idx*4)[0]
    l = dex[off]
    start = off + (1 if l <= 127 else 2)
    end = dex.find(b'\x00', start)
    return dex[start:end].decode('utf-8', errors='ignore')

def get_type(idx):
    descriptor_idx = struct.unpack_from('<I', dex, type_ids_off + idx*4)[0]
    return get_str(descriptor_idx)

def get_method(idx):
    class_idx, proto_idx, name_idx = struct.unpack_from('<HHI', dex, method_ids_off + idx*8)
    return get_type(class_idx) + '->' + get_str(name_idx)

pc = 2661052
print(f'Starting disasm at {pc}...')
while pc < 2661052 + 500:
    op = dex[pc]
    if op == 0x1a: # const-string
        reg = dex[pc+1]
        str_idx = struct.unpack_from('<H', dex, pc+2)[0]
        s = get_str(str_idx)
        print(f'{pc}: const-string v{reg}, "{s}"')
        pc += 4
    elif op in (0x6e, 0x74): # invoke-virtual
        m_idx = struct.unpack_from('<H', dex, pc+2)[0]
        print(f'{pc}: invoke-virtual {get_method(m_idx)}')
        pc += 6
    elif op in (0x70, 0x76): # invoke-direct
        m_idx = struct.unpack_from('<H', dex, pc+2)[0]
        print(f'{pc}: invoke-direct {get_method(m_idx)}')
        pc += 6
    elif op in (0x71, 0x77): # invoke-static
        m_idx = struct.unpack_from('<H', dex, pc+2)[0]
        print(f'{pc}: invoke-static {get_method(m_idx)}')
        pc += 6
    elif op in (0x72, 0x78): # invoke-interface
        m_idx = struct.unpack_from('<H', dex, pc+2)[0]
        print(f'{pc}: invoke-interface {get_method(m_idx)}')
        pc += 6
    elif op in (0x52, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59): # iget
        pc += 4
    elif op in (0x5a, 0x5b, 0x5c, 0x5d, 0x5e, 0x5f, 0x60, 0x61): # iput
        pc += 4
    elif op in (0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69): # sget
        pc += 4
    elif op in (0x6a, 0x6b, 0x6c, 0x6d): # sput
        pc += 4
    elif op in (0x0e,):
        print(f'{pc}: return-void')
        pc += 2
        break
    else:
        pc += 2
