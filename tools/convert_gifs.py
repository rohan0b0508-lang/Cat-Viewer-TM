import argparse, json, random, re, ssl, struct, subprocess, tempfile, urllib.error, urllib.request
from pathlib import Path

RARITY_BY_NAME = {
    "buh": "Common", "ceoofl9": "Rare", "chineseleaf": "Uncommon",
    "chonker": "Epic", "cup": "Uncommon", "fatt": "Uncommon",
    "glorp": "Common", "heart": "Common", "knucks": "Rare",
    "lunaistabby": "Uncommon", "mimimimimimimi": "Rare",
    "noted": "Legendary", "ohno": "Uncommon", "sleepy": "Rare",
    "stare": "Common", "stare2": "Epic", "trapped": "Common",
}

def read_gif(path):
    data = memoryview(path.read_bytes()); p=0
    def take(n):
        nonlocal p
        b=data[p:p+n].tobytes(); p+=n
        if len(b)!=n: raise ValueError(f'truncated GIF: {path}')
        return b
    def u8(): return take(1)[0]
    def u16(): return struct.unpack('<H',take(2))[0]
    if take(6) not in (b'GIF87a',b'GIF89a'): raise ValueError('not GIF')
    w,h=u16(),u16(); packed=u8(); bg=u8(); u8()
    def palette(n): return [tuple(take(3))+(255,) for _ in range(n)]
    gct=palette(1 << ((packed&7)+1)) if packed&0x80 else []
    canvas=[(0,0,0,0)]*(w*h); frames=[]; delay=0; trans=None; disposal=0
    while p<len(data):
        marker=u8()
        if marker==0x3b: break
        if marker==0x21:
            label=u8()
            if label==0xf9:
                size=u8(); b=take(size); u8()
                if size>=4:
                    flags=b[0]; disposal=(flags>>2)&7; delay=struct.unpack('<H',b[1:3])[0]*10
                    trans=b[3] if flags&1 else None
            else:
                while True:
                    n=u8()
                    if not n: break
                    take(n)
            continue
        if marker!=0x2c: raise ValueError(f'unknown GIF block {marker}')
        left,top,fw,fh=u16(),u16(),u16(),u16(); ip=u8()
        pal=palette(1<<((ip&7)+1)) if ip&0x80 else gct
        mincode=u8(); chunks=bytearray()
        while True:
            n=u8()
            if n==0: break
            chunks.extend(take(n))
        # GIF LZW, least-significant bits first.
        clear=1<<mincode; end=clear+1; size=mincode+1; table={i:[i] for i in range(clear)}
        table[clear]=[]; table[end]=[]; bit=0; old=None; indices=[]
        while True:
            code=0
            for k in range(size): code |= ((chunks[(bit+k)//8] >> ((bit+k)%8))&1)<<k
            bit+=size
            if code==clear:
                table={i:[i] for i in range(clear)}; table[clear]=[]; table[end]=[]; size=mincode+1; old=None; continue
            if code==end: break
            if code in table: entry=table[code]
            elif old is not None and code==len(table): entry=old+[old[0]]
            else: raise ValueError(f'bad LZW code in {path}')
            indices.extend(entry)
            if old is not None:
                table[len(table)]=old+[entry[0]]
                if len(table)==(1<<size) and size<12: size+=1
            old=entry
            if len(indices)>=fw*fh: break
        # Restore prior frame according to disposal before painting this one.
        if disposal==2:
            # Transparency makes the background transparent for common web GIFs.
            for yy in range(top, min(top+fh,h)):
                for xx in range(left,min(left+fw,w)): canvas[yy*w+xx]=(0,0,0,0)
        elif disposal==3 and 'previous' in locals(): canvas=previous
        previous=canvas.copy() if disposal==3 else None
        disposal_now=disposal
        # GIF interlace row ordering.
        rows=list(range(fh))
        if ip&0x40: rows=[*range(0,fh,8),*range(4,fh,8),*range(2,fh,4),*range(1,fh,2)]
        for seq,y in enumerate(rows):
            for x in range(fw):
                n=seq*fw+x
                if n>=len(indices): break
                idx=indices[n]
                if idx!=trans and idx<len(pal) and left+x<w and top+y<h: canvas[(top+y)*w+left+x]=pal[idx]
        frames.append((w,h,canvas.copy(),max(delay,20)))
        delay=0; trans=None; disposal=0
    return frames

def write_atlas(file, frames):
    # Pack at most 50 frames into one texture so the client only loads one
    # image per animation. A one-pixel gutter prevents neighboring-frame bleed.
    source_width, source_height = frames[0][0], frames[0][1]
    scale = max(1, (max(source_width, source_height) + 255) // 256)
    width = (source_width + scale - 1) // scale
    height = (source_height + scale - 1) // scale
    count = len(frames)
    columns = min(8, count)
    rows = (count + columns - 1) // columns
    cell_width, cell_height = width + 2, height + 2
    atlas_width, atlas_height = columns * cell_width, rows * cell_height
    atlas = bytearray(atlas_width * atlas_height * 4)

    for index, (frame_width, frame_height, pixels, _delay) in enumerate(frames):
        if frame_width != source_width or frame_height != source_height:
            raise ValueError("GIF frame canvas dimensions changed")
        column, row = index % columns, index // columns
        origin_x, origin_y = column * cell_width + 1, row * cell_height + 1
        for y in range(-1, height + 1):
            source_y = min(source_height - 1, max(0, y * scale))
            target_y = origin_y + y
            for x in range(-1, width + 1):
                source_x = min(source_width - 1, max(0, x * scale))
                r, g, b, a = pixels[source_y * source_width + source_x]
                offset = (target_y * atlas_width + origin_x + x) * 4
                atlas[offset:offset + 4] = bytes((b, g, r, a))

    header = bytearray(18)
    header[2] = 2
    header[12:14] = struct.pack('<H', atlas_width)
    header[14:16] = struct.pack('<H', atlas_height)
    header[16] = 32
    header[17] = 0x28
    with file.open('wb') as output:
        output.write(header)
        output.write(atlas)
    return width, height, columns, rows, atlas_width, atlas_height

parser = argparse.ArgumentParser(description="Build the Cat add-on's GIF atlas files and animation manifest.")
parser.add_argument("source", type=Path, help="Folder containing GIF files, such as assets/")
parser.add_argument("output", type=Path, help="The add-on's CatFrames directory")
args = parser.parse_args()
source = args.source
if not source.is_dir():
    parser.error("source must be a directory containing GIF files")
gifs = sorted(path for path in source.iterdir() if path.suffix.lower() == ".gif")
out = args.output
out.mkdir(parents=True, exist_ok=True)
catalog_path = out.parent / "CatCatalog.json"
manifest_path = out.parent / "CatGenerated.lua"
if catalog_path.is_file():
    try:
        catalog_data = json.loads(catalog_path.read_text(encoding="utf-8"))
        catalog_entries = catalog_data.get("gifs", [])
        if not isinstance(catalog_entries, list):
            raise ValueError("the 'gifs' field must be a list")
    except (json.JSONDecodeError, AttributeError, ValueError) as error:
        parser.error(f"could not read {catalog_path}: {error}")
else:
    catalog_data = {}
    catalog_entries = []
catalog_by_name = {
    entry.get("name"): entry for entry in catalog_entries
    if isinstance(entry, dict) and isinstance(entry.get("name"), str)
}
if not gifs and not any(isinstance(entry, dict) and entry.get("url") for entry in catalog_entries):
    parser.error("no local GIFs or catalog URL sources were found")
manifest = ["-- Generated by tools/convert_gifs.py from CatCatalog.json.", "CatGeneratedAnimations = {"]
seen_names = set()
valid_rarities = {"Common", "Uncommon", "Rare", "Epic", "Legendary"}

def lua_quote(value):
    value = str(value or "")
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"').replace("\r", "\\r").replace("\n", "\\n") + '"'

def prompt_credit(filename):
    try:
        return input(f"Who submitted {filename}? (leave blank for Unknown): ").strip() or "Unknown"
    except EOFError:
        return "Unknown"

def open_url_with_system_trust(request):
    try:
        return urllib.request.urlopen(request, timeout=30)
    except urllib.error.URLError as error:
        reason = getattr(error, "reason", None)
        if not isinstance(reason, ssl.SSLCertVerificationError):
            raise
        # Some macOS Python installs do not include Apple's trusted roots.
        # Load the roots from Keychain and retry with normal TLS verification.
        roots = subprocess.run(
            ["security", "find-certificate", "-a", "-p", "/System/Library/Keychains/SystemRootCertificates.keychain"],
            check=True, capture_output=True, text=True,
        ).stdout
        if not roots.strip():
            raise RuntimeError("macOS did not provide any trusted root certificates") from error
        context = ssl.create_default_context(cadata=roots)
        return urllib.request.urlopen(request, timeout=30, context=context)

sources = [(re.sub(r"[^A-Za-z0-9_-]", "_", gif.stem), gif, None) for gif in gifs]
for entry in catalog_entries:
    if isinstance(entry, dict) and isinstance(entry.get("url"), str) and entry["url"].strip():
        sources.append((entry.get("name", ""), None, entry["url"].strip()))

with tempfile.TemporaryDirectory(prefix="cat-gif-import-") as temp_dir:
  for stem, gif, url in sources:
    if url:
        if not isinstance(stem, str) or not stem:
            parser.error("every catalog URL entry needs a name")
        if not re.match(r"^https?://", url, re.IGNORECASE):
            parser.error(f"URL source for {stem!r} must start with http:// or https://")
        try:
            request = urllib.request.Request(url, headers={"User-Agent": "CatGIFImporter/1.0"})
            with open_url_with_system_trust(request) as response:
                payload = response.read(50 * 1024 * 1024 + 1)
            if len(payload) > 50 * 1024 * 1024:
                parser.error(f"GIF at {url} exceeds the 50 MB import limit")
            if payload[:6] not in (b"GIF87a", b"GIF89a"):
                parser.error(f"URL for {stem!r} did not return a direct GIF file")
            gif = Path(temp_dir) / f"{stem}.gif"
            gif.write_bytes(payload)
        except Exception as error:
            parser.error(f"could not download GIF for {stem!r}: {error}")
    stem = re.sub(r"[^A-Za-z0-9_-]", "_", stem)
    if not stem or stem[0].isdigit():
        stem = "cat_" + stem
    if stem in seen_names:
        parser.error(f"more than one GIF becomes the name {stem!r}; rename the source files")
    seen_names.add(stem)

    entry = catalog_by_name.get(stem)
    if entry is None:
        entry = {"name": stem}
        catalog_entries.append(entry)
        catalog_by_name[stem] = entry
    rarity = entry.get("rarity")
    if rarity not in valid_rarities:
        rarity = RARITY_BY_NAME.get(stem)
        if rarity is None:
            roll = random.randint(1, 100)
            if roll <= 50:
                rarity = "Common"
            elif roll <= 85:
                rarity = "Uncommon"
            elif roll <= 95:
                rarity = "Rare"
            elif roll <= 99:
                rarity = "Epic"
            else:
                rarity = "Legendary"
        entry["rarity"] = rarity
    if not isinstance(entry.get("credit"), str) or not entry["credit"].strip():
        entry["credit"] = prompt_credit(gif.name)
    if not isinstance(entry.get("description", ""), str):
        parser.error(f"description for {stem!r} must be a string")

    atlas_path = out / f"{stem}.tga"
    frames = read_gif(gif)
    step = max(1, (len(frames) + 49) // 50)
    chosen = frames[::step]
    width, height, columns, rows, atlas_width, atlas_height = write_atlas(atlas_path, chosen)
    description = entry.get("description", "")
    manifest.append(
        f"    {{ name = {lua_quote(stem)}, rarity = {lua_quote(rarity)}, "
        f"credit = {lua_quote(entry['credit'])}, description = {lua_quote(description)}, "
        f"count = {len(chosen)}, width = {width}, height = {height} }},"
    )
    print(f"{stem}: {rarity}, credit: {entry['credit']}; atlas {atlas_width}x{atlas_height}")

catalog_data["gifs"] = catalog_entries
catalog_path.write_text(json.dumps(catalog_data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
manifest.append("}")
manifest_path.write_text("\n".join(manifest) + "\n", encoding="utf-8")
print(f"Updated {catalog_path} and {manifest_path} with {len(seen_names)} GIFs")
