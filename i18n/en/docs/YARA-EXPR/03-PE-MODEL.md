# 03 pe object model: from bytes to object tree

> This file specifies what to write under `crates/trit-re/src/sigscan/pe2/`.
> Basis is libyara v4.5.4's `modules/pe/pe.c` and `pe_utils.c`; follow its logic and evaluate from **raw bytes**. Don't use `crate::pe::PeInfo`: the two sides have different parsing rules, which is exactly where the baseline's `entry_point` difference comes from.
> Verification: `tests/data/yara_expr/pe_fields.tsv` (1252 official readings, of which 1088 are exact per-field values) and group I of `expr_core.tsv`.

---

## 1. The two functions you must deliver

The seam patch already has placeholders (`sigscan/pe2.rs`):

```rust
/// 从完整文件字节构造 pe 对象树。
pub(super) fn build(data: &[u8]) -> Node

/// 函数调用。owner = 函数所属的对象结点，name = 函数名，
/// args = 实参表达式（正则实参从这里取），vals = 已求值且全部有定义的实参。
pub(super) fn call(owner: &Node, name: &str, args: &[Expr], vals: &[Val]) -> Val
```

`Node` is in `sigscan/modreg.rs`:

```rust
enum Node {
    Int(i64), Str(Vec<u8>), Undef, Unknown,
    Struct { fields: Vec<(&'static str, Node)>, missing_undef: bool },
    Array(Vec<Node>),
    Dict(Vec<(Vec<u8>, Node)>),
}
```

Path navigation, index truncation, dictionary lookup, iteration, and undefined propagation for arguments are all already done in `modreg.rs`. You only build the tree and write the functions.

### 1.1 Tree shape

**Not PE** (`rva::pe_header(data)` returns `None`):

```rust
Node::Struct { fields: vec![("is_pe", Node::Int(0))], missing_undef: true }
```

`missing_undef: true` makes all other fields `Undef`, matching official.

**Is PE**:

```rust
Node::Struct { fields: vec![("is_pe", Node::Int(1)), ("machine", …), …], missing_undef: false }
```

`missing_undef: false` makes fields **you didn't put into the tree** automatically `Unknown` (registered abstention). So you can add block by block; unfinished parts won't give wrong answers.

Nested structures (`linker_version`, `overlay`, `rich_signature` etc.) and array elements are also `Node::Struct`, likewise with `missing_undef: false`.

Field values: put `Node::Int` / `Node::Str` when there is a value; put `Node::Undef` when official is explicitly undefined; when unsure, **don't put it in**.

### 1.2 How functions get data

`call` only receives the `owner` node, not the raw bytes. Approach: `build` puts whatever the functions need into the tree too, using private field names starting with an underscore (rules can't write them because the schema lacks them). E.g.:

- `("_is_64", Node::Int(0 或 1))`
- `("_rva_table", …)`: the section-table summary `rva_to_offset` needs, or just bring a reference to `data` in.

An even simpler approach is to turn `build` and `call` into methods on a stateful struct holding `data: &[u8]` and the parsed `PeHeader`. That requires changing the two call sites in `modreg.rs`, which is an allowed change. Either works; stay consistent once chosen.

---

## 2. Rules for reading bytes

- All multi-byte fields are little-endian.
- **Every read must check bounds**. Official writes `struct_fits_in_pe(pe, 指针, 类型)`, meaning "this whole struct falls inside the file". In Rust that's `data.get(off..off + size)`; if unavailable handle it as specified at that spot (mostly "stop this item").
- Compute file offsets with `u64` or `usize`, use `checked_add` for addition.
- `rva::rva_to_offset(data, &header, rva)` is already written and tested against official readings; returning `None` corresponds to official's -1.

---

## 3. First part: headers, data directories, section table, overlay (task T20)

Notation: `nt` = `e_lfanew`, `coff` = `nt + 4`, `opt` = `nt + 24`, `plus` = optional header magic is 0x20B.

### 3.1 COFF header (offsets relative to `coff`)

| Field | Offset | Width |
|---|---|---|
| `machine` | 0 | u16 |
| `number_of_sections` | 2 | u16 (raw value, not capped at 96) |
| `timestamp` | 4 | u32 |
| `pointer_to_symbol_table` | 8 | u32 |
| `number_of_symbols` | 12 | u32 |
| `size_of_optional_header` | 16 | u16 |
| `characteristics` | 18 | u16 |

### 3.2 Optional header (offsets relative to `opt`)

| Field | PE32 | PE32+ | Width |
|---|---|---|---|
| `opthdr_magic` | 0 | 0 | u16 |
| `linker_version.major` / `.minor` | 2 / 3 | 2 / 3 | u8 |
| `size_of_code` | 4 | 4 | u32 |
| `size_of_initialized_data` | 8 | 8 | u32 |
| `size_of_uninitialized_data` | 12 | 12 | u32 |
| `entry_point_raw` | 16 | 16 | u32 |
| `base_of_code` | 20 | 20 | u32 |
| `base_of_data` | 24 | **not set** (Undef) | u32 |
| `image_base` | 28 (u32) | 24 (u64) | |
| `section_alignment` | 32 | 32 | u32 |
| `file_alignment` | 36 | 36 | u32 |
| `os_version.major` / `.minor` | 40 / 42 | same | u16 |
| `image_version.major` / `.minor` | 44 / 46 | same | u16 |
| `subsystem_version.major` / `.minor` | 48 / 50 | same | u16 |
| `win32_version_value` | 52 | 52 | u32 |
| `size_of_image` | 56 | 56 | u32 |
| `size_of_headers` | 60 | 60 | u32 |
| `checksum` | 64 | 64 | u32 |
| `subsystem` | 68 | 68 | u16 |
| `dll_characteristics` | 70 | 70 | u16 |
| `size_of_stack_reserve` | 72 (u32) | 72 (u64) | |
| `size_of_stack_commit` | 76 (u32) | 80 (u64) | |
| `size_of_heap_reserve` | 80 (u32) | 88 (u64) | |
| `size_of_heap_commit` | 84 (u32) | 96 (u64) | |
| `loader_flags` | 88 | 104 | u32 |
| `number_of_rva_and_sizes` | 92 | 108 | u32 |
| data directories start | 96 | 112 | 8 bytes each: RVA u32 + size u32 |

`u64` fields are bit-cast to `i64`.

`entry_point` = `rva_to_offset(entry_point_raw)`; when unmappable official's value is **-1** (defined, not undefined).

### 3.3 Data directories

`data_directories[i].{virtual_address, size}`, `i` from 0 to `min(number_of_rva_and_sizes, 16) - 1`. Stop if an item's 8 bytes aren't inside the file.

**Reading data directories elsewhere ignores `number_of_rva_and_sizes`**: import, export, resource, debug directories read the 8 bytes at "data directory start + 8 × index" directly, only requiring them to be inside the file (official's `pe_get_directory_entry`). Indices: export 0, import 1, resource 2, debug 6.

### 3.4 Section table

Start = `opt + size_of_optional_header`, 40 bytes each, at most `min(number_of_sections, 96)` items, stop if an item isn't inside the file.

| Field | Offset | Width |
|---|---|---|
| name | 0 | 8 bytes |
| `virtual_size` | 8 | u32 |
| `virtual_address` | 12 | u32 |
| `raw_data_size` | 16 | u32 |
| `raw_data_offset` | 20 | u32 |
| `pointer_to_relocations` | 24 | u32 |
| `pointer_to_line_numbers` | 28 | u32 |
| `number_of_relocations` | 32 | u16 |
| `number_of_line_numbers` | 34 | u16 |
| `characteristics` | 36 | u32 |

`name`: the 8 bytes **with trailing NULs stripped** (not truncated at the first NUL). `.data\0\0x`'s name is all 8 bytes, with two NULs in the middle.

`full_name`:

1. `pointer_to_symbol_table == 0`, or the name's first byte isn't `/` → equals `name`.
2. Otherwise: string table start = `pointer_to_symbol_table + number_of_symbols * 18`; index = consecutive decimal digits after `/` in the name (at most up to the 8th byte); read a C string at "start + index": end at NUL; on a non-printable byte (outside 0x20–0x7E) or reading past the file → `Node::Undef`.

### 3.5 overlay

In the section loop maintain `(highest_ofs, highest_siz)`, initial `(0, 0)`: for each section, if `raw_data_offset + raw_data_size > highest_ofs + highest_siz`, replace the pair with this section's. After the loop `end = highest_ofs + highest_siz`.

- `end != 0` and `文件长度 > end` → `overlay.offset = end`, `overlay.size = 文件长度 - end`.
- Otherwise both are 0.

`size_of_headers` is not consulted. A PE with no sections has both 0.

---

## 4. Rich header (task T21)

```
若 文件长度 < 64 或前两字节不是 "MZ" → 没有 Rich 头
nt = e_lfanew（u32）
若 nt > 文件长度 + 4 或 nt < 4 → 没有
p = nt - 4
循环（p >= 64）：                         # 往回找 "Rich"，每次退 4 字节
    若 p 处的 u32 == 0x68636952：
        key = (p + 4) 处的 u32；rich = p；p -= 4；跳出
    p -= 4
若 key == 0（含没找到）→ 没有
循环（p >= 64）：                         # 继续往回找解密后的 "DanS"
    若 (p 处的 u32 ^ key) == 0x536E6144：dans = p；跳出
    p -= 4
没找到 dans → 没有
len = rich - dans
```

Out-of-bounds when reading u32 → treat as no Rich header.

When there is a Rich header (`rich_signature` is a struct node):

| Field | Value |
|---|---|
| `offset` | `dans` |
| `length` | `len` |
| `key` | `key` |
| `raw_data` | `data[dans..rich]` |
| `clear_data` | `raw_data` every 4 bytes XORed with `key` (little-endian) |
| `version_data` | When `len >= 16`: from byte 16 of `clear_data`, take the first 4 bytes of every 8-byte item and concatenate. When `len < 16` don't put it in (Unknown) |

When there is no Rich header: the whole `rich_signature` node is `Node::Undef`, so all fields and functions under it are undefined.

Functions `version(v)`, `version(v, toolid)`, `toolid(t)`, `toolid(t, v)`:

- `len < 16` → Undef.
- Read `clear_data` from byte 16 as 8-byte items: `id_version` (u32), `times` (u32).
- An item's "version" is `id_version & 0xFFFF`, "tool id" is `id_version >> 16`.
- Return the sum of `times` over all matching items. Given only version, compare version only; given only tool id, compare tool id only; given both, both must match.

Readings (`pe64_full`): `version(0x7809) == 7`, `toolid(0x103) == 14`, `version(0x7809, 0x105) == 2`.

---

## 5. Import table (task T22)

First set defaults `number_of_imports = 0`, `number_of_imported_functions = 0`, then:

```
(va, _) = 数据目录[1]；读不到或 va == 0 → 结束
off = rva_to_offset(va)；None → 结束
parsed = 0；total_funcs = 0
循环：desc = data[off .. off + 20]（读不到 → 结束）
    name_rva = desc[12..16]；若 name_rva == 0 → 结束
    若 parsed >= 16384 → 结束
    parsed += 1
    若 name_off = rva_to_offset(name_rva) 有值：
        dll = name_off 处的 C 字符串，按下面的规则判合法：
            最多看 n = min(文件长度 - name_off, 256) 个字节；
            每个字节必须在 0x20..=0x7E 且不是 " * < > ? |；
            必须在 n 个字节之内遇到 NUL，且长度 > 0
        合法 → funcs = 解析这个描述符的函数（见下）
               funcs 非空 → 把 (dll, funcs) 加入结果
    off += 20
number_of_imports = 结果里的 DLL 数
number_of_imported_functions = total_funcs
```

Descriptor layout: `OriginalFirstThunk` @0, `Name` @12, `FirstThunk` @16.

Function to parse one descriptor:

```
t = rva_to_offset(OriginalFirstThunk)
若 t 是 None 或 Some(0) → t = rva_to_offset(FirstThunk)
若 t 是 None → 没有函数
宽度 w = plus ? 8 : 4；序号标志 = 最高位
idx = 0；attempts = 0
循环：thunk = t + idx * w 处的 w 字节整数（读不到 → 结束）
    若 thunk == 0 → 结束
    若 attempts >= 16384 或 total_funcs >= 16384 → 结束
    attempts += 1
    若最高位没置位（按名字导入）：
        若 o = rva_to_offset(thunk) 有值，且 data[o..o+3] 在文件内：
            name = (o + 2) 处的 C 字符串，最多 512 字节
    否则（按序号导入）：
        若除最高位和低 16 位之外没有别的位：ordinal = thunk & 0xFFFF；
            name = ordinals::ord_name(dll, ordinal)；有序号 = 是
    rva = FirstThunk + w * idx
    若 name 有值但不合法 → 跳过这一项（idx += 1，继续）
        合法 = 非空，且每个字符是字母、数字或 . _ ? @ $ ( ) < > 之一
    若 name 有值或有序号 → 记一个函数 { name, ordinal（有序号才有）, rva }；total_funcs += 1
    idx += 1
```

The argument to `rva_to_offset(thunk)` is the full 64-bit value (don't truncate to 32 bits for PE32+).

Shape in the tree:

```
import_details: Array[
    Struct{ library_name: Str, number_of_functions: Int,
            functions: Array[ Struct{ name: Str, ordinal: Int 或 Undef, rva: Int（rva 为 0 时 Undef）} ] } ]
```

Functions (all compare DLL names and function names **case-insensitively**, as C strings):

| Call | Returns |
|---|---|
| `imports(dll, func)` | 1 if there is a match, else 0 |
| `imports(dll)` | Function count of that DLL (sum over multiple same-named DLLs) |
| `imports(dll, ordinal)` | 1 if that DLL has a function "imported by ordinal with equal ordinal", else 0 |
| `imports(flags, …)` three overloads | When `flags & 1` same as above; when `flags & 2` (delayed import): boolean overloads still return 1 if normal import already hit, else `Unknown`; counting overloads return `Unknown` |
| `imports(正则, 正则)` and versions with flags | `Unknown` (official requires "match length > 0", the current regex engine can't get match length) |
| `import_rva`, `delayed_import_rva` | `Unknown` |

On non-PE these functions are all undefined; `modreg` already handles it (under a root node with `missing_undef: true`, the function's owner isn't reachable). **But note**: a function's owner is the module root, and the root on non-PE is an existing struct node, so `call` must first check `is_pe`: 0 returns `Val::Undef`.

Readings (`pe64_full`): 3 DLLs (`KERNEL32.dll` 2 functions, `WS2_32.dll` 3, `misc.dll` 1). `evil*.dll` skipped for invalid name; `bad name!` skipped for invalid function name; `WS2_32.dll`'s ordinals 3, 115, 999 yield `closesocket`, `WSAStartup`, `ord999` respectively; `misc.dll`'s `OriginalFirstThunk` is 0, so it uses `FirstThunk`.

---

## 6. Export table (task T23)

First set default `number_of_exports = 0`, then strictly in this order. **Every "end" is an early return; fields already put into the tree are kept.**

```
(va, size) = 数据目录[0]；读不到或 va == 0 → 结束
start = rva_to_offset(va)；None → 结束
dir = data[start .. start + 40]；读不到 → 结束
n = min(NumberOfFunctions, 16384)
base = Base
放 export_timestamp = TimeDateStamp
name_off = rva_to_offset(Name)
若 name_off 有值且 > 0 → 放 dll_name = 该处的 C 字符串（到文件尾为止）
bound = 文件长度 - (name_off 有值 ? name_off : -1)      # 用回绕算术；name_off 是 None 时等于 文件长度 + 1
若 n * 4 > bound → 结束
若 NumberOfNames > 0：
    names = rva_to_offset(AddressOfNames)；None → 结束
    若 NumberOfNames * 4 > 文件长度 - names → 结束
ords = rva_to_offset(AddressOfNameOrdinals)；None → 结束
若 ords 之后的剩余字节 < 2 * n → 结束
funcs = rva_to_offset(AddressOfFunctions)；None → 结束
若 funcs 之后的剩余字节 < 4 * n → 结束
n_names = min(NumberOfNames, n)
对 i 从 0 到 n - 1：
    ordinal = base + i
    rva = funcs 处第 i 个 u32
    off = rva_to_offset(rva)
    若 off 有值 且 start < off < start + size：
        forward_name = off 处的 C 字符串，最多 512 字节；**不放 offset**
    否则：
        offset = off 有值 ? off : Undef
    若有 names：找第一个 j（0 ≤ j < n_names）使得 ords 处第 j 个 u16 == i：
        若 o = rva_to_offset(names 处第 j 个 u32) 有值且 > 0 → name = 该处的 C 字符串，最多 512 字节
number_of_exports = n
```

Export directory layout: `TimeDateStamp` @4, `Name` @12, `Base` @16, `NumberOfFunctions` @20, `NumberOfNames` @24, `AddressOfFunctions` @28, `AddressOfNames` @32, `AddressOfNameOrdinals` @36.

Each export item: `Struct{ ordinal, rva, offset（或没有）, forward_name（或没有）, name（或没有）}`. Missing fields here must be **explicitly put as `Node::Undef`** (official is undefined, not abstention).

Functions (n = `number_of_exports`):

| Call | Returns |
|---|---|
| `exports(name)` | n == 0 gives 0; else 1 if any export has a **case-insensitive** equal name, else 0 |
| `exports(正则)` | n == 0 gives 0; else 1 if any name is found by the regex, else 0. Regex outside engine subset → `Unknown` |
| `exports(ordinal)` | n == 0 gives 0; **`ordinal == 0` or `ordinal > n` gives 0**; else 1 if any ordinal equals, else 0 |
| `exports_index(…)` three overloads | Same match rules, returns the index; n == 0, not found, `ordinal == 0 或 > n` → Undef |

`exports(ordinal)` compares the ordinal with the **export count**; that's official's code. `pe64_full` has 3 exports with ordinals 5–7, so `pe.exports(5)` doesn't hit (5 > 3); there's a vector.

---

## 7. Resources and version info (task T24)

### 7.1 Traversal

```
(va, _) = 数据目录[2]；读不到或 va == 0 → 没有资源
base = rva_to_offset(va)；None → 没有资源
根目录 = data[base .. base + 16]；读不到 → 没有资源
放 resource_timestamp（@4，u32）、resource_version.major（@8，u16）、resource_version.minor（@10，u16）
type = id = lang = -1                       # 三个整数，整个遍历过程共用
遍历(根目录偏移 = base, 层 = 0, type_str = 无, name_str = 无, lang_str = 无)
```

Directory header is 16 bytes: `Characteristics` @0 (u32), `NumberOfNamedEntries` @12 (u16), `NumberOfIdEntries` @14 (u16). Directory entry is 8 bytes: `Name` @0, `OffsetToData` @4.

```
遍历(dir, 层, type_str, name_str, lang_str):
    若 Characteristics != 0 或 NumberOfNamedEntries > 32768 或 NumberOfIdEntries > 32768 → 返回
    total = NumberOfNamedEntries + NumberOfIdEntries
    若 data[dir + 16 .. dir + 16 + total * 8] 不在文件内 → 返回
    e = dir + 16
    对 i 从 0 到 total - 1：
        若 e 处的 OffsetToData == 0 → continue        # 注意：e 不前进。等于这一层到此为止
        按层：0 → type = Name；type_str = 名字串(e)
              1 → id = Name；  name_str = 名字串(e)
              2 → lang = Name；lang_str = 名字串(e)
        若 OffsetToData 最高位置位 且 层 < 2：
            sub = base + (OffsetToData & 0x7FFFFFFF)
            若 data[sub .. sub + 16] 在文件内 → 遍历(sub, 层 + 1, type_str, name_str, lang_str)
        否则：
            d = base + (OffsetToData & 0x7FFFFFFF)
            若 data[d .. d + 16] 在文件内，且 Size（@4）在 1..=0x3FFFFFFF：
                收集(d, type, id, lang, type_str, name_str, lang_str)
        e += 8
```

"`continue` doesn't advance `e`" is the actual behavior of official code and must be copied: after an entry with `OffsetToData == 0`, the rest of the iterations at this level all look at the same entry, effectively stopping.

`名字串(e)`: when `Name`'s top bit is set, `s = base + (Name & 0x7FFFFFFF)`; `data[s..s+2]` must be in file; length `L` (u16) > 1000 → none; `data[s .. s + 2 + 2L]` must be in file; result is `data[s+2 .. s+2+2L]` (raw bytes of UTF-16LE). Top bit not set → none.

### 7.2 Collecting an item

Once 65536 items are collected, stop collecting. Data entry is 16 bytes: `OffsetToData` (RVA) @0, `Size` @4.

| Field | Value |
|---|---|
| `rva` | `OffsetToData` |
| `offset` | `rva_to_offset(rva)`; None → Undef |
| `length` | `Size` |
| `type_string` / `type` | With `type_str` → put `type_string`, put Undef for `type`. Without → when `type != -1` put `type`, put Undef for `type_string` |
| `name_string` / `id` | Same as above |
| `language_string` / `language` | Same as above |

When `type == 16` (version resource) also do 7.3. Finally `number_of_resources` = number of collected items.

### 7.3 Version info

Three helpers (UTF-16LE strings, `p` is a file offset):

- `宽串等于(p, "TEXT")`: from p, one unit every 2 bytes, in sequence each ASCII char of TEXT (high byte 0), immediately followed by one `00 00`.
- `宽串长度(p)`: number of units, counting until the first `00 00` (out-of-bounds counts as failure).
- `宽串转窄(p, 最多 n 个字符)`: take each unit's **low byte** in sequence, stop at a unit whose low byte is 0 (ignoring the high byte), at most n.
- `宽串在文件内(p)`: starting from p, a `00 00` unit can be found within the file.
- `对齐(x)` = `(x + 3) & !3`.

Each node header is 6 bytes: `Length` (u16) @0, `ValueLength` (u16) @2, `Type` (u16) @4, key starts at @6.

```
vi = rva_to_offset(数据项的 OffsetToData)；None → 返回
data[vi .. vi + 6] 与 data[vi + 6 .. vi + 6 + 32] 要在文件内，否则返回
若不满足 宽串等于(vi + 6, "VS_VERSION_INFO") → 返回
p = vi + 92
当 data[p + 6 .. p + 6 + 24] 在文件内 且 宽串等于(p + 6, "VarFileInfo") 且 p 处 Length != 0：
    p += 对齐(Length)
当 data[p + 6 .. p + 6 + 30] 在文件内 且 宽串等于(p + 6, "StringFileInfo") 且 p 处 Length != 0：
    table = p + 36
    p += 对齐(Length)
    当 data[table .. table + 6] 在文件内 且 宽串在文件内(table + 6) 且 table 处 Length != 0 且 table < p：
        s = table + 对齐(6 + 2 * (宽串长度(table + 6) + 1))
        table += 对齐(table 处 Length)
        当 data[s .. s + 6] 在文件内 且 宽串在文件内(s + 6) 且 s 处 Length != 0 且 s < table：
            v = s + 对齐(6 + 2 * (宽串长度(s + 6) + 1))
            若 宽串在文件内(v)：
                key = 宽串转窄(s + 6, 63)
                value = s 处 ValueLength == 0 ? 空串 : 宽串转窄(v, 255)
                version_info[key] = value          # 同名键：覆盖已有的值，位置不变
                version_info_list 追加 { key, value }
            s += 对齐(s 处 Length)
number_of_version_infos = version_info_list 的长度
```

Readings (`pe64_full`): 4 entries. `ProductName`'s original value is `café 中`, after narrowing it's `caf\xe9 -` (`é`'s low byte is 0xE9, `中` is U+4E2D, low byte 0x2D is `-`). `Empty`'s value is the empty string, defined.

### 7.4 Functions

- `locale(x)`: 1 if any resource has `language & 0xFFFF == x`, else 0.
- `language(x)`: 1 if any resource has `language & 0xFF == x`, else 0.
- When a resource's `language` is Undef (given by a name string), official uses the sentinel bit pattern in the comparison: treat it as `0xFFFABADAFABADAFF` and take the low bits.

---

## 8. The rest (task T25)

| Name | Rule |
|---|---|
| `is_dll()` | `characteristics & 0x2000`. **Returns 0x2000 or 0, not 1** (visible in loop counting; there's a vector `for 8193 i in (0..0) : (pe.is_dll())`) |
| `is_32bit()` / `is_64bit()` | By optional header magic, return 0 / 1 |
| `section_index(name)` | Index of the first section whose "name compares equal as C strings"; both the argument and section names are truncated at the first NUL. None → Undef |
| `section_index(addr)` | Index of the first section satisfying `raw_data_offset <= addr < raw_data_offset + raw_data_size`. None → Undef |
| `rva_to_offset(rva)` | `rva::rva_to_offset`, argument bit-cast to u64; None → Undef |
| `calculate_checksum()` | See below |
| `pdb_path` | See below |

`calculate_checksum()`: sum the file as 4-byte little-endian groups into a 64-bit sum, skipping the group containing the checksum field (file offset `opt + 64`; only skipped if that offset is a multiple of 4); pad the trailing less-than-4 bytes as little-endian; after each addition fold if the sum exceeds 32 bits (`(s & 0xffffffff) + (s >> 32)`); finally `s = (s & 0xffff) + (s >> 16)`, `s += s >> 16`, `s &= 0xffff`, then add the file length.

`pdb_path`: data directory[6]; size or RVA 0 → none. `off = rva_to_offset(RVA)`. For each 28-byte debug directory entry (`Type` @12, `AddressOfRawData` @20, `PointerToRawData` @24), only look at `Type == 2`: `cv = rva_to_offset(AddressOfRawData)` (when `AddressOfRawData` nonzero); if `cv` missing or 0 and `PointerToRawData != 0` → use `PointerToRawData`; still missing or 0 → next entry. 4-byte signature at `cv`: `RSDS` → path at `cv + 24`; `NB10` → `cv + 16`; `MTOC` → `cv + 20`. The path is a C string, counts only if length < 4096; stop at the first one found. None → Undef.

---

## 9. Not implemented (stay abstained)

These exist in the schema; parsing and type checking proceed as usual, but at evaluation the tree lacks them, so they are automatically `Unknown`:

`signatures[*]`, `number_of_signatures`, `is_signed`, `imphash()`, `delayed_import_details[*]`, `number_of_delayed_imports`, `number_of_delayed_imported_functions`, `import_rva()`, `delayed_import_rva()`, regex versions of `imports()`.

Each one must be registered as a row in the gap table of `docs/YARA-EXPR.md` with its reason.

---

## 10. How to verify

1. `cargo test -p trit-re --test yara_expr_vectors -- --nocapture`: check whether `pe_fields.tsv` wrong verdicts are 0 and the abstention count is falling.
2. Real samples: `tools/gen_value_probes.py` generates per-field exact-value rules for a sample directory, then cross-check with the repo's `scripts/yara_diff.py`. Run it after each block; DIFF must be 0.
3. Handling order on mismatch: first check line by line against this file's pseudo-code; then read the corresponding function in `pe.c`; still mismatch → make this field not enter the tree in that case (abstain) and register the reason. **Don't add special-casing to make some sample pass.**