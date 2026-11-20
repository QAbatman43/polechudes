"""Add Bagheera and Freken Bok to both local copies of the DOS game.

The 16-bit executable has six fixed opponent profiles and a seven-word shuffle
table. Store larger tables in initialized data reserved from two non-gameplay
debug error messages; appending to the EXE would put them in the near heap.
"""

from pathlib import Path
import struct


HERE = Path(__file__).resolve().parent
WIN = HERE
WEB = HERE.parent / "openpole-web" / "game"
EXE_SIZE = 80452
LIB_SIZE = 80640
OLD_SHUFFLE = 0x24C8
OLD_PROFILE = 0x24DC
DATA_FILE_BASE = 0x111A0
SHUFFLE_FILE = 0x12277
NAMES_FILE = 0x12331
DEBUG_TABLE_SPACE = b"debug buffer overflow (increase DBG_BUF_CAP or flush more often)\0"
DEBUG_NAMES_SPACE = b"debug buffer malloc failed (stack too big / not enough near heap)\0"


def check(data, offset, expected, path):
    if data[offset : offset + len(expected)] != expected:
        raise ValueError(f"Unexpected bytes in {path} at 0x{offset:X}")


def resource(data, number):
    start = 128 + 128 * sum(data[1:number])
    size = 128 * data[number]
    return data[start : start + size]


def patch_lib(data, source, path):
    if len(data) != LIB_SIZE or data[0] != 57:
        raise ValueError(f"Unexpected POLE.LIB version: {path}")
    if len(source) != 86144 or source[0] != 61:
        raise ValueError("Unexpected POLE2.LIB version")
    result = bytearray(data)
    result[0] = 59
    for target, original in ((58, 57), (59, 56)):
        sprite = resource(source, original)
        if len(sprite) != source[original] * 128:
            raise ValueError(f"Incomplete source sprite {original}")
        result[target] = source[original]
        result.extend(sprite)
    return bytes(result)


def patch_exe(data, path):
    expanded = len(data) == 80520
    if len(data) not in (EXE_SIZE, 80520):
        raise ValueError(f"Unexpected OPENPOLE.EXE version: {path}")
    check(data, 0, b"MZ", path)
    check(data, 0x991, struct.pack("<H", 8 if expanded else 6), path)
    check(data, 0x13668, struct.pack("<7H", *range(7)), path)
    check(data, 0x12276, DEBUG_TABLE_SPACE, path)
    check(data, 0x12330, DEBUG_NAMES_SPACE, path)
    if expanded:
        check(data, EXE_SIZE, struct.pack("<9H", *range(9)), path)

    profiles = data[0x1367C : 0x1367C + 6 * 4]
    sprite_ids = [struct.unpack_from("<H", profiles, i * 4)[0] for i in range(6)]
    if sprite_ids != [22, 23, 49, 50, 51, 52]:
        raise ValueError(f"Unexpected opponent profiles: {path}")

    bagheera = "БАГИРА".encode("cp866") + b"\0"
    freken = "ФРЕКЕН БОК".encode("cp866") + b"\0"
    shuffle_offset = SHUFFLE_FILE - DATA_FILE_BASE
    profile_offset = shuffle_offset + 9 * 2
    bagheera_offset = NAMES_FILE - DATA_FILE_BASE
    freken_offset = bagheera_offset + len(bagheera)

    table = bytearray(profiles)
    table.extend(struct.pack("<HHHH", 58, bagheera_offset, 59, freken_offset))
    result = bytearray(data[:EXE_SIZE])
    result[0x12276] = 0
    result[SHUFFLE_FILE : SHUFFLE_FILE + 18] = struct.pack("<9H", *range(9))
    result[SHUFFLE_FILE + 18 : SHUFFLE_FILE + 50] = table
    result[0x12330] = 0
    result[NAMES_FILE : NAMES_FILE + len(bagheera)] = bagheera
    result[NAMES_FILE + len(bagheera) : NAMES_FILE + len(bagheera) + len(freken)] = freken

    old_shuffle = EXE_SIZE - DATA_FILE_BASE if expanded else OLD_SHUFFLE
    old_profile = old_shuffle + 18 if expanded else OLD_PROFILE

    changes = {
        0x0C16: (old_shuffle, shuffle_offset),
        0x0C1A: (old_shuffle + 2, shuffle_offset + 2),
        0x0C1E: (old_shuffle + 2, shuffle_offset + 2),
        0x0C23: (old_shuffle, shuffle_offset),
        0x14DE: (old_shuffle - 2, shuffle_offset - 2),
        0x8A63: (old_shuffle, shuffle_offset),
        0x8AB1: (old_profile - 4, profile_offset - 4),
        0x8AD6: (old_profile - 2, profile_offset - 2),
    }
    for offset, (old, new) in changes.items():
        check(result, offset, struct.pack("<H", old), path)
        struct.pack_into("<H", result, offset, new)

    struct.pack_into("<H", result, 0x991, 8)
    if expanded:
        check(result, 0xB614, struct.pack("<H", 80520 - DATA_FILE_BASE), path)
        struct.pack_into("<H", result, 0xB614, EXE_SIZE - DATA_FILE_BASE)
        struct.pack_into("<HH", result, 2, 68, 158)
    return bytes(result)


def main():
    source = (WIN / "POLE2.LIB").read_bytes()
    files = {}
    for directory in (WIN, WEB):
        lib_path = directory / "POLE.LIB"
        exe_path = directory / "OPENPOLE.EXE"
        lib = lib_path.read_bytes()
        exe = exe_path.read_bytes()
        if lib[0] == 57:
            files[lib_path] = patch_lib(lib, source, lib_path)
        elif lib[0] != 59:
            raise ValueError(f"Unexpected POLE.LIB version: {lib_path}")
        if exe[SHUFFLE_FILE:SHUFFLE_FILE + 18] == struct.pack("<9H", *range(9)):
            print(f"Already patched: {exe_path}")
        else:
            files[exe_path] = patch_exe(exe, exe_path)

    for path, data in files.items():
        path.write_bytes(data)
        print(f"Patched: {path}")


if __name__ == "__main__":
    main()
