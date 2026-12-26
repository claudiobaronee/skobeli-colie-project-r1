"""Os pedaços de comida que aparecem tanto nos pratos quanto nos itens caídos."""
import math

from mathutils import noise

from forja import BRILHO, FOSCO, METAL, V, curve, dark, light, mix, place, smooth, turn

PEIXES = {
    # lombo, barriga, barbatana, comprimento, altura, largura
    "lambari": ("8fb0c4", "f2f4ee", "e07a4a", 0.26, 0.32, 0.17),
    "truta": ("7f9a5e", "f2cfa8", "c98a5a", 0.42, 0.29, 0.18),
    "bagre": ("6f6a72", "cfc4b8", "5a545e", 0.48, 0.24, 0.23),
    "tucunare": ("9fb23e", "f3c94a", "e0703a", 0.46, 0.36, 0.19),
    "dourado": ("f0a526", "ffe9a0", "e8622c", 0.52, 0.33, 0.18),
    "peixe_cego": ("e8c3cc", "fbeef0", "f0a9ba", 0.36, 0.3, 0.2),
}


def peixe(m, tipo, assado=0.0, finish=METAL, olhos=(-1, 1)):
    """Um peixe no eixo z, com a cabeça em +z, o corpo de lado a lado em x. No
    prato só se vê o olho de cima (`olhos`)."""
    lombo, barriga, nadadeira, comprido, alto, largo = PEIXES[tipo]
    if assado:
        lombo, barriga, nadadeira = mix(lombo, "a8602a", assado), mix(barriga, "e0a050", assado), mix(nadadeira, "7a3f1e", assado)
    L = comprido
    perfil = curve([(-0.40, 0.16, 0.16), (-0.28, 0.32, 0.34), (-0.08, 0.86, 0.85), (0.12, 1.0, 1.0), (0.28, 0.86, 0.95), (0.4, 0.56, 0.7), (0.475, 0.26, 0.4), (0.49, 0.03, 0.05)], 3)
    aneis = []
    for z, h, w in perfil:
        aneis.append([V(math.cos(a) * w * largo * 0.5 * L, math.sin(a) * h * alto * 0.5 * L * (1.0 if math.sin(a) > 0 else 0.92), z * L) for a in [math.tau * (s + 0.5) / 14 for s in range(14)]])

    def pinta(p, n, c):
        x, y, z = p.x / L, p.y / (alto * 0.5 * L), p.z / L
        cor = mix(barriga, lombo, smooth(-0.25, 0.3, y))
        cor = dark(cor, 0.16 * smooth(0.6, 1.0, y))
        # A guelra, uma meia-lua escura.
        guelra = abs(math.hypot(z - 0.4, y * 0.16) - 0.165)
        if z < 0.32 and abs(y) < 0.75:
            cor = mix(dark(cor, 0.4), cor, smooth(0.0, 0.03, guelra))
        if tipo == "tucunare":
            faixa = min(abs(z - k) for k in (0.12, -0.06, -0.22))
            cor = mix(dark(lombo, 0.65), cor, max(smooth(0.012, 0.035, faixa), smooth(0.0, -0.3, y)))
        elif tipo == "truta":
            if y > -0.1 and noise.noise(p / L * 26.0) > 0.28:
                cor = mix(cor, "5a3a30", 0.7)
            cor = mix(cor, "e88a7a", 0.55 * (1 - smooth(0.05, 0.28, abs(y))))
        elif tipo == "lambari":
            cor = mix(cor, "f2b53a", 0.6 * (1 - smooth(0.04, 0.2, abs(y - 0.12))))
        elif tipo == "dourado":
            cor = mix(cor, "c8741a", 0.45 * smooth(0.3, 0.9, math.sin(y * 16.0)) * smooth(0.3, 0.2, z))
        if assado:
            # As marcas da grelha, em diagonal.
            risca = abs(((z + y * 0.06) * 8.0) % 1.0 - 0.5)
            if -0.3 < z < 0.26:
                cor = mix("3a1f14", cor, smooth(0.06, 0.16, risca))
        return cor

    m.loft(aneis, lombo, finish=finish, angle=80, paint=pinta)
    fundo = {"angle": 80, "finish": finish}
    leque = lambda p, n, c: mix(c, dark(c, 0.35), 0.8 if math.sin(math.atan2(p.y, -(p.z / L + 0.33) * L) * 22) > 0.3 else 0.0)
    e = 0.024 * L
    m.push(place(0, 0, 0, rot=turn(y=-90)))
    # No plano (z, y) do peixe: x daqui é o z dele.
    cauda = [(-0.36, 0.03), (-0.46, 0.13), (-0.56, 0.19), (-0.535, 0.08), (-0.5, 0.0), (-0.535, -0.08), (-0.56, -0.19), (-0.46, -0.13), (-0.36, -0.03)]
    for forma in (cauda, [(0.18, alto * 0.42), (0.1, alto * 0.5 + 0.075), (-0.02, alto * 0.5 + 0.06), (-0.14, alto * 0.42 + 0.035), (-0.18, alto * 0.3)], [(-0.06, -alto * 0.36), (-0.15, -alto * 0.42 - 0.06), (-0.21, -alto * 0.3 - 0.03), (-0.2, -alto * 0.2)]):
        m.slab([(x * L, y * L) for x, y in forma], e, nadadeira, bevel=e * 0.3, segments=1, angle=50, finish=finish, paint=lambda p, n, c: mix(dark(c, 0.22), light(c, 0.12), smooth(0.05, 0.2, abs(p.y) / L)))
    m.pop()
    for lado in (-1, 1):
        w = largo * 0.5 * L
        m.leaf((lado * w * 0.9, -alto * 0.12 * L, 0.2 * L), (lado * (w + 0.055 * L), -alto * 0.26 * L, 0.04 * L), 0.085 * L, nadadeira, up=(lado, 0.4, 0), arch=0.008, thick=0.008 * L + 0.001, finish=finish)
        if tipo != "peixe_cego" and lado in olhos:
            olho = (lado * w * 0.68, alto * 0.13 * L, 0.385 * L)
            m.blob(olho, 0.031 * L, "f8f4e6" if assado < 0.5 else "f3ead2", detail=2, finish=finish)
            m.blob((olho[0] + lado * 0.0145 * L, olho[1], olho[2] + 0.005 * L), 0.0205 * L, "1c1614", detail=2, finish=finish)
        if tipo == "bagre":
            m.tube([(lado * 0.03 * L, -0.03 * L, 0.46 * L), (lado * 0.13 * L, -0.055 * L, 0.5 * L), (lado * 0.19 * L, -0.02 * L, 0.42 * L)], [0.009 * L, 0.006 * L, 0.001], dark(lombo, 0.2), sides=6, steps=3, finish=finish)


def cenoura(m, comprido=0.2, raio=0.035, cor="f08a34", folhas=True):
    """De pé: a ponta embaixo, na origem, e as folhas em cima."""
    m.lathe([(0, 0), (raio * 0.35, comprido * 0.12), (raio * 0.66, comprido * 0.4), (raio * 0.95, comprido * 0.8), (raio * 0.9, comprido * 0.95), (raio * 0.4, comprido), (0, comprido)], cor, sides=12, angle=60, paint=lambda p, n, c: dark(c, 0.25) if math.sin(p.y / comprido * 40 + math.atan2(p.x, p.z) * 2) > 0.82 else c)
    if folhas:
        for i in range(5):
            a = math.tau * i / 5
            m.leaf((0, comprido * 0.98, 0), (math.cos(a) * comprido * 0.28, comprido * (1.42 + 0.1 * (i % 2)), math.sin(a) * comprido * 0.28), comprido * 0.17, "5f9e3a", up=(math.cos(a), 0.2, math.sin(a)), arch=0.02)


def rodela(m, spot, raio, casca, miolo, rot=None, alto=0.02):
    m.push(place(*spot, rot=rot))
    m.lathe([(0, 0, 1), (raio * 0.82, 0, 0), (raio, alto * 0.25, 0), (raio, alto * 0.75, 0), (raio * 0.84, alto, 1), (0, alto, 1)], [casca, miolo], sides=14, angle=50)
    m.pop()


def limao(m, spot, raio, rot=None, alto=0.022):
    m.push(place(*spot, rot=rot))
    m.lathe([(0, 0, 1), (raio * 0.86, 0, 0), (raio, alto * 0.3, 0), (raio, alto * 0.7, 0), (raio * 0.86, alto, 1), (raio * 0.45, alto, 1), (0, alto, 1)], ["9cc43a", "eef0a0"], sides=16, angle=50)
    for i in range(7):
        a = math.tau * i / 7
        m.slab([(raio * 0.12, 0), (raio * 0.62, raio * 0.2), (raio * 0.72, 0), (raio * 0.62, -raio * 0.2)], 0.004, "cfe05a", spot=(0, alto + 0.0005, 0), rot=turn(x=-90) @ turn(z=math.degrees(a)), bevel=0.001, segments=1)
    m.pop()


def raminho(m, spot, tamanho, cor="4f9a3c", folhas=6, seed=0.0):
    """Um raminho deitado, aberto em roda."""
    for i in range(folhas):
        a = math.tau * i / folhas + seed
        longe = tamanho * (1.0 if i % 2 == 0 else 0.7)
        m.leaf(spot, (spot[0] + math.cos(a) * longe, spot[1] + tamanho * 0.3, spot[2] + math.sin(a) * longe), tamanho * 0.55, light(cor, 0.12 * (i % 2)), arch=tamanho * 0.25, thick=tamanho * 0.05)


def erva(m, cor, tamanho=0.3, hastes=5, flor=None, abre=0.45):
    """Um maço amarrado, de pé."""
    for i in range(hastes):
        a = math.tau * i / hastes + 0.3
        f = V(math.cos(a), 0, math.sin(a)) * (abre * tamanho * (0.55 if i % 2 else 1.0))
        topo = V(0, tamanho * (1.0 if i % 2 == 0 else 1.15)) + f
        meio = V(0, tamanho * 0.45) + f * 0.3
        m.tube([(f.x * -0.25, 0, f.z * -0.25), meio, topo], [0.009, 0.0075, 0.003], dark(cor, 0.25), sides=6, steps=4)
        for k in range(5):
            t = 0.42 + 0.13 * k
            p = meio.lerp(topo, (t - 0.42) / 0.55)
            for lado in (-1, 1):
                b = a + lado * 1.35 + k * 0.5
                l = tamanho * (0.26 - 0.026 * k)
                m.leaf(p, p + V(math.cos(b) * l, l * 0.42, math.sin(b) * l), l * 0.5, light(cor, 0.05 * k), arch=l * 0.18)
        if flor:
            m.blob(topo, tamanho * 0.055, flor, detail=1, rough=0.15)
    m.ring((0, tamanho * 0.27, 0), 0.031, 0.0085, "d6b987", sides=12, inner=6)
    m.ring((0, tamanho * 0.32, 0), 0.032, 0.0085, "d6b987", rot=turn(z=9), sides=12, inner=6)


def cogumelo(m, spot, alto, raio, chapeu, pe="f1e4cc", rot=None, pintas=None, brilho=False):
    m.push(place(*spot, rot=rot))
    m.lathe([(0, 0), (raio * 0.42, 0), (raio * 0.36, alto * 0.3), (raio * 0.27, alto * 0.72), (raio * 0.3, alto * 0.8), (0, alto * 0.8)], pe, sides=12, angle=60, paint=lambda p, n, c: mix(dark(c, 0.15), c, smooth(0, alto * 0.5, p.y)))
    m.lathe([(0, alto * 0.76, 1), (raio * 0.8, alto * 0.66, 1), (raio * 0.97, alto * 0.66, 0), (raio * 1.02, alto * 0.75, 0), (raio * 0.86, alto * 0.98, 0), (raio * 0.52, alto * 1.16, 0), (raio * 0.2, alto * 1.24, 0), (0, alto * 1.25, 0)], [chapeu, mix(pe, chapeu, 0.35)], sides=18, angle=60, finish=FOSCO, paint=lambda p, n, c: mix(c, light(c, 0.35), smooth(0.8, 1.25, p.y / alto)) if n.y > 0 else c)
    if pintas:
        for i in range(8):
            a = 2.4 * i
            r = raio * (0.2 + 0.62 * ((i * 0.37) % 1.0))
            y = alto * (1.25 - 0.36 * (r / raio) ** 2.1)
            m.blob((math.cos(a) * r, y - 0.002, math.sin(a) * r), (raio * 0.13, raio * 0.06, raio * 0.13), pintas, detail=1, finish=BRILHO if brilho else FOSCO)
    m.pop()


def coxa(m, comprido, carne="b5602c", osso="f5ead2"):
    """Uma coxa assada deitada no eixo x, com o osso em +x."""
    L = comprido
    m.tube([(-0.5 * L, 0, 0), (-0.45 * L, 0.0, 0), (-0.22 * L, 0.02 * L, 0), (0.05 * L, 0.02 * L, 0), (0.22 * L, 0.0, 0), (0.3 * L, 0, 0)], [0.02 * L, 0.17 * L, 0.29 * L, 0.21 * L, 0.095 * L, 0.05 * L], carne, sides=14, steps=3, rough=0.02, angle=70, paint=lambda p, n, c: mix(dark(c, 0.28), light(c, 0.14), smooth(-0.6, 0.9, n.y) * 0.8 + 0.5 * noise.noise(p / L * 7)))
    m.tube([(0.2 * L, 0, 0), (0.44 * L, 0, 0)], [0.045 * L, 0.04 * L], osso, sides=10, steps=2)
    for z in (-1, 1):
        m.blob((0.47 * L, 0, z * 0.035 * L), 0.055 * L, osso, detail=2)


def bife(m, spot, raio, rot=None):
    """Um naco com gordura na beira e osso."""
    m.push(place(*spot, rot=rot))
    forma = lambda _i, a, r, y: (r * (1 + 0.16 * math.cos(a) + 0.1 * math.sin(2 * a)), y)
    h = raio * 0.42
    m.lathe([(0, 0, 1), (raio * 0.8, 0, 1), (raio * 0.98, h * 0.2, 0), (raio, h * 0.6, 0), (raio * 0.88, h * 0.95, 0), (raio * 0.8, h, 1), (raio * 0.4, h * 1.06, 1), (0, h * 1.08, 1)], ["f6dcc8", "cf4a42"], sides=22, wave=forma, angle=50, paint=lambda p, n, c: mix(c, "f3b5a4", 0.75 * smooth(0.22, 0.42, noise.noise(p / raio * V(3, 3, 3).x * 1.5))) if c[1] < 0.5 else c)
    m.lathe([(raio * 0.09, h * 0.9), (raio * 0.2, h * 0.9), (raio * 0.2, h * 1.2), (raio * 0.09, h * 1.2)], "fbf2de", sides=12, close=True, bevel=0.004)
    m.pop()


def arroz(m, spot, tamanho, cor="fbf6ea", graos=46):
    """Um montinho com grãos por cima."""
    x, y, z = spot
    r, h = tamanho
    m.blob((x, y, z), (r, h, r), cor, detail=3, rough=0.1, freq=6, angle=80)
    for i in range(graos):
        a, k = m.rng.uniform(0, math.tau), math.sqrt(m.rng.uniform(0.0, 0.92))
        alto = math.sqrt(max(0.0, 1 - k * k))
        m.blob((x + math.cos(a) * r * k, y + h * alto * 1.01, z + math.sin(a) * r * k), (0.017, 0.0085, 0.0085), light(cor, 0.4), detail=1, rot=turn(y=m.rng.uniform(0, 180), z=m.rng.uniform(-25, 25)))
