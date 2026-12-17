# Dibuja una lámina con los enemigos a partir del EnemyModels.lua real (render propio, no Studio).
import subprocess, sys, os, json, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
src = open(sys.argv[1]).read().replace("require(Shared.Models)", "__Models")
out = sys.argv[2]
CASES = [
 # titulo, kind, theme, body, accent, elite, size
 ("Peón · Pradera", "Grunt", 1, (150,152,162), (255,190,40), False, 4.5),
 ("Enjambre · Setas", "Swarm", 2, (120,112,128), (240,70,90), False, 4.5),
 ("Embestidor · Cantera", "Charger", 4, (132,122,114), (240,120,40), False, 4.5),
 ("Tirador · Cristal", "Shooter", 5, (84,64,132), (196,110,255), False, 4.5),
 ("Bruto · Volcán", "Brute", 8, (64,46,50), (255,100,34), False, 4.5),
 ("Excavador · Mina", "Burrower", 6, (82,68,62), (255,176,50), False, 4.5),
 ("Escudero · Gruta Helada", "Shield", 7, (110,150,190), (70,170,250), False, 4.5),
 ("JEFE · Señor de la Tormenta", "Boss", 12, (66,70,108), (255,232,70), False, 4.5),
]
lua_cases = ",".join('{kind="%s",theme=%d,body=Color3.fromRGB(%d,%d,%d),accent=Color3.fromRGB(%d,%d,%d),elite=%s,size=%s}' % (k,t,*b,*a,str(e).lower(),s) for _,k,t,b,a,e,s in CASES)
harness = r'''
local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, __V) end
__V = {
	__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
	__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
	__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end,
	__mul = function(a, b) if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end return vec(a * b.X, a * b.Y, a * b.Z) end,
	__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end,
}
Vector3 = { new = function(x, y, z) return vec(x or 0, y or 0, z or 0) end }
local function cf(p, rot) return setmetatable({ Position = p, rot = rot or 0 }, __C) end
__C = { __mul = function(a, b) return cf(a.Position, a.rot + b.rot) end,
	__index = { ToObjectSpace = function(self, other) return cf(vec(0, 0, 0)) end } }
CFrame = {
	new = function(x, y, z) if type(x) == "table" then return cf(x) end return cf(vec(x or 0, y or 0, z or 0)) end,
	Angles = function(x, y, z) return cf(vec(0, 0, 0), z) end,
}
local function color(r, g, b)
	return setmetatable({ R = r, G = g, B = b }, { __index = { Lerp = function(self, o, t) return color(self.R + (o.R - self.R) * t, self.G + (o.G - self.G) * t, self.B + (o.B - self.B) * t) end } })
end
Color3 = { new = function(r, g, b) return color(r or 0, g or 0, b or 0) end, fromRGB = function(r, g, b) return color(r / 255, g / 255, b / 255) end }
Enum = setmetatable({}, { __index = function(t, k) return setmetatable({}, { __index = function(_, k2) return k .. "." .. tostring(k2) end }) end })
local all = {}
Instance = { new = function(class)
	return setmetatable({ ClassName = class, attrs = {} }, { __index = { SetAttribute = function(self, k, v) self.attrs[k] = v end } })
end }
__Models = { P = function(parent, props)
	local part = Instance.new("Part")
	for k, v in props do part[k] = v end
	part.Position = part.CFrame.Position
	table.insert(all, part)
	return part
end }
script = { Parent = {} }
local function __module()
''' + src + r'''
end
local EnemyModels = __module()
for _, c in { ''' + lua_cases + r''' } do
	all = {}
	EnemyModels.enemy({ name = "x", body = c.body, accent = c.accent, size = c.size, kind = c.kind, theme = c.theme }, c.elite)
	print("MODEL")
	for _, p in all do
		if p.Name ~= "Root" and (p.Transparency or 0) < 1 then
			local col = p.Color or Color3.new(0.5, 0.5, 0.5)
			print(string.format("%f %f %f %f %f %f %f %f %f %d %f %d", p.Position.X, p.Position.Y, p.Position.Z, p.Size.X, p.Size.Y, p.Size.Z, col.R, col.G, col.B,
				p.Material == "Material.Neon" and 1 or 0, p.CFrame.rot, p.Material == "Material.Metal" and 1 or 0))
		end
	end
end
'''
open("/tmp/render_enemies.luau", "w").write(harness)
r = subprocess.run([os.path.expanduser("~/tools/luau"), "/tmp/render_enemies.luau"], capture_output=True, text=True)
if r.returncode != 0 or "MODEL" not in r.stdout: print(r.stdout[-2000:], r.stderr[-3000:]); sys.exit(1)
models = []
for line in r.stdout.splitlines():
    if line == "MODEL": models.append([])
    elif line.strip(): models[-1].append([float(x) for x in line.split()])
print([len(m) for m in models])

SS = 2
CW, CH = 620 * SS, 640 * SS
def norm(v): return v / np.linalg.norm(v)
def render(boxes, yaw=-32, pitch=16):
    ya, pi = math.radians(yaw), math.radians(pitch)
    # cámara delante (el frente es -Z), algo a un lado y por encima
    campos = np.array([math.sin(ya) * math.cos(pi), math.sin(pi), -math.cos(ya) * math.cos(pi)])
    fwd = -campos
    right = norm(np.cross(fwd, np.array([0, 1, 0.0])))
    up = np.cross(right, fwd)
    light = norm(np.array([-0.5, 0.9, -0.55]))
    quads = []
    pts_all = []
    for b in boxes:
        c = np.array(b[0:3]); h = np.array(b[3:6]) / 2; col = np.array(b[6:9]); neon = b[9] > 0; rot = b[10]; metal = b[11] > 0
        cr, sr = math.cos(rot), math.sin(rot)
        R = np.array([[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]])
        for axis in range(3):
            for sgn in (-1, 1):
                n = np.zeros(3); n[axis] = sgn
                nw = R @ n
                if nw @ campos <= 1e-6: continue
                a1, a2 = [(1, 2), (0, 2), (0, 1)][axis]
                cs = []
                for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = np.zeros(3); p[axis] = sgn * h[axis]; p[a1] = u * h[a1]; p[a2] = v * h[a2]
                    cs.append(c + R @ p)
                if neon: shade = col * 1.0 + 0.25
                else:
                    d = max(0.0, nw @ light)
                    shade = col * (0.42 + 0.72 * d)
                    if metal: shade = shade * 0.9 + 0.1 * d
                    if nw[1] > 0.9: shade = shade + 0.05
                quads.append((cs, np.clip(shade, 0, 1), neon))
                pts_all += cs
    P = np.array(pts_all)
    xs, ys = P @ right, P @ up
    scale = min((CW * 0.86) / (xs.max() - xs.min()), (CH * 0.8) / (ys.max() - ys.min()))
    ox = CW / 2 - (xs.max() + xs.min()) / 2 * scale
    oy = CH * 0.9 + ys.min() * scale
    zbuf = np.full((CH, CW), np.inf); img = np.zeros((CH, CW, 3)); ident = np.zeros((CH, CW), dtype=np.int32); glow = np.zeros((CH, CW, 3))
    for qi, (cs, shade, neon) in enumerate(quads, 1):
        S = np.array([[p @ right * scale + ox, oy - p @ up * scale, p @ fwd] for p in cs])
        for tri in ((0, 1, 2), (0, 2, 3)):
            a, b, c = S[tri[0]], S[tri[1]], S[tri[2]]
            x0, x1 = int(max(0, math.floor(min(a[0], b[0], c[0])))), int(min(CW - 1, math.ceil(max(a[0], b[0], c[0]))))
            y0, y1 = int(max(0, math.floor(min(a[1], b[1], c[1])))), int(min(CH - 1, math.ceil(max(a[1], b[1], c[1]))))
            if x1 < x0 or y1 < y0: continue
            X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(den) < 1e-9: continue
            w0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den
            w1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den
            w2 = 1 - w0 - w1
            e = -1e-4
            Z = w0 * a[2] + w1 * b[2] + w2 * c[2]
            sub = zbuf[y0:y1 + 1, x0:x1 + 1]
            m = (w0 >= e) & (w1 >= e) & (w2 >= e) & (Z < sub - 1e-7)
            sub[m] = Z[m]
            img[y0:y1 + 1, x0:x1 + 1][m] = shade
            ident[y0:y1 + 1, x0:x1 + 1][m] = qi
            glow[y0:y1 + 1, x0:x1 + 1][m] = shade if neon else 0
    mask = ident > 0
    # contornos: cambio de cara
    edge = np.zeros_like(mask)
    for dy, dx in ((0, 1), (1, 0)):
        d = ident != np.roll(ident, (dy, dx), (0, 1))
        edge |= d
    edge &= (mask | np.roll(mask, 1, 0) | np.roll(mask, 1, 1))
    img[edge & mask] *= 0.45
    return img, mask, edge & ~mask, glow, oy

W = 4 * 620; H = 2 * 700 + 150
sheet = Image.new("RGB", (W, H), (24, 22, 34))
dr = ImageDraw.Draw(sheet)
for y in range(H):
    t = y / H
    dr.line([(0, y), (W, y)], fill=(int(30 + 14 * t), int(26 + 10 * t), int(44 + 22 * t)))
def font(sz, bold=True):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",):
        if os.path.exists(p): return ImageFont.truetype(p, sz)
    return ImageFont.load_default()
dr.text((40, 30), "DRILLVERSE · Enemigos a pie", font=font(64), fill=(255, 255, 255))
dr.text((42, 104), "Render propio hecho con las piezas reales de EnemyModels.lua (no es una captura de Roblox Studio)", font=font(26, False), fill=(190, 190, 210))
for i, (case, boxes) in enumerate(zip(CASES, models)):
    img, mask, outer, glow, oy = render(boxes)
    col, row = i % 4, i // 4
    x0, y0 = col * 620, 150 + row * 700
    # suelo y sombra
    acc = case[4]
    shadow = Image.new("L", (CW, CH), 0)
    ImageDraw.Draw(shadow).ellipse([CW * 0.2, oy - CH * 0.05, CW * 0.8, oy + CH * 0.05], fill=150)
    shadow = shadow.filter(ImageFilter.GaussianBlur(14 * SS)).resize((620, 640), Image.LANCZOS)
    sheet.paste(Image.new("RGB", (620, 640), (10, 8, 16)), (x0, y0), shadow)
    rgba = np.zeros((CH, CW, 4)); rgba[..., :3] = img; rgba[..., 3] = mask
    rgba[outer] = (0.05, 0.04, 0.08, 1)
    im = Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), "RGBA").resize((620, 640), Image.LANCZOS)
    g = Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8), "RGB").resize((620, 640), Image.LANCZOS).filter(ImageFilter.GaussianBlur(9))
    region = sheet.crop((x0, y0, x0 + 620, y0 + 640))
    region = Image.fromarray(np.clip(np.asarray(region).astype(float) + np.asarray(g) * 0.55, 0, 255).astype(np.uint8))
    region.paste(im, (0, 0), im)
    g2 = Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8), "RGB").resize((620, 640), Image.LANCZOS).filter(ImageFilter.GaussianBlur(5))
    region = Image.fromarray(np.clip(np.asarray(region).astype(float) + np.asarray(g2) * 0.3, 0, 255).astype(np.uint8))
    sheet.paste(region, (x0, y0))
    f = font(30)
    tw = dr.textlength(case[0], font=f)
    dr.text((x0 + 310 - tw / 2, y0 + 645), case[0], font=f, fill=tuple(min(255, int(c * 0.6 + 110)) for c in acc))
sheet.save(out)
print("ok", out, sheet.size)
