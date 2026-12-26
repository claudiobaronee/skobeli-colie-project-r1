"""Os pratos das receitas, cada um numa malha só, com a louça embaixo de tudo.
A louça tem alfa 0: as mordidas (Leftovers) não a comem. Raio de 0,5: o jogo os
põe na mesa com RecipeData.model_scale."""
import math

from mathutils import noise

from comida import arroz, bife, cenoura, cogumelo, coxa, limao, peixe, raminho, rodela
from forja import BRILHO, FOSCO, METAL, Model, V, dark, light, mix, place, smooth, turn


def prato(m, cor="f4ecdc", faixa="4f7fae", raio=0.52):
    m.floor = 0.0
    k = raio / 0.52
    m.lathe([(0, 0, 0), (0.3 * k, 0, 0), (0.33 * k, 0.012, 0), (0.44 * k, 0.05, 0), (0.515 * k, 0.078, 1), (0.52 * k, 0.09, 1), (0.505 * k, 0.095, 1), (0.465 * k, 0.082, 0), (0.42 * k, 0.066, 1), (0.405 * k, 0.062, 0), (0.35 * k, 0.045, 0), (0, 0.042, 0)], [cor, faixa], sides=40, angle=60, alpha=0.0)


def tabua(m, comprida=1.0, larga=0.62, cor="b57a45"):
    veio = lambda p, n, c: mix(c, dark(c, 0.28), 0.8 * smooth(0.0, 0.4, noise.noise(V(p.x * 2.5, p.y * 9, p.z * 22))))
    # Muitos pedaços ao comprido, para o veio aparecer.
    for i in range(5):
        z = (i - 2) * larga / 5
        m.box((0, 0.03, z), (comprida * (1.0 if abs(i - 2) < 2 else 0.94), 0.055, larga / 5 - 0.004), light(cor, 0.08 * (i % 2)), bevel=0.012, paint=veio, alpha=0.0)
    for x in (-0.36, 0.36):
        m.box((x * comprida, 0.008, 0), (0.06, 0.016, larga * 0.9), dark(cor, 0.35), bevel=0.004, alpha=0.0)


def tigela(m, caldo, cor="b0603a", faixa="f0dfc0", raio=0.45, alto=0.25):
    """Uma tigela de barro com o caldo dentro; devolve a altura do caldo."""
    r, h = raio, alto
    m.lathe([(0, 0, 0), (0.2, 0, 0), (0.215, 0.02, 0), (0.3 * r / .45, 0.045, 0), (0.93 * r, h * 0.55, 0), (0.985 * r, h * 0.7, 1), (1.0 * r, h * 0.84, 0), (1.03 * r, h * 0.93, 0), (1.03 * r, h, 0), (0.97 * r, h * 1.02, 0), (0.92 * r, h * 0.94, 0), (0.85 * r, h * 0.55, 0), (0.25, 0.07, 0), (0, 0.065, 0)], [cor, faixa], sides=36, angle=60, alpha=0.0)
    y = h * 0.78
    onda = lambda _i, a, rr, yy: (rr, yy + 0.004 * math.sin(a * 5 + rr * 30))
    m.lathe([(0, 0.07), (0.25, 0.075), (0.835 * r, h * 0.55), (0.895 * r, y), (0.7 * r, y + 0.006), (0.4 * r, y + 0.01), (0, y + 0.012)], caldo, sides=30, wave=onda, angle=70, paint=lambda p, n, c: mix(c, light(c, 0.3), 0.7 * smooth(0.05, 0.4, noise.noise(p * 7.0))))
    return y + 0.008


def gotas(m, y, raio, cor, quantas=9):
    """Os olhinhos de gordura no caldo."""
    for i in range(quantas):
        a, d = m.rng.uniform(0, math.tau), raio * math.sqrt(m.rng.uniform(0.02, 0.9))
        t = m.rng.uniform(0.01, 0.024)
        m.blob((math.cos(a) * d, y, math.sin(a) * d), (t, 0.004, t), cor, detail=1)


def alface(m, spot, raio, cor="8cc34a", folhas=5, seed=0.0):
    for i in range(folhas):
        a = math.tau * i / folhas + seed
        x, y, z = spot
        m.leaf((x, y, z), (x + math.cos(a) * raio, y + 0.035, z + math.sin(a) * raio), raio * 0.95, light(cor, 0.16 * (i % 2)), arch=0.03, thick=0.007)


def prato_executivo():
    """Arroz, feijão, bife, ovo e salada."""
    m = Model("prato_executivo")
    prato(m, faixa="c2553f")
    arroz(m, (-0.17, 0.05, -0.14), (0.185, 0.13))
    m.blob((0.17, 0.05, -0.17), (0.185, 0.075, 0.16), "5b2c20", detail=3, rough=0.1, angle=80)
    for i in range(26):
        a, k = m.rng.uniform(0, math.tau), math.sqrt(m.rng.uniform(0, 0.95))
        m.blob((0.17 + math.cos(a) * 0.17 * k, 0.05 + 0.076 * math.sqrt(1 - k * k * 0.92), -0.17 + math.sin(a) * 0.145 * k), (0.028, 0.017, 0.018), light("6d3325", m.rng.uniform(0, 0.14)), detail=2, rot=turn(y=m.rng.uniform(0, 180)))
    m.push(place(0.14, 0.06, 0.15, rot=turn(z=6, y=24)))
    m.blob((0, 0.03, 0), (0.2, 0.045, 0.135), "8d4a26", detail=3, rough=0.1, angle=70, paint=lambda p, n, c: mix("4a2415", c, smooth(0.05, 0.16, abs(((p.x + p.z * 0.4) * 11) % 1 - 0.5))) if n.y > 0.2 else c)
    # O ovo frito em cima do bife.
    m.lathe([(0, 0.062), (0.1, 0.062), (0.118, 0.07), (0.108, 0.079), (0.06, 0.083), (0, 0.085)], "fffaf0", sides=22, wave=lambda i, a, r, y: (r * (1 + 0.13 * math.sin(a * 3 + 1) + 0.06 * math.sin(a * 5)), y), angle=70)
    m.blob((0.01, 0.085, 0.0), (0.05, 0.034, 0.05), "ffb52e", detail=3, finish=METAL)
    m.pop()
    alface(m, (-0.2, 0.055, 0.17), 0.15, folhas=6)
    for x, z, g in ((-0.24, 0.13, 20), (-0.17, 0.2, -15), (-0.26, 0.22, 30)):
        rodela(m, (x, 0.1, z), 0.056, "d8392e", "f0705a", rot=turn(x=16, y=g, z=8))
    raminho(m, (-0.17, 0.182, -0.14), 0.05)
    return m


def assado_de_caca():
    m = Model("assado_de_caca")
    tabua(m)
    alface(m, (0.0, 0.06, 0.0), 0.3, "7fb045", 7)
    m.push(place(-0.08, 0.235, 0.0, rot=turn(y=-14, z=6)))
    coxa(m, 0.8, "b86030")
    m.pop()
    for i, (x, z) in enumerate(((0.26, 0.2), (0.35, 0.09), (0.16, 0.24), (-0.36, 0.2), (-0.38, -0.2), (0.3, -0.21))):
        m.blob((x, 0.105, z), (0.066, 0.052, 0.056), "e6b450", detail=2, rough=0.12, rot=turn(y=40 * i), angle=60, paint=lambda p, n, c: mix(c, "c88a3a", 0.5 * smooth(0.1, 0.5, noise.noise(p * 14))))
    for x, z, g in ((-0.2, 0.26, 80), (-0.08, 0.27, 95)):
        m.push(place(x, 0.09, z, rot=turn(y=g, z=-92)))
        cenoura(m, 0.2, 0.034, folhas=False)
        m.pop()
    raminho(m, (-0.2, 0.44, 0.0), 0.085, "3f8a3a", 6)
    return m


def peixe_no_prato(nome, tipo, tamanho, faixa, assado, extra):
    m = Model(nome)
    prato(m, faixa=faixa)
    extra(m)
    comprido = {"truta": .42, "dourado": .52, "peixe_cego": .36}[tipo]
    m.push(place(0.02, 0.05 + tamanho * 0.095, 0.0, rot=turn(y=72) @ turn(z=74), scale=tamanho / comprido))
    peixe(m, tipo, assado, finish=FOSCO, olhos=(1,))
    m.pop()
    return m


def truta_com_ervas():
    def extra(m):
        for i in range(9):
            a = math.tau * i / 9
            m.leaf((math.cos(a) * 0.1, 0.06, math.sin(a) * 0.07), (math.cos(a) * 0.4, 0.09, math.sin(a) * 0.3), 0.13, light("4f9a3c", 0.14 * (i % 3)), arch=0.03, thick=0.007)
        for x, z, g in ((-0.27, 0.2, 10), (-0.16, 0.27, -20), (0.3, -0.18, 5)):
            limao(m, (x, 0.1, z), 0.075, rot=turn(x=14, y=g))
    m = peixe_no_prato("truta_com_ervas", "truta", 0.9, "5f9a55", 0.25, extra)
    raminho(m, (0.06, 0.225, 0.0), 0.085, "3f8a3a", 6)
    return m


def dourado_na_brasa():
    def extra(m):
        for x, z, c in ((-0.28, 0.17, "d8392e"), (-0.17, 0.25, "f0b53a"), (-0.05, 0.3, "d8392e"), (0.26, -0.2, "6fae45"), (0.15, -0.27, "f0b53a")):
            rodela(m, (x, 0.075, z), 0.07, c, light(c, 0.35), rot=turn(x=12, y=x * 200), alto=0.026)
    m = peixe_no_prato("dourado_na_brasa", "dourado", 0.96, "e0a23a", 0.32, extra)
    for i in range(3):
        limao(m, (-0.08 + i * 0.085, 0.222 - 0.006 * i, 0.03 - i * 0.02), 0.052, rot=turn(x=10, z=-14), alto=0.016)
    return m


def peixe_cego_na_brasa():
    def extra(m):
        for i in range(7):
            a = math.tau * i / 7 + 0.2
            m.blob((math.cos(a) * 0.3, 0.075, math.sin(a) * 0.26), (0.06, 0.03, 0.05), "3aa58c", detail=2, rough=0.3)
        for x, z in ((-0.26, 0.17), (0.28, -0.14)):
            cogumelo(m, (x, 0.07, z), 0.1, 0.06, "4f73d1", pintas="a9e4ff")
    m = peixe_no_prato("peixe_cego_na_brasa", "peixe_cego", 0.84, "6d5fae", 0.38, extra)
    return m


def lambari_frito():
    """Uma porção de lambaris empanados, com limão e molho."""
    m = Model("lambari_frito")
    tabua(m, 0.96, 0.64, "a56f3e")
    m.slab([(-0.38, -0.23), (0.34, -0.26), (0.38, 0.22), (-0.35, 0.26)], 0.006, "f3e6c6", spot=(0, 0.062, 0), rot=turn(x=-90), bevel=0.002, alpha=0.0, segments=1)
    for i, (x, y, z, g) in enumerate(((-0.24, 0.1, 0.0, 6), (-0.13, 0.1, 0.03, -8), (-0.02, 0.1, -0.01, 4), (0.09, 0.1, 0.02, -5), (-0.18, 0.165, 0.0, -12), (-0.06, 0.168, 0.01, 9), (0.05, 0.165, 0.0, -4), (-0.06, 0.225, 0.0, 28))):
        m.push(place(x, y, z, rot=turn(y=g, x=-3) @ turn(z=70), scale=1.65))
        peixe(m, "lambari", 0.62, finish=FOSCO, olhos=(1,))
        m.pop()
    m.push(place(0.31, 0.065, 0.12))
    m.lathe([(0, 0, 0), (0.05, 0, 0), (0.09, 0.05, 0), (0.095, 0.075, 0), (0.08, 0.075, 0), (0.07, 0.06, 1), (0, 0.062, 1)], ["f4ecdc", "e85a34"], sides=20, angle=50)
    m.pop()
    limao(m, (0.3, 0.07, -0.13), 0.085, rot=turn(x=8))
    limao(m, (0.25, 0.085, -0.05), 0.08, rot=turn(x=22, y=40))
    raminho(m, (-0.36, 0.07, 0.2), 0.09, "4f9a3c", 6)
    return m


def ensopado_de_cogumelo():
    m = Model("ensopado_de_cogumelo")
    y = tigela(m, "c98d52", "6b5a86", "cbbbe8")
    gotas(m, y, 0.3, "f2cf8a")
    for x, z, h, r, g in ((-0.12, -0.08, 0.17, 0.12, (6, 0, 10)), (0.13, 0.02, 0.15, 0.1, (-8, 0, -14)), (-0.02, 0.17, 0.12, 0.085, (16, 0, 4)), (0.06, -0.2, 0.12, 0.08, (-14, 0, 6))):
        cogumelo(m, (x, y - 0.05, z), h, r, "4f73d1", pintas="b5e9ff", rot=turn(*g), brilho=True)
    for x, z in ((-0.24, 0.12), (0.24, 0.17), (0.25, -0.13), (-0.2, -0.24)):
        rodela(m, (x, y - 0.006, z), 0.042, "f08a34", "f7ab5a", rot=turn(x=10, y=x * 300))
    raminho(m, (-0.17, y + 0.01, 0.23), 0.06)
    return m


def ensopado_de_coelho():
    m = Model("ensopado_de_coelho")
    y = tigela(m, "a0502a", "8a5a3a", "e8c48a")
    gotas(m, y, 0.32, "e08a3a")
    m.push(place(-0.02, y + 0.045, -0.06, rot=turn(y=28, z=12)))
    coxa(m, 0.42, "c47a44")
    m.pop()
    m.push(place(0.06, y + 0.03, 0.12, rot=turn(y=200, z=14)))
    coxa(m, 0.32, "b86c3a")
    m.pop()
    for i, (x, z) in enumerate(((-0.24, 0.1), (0.27, 0.0), (0.1, -0.26), (-0.12, 0.25))):
        rodela(m, (x, y - 0.004, z), 0.046, "f08a34", "f7ab5a", rot=turn(x=12, y=70 * i))
    for i, (x, z) in enumerate(((-0.26, -0.1), (0.22, 0.2), (-0.12, -0.25))):
        m.blob((x, y + 0.012, z), (0.058, 0.042, 0.05), "eac05e", detail=2, rough=0.12, rot=turn(y=50 * i))
    for i in range(9):
        a = 2.4 * i
        m.blob((math.cos(a) * 0.26, y + 0.006, math.sin(a) * 0.26), 0.019, "7fc04a", detail=2)
    raminho(m, (0.02, y + 0.13, -0.05), 0.06, "3f8a3a", 5)
    return m


def moqueca_do_rio():
    m = Model("moqueca_do_rio")
    y = tigela(m, "ee8a2c", "3a2c2a", "5a4640", 0.46, 0.23)
    for lado in (-1, 1):
        m.tube([(lado * 0.44, 0.15, -0.075), (lado * 0.54, 0.165, -0.045), (lado * 0.54, 0.165, 0.045), (lado * 0.44, 0.15, 0.075)], [0.021, 0.024, 0.024, 0.021], "3a2c2a", sides=8, alpha=0.0)
    gotas(m, y, 0.33, "ffc24a", 12)
    # As postas do peixe.
    for x, z, g in ((-0.13, -0.07, 15), (0.13, 0.05, -30), (-0.03, 0.2, 70)):
        m.push(place(x, y - 0.012, z, rot=turn(y=g, x=6)))
        forma = lambda i, a, r, yy: (r * (1 + 0.2 * math.cos(a)), yy)
        m.lathe([(0, 0, 1), (0.1, 0, 0), (0.112, 0.012, 0), (0.112, 0.045, 0), (0.1, 0.058, 1), (0, 0.062, 1)], ["6f6a72", "fbeedd"], sides=20, wave=forma, angle=50)
        m.lathe([(0.012, 0.055), (0.024, 0.055), (0.022, 0.07), (0.012, 0.07)], "f4dcc0", sides=10, close=True)
        m.pop()
    for x, z, c, g in ((0.2, -0.16, "d8392e", 20), (-0.27, 0.1, "6fae45", -30), (0.24, 0.2, "f5c53a", 60), (0.02, -0.25, "6fae45", 0), (-0.2, -0.23, "f5c53a", 45)):
        # Anéis de pimentão.
        m.push(place(x, y + 0.012, z, rot=turn(x=14, y=g)))
        m.lathe([(0.05, -0.014), (0.062, -0.014), (0.062, 0.014), (0.05, 0.014)], c, sides=18, close=True, bevel=0.003, wave=lambda i, a, r, yy: (r * (1 + 0.12 * math.cos(a * 3)), yy))
        m.pop()
    raminho(m, (0.0, y + 0.05, 0.02), 0.085, "4f9a3c", 7)
    return m


def omelete_do_ninho():
    m = Model("omelete_do_ninho")
    prato(m, faixa="8a5fae")
    alface(m, (0.0, 0.05, -0.05), 0.36, "8cc34a", 7)
    ovo = lambda p, n, c: mix(c, "c97a2a", 0.75 * smooth(0.12, 0.42, noise.noise(p * 8.5)))
    # A omelete dobrada: uma meia-lua gorda, com o queijo escorrendo pela beira.
    linhas = []
    for i in range(17):
        a = math.pi * i / 16
        linhas.append((-math.cos(a) * 0.36, math.sin(a) * 0.27))
    for k, (cresce, y, cor) in enumerate(((1.0, 0.115, "f7c545"), (0.93, 0.175, "fbd35c"))):
        aneis = []
        for i in range(25):
            t = i / 24
            x = (t * 2 - 1) * 0.37 * cresce
            fundo = 0.29 * cresce * math.sqrt(max(0.0, 1 - (x / (0.372 * cresce)) ** 2)) + 0.004
            alto = 0.055 * min(1.0, fundo / 0.12)
            aneis.append([V(x, y + math.sin(b) * alto, -0.12 + fundo * 0.5 + math.cos(b) * fundo * 0.5) for b in [math.tau * (s + 0.5) / 16 for s in range(16)]])
        m.loft(aneis, cor, angle=80, paint=ovo)
    for i in range(6):
        x = -0.22 + i * 0.09
        m.blob((x, 0.143, 0.145 - 0.9 * x * x), (0.045, 0.02, 0.04), "fff0b8", detail=2)
    for i, (x, z) in enumerate(((-0.17, 0.02), (0.0, 0.06), (0.16, 0.0), (0.07, -0.05), (-0.08, -0.03))):
        m.blob((x, 0.232, z), (0.018, 0.006, 0.012), "4f9a3c", detail=1, rot=turn(y=50 * i))
    for x, z, g in ((-0.28, 0.24, 15), (-0.17, 0.3, -20)):
        rodela(m, (x, 0.08, z), 0.062, "d8392e", "f0705a", rot=turn(x=14, y=g))
    # Um ovinho de aranha de enfeite.
    m.blob((0.27, 0.115, 0.22), (0.058, 0.07, 0.058), "ece4f4", detail=3, paint=lambda p, n, c: mix(c, "9a6fc4", 0.8 * smooth(0.18, 0.32, noise.noise(p * 24))))
    return m


def torta(nome, recheio, claro, enfeite):
    m = Model(nome)
    prato(m, faixa="b5654a", raio=0.52)
    massa = "e3a552"
    doura = lambda p, n, c: mix(c, "b86a28", 0.55 * smooth(0.0, 0.45, noise.noise(p * 7)) + 0.25 * smooth(0.6, 1.0, n.y))
    m.lathe([(0, 0.05), (0.33, 0.05), (0.345, 0.06), (0.405, 0.25), (0.385, 0.27), (0, 0.27)], dark(massa, 0.12), sides=48, angle=50, wave=lambda i, a, r, y: (r * (1 + (0.022 * math.cos(a * 24) if i in (2, 3) else 0)), y), paint=doura)
    m.lathe([(0, 0.26), (0.375, 0.262), (0.34, 0.292), (0.2, 0.318), (0, 0.328)], recheio, sides=32, angle=70, paint=lambda p, n, c: mix(c, claro, 0.8 * smooth(0.05, 0.4, noise.noise(p * 15))))
    # A borda beliscada.
    for i in range(22):
        a = math.tau * i / 22
        m.blob((math.cos(a) * 0.4, 0.283, math.sin(a) * 0.4), (0.046, 0.036, 0.064), massa, detail=2, rot=turn(y=-math.degrees(a) + 24), angle=80, paint=doura)
    # As tiras trançadas.
    for eixo in (0, 1):
        for j, fora in enumerate((-0.23, -0.077, 0.077, 0.23)):
            meio = math.sqrt(0.375 ** 2 - fora ** 2)
            pontos = []
            for k in range(13):
                t = k / 6 - 1
                s = t * meio
                y = 0.3 + 0.032 * (1 - (s * s + fora * fora) / 0.14) + 0.013 * math.cos((s / 0.154 + 0.5 + j + eixo) * math.pi) * (1 if abs(t) < 0.9 else 0)
                pontos.append((s, y, fora) if eixo == 0 else (fora, y, s))
            m.tube(pontos, [(0.036, 0.0125)] * 13, massa, sides=8, steps=2, side=(0, 0, 1) if eixo == 0 else (1, 0, 0), angle=50, paint=doura)
    enfeite(m)
    return m


def torta_de_ervas():
    def enfeite(m):
        raminho(m, (0.0, 0.355, 0.0), 0.14, "4f9a3c", 6)
        for a in (0.5, 2.6, 4.7):
            m.blob((math.cos(a) * 0.035, 0.385, math.sin(a) * 0.035), 0.022, "f0f0d0", detail=2)
    return torta("torta_de_ervas", "5f9038", "a9cc5a", enfeite)


def amoras(m, spot, raio, cor="6a2f86"):
    x, y, z = spot
    for i in range(16):
        b = 1 - 2 * (i + 0.5) / 16
        a = 2.4 * i
        r = math.sqrt(1 - b * b)
        m.blob((x + math.cos(a) * r * raio * 0.68, y + b * raio * 0.8, z + math.sin(a) * r * raio * 0.68), raio * 0.4, light(cor, 0.1 * (i % 3)), detail=1, angle=80, finish=METAL)


def torta_de_amora():
    def enfeite(m):
        for i, (x, z) in enumerate(((0, 0.055), (0.05, -0.03), (-0.05, -0.03))):
            amoras(m, (x, 0.385, z), 0.05)
        amoras(m, (0, 0.445, 0), 0.046, "8a3f9a")
        for a in (0.6, 2.5, 4.4):
            m.leaf((math.cos(a) * 0.05, 0.36, math.sin(a) * 0.05), (math.cos(a) * 0.19, 0.375, math.sin(a) * 0.19), 0.09, "5fa544", arch=0.02, thick=0.006)
    return torta("torta_de_amora", "5b2a6e", "a04fae", enfeite)


def banquete_do_rei():
    m = Model("banquete_do_rei")
    ouro = "eeb544"
    m.lathe([(0, 0, 0), (0.33, 0, 0), (0.36, 0.015, 0), (0.44, 0.03, 0), (0.55, 0.075, 0), (0.565, 0.09, 0), (0.55, 0.102, 0), (0.5, 0.085, 0), (0.42, 0.055, 0), (0, 0.05, 0)], ouro, sides=40, wave=lambda i, a, r, y: (r * (1 + (0.022 * math.cos(a * 16) if 3 < i < 8 else 0)), y), angle=60, alpha=0.0)
    for i in range(8):
        a = math.tau * i / 8
        m.blob((math.cos(a) * 0.518, 0.1, math.sin(a) * 0.518), (0.02, 0.012, 0.02), "d0323e" if i % 2 else "3f74f0", detail=1, alpha=0.0)
    alface(m, (0, 0.055, 0), 0.43, "7fb045", 10)
    carne = lambda p, n, c: mix(dark(c, 0.3), light(c, 0.1), 0.55 + 0.45 * n.y + 0.5 * noise.noise(p * 6))
    # A peça inteira, com as costelas em coroa.
    m.blob((0, 0.21, 0), (0.3, 0.17, 0.22), "b05a2a", detail=3, rough=0.12, freq=3, angle=80, paint=carne)
    m.blob((0, 0.31, 0), (0.22, 0.085, 0.16), "cf7a3a", detail=3, rough=0.15, angle=80, paint=carne)
    for i in range(7):
        t = i / 6 * 2 - 1
        x = t * 0.21
        for lado in (-1, 1):
            m.tube([(x, 0.27, lado * 0.12), (x * 1.12, 0.38, lado * 0.15), (x * 1.18, 0.5, lado * 0.1)], [0.022, 0.0165, 0.015], "fbf0da", sides=8, steps=3)
            m.blob((x * 1.18, 0.505, lado * 0.1), (0.024, 0.02, 0.024), "fbf0da", detail=2)
    for i in range(8):
        a = math.tau * i / 8 + 0.2
        x, z = math.cos(a) * 0.4, math.sin(a) * 0.36
        if i % 2 == 0:
            m.blob((x, 0.135, z), 0.074, "3a2b30", detail=2, rough=0.3, freq=7, angle=60, paint=lambda p, n, c: mix(c, "7a5f58", 0.7 * smooth(0.2, 0.4, noise.noise(p * 30))))
        else:
            m.blob((x, 0.125, z), (0.068, 0.056, 0.06), "eac05e", detail=2, rough=0.12)
            raminho(m, (x, 0.175, z), 0.05)
    # A coroa, na frente.
    m.lathe([(0.075, 0.375), (0.09, 0.375), (0.095, 0.43), (0.082, 0.43)], ouro, sides=20, close=True, finish=FOSCO)
    for i in range(6):
        a = math.tau * i / 6
        m.tube([(math.cos(a) * 0.088, 0.425, math.sin(a) * 0.088), (math.cos(a) * 0.1, 0.478, math.sin(a) * 0.1)], [0.026, 0.002], ouro, sides=6, steps=1, flat=0.4, side=(-math.sin(a), 0, math.cos(a)))
        m.blob((math.cos(a) * 0.101, 0.484, math.sin(a) * 0.101), 0.0125, "d0323e", detail=1)
    return m


def caneca():
    """A caneca de cerveja, no tamanho do jogo; a espuma é outra peça."""
    m = Model("caneca")
    H, R = 0.2, 0.075
    veio = lambda p, n, c: mix(c, dark(c, 0.3), 0.7 * smooth(0.0, 0.4, noise.noise(V(math.atan2(p.x, p.z) * 5, p.y * 6, 0))))
    # As aduelas, com um vinco entre uma e outra.
    m.lathe([(0, 0.0), (R * 1.02, 0.0), (R * 1.1, 0.008), (R * 1.12, H * 0.3), (R * 1.07, H * 0.75), (R * 1.02, H - 0.004), (R * 0.97, H), (R * 0.86, H - 0.004), (R * 0.84, 0.02), (0, 0.018)], "b0743f", sides=40, angle=45, paint=veio, wave=lambda i, a, r, y: (r * (1 - (0.045 if i < 7 and int(round(a / math.tau * 40)) % 5 == 0 else 0)), y))
    for y in (H * 0.17, H * 0.8):
        r = R * (1.13 if y < H * 0.5 else 1.075)
        m.lathe([(r - 0.006, y - 0.013), (r + 0.004, y - 0.013), (r + 0.007, y), (r + 0.004, y + 0.013), (r - 0.006, y + 0.013)], "7b838d", sides=26, close=True, finish=METAL, bevel=0.002)
        for a in (0.6, 2.2, 3.9, 5.5):
            m.blob((math.cos(a) * (r + 0.006), y, math.sin(a) * (r + 0.006)), 0.0055, "e0aa42", detail=1, finish=METAL)
    m.tube([(R * 1.02, H * 0.78, 0), (R + 0.05, H * 0.8, 0), (R + 0.066, H * 0.52, 0), (R + 0.045, H * 0.24, 0), (R * 1.05, H * 0.24, 0)], [(0.017, 0.012), (0.0155, 0.0125), (0.0155, 0.0125), (0.0155, 0.0125), (0.017, 0.012)], "9a6236", sides=10, side=(0, 0, 1), angle=60)
    return m


def espuma():
    m = Model("espuma")
    R = 0.075
    m.lathe([(0, -0.02, 1), (R * 0.84, -0.02, 1), (R * 0.85, -0.004, 0), (R * 0.98, 0.012, 0), (R * 0.85, 0.032, 0), (R * 0.4, 0.044, 0), (0, 0.047, 0)], ["fff4d8", "eda62c"], sides=20, angle=80)
    for i in range(13):
        a = 2.4 * i
        d = R * math.sqrt((i + 0.4) / 13) * 0.92
        t = m.rng.uniform(0.017, 0.028)
        m.blob((math.cos(a) * d, 0.03 + 0.012 * (1 - d / R), math.sin(a) * d), (t, t * 0.8, t), light("ffefc8", 0.3 * (i % 2)), detail=2)
    # Um fio de espuma que escorre pela beira.
    for z, d in ((0.72, 0.055), (2.4, 0.035), (4.4, 0.045)):
        x, k = math.cos(z), math.sin(z)
        m.tube([(x * R * 0.9, 0.03, k * R * 0.9), (x * R * 1.12, 0.008, k * R * 1.12), (x * R * 1.13, -d * 0.6, k * R * 1.13), (x * R * 1.12, -d, k * R * 1.12)], [0.013, 0.014, 0.0135, 0.006], "fff4d8", sides=10, angle=80)
    return m


def xicara():
    m = Model("xicara")
    H, R, barro, verde = 0.13, 0.09, "f4e8d0", "6fa04a"
    m.lathe([(0, 0, 0), (R * 0.85, 0, 0), (R * 1.45, 0.012, 0), (R * 1.58, 0.02, 1), (R * 1.56, 0.026, 1), (R * 1.35, 0.02, 0), (R * 0.75, 0.011, 0), (0, 0.01, 0)], [barro, verde], sides=30, angle=60)
    y0 = 0.018
    m.lathe([(0, y0 - 0.006, 0), (R * 0.5, y0 - 0.006, 0), (R * 0.55, y0 + 0.008, 0), (R * 0.82, y0 + H * 0.3, 0), (R * 0.97, y0 + H * 0.62, 1), (R * 0.99, y0 + H * 0.74, 0), (R, y0 + H * 0.96, 0), (R * 0.97, y0 + H, 0), (R * 0.9, y0 + H * 0.96, 0), (R * 0.86, y0 + H * 0.6, 0), (R * 0.5, y0 + 0.02, 0), (0, y0 + 0.016, 0)], [barro, verde], sides=30, angle=60)
    m.tube([(R * 0.95, y0 + H * 0.82, 0), (R + 0.042, y0 + H * 0.84, 0), (R + 0.045, y0 + H * 0.45, 0), (R * 0.8, y0 + H * 0.32, 0)], [0.0125, 0.0115, 0.0105, 0.0115], barro, sides=8, angle=60)
    return m


def cha():
    """O chá e a folhinha boiando, para dentro da xícara."""
    m = Model("cha")
    m.lathe([(0, 0.125), (0.0795, 0.125), (0.0795, 0.131), (0, 0.133)], "a3b83c", sides=26, finish=METAL, paint=lambda p, n, c: mix(c, "d6d66a", smooth(0.03, 0.075, math.hypot(p.x, p.z)) * 0.6))
    m.leaf((0.03, 0.134, -0.01), (-0.035, 0.137, 0.02), 0.034, "4f8a3c", arch=0.004, thick=0.003)
    m.leaf((0.03, 0.134, -0.01), (0.0, 0.14, -0.045), 0.022, "6fae4a", arch=0.004, thick=0.003)
    return m


TODAS = [prato_executivo, assado_de_caca, truta_com_ervas, dourado_na_brasa, peixe_cego_na_brasa, lambari_frito, ensopado_de_cogumelo, ensopado_de_coelho,
         moqueca_do_rio, omelete_do_ninho, torta_de_ervas, torta_de_amora, banquete_do_rei, caneca, espuma, xicara, cha]
