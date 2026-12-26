"""O que cai no chão: ingredientes, pedras e minérios, o pergaminho e as peças de
armadura. De pé no chão, com uns 0,35 m: grandes, para se ver de longe."""
import math

from mathutils import noise

from comida import PEIXES, arroz, bife, cenoura, cogumelo, coxa, erva, peixe, raminho
from forja import BRILHO, FOSCO, METAL, Model, V, dark, light, mix, place, smooth, turn
from pratos import amoras

CORDA, OURO = "d6b987", "e8b045"


def item_peixe(tipo):
    m = Model(tipo)
    # De lado, num arco, como quem acabou de sair da água.
    L = PEIXES[tipo][3]
    s = 0.42 / L * {"lambari": 0.8, "dourado": 1.15, "bagre": 1.1}.get(tipo, 1.0)
    m.push(place(0, 0.17, 0, rot=turn(y=90) @ turn(x=-16), scale=s))
    peixe(m, tipo)
    m.pop()
    return m


def saco(m, cor, boca=0.105, alto=0.24, raio=0.15):
    pano = lambda p, n, c: mix(c, dark(c, 0.25), 0.5 * smooth(0.0, 0.4, noise.noise(p * 16)))
    m.lathe([(0, 0), (raio * 0.8, 0), (raio, alto * 0.16), (raio * 1.04, alto * 0.45), (raio * 0.86, alto * 0.78), (boca * 0.92, alto * 0.9), (boca * 1.18, alto * 1.0), (boca * 1.22, alto * 1.06), (boca, alto * 1.02), (boca * 0.85, alto * 0.88), (0, alto * 0.86)], cor, sides=24, wave=lambda i, a, r, y: (r * (1 + 0.045 * math.sin(a * 5 + i) + 0.02 * math.sin(a * 9)), y), angle=70, paint=pano)
    m.ring((0, alto * 0.88, 0), boca * 1.02, 0.0095, dark(CORDA, 0.2), sides=20, inner=6)
    m.tube([(0.02, alto * 0.88, boca), (0.045, alto * 0.74, boca * 1.35), (0.03, alto * 0.58, raio * 1.08)], [0.0075, 0.007, 0.004], dark(CORDA, 0.2), sides=6)


def arroz_saco():
    m = Model("arroz")
    saco(m, "cdb287")
    arroz(m, (0, 0.215, 0), (0.105, 0.065), graos=40)
    for i in range(7):
        a = 0.6 + i * 0.35
        m.blob((math.cos(a) * 0.19, 0.008, math.sin(a) * 0.19), (0.017, 0.0085, 0.0085), "fffaf0", detail=1, rot=turn(y=50 * i))
    return m


def especiarias():
    m = Model("especiarias")
    saco(m, "a8553c", alto=0.2, raio=0.13)
    m.lathe([(0, 0.17), (0.09, 0.172), (0.055, 0.225), (0.02, 0.26), (0, 0.265)], "f09a2a", sides=20, angle=70, paint=lambda p, n, c: mix(c, "d8532a", 0.8 * smooth(-0.1, 0.35, noise.noise(p * 22))))
    # Pimentas e um pau de canela encostados.
    for x, z, g in ((0.15, 0.1, 30), (0.2, 0.03, -20)):
        m.push(place(x, 0.024, z, rot=turn(y=g)))
        m.tube([(-0.055, 0, 0), (0, 0.008, 0), (0.045, 0.002, 0.012), (0.075, -0.01, 0.03)], [0.016, 0.0215, 0.015, 0.002], "d8302a", sides=9, finish=METAL)
        m.tube([(-0.05, 0, 0), (-0.068, 0.004, 0), (-0.09, 0.02, 0)], [0.0125, 0.007, 0.004], "5f9e3a", sides=6)
        m.pop()
    for i in range(3):
        m.tube([(-0.2 + i * 0.022, 0.02 + 0.016 * (i == 1), 0.06), (-0.12 + i * 0.022, 0.02 + 0.016 * (i == 1), 0.2)], [0.0165, 0.0165], light("8f4f2a", 0.08 * i), sides=9, steps=2, angle=50)
    return m


def feijoada():
    m = Model("feijoada")
    barro = "5a4038"
    m.lathe([(0, 0), (0.13, 0), (0.18, 0.04), (0.2, 0.1), (0.185, 0.165), (0.17, 0.185), (0.18, 0.2), (0.16, 0.2), (0.15, 0.17), (0, 0.165)], barro, sides=28, angle=60)
    m.lathe([(0, 0.15), (0.155, 0.165), (0.09, 0.178), (0, 0.182)], "3f2018", sides=24, angle=70, finish=METAL)
    for lado in (-1, 1):
        m.tube([(lado * 0.18, 0.14, -0.045), (lado * 0.24, 0.155, -0.025), (lado * 0.24, 0.155, 0.025), (lado * 0.18, 0.14, 0.045)], [0.015, 0.016, 0.016, 0.015], barro, sides=8)
    for i in range(20):
        a, k = 2.4 * i, math.sqrt((i + .5) / 20) * 0.135
        m.blob((math.cos(a) * k, 0.183, math.sin(a) * k), (0.021, 0.0125, 0.0135), light("6a3024", 0.05 * (i % 3)), detail=2, rot=turn(y=70 * i))
    for x, z, g in ((0.05, 0.05, 20), (-0.065, 0.02, -40), (0.02, -0.075, 80)):
        m.push(place(x, 0.198, z, rot=turn(y=g, z=8)))
        m.lathe([(0, -0.013, 1), (0.031, -0.013, 0), (0.035, 0, 0), (0.031, 0.013, 0), (0, 0.013, 1)], ["9a3a2a", "d9705a"], sides=14, angle=50)
        m.pop()
    m.leaf((-0.02, 0.2, 0.06), (-0.1, 0.225, 0.12), 0.05, "4f8a3c")
    m.leaf((-0.02, 0.2, 0.06), (0.03, 0.225, 0.13), 0.045, "5f9e44")
    return m


def carne():
    m = Model("carne")
    m.push(place(0, 0.19, 0, rot=turn(x=74, z=-10)))
    bife(m, (0, -0.04, 0), 0.19)
    m.pop()
    return m


def carne_de_caca():
    m = Model("carne_de_caca")
    m.push(place(0, 0.19, 0, rot=turn(z=38, y=-10)))
    coxa(m, 0.46, "b8493c", "fbf0da")
    m.pop()
    return m


def coelho():
    """A peça do coelho amarrada com barbante."""
    m = Model("coelho")
    m.push(place(0, 0.13, 0))
    m.tube([(-0.19, 0, 0), (-0.16, 0.0, 0), (-0.05, 0.015, 0), (0.08, 0.01, 0), (0.17, 0, 0), (0.2, 0, 0)], [0.03, 0.095, 0.115, 0.11, 0.08, 0.02], "dd8f78", sides=14, angle=80, paint=lambda p, n, c: mix(c, "f6d8c6", 0.75 * smooth(0.0, 0.35, noise.noise(p * 13))))
    for x, r in ((-0.11, 0.112), (-0.02, 0.123), (0.07, 0.119), (0.14, 0.1)):
        m.ring((x, 0.01, 0), r, 0.0065, CORDA, rot=turn(z=90), sides=18, inner=6)
    m.pop()
    for lado in (-1, 1):
        m.push(place(0.1, 0.09, lado * 0.09, rot=turn(y=-lado * 26, z=18)))
        coxa(m, 0.24, "d98268", "fbf0da")
        m.pop()
    raminho(m, (-0.03, 0.258, 0.0), 0.075, "5f9e44", 5)
    return m


def legumes():
    m = Model("legumes")
    m.push(place(-0.12, 0.03, 0.04, rot=turn(z=16, x=8)))
    cenoura(m, 0.24, 0.048)
    m.pop()
    # O tomate e o repolho.
    m.push(place(0.12, 0, 0.09))
    m.lathe([(0, 0), (0.045, 0.004), (0.08, 0.04), (0.082, 0.075), (0.055, 0.11), (0.018, 0.112), (0, 0.105)], "e0402f", sides=20, finish=METAL, angle=80, wave=lambda i, a, r, y: (r * (1 + 0.04 * math.cos(a * 5)), y))
    for i in range(5):
        a = math.tau * i / 5
        m.leaf((0, 0.11, 0), (math.cos(a) * 0.05, 0.108, math.sin(a) * 0.05), 0.022, "4f8a34", arch=0.008)
    m.tube([(0, 0.105, 0), (0.006, 0.14, 0)], [0.007, 0.006], "4f8a34", sides=6)
    m.pop()
    m.push(place(0.05, 0.105, -0.07))
    m.blob((0, 0, 0), 0.105, "a9d46a", detail=3, angle=80)
    for i in range(9):
        a = math.tau * i / 9
        alto = 0.1 if i % 2 else 0.045
        b = V(math.cos(a), 0, math.sin(a))
        m.tube([b * 0.05 + V(0, -0.09), b * 0.108 + V(0, -0.03), b * 0.118 + V(0, 0.03), b * 0.085 + V(0, alto)], [(0.022, 0.006), (0.056, 0.007), (0.056, 0.007), (0.012, 0.003)], light("7cb548", 0.14 * (i % 2)), sides=8, side=(-b.z, 0, b.x), angle=70)
    m.pop()
    return m


def mel():
    m = Model("mel")
    pote = "d98a3a"
    m.lathe([(0, 0), (0.095, 0), (0.135, 0.035), (0.15, 0.1), (0.13, 0.165), (0.1, 0.19), (0.115, 0.205), (0.115, 0.228), (0.095, 0.232), (0.09, 0.2), (0, 0.2)], pote, sides=26, angle=50)
    m.lathe([(0.139, 0.06), (0.152, 0.075), (0.156, 0.1), (0.148, 0.125), (0.136, 0.11)], "f6e3b5", sides=26, close=True, angle=60)
    m.lathe([(0, 0.19), (0.092, 0.215), (0.05, 0.226), (0, 0.23)], "ffb52a", sides=22, finish=METAL, angle=80)
    # O mel que escorre pela borda.
    for a, d in ((0.9, 0.09), (1.35, 0.05), (2.6, 0.07)):
        x, z = math.cos(a), math.sin(a)
        m.tube([(x * 0.09, 0.225, z * 0.09), (x * 0.122, 0.228, z * 0.122), (x * 0.127, 0.2, z * 0.127), (x * 0.142, 0.21 - d, z * 0.142), (x * 0.148, 0.2 - d, z * 0.148)], [0.02, 0.021, 0.016, 0.0165, 0.005], "ffb52a", sides=9, finish=METAL)
    # A colher de mel.
    m.push(place(-0.02, 0.21, 0, rot=turn(z=24, x=-8)))
    m.tube([(0, 0, 0), (0, 0.2, 0)], [0.009, 0.0095], "a56f3e", sides=8, steps=2)
    m.blob((0, 0.205, 0), 0.0155, "a56f3e", detail=2)
    m.pop()
    m.blob((0.0, 0.1, 0.157), (0.034, 0.03, 0.008), "8a4a22", detail=2)
    return m


def amora():
    m = Model("amora")
    for x, y, z, r, c in ((-0.09, 0.09, 0.03, 0.092, "6a2f86"), (0.1, 0.085, 0.05, 0.085, "7a3a9a"), (0.01, 0.09, -0.1, 0.088, "8a2f6e"), (0.01, 0.215, 0.0, 0.088, "6f3190")):
        amoras(m, (x, y, z), r, c)
    for a in (0.3, 1.6, 2.9, 4.2, 5.4):
        m.leaf((0.01, 0.29, 0), (0.01 + math.cos(a) * 0.09, 0.288, math.sin(a) * 0.09), 0.045, "5fa544", arch=0.018)
    m.tube([(0.01, 0.28, 0), (0.02, 0.33, 0), (0.045, 0.37, 0)], [0.01, 0.008, 0.007], "7a5a34", sides=6)
    return m


def ervas_do_mato():
    m = Model("ervas_do_mato")
    erva(m, "6fa844", 0.32, 6, abre=0.42)
    return m


def ervas_raras():
    m = Model("ervas_raras")
    erva(m, "3f9a7a", 0.32, 5, flor="c69aff", abre=0.42)
    for i in range(5):
        a = math.tau * i / 5 + 0.3
        k = 0.42 * 0.32 * (0.55 if i % 2 else 1.0)
        y = 0.32 * (1.0 if i % 2 == 0 else 1.15)
        for j in range(5):
            b = math.tau * j / 5
            m.leaf((math.cos(a) * k, y, math.sin(a) * k), (math.cos(a) * k + math.cos(b) * 0.045, y + 0.02, math.sin(a) * k + math.sin(b) * 0.045), 0.032, "b07af0", arch=0.008, finish=FOSCO)
    return m


def cogumelo_das_cavernas():
    m = Model("cogumelo_das_cavernas")
    cogumelo(m, (-0.03, 0, 0), 0.25, 0.155, "4a74e0", pintas="6fd0ff", rot=turn(z=5), brilho=True)
    cogumelo(m, (0.13, 0, 0.06), 0.135, 0.085, "5a86f0", pintas="6fd0ff", rot=turn(z=-14), brilho=True)
    cogumelo(m, (-0.1, 0, 0.13), 0.085, 0.056, "5a86f0", rot=turn(x=16))
    return m


def musgo_luminoso():
    m = Model("musgo_luminoso")
    m.blob((0, 0.05, 0), (0.17, 0.07, 0.14), "7d7684", detail=2, rough=0.25, chip=5, angle=16)
    for i in range(15):
        a, k = 2.4 * i, math.sqrt((i + .5) / 15)
        m.blob((math.cos(a) * k * 0.14, 0.115 - 0.05 * k * k, math.sin(a) * k * 0.115), m.rng.uniform(0.038, 0.058), mix("2f9a78", "58c890", (i * 0.31) % 1), detail=2, rough=0.35, freq=9, angle=80)
    for i in range(9):
        a, k = 2.4 * i + 1, math.sqrt((i + .5) / 9) * 0.12
        x, z, h = math.cos(a) * k, math.sin(a) * k, 0.2 + 0.05 * math.sin(i * 2.1)
        m.tube([(x, 0.12, z), (x * 1.15, h, z * 1.15)], [0.0045, 0.003], "7ad8a0", sides=5, steps=2)
        m.blob((x * 1.15, h + 0.008, z * 1.15), 0.0155, "5cf0a0", detail=2, finish=BRILHO)
    return m


def ovo_de_aranha():
    m = Model("ovo_de_aranha")
    casca = lambda p, n, c: mix(c, "8a5fc0", 0.9 * smooth(0.14, 0.26, noise.noise(p * 15)))
    m.lathe([(0, 0.02), (0.07, 0.03), (0.115, 0.08), (0.128, 0.14), (0.112, 0.21), (0.075, 0.27), (0.035, 0.3), (0, 0.307)], "efe6f8", sides=26, angle=80, paint=casca, finish=METAL)
    # O ninho de teia.
    for i in range(3):
        m.ring((0, 0.022 + i * 0.016, 0), 0.125 + 0.012 * (1 - abs(i - 1)), 0.0165, light("cfc9da", 0.2 * (i % 2)), rot=turn(x=5 * (i - 1), z=-6 * (i - 1)), sides=22, inner=6)
    for i in range(9):
        a = math.tau * i / 9
        m.tube([(math.cos(a) * 0.128, 0.05, math.sin(a) * 0.128), (math.cos(a) * 0.16, 0.02, math.sin(a) * 0.16), (math.cos(a) * 0.215, 0.003, math.sin(a) * 0.215)], [0.007, 0.0055, 0.002], "ddd8e8", sides=5, steps=2)
    return m


def trufa_negra():
    m = Model("trufa_negra")
    tinta = lambda p, n, c: mix(c, "8a6a5e", 0.8 * smooth(0.2, 0.36, noise.noise(p * 34)))
    m.blob((-0.03, 0.12, 0), (0.135, 0.12, 0.125), "3f2f35", detail=3, rough=0.32, freq=8, angle=70, paint=tinta)
    # A metade cortada, com os veios claros.
    m.push(place(0.13, 0.075, 0.09, rot=turn(x=52, z=-22)))
    veios = lambda p, n, c: mix("efdcc4", c, smooth(0.0, 0.07, abs(noise.noise(p * 32)))) if n.y > 0.7 else c
    m.lathe([(0, -0.055, 0), (0.045, -0.048, 0), (0.078, -0.015, 0), (0.082, 0.01, 0), (0.074, 0.016, 1), (0.06, 0.017, 1), (0.045, 0.0175, 1), (0.03, 0.018, 1), (0.015, 0.018, 1), (0, 0.018, 1)], ["3f2f35", "7a5a4e"], sides=36, angle=40, paint=veios)
    m.pop()
    return m


# --- Pedras e minérios -------------------------------------------------------------

def pedra(nome, cor, veio=None, acabamento=METAL, quina=0.0):
    m = Model(nome)
    tinta = lambda p, n, c: mix(dark(c, 0.12), light(c, 0.14), smooth(-0.3, 0.9, n.y))
    pedras = [((0, 0.115, 0), (0.175, 0.125, 0.15), 15), ((0.125, 0.055, 0.1), (0.075, 0.06, 0.07), 9), ((-0.14, 0.045, 0.085), (0.06, 0.05, 0.055), 8)]
    for spot, tam, lascas in pedras:
        m.blob(spot, tam, cor, detail=3, rough=0.18, chip=lascas, bevel=0.006, segments=1, angle=12, paint=tinta)
    if veio:
        # Pepitas do minério saindo da pedra.
        for i in range(11):
            a = 2.4 * i
            b = 0.95 - 1.15 * (i + 0.5) / 11
            r = math.sqrt(1 - b * b)
            fora = V(math.cos(a) * r, b, math.sin(a) * r)
            t = 0.032 + 0.016 * ((i * 0.37) % 1)
            m.blob((fora.x * 0.142, 0.115 + fora.y * 0.1, fora.z * 0.122), (t, t * 0.9, t), veio, detail=1, chip=3, finish=acabamento, angle=10, paint=lambda p, n, c: light(c, 0.12 * max(0, n.y)))
    m.look = {"edge": 0.4}
    return m


def obsidiana():
    m = Model("obsidiana")
    for x, z, h, r, gx, gz in ((0, 0, 0.33, 0.075, 0, 5), (0.085, 0.03, 0.23, 0.056, 6, -20), (-0.085, 0.03, 0.25, 0.058, 8, 21), (0.01, 0.09, 0.17, 0.048, 26, 0), (0.0, -0.08, 0.2, 0.05, -22, -4)):
        m.push(place(x * 0.7, 0, z * 0.7, rot=turn(x=gx, z=gz)))
        aneis = [[V(math.cos(math.tau * s / 5 + x * 9) * r * k, h * y, math.sin(math.tau * s / 5 + x * 9) * r * k) for s in range(5)] for y, k in ((0, 0.75), (0.25, 1.0), (0.72, 0.8), (1.0, 0.06))]
        m.loft(aneis, ["2f2440", "54387a", "231a30"], pick=lambda i, s: (s + i) % 3, finish=METAL, bevel=0.004, segments=1, angle=12)
        m.pop()
    return m


def carvao():
    m = Model("carvao")
    for i, (x, y, z, t) in enumerate(((-0.08, 0.075, 0.03, 0.095), (0.09, 0.07, 0.05, 0.088), (0.0, 0.07, -0.09, 0.09), (0.01, 0.185, 0.0, 0.088))):
        m.blob((x, y, z), (t, t * 0.85, t), "35323a", detail=2, rough=0.2, chip=11, bevel=0.005, segments=1, angle=12, finish=METAL if i % 2 else FOSCO)
    return m


def madeira():
    m = Model("madeira")
    casca = lambda p, n, c: mix(dark(c, 0.3), light(c, 0.1), smooth(-0.35, 0.35, noise.noise(V(p.x * 5, math.atan2(p.y, p.z) * 5, 0))))
    for y, z, giro in ((0.07, -0.075, 4), (0.07, 0.075, -5), (0.195, 0.0, 9)):
        m.push(place(0, y, z, rot=turn(y=giro) @ turn(z=90)))
        m.lathe([(0, -0.19, 1), (0.03, -0.19, 2), (0.036, -0.19, 1), (0.058, -0.188, 1), (0.068, -0.18, 0), (0.071, -0.08, 0), (0.069, 0.06, 0), (0.068, 0.18, 0), (0.058, 0.188, 1), (0.036, 0.19, 2), (0.03, 0.19, 1), (0, 0.19, 1)], ["7a5236", "e8c288", "c2925a"], sides=18, angle=50, wave=lambda i, a, r, yy: (r * (1 + (0.06 * math.sin(a * 5 + y * 40) if 3 < i < 8 else 0)), yy), paint=lambda p, n, c: casca(p, n, c) if c[0] < 0.55 else c)
        m.pop()
    for x in (-0.09, 0.09):
        pts = [(x, 0.005, -0.14), (x, 0.09, -0.155), (x, 0.235, -0.06), (x, 0.272, 0.0), (x, 0.235, 0.06), (x, 0.09, 0.155), (x, 0.005, 0.14)]
        m.tube(pts, [0.0085] * 7, CORDA, sides=6, steps=4)
    return m


# --- Pergaminho e armaduras ----------------------------------------------------------

def receita():
    """O pergaminho enrolado, com fita e lacre."""
    m = Model("receita")
    papel = "f3dfae"
    tinta = lambda p, n, c: mix(c, "c99a5a", 0.6 * smooth(0.0, 0.45, noise.noise(p * 12)))
    m.push(place(0, 0.2, 0, rot=turn(z=62, x=-8)))
    # A folha em caracol, para se ver as voltas na ponta.
    fora = []
    n = 44
    for i in range(n + 1):
        a = i / n * math.tau * 2.4
        r = 0.018 + 0.047 * i / n
        fora.append((math.cos(a) * r, math.sin(a) * r))
    dentro = [(x * (1 - 0.0062 / math.hypot(x, z)), z * (1 - 0.0062 / math.hypot(x, z))) for x, z in fora]
    linha = fora + dentro[::-1]
    aneis = [[V(x * k, y, z * k) for x, z in linha] for y, k in ((-0.2, 1.05), (-0.19, 1.0), (-0.06, 0.95), (0.06, 0.95), (0.19, 1.0), (0.2, 1.05))]
    m.loft(aneis, papel, angle=40, paint=tinta)
    m.lathe([(0.055, -0.024), (0.066, -0.024), (0.066, 0.024), (0.055, 0.024)], "c8323a", sides=22, close=True, bevel=0.003)
    m.push(place(0, 0, 0.066, rot=turn(x=90)))
    m.lathe([(0, 0), (0.036, 0), (0.038, 0.008), (0.03, 0.014), (0.024, 0.01), (0, 0.011)], "a8202c", sides=16, finish=METAL, wave=lambda i, a, r, y: (r * (1 + (0.07 * math.sin(a * 5) if i in (1, 2) else 0)), y))
    m.pop()
    for lado in (-1, 1):
        m.tube([(0, 0, 0.068), (lado * 0.022, -0.05, 0.075), (lado * 0.034, -0.105, 0.062)], [(0.013, 0.003), (0.015, 0.003), (0.016, 0.003)], "c8323a", sides=6, side=(1, 0, 0))
    m.pop()
    return m


ERAS = {
    # corpo, detalhe, pano, acabamento
    "couro": ("a0683c", "e0c08a", "6a3d25", FOSCO), "bronze": ("dc9142", "8a4a24", "7a3a26", METAL), "ferro": ("c3ccd4", "5c636d", "94352f", METAL),
    "prata": ("cfe0fb", "3f74f0", "34438a", METAL), "barbaro": ("8a5a38", "f1e4ca", "b59a7a", FOSCO), "rei": ("eeb544", "d0323e", "7a1524", METAL),
}


def pelo(m, spot, raio, alto, cor, quantos=16):
    """Uma gola de pele."""
    for i in range(quantos):
        a = math.tau * i / quantos
        m.blob((spot[0] + math.cos(a) * raio, spot[1], spot[2] + math.sin(a) * raio * 0.8), (alto, alto * 0.85, alto), light(cor, 0.16 * (i % 2)), detail=1, rough=0.4, freq=8, angle=70)


def elmo(era):
    corpo, detalhe, pano, tipo = ERAS[era]
    m = Model(era + "_elmo")
    if era == "rei":
        # A coroa, com o forro de veludo.
        m.lathe([(0, 0.06), (0.125, 0.06), (0.14, 0.13), (0.11, 0.21), (0.05, 0.235), (0, 0.24)], pano, sides=24, angle=70)
        m.lathe([(0.135, 0.04), (0.152, 0.04), (0.156, 0.07), (0.158, 0.115), (0.142, 0.115)], corpo, sides=30, close=True, finish=tipo, bevel=0.004)
        for i in range(8):
            a = math.tau * i / 8 + math.pi / 2
            f, l = V(math.cos(a), 0, math.sin(a)), (-math.sin(a), 0, math.cos(a))
            alto = 0.25 if i % 2 == 0 else 0.19
            m.tube([f * 0.15 + V(0, 0.105), f * 0.158 + V(0, 0.15), f * 0.168 + V(0, alto)], [(0.052, 0.008), (0.036, 0.0075), (0.003, 0.003)], corpo, sides=8, side=l, finish=tipo, angle=40)
            m.blob(f * 0.169 + V(0, alto + 0.008), 0.0145, detalhe if i % 2 == 0 else "3f74f0", detail=1, finish=METAL, angle=8)
            m.blob(f * 0.158 + V(0, 0.078), (0.017, 0.017, 0.017), "3f74f0" if i % 2 == 0 else detalhe, detail=1, finish=METAL, angle=8)
        m.look = {}
        return m
    if era in ("couro", "barbaro"):
        m.lathe([(0, 0.05), (0.13, 0.05), (0.145, 0.07), (0.15, 0.14), (0.132, 0.215), (0.09, 0.27), (0.04, 0.293), (0, 0.297)], corpo, sides=26, angle=60, paint=lambda p, n, c: dark(c, 0.35) if min(abs(p.x), abs(p.z)) < 0.007 and p.y > 0.1 else c)
        if era == "couro":
            m.lathe([(0.138, 0.05), (0.158, 0.05), (0.162, 0.075), (0.158, 0.098), (0.14, 0.098)], pano, sides=26, close=True, bevel=0.004)
            for i in range(12):
                a = math.tau * i / 12
                m.blob((math.cos(a) * 0.161, 0.075, math.sin(a) * 0.161), 0.01, detalhe, detail=1, finish=METAL)
            for lado in (-1, 1):
                m.slab([(-0.035, 0.07), (0.035, 0.07), (0.028, -0.01), (0, -0.045), (-0.028, -0.01)], 0.02, pano, spot=(lado * 0.148, 0, 0), rot=turn(y=90, x=-8 * lado), bevel=0.006)
        else:
            pelo(m, (0, 0.07, 0), 0.145, 0.044, pano)
            for lado in (-1, 1):
                m.tube([(lado * 0.125, 0.16, 0), (lado * 0.2, 0.165, 0), (lado * 0.255, 0.22, 0), (lado * 0.262, 0.32, 0)], [0.036, 0.036, 0.026, 0.002], detalhe, sides=12, steps=5, paint=lambda p, n, c: mix(c, "a8845a", smooth(0.24, 0.13, abs(p.x))))
                m.ring((lado * 0.145, 0.16, 0), 0.036, 0.0095, "7b838d", rot=turn(z=90), finish=METAL, sides=14, inner=6)
        return m
    # Os de metal: casco, viseira e crista.
    m.lathe([(0, 0.0), (0.115, 0.0), (0.13, 0.012), (0.128, 0.05), (0.145, 0.13), (0.14, 0.2), (0.105, 0.265), (0.05, 0.298), (0, 0.303)], corpo, sides=28, finish=tipo, angle=60)
    m.lathe([(0.128, 0.155), (0.152, 0.155), (0.155, 0.172), (0.15, 0.188), (0.128, 0.188)], detalhe, sides=28, finish=tipo, close=True, bevel=0.003)
    m.box((0, 0.127, 0.13), (0.15, 0.024, 0.032), "17141a", bevel=0.007)
    for lado in (-1, 1):
        for i in range(3):
            m.box((lado * (0.03 + 0.027 * i), 0.068 - 0.004 * i, 0.127 - 0.011 * i), (0.011, 0.042, 0.018), "17141a", rot=turn(y=lado * (12 + 10 * i)), bevel=0.004)
    m.tube([(0, 0.17, 0.152), (0, 0.11, 0.157), (0, 0.02, 0.137)], [(0.0135, 0.012), (0.012, 0.014), (0.009, 0.008)], light(corpo, 0.15), sides=8, side=(1, 0, 0), finish=tipo, angle=40)
    if era == "bronze":
        for i in range(13):
            a = math.radians(-22 + 17 * i)
            p = V(0, 0.15 + math.sin(a) * 0.16, math.cos(a) * 0.16)
            q = V(0, 0.15 + math.sin(a) * 0.232, math.cos(a) * 0.232)
            m.tube([p, p.lerp(q, 0.6), q], [(0.021, 0.024), (0.023, 0.026), (0.017, 0.017)], light("c8412f", 0.1 * (i % 2)), sides=7, steps=2, side=(1, 0, 0)) if a > 0.5 else None
    elif era == "ferro":
        m.tube([(0, 0.29, 0.02), (0, 0.34, -0.03), (0.0, 0.35, -0.12), (0.0, 0.27, -0.2), (0, 0.17, -0.225)], [0.011, 0.03, 0.041, 0.034, 0.003], pano, sides=10, rough=0.08, steps=5)
    else:
        for lado in (-1, 1):
            for i in range(3):
                m.tube([(lado * 0.143, 0.165 + 0.012 * i, 0.01), (lado * 0.185, 0.2 + 0.03 * i, -0.04), (lado * 0.185, 0.25 + 0.045 * i, -0.13 + 0.015 * i)], [(0.02, 0.006), (0.021, 0.006), (0.002, 0.002)], light(corpo, 0.12 * i), sides=7, side=(0, 1, 0.4), finish=tipo, angle=40)
        m.blob((0, 0.172, 0.158), (0.02, 0.024, 0.014), detalhe, detail=1, finish=METAL, angle=8)
    return m


def peitoral(era):
    corpo, detalhe, pano, tipo = ERAS[era]
    m = Model(era + "_peitoral")
    # O tronco: largo no peito, fino na cintura e achatado de frente.
    linhas = [(0.125, 0.0, 0.62), (0.12, 0.05, 0.64), (0.135, 0.12, 0.66), (0.165, 0.2, 0.68), (0.17, 0.26, 0.66), (0.145, 0.315, 0.6), (0.09, 0.345, 0.62)]
    aneis = []
    for r, y, f in linhas:
        anel = []
        for s in range(24):
            a = math.tau * s / 24
            z = math.sin(a) * r * f
            # Os peitos da couraça.
            if z > 0 and 0.12 < y < 0.3 and tipo == METAL:
                z += 0.014 * abs(math.sin(a * 2)) * math.sin((y - 0.12) / 0.18 * math.pi)
            anel.append(V(math.cos(a) * r, y, z))
        aneis.append(anel)
    risca = None
    if era == "couro":
        risca = lambda p, n, c: dark(c, 0.4) if abs(p.x) < 0.006 and p.z > 0 else c
    m.loft(aneis, corpo, finish=tipo, angle=60, paint=risca)
    m.push(place(0, 0, 0, scale=(1, 1, 0.66)))
    m.lathe([(0.11, 0.05), (0.13, 0.05), (0.133, 0.068), (0.13, 0.086), (0.11, 0.086)], pano, sides=24, close=True, bevel=0.004)
    m.ring((0, 0.342, 0), 0.085, 0.014, detalhe if era != "barbaro" else pano, sides=22, inner=8, finish=tipo)
    m.pop()
    m.box((0, 0.068, 0.092), (0.045, 0.045, 0.014), OURO if era != "prata" else "e9f0ff", bevel=0.005, finish=METAL)
    m.box((0, 0.068, 0.1), (0.024, 0.024, 0.008), pano, bevel=0.002)
    # O saiote.
    for i in range(7):
        x = (i - 3) * 0.036
        m.box((x, -0.012, 0.078 - 5.0 * x * x), (0.032, 0.075, 0.012), corpo if i % 2 == 0 else (pano if tipo == METAL else dark(corpo, 0.2)), rot=turn(x=-8, y=x * 200), bevel=0.004, finish=tipo if i % 2 == 0 else FOSCO)
    for lado in (-1, 1):
        # As ombreiras, em placas.
        if era == "barbaro":
            for i in range(6):
                m.blob((lado * (0.15 + 0.012 * (i % 3)), 0.305 - 0.012 * (i % 2), (i - 2.5) * 0.026), 0.043, light(pano, 0.14 * (i % 2)), detail=1, rough=0.4, freq=8, angle=70)
        else:
            for i in range(3):
                m.push(place(lado * (0.165 + 0.017 * i), 0.305 - 0.031 * i, 0, rot=turn(z=-lado * (22 + 12 * i)), scale=(1.0, 0.72, 1.12)))
                m.lathe([(0, 0.07), (0.035, 0.064), (0.062, 0.035), (0.07, 0.0), (0.064, -0.006), (0.052, 0.022), (0, 0.045)], light(corpo, 0.08 * i), sides=18, finish=tipo, angle=50)
                m.pop()
            m.blob((lado * 0.175, 0.338, 0.0), 0.013, detalhe, detail=1, finish=METAL)
    # O emblema de cada era.
    if era == "couro":
        for i in range(5):
            y = 0.13 + i * 0.036
            for lado in (-1, 1):
                m.tube([(-lado * 0.02, y, 0.112), (lado * 0.02, y + 0.02, 0.112)], [0.004, 0.004], detalhe, sides=6, steps=1)
    elif era == "bronze":
        m.push(place(0, 0.225, 0.108, rot=turn(x=90)))
        m.lathe([(0, 0), (0.036, 0), (0.038, 0.007), (0.028, 0.012), (0.012, 0.016), (0, 0.016)], detalhe, sides=18, finish=METAL, bevel=0.002)
        m.pop()
    elif era == "ferro":
        m.slab([(-0.036, 0.045), (0.036, 0.045), (0.036, 0.0), (0, -0.05), (-0.036, 0.0)], 0.014, pano, spot=(0, 0.222, 0.117), bevel=0.003)
        m.slab([(-0.007, 0.034), (0.007, 0.034), (0.007, 0.012), (0.024, 0.012), (0.024, 0), (0.007, 0), (0.007, -0.03), (-0.007, -0.03), (-0.007, 0), (-0.024, 0), (-0.024, 0.012), (-0.007, 0.012)], 0.006, OURO, spot=(0, 0.222, 0.1255), bevel=0.0015, segments=1, finish=METAL)
    elif era == "prata":
        m.blob((0, 0.235, 0.116), (0.024, 0.034, 0.014), detalhe, detail=1, finish=METAL, angle=8)
        for lado in (-1, 1):
            m.tube([(lado * 0.022, 0.235, 0.116), (lado * 0.07, 0.25, 0.115), (lado * 0.115, 0.29, 0.085)], [(0.012, 0.005), (0.015, 0.005), (0.001, 0.001)], "f4f8ff", sides=7, side=(0, 1, 0), finish=METAL)
    elif era == "barbaro":
        m.tube([(-0.13, 0.32, 0.055), (-0.03, 0.22, 0.119), (0.09, 0.1, 0.092)], [(0.02, 0.007)] * 3, dark(corpo, 0.4), sides=6, steps=5, side=(0.7, 0.7, 0))
        for i in range(5):
            t = i / 4
            m.tube([(-0.06 + 0.12 * t, 0.29 - 0.02 * math.sin(t * math.pi), 0.108 + 0.01 * math.sin(t * math.pi)), (-0.062 + 0.124 * t, 0.25 - 0.025 * math.sin(t * math.pi), 0.128)], [0.011, 0.001], detalhe, sides=7, steps=2)
    else:
        m.slab([(-0.05, -0.02), (0.05, -0.02), (0.058, 0.04), (0.027, 0.012), (0, 0.052), (-0.027, 0.012), (-0.058, 0.04)], 0.012, light(corpo, 0.3), spot=(0, 0.215, 0.118), bevel=0.003, finish=METAL)
        for x in (-0.03, 0, 0.03):
            m.blob((x, 0.204, 0.126), 0.009, detalhe, detail=1, finish=METAL, angle=8)
    return m


def botas(era):
    corpo, detalhe, pano, tipo = ERAS[era]
    m = Model(era + "_botas")
    for lado in (-1, 1):
        m.push(place(lado * 0.095, 0, 0.0 if lado < 0 else 0.035, rot=turn(y=lado * 9)))
        couro = pano if tipo == METAL else corpo
        # O cano, a sola e o bico numa forma só, de cima para a ponta.
        m.tube([(0, 0.25, -0.05), (0, 0.17, -0.05), (0, 0.09, -0.045), (0, 0.055, 0.0), (0, 0.045, 0.07), (0, 0.04, 0.125), (0, 0.038, 0.145)], [(0.068, 0.068), (0.058, 0.06), (0.056, 0.064), (0.058, 0.062), (0.058, 0.044), (0.044, 0.034), (0.012, 0.012)], couro, sides=16, steps=3, side=(1, 0, 0), angle=70)
        m.slab([(-0.05, -0.105), (0.05, -0.105), (0.056, -0.04), (0.064, 0.06), (0.048, 0.135), (0.0, 0.16), (-0.048, 0.135), (-0.064, 0.06), (-0.056, -0.04)], 0.024, dark(couro, 0.5), spot=(0, 0.012, 0), rot=turn(x=90), bevel=0.005)
        if era == "barbaro":
            pelo(m, (0, 0.25, -0.05), 0.062, 0.034, pano, 11)
        else:
            m.push(place(0, 0.25, -0.05))
            m.lathe([(0.052, -0.02), (0.073, -0.02), (0.079, 0.0), (0.075, 0.02), (0.052, 0.02)], detalhe if era != "prata" else light(corpo, 0.2), sides=20, close=True, bevel=0.004, finish=tipo)
            m.lathe([(0, 0.004), (0.055, 0.004), (0, 0.006)], "2a1d18", sides=16)
            m.pop()
        if tipo == METAL:
            # A caneleira e as placas do pé.
            m.tube([(0, 0.225, 0.012), (0, 0.16, 0.014), (0, 0.085, 0.016)], [(0.052, 0.014), (0.05, 0.016), (0.04, 0.014)], corpo, sides=10, side=(1, 0, 0), finish=tipo, angle=50)
            for i in range(3):
                z, r = 0.035 + 0.04 * i, 0.064 - 0.006 * i
                arco = [math.radians(200 - 22 * k) for k in range(11)]
                m.tube([(math.cos(a) * r, 0.034 + math.sin(a) * (0.062 - 0.011 * i), z) for a in arco], [(0.027, 0.0065)] * 11, light(corpo, 0.08 * i), sides=8, steps=1, side=(0, 0, 1), finish=tipo, angle=50)
            m.blob((0, 0.215, 0.032), 0.0125, detalhe, detail=1, finish=METAL, angle=8)
        else:
            for y in (0.12, 0.165, 0.21) if era == "couro" else (0.115, 0.15, 0.185):
                m.push(place(0, y, -0.048, rot=turn(x=-4)))
                m.lathe([(0.054, -0.0085), (0.0655, -0.0085), (0.0655, 0.0085), (0.054, 0.0085)], detalhe if era == "barbaro" else dark(corpo, 0.4), sides=18, close=True, bevel=0.002)
                m.pop()
                if era == "couro":
                    m.box((0, y, 0.02), (0.022, 0.022, 0.008), OURO, bevel=0.003, finish=METAL)
        m.pop()
    return m


TODAS = [lambda t=t: item_peixe(t) for t in PEIXES]
TODAS += [arroz_saco, especiarias, feijoada, carne, carne_de_caca, coelho, legumes, mel, amora, ervas_do_mato, ervas_raras, cogumelo_das_cavernas, musgo_luminoso, ovo_de_aranha, trufa_negra]
TODAS += [
    lambda: pedra("pedra", "a39a94"), lambda: pedra("granito", "b06c66", "dcb4ac", FOSCO), lambda: pedra("basalto", "555c74", "3a4056", FOSCO), obsidiana, carvao, madeira,
    lambda: pedra("cobre", "8f8880", "1f9e80"), lambda: pedra("estanho", "77737c", "e6d29a"), lambda: pedra("ferro", "7d7470", "cc602a"), lambda: pedra("prata", "565d72", "b4d2ff"),
    receita,
]
TODAS += [lambda e=e, f=f: f(e) for e in ERAS for f in (elmo, peitoral, botas)]
