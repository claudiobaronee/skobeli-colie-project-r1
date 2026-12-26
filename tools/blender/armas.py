"""As armas e ferramentas, de pé, com a mão na origem. As medidas que o jogo usa
(a ponta do cajado, da vara, do arco e da flecha) são as de ToolModels,
WildModels e WildBow."""
import math

from forja import BRILHO, FOSCO, METAL, Model, V, curve, dark, light, mix, place, smooth, turn

MADEIRA, COURO, CORDA, LATAO, FERRUGEM = "8a5a32", "6a3d25", "d6b987", "e0aa42", "8a4a2a"
RUBI, SAFIRA = "d0323e", "3f74f0"


def cabo(m, baixo, cima, raio, cor, voltas=9, fundo=0.86, meio=(0.0, 0.0)):
    """O cabo enrolado numa tira, com as voltas marcadas."""
    m.tube([(meio[0], baixo, meio[1]), (meio[0], cima, meio[1])], [raio * 0.9, raio * 0.9], dark(cor, 0.35), sides=10, flat=fundo)
    passo = (cima - baixo) / voltas
    for i in range(voltas):
        y = baixo + passo * (i + 0.5)
        gordo = raio * (1.05 + 0.1 * math.sin((i + 0.5) / voltas * math.pi))
        m.push(place(meio[0], y, meio[1], rot=turn(z=9)))
        m.lathe([(gordo * 0.86, -passo * 0.5), (gordo, -passo * 0.26), (gordo, passo * 0.26), (gordo * 0.86, passo * 0.5)], light(cor, 0.05 * (i % 2)), sides=12, wave=lambda _i, a, r, y: (r, y), angle=60)
        m.pop()


def volta(m, centro, larga, funda, cor=CORDA, grosso=0.0075, giro=None):
    m.push(place(*centro, rot=giro, scale=(1.0, 1.0, funda / larga)))
    m.ring((0, 0, 0), larga, grosso, cor, sides=14, inner=6, angle=70)
    m.pop()


def pedra_preciosa(m, spot, raio, cor, rot=None):
    m.push(place(*spot, rot=rot))
    m.lathe([(0.0, -raio * 0.3), (raio, 0.0), (raio * 0.72, raio * 0.42), (0.0, raio * 0.5)], [cor], sides=8, finish=METAL, angle=12, paint=lambda p, n, c: light(c, 0.5 * max(0.0, n.y - 0.3)) if n.y > 0 else c)
    m.pop()


def lamina(m, contorno, funda, cor, sulco=0.0, brilho=None, gasto=False):
    """Lâmina com fio claro, chanfro e sulco. `contorno` é [(altura, meia largura)]."""
    linhas = curve(contorno, 5)
    topo, base = linhas[-1][0], linhas[0][0]
    aneis = []
    for i, (y, w) in enumerate(linhas):
        w = max(w, 0.0006)
        fim = smooth(topo, topo - 0.16, y)
        d = max(funda * (0.35 + 0.65 * fim) * min(1.0, w / 0.02), 0.0005)
        fundo = d * (1.0 - sulco * smooth(topo - 0.14, topo - 0.24, y))
        e = d if w * 0.3 > 0 else 0
        l, r = w, w
        if gasto and 3 < i < len(linhas) - 4:
            l -= m.rng.choice((0.0,) * 7 + (0.009, 0.006))
            r -= m.rng.choice((0.0,) * 7 + (0.01, 0.006))
        meia = [(r, 0.0), (w * 0.6, d), (w * 0.3, e), (w * 0.2, fundo), (-w * 0.2, fundo), (-w * 0.3, e), (-w * 0.6, d)]
        anel = meia + [(-l, 0.0)] + [(-x, -z) for x, z in meia[1:]]
        aneis.append([V(x, y, z) for x, z in anel])
    fio, corpo, vinco = light(cor, 0.55), cor, dark(cor, 0.3)
    faixa = [0, 1, 1, 2, 1, 1, 0]
    pinta = None
    if gasto:
        from mathutils import noise
        pinta = lambda p, n, c: mix(c, FERRUGEM, 0.75 * smooth(0.12, 0.42, noise.noise(p * 26.0)))
    m.loft(aneis, [fio, corpo, vinco], pick=lambda i, s: faixa[s % 7], finish=METAL, angle=16, paint=pinta)
    if brilho:
        for lado in (-1, 1):
            for k in range(5):
                y = base + 0.12 + k * 0.085
                m.slab([(0, 0.017), (0.0055, 0), (0, -0.017), (-0.0055, 0)], 0.002, brilho, spot=(0, y, lado * funda * (1.0 - sulco) + lado * 0.0006), bevel=0, finish=BRILHO)


def guarda(m, alcance, sobe, grosso, cor, ponta=1.5):
    pontos, raios = [], []
    for i in range(9):
        t = i / 4.0 - 1.0
        fim = abs(t)
        pontos.append((t * alcance, 0.12 + sobe * fim * fim, 0.0))
        g = grosso * (1.35 - 0.6 * fim) if fim < 0.99 else grosso * ponta
        raios.append((g, g * 1.1))
    m.tube(pontos, raios, cor, sides=8, steps=3, finish=METAL, angle=45)


def pomo(m, y, raio, cor, pedra=None):
    m.push(place(0, y, 0))
    m.lathe([(0.0, -raio), (raio * 0.6, -raio * 0.88), (raio, -raio * 0.25), (raio, raio * 0.25), (raio * 0.7, raio * 0.75), (raio * 0.5, raio * 1.1), (0.0, raio * 1.1)], cor, sides=10, finish=METAL, bevel=raio * 0.12, angle=30)
    m.pop()
    if pedra:
        for lado in (-1, 1):
            pedra_preciosa(m, (0, y, lado * raio * 0.88), raio * 0.55, pedra, turn(x=90 * lado))


def espada_velha(nome="espada_velha", cor="c3c9cc"):
    m = Model(nome)
    lamina(m, [(0.12, 0.034), (0.2, 0.036), (0.45, 0.036), (0.6, 0.034), (0.67, 0.022), (0.71, 0.0)], 0.0125, cor, 0.55, gasto=True)
    guarda(m, 0.105, 0.0, 0.0145, dark(LATAO, 0.35))
    cabo(m, -0.065, 0.1, 0.02, COURO, 8)
    pomo(m, -0.088, 0.03, dark(LATAO, 0.3))
    return m


def espada_de_pedra():
    m = Model("espada_de_pedra")
    cor = "8f8b99"
    larguras = [0.03, 0.05, 0.044, 0.058, 0.05, 0.056, 0.046, 0.036, 0.0]
    aneis = []
    for i, w in enumerate(larguras):
        y = 0.12 + 0.57 * i / 8.0
        w = max(w, 0.002)
        d = min(w * 0.42, 0.019)
        r = m.rng.uniform
        aneis.append([V(w * r(.9, 1.12), y + r(-.012, .012), 0), V(w * .42, y + r(-.02, .02), d * r(.8, 1.1)), V(-w * .3, y + r(-.02, .02), d * r(.8, 1.15)), V(-w * r(.9, 1.12), y + r(-.012, .012), 0), V(-w * .4, y, -d * r(.8, 1.1)), V(w * .35, y, -d * r(.8, 1.1))])
    m.loft(aneis, [light(cor, 0.32), cor, dark(cor, 0.12)], pick=lambda i, s: [0, 1, 0, 0, 2, 0][s] if (i + s) % 3 else 1, bevel=0.0035, segments=1, angle=14)
    m.tube([(-0.125, 0.116, 0), (-0.05, 0.108, 0), (0.05, 0.112, 0), (0.13, 0.126, 0)], [0.013, 0.021, 0.022, 0.013], MADEIRA, sides=9, rough=0.06)
    m.blob((0.075, 0.122, 0.012), 0.012, dark(MADEIRA, 0.25), detail=1)
    for giro in (-38, 38):
        volta(m, (0, 0.118, 0), 0.045, 0.031, giro=turn(z=giro))
    for y in (0.153, 0.168, 0.183):
        volta(m, (0, y, 0), 0.044, 0.026)
    m.tube([(0.035, 0.15, 0.02), (0.05, 0.12, 0.034), (0.046, 0.085, 0.036)], [0.006, 0.006, 0.004], CORDA, sides=6)
    m.tube([(0, -0.075, 0), (0.002, 0.0, 0), (0, 0.11, 0)], [0.019, 0.021, 0.019], dark(MADEIRA, 0.12), sides=9, rough=0.05)
    for y in (-0.03, -0.016, 0.05, 0.064):
        volta(m, (0, y, 0), 0.022, 0.022, grosso=0.006)
    m.blob((0, -0.09, 0), (0.032, 0.03, 0.03), dark(cor, 0.1), detail=2, chip=9, angle=12)
    return m


def espada_de_bronze():
    m = Model("espada_de_bronze")
    cor = "dc9142"
    lamina(m, [(0.12, 0.04), (0.2, 0.034), (0.32, 0.038), (0.46, 0.053), (0.56, 0.047), (0.64, 0.024), (0.68, 0.0)], 0.0145, cor, 0.45)
    # A guarda em meia-lua abraça a base da lâmina.
    guarda(m, 0.1, -0.026, 0.0185, dark(cor, 0.3), 1.2)
    m.slab([(-0.055, 0.12), (0.055, 0.12), (0.04, 0.165), (0.0, 0.19), (-0.04, 0.165)], 0.042, dark(cor, 0.22), finish=METAL, bevel=0.007)
    for lado in (-1, 1):
        for x in (-0.026, 0.026):
            m.blob((x, 0.138, lado * 0.021), 0.007, light(LATAO, 0.2), detail=1, finish=METAL)
    cabo(m, -0.068, 0.102, 0.021, "7a3a26", 7)
    m.push(place(0, -0.092, 0, rot=turn(x=90)))
    m.lathe([(0.0, -0.016), (0.03, -0.016), (0.038, 0.0), (0.03, 0.016), (0.012, 0.022), (0.0, 0.022)], dark(cor, 0.15), sides=14, finish=METAL, bevel=0.003)
    m.pop()
    return m


def espada_de_ferro():
    m = Model("espada_de_ferro")
    cor = "d3dbe0"
    lamina(m, [(0.12, 0.041), (0.24, 0.041), (0.5, 0.037), (0.66, 0.034), (0.73, 0.021), (0.775, 0.0)], 0.014, cor, 0.6)
    guarda(m, 0.142, 0.05, 0.015, "5c636d", 1.7)
    m.box((0, 0.122, 0), (0.062, 0.05, 0.05), "6d7580", bevel=0.009, finish=METAL)
    for lado in (-1, 1):
        pedra_preciosa(m, (0, 0.122, lado * 0.025), 0.016, LATAO, turn(x=90 * lado))
    cabo(m, -0.075, 0.1, 0.02, "94352f", 9)
    for y in (-0.072, 0.096):
        m.ring((0, y, 0), 0.021, 0.0055, LATAO, finish=METAL, inner=6, sides=12)
    pomo(m, -0.103, 0.034, LATAO, RUBI)
    return m


def espada_de_prata():
    m = Model("espada_de_prata")
    cor = "cfe0fb"
    lamina(m, [(0.12, 0.03), (0.18, 0.036), (0.3, 0.033), (0.6, 0.032), (0.75, 0.027), (0.82, 0.014), (0.86, 0.0)], 0.013, cor, 0.5, brilho="4f8dff")
    for lado in (-1, 1):
        # A guarda são duas asas.
        m.tube([(0, 0.115, 0), (lado * 0.06, 0.118, 0), (lado * 0.12, 0.15, 0), (lado * 0.155, 0.205, 0)], [(0.02, 0.017), (0.018, 0.013), (0.014, 0.01), (0.002, 0.002)], light(cor, 0.15), finish=METAL, sides=8, angle=50)
        m.tube([(lado * 0.04, 0.115, 0), (lado * 0.09, 0.108, 0), (lado * 0.13, 0.125, 0)], [(0.014, 0.012), (0.01, 0.008), (0.001, 0.001)], dark(cor, 0.12), finish=METAL, sides=8)
        pedra_preciosa(m, (0, 0.122, lado * 0.017), 0.02, SAFIRA, turn(x=90 * lado))
    cabo(m, -0.085, 0.1, 0.019, "34438a", 10)
    for y in (-0.082, 0.096):
        m.ring((0, y, 0), 0.02, 0.005, cor, finish=METAL, inner=6, sides=12)
    pomo(m, -0.112, 0.03, cor, SAFIRA)
    return m


def haste(m, cor=MADEIRA, topo=0.65):
    """O cabo de uma ferramenta: madeira com nós, mais gorda no pé."""
    from mathutils import noise
    veio = lambda p, n, c: mix(c, dark(c, 0.3), 0.7 * smooth(0.1, 0.5, noise.noise(V(p.x * 60, p.y * 7, p.z * 60))))
    m.tube([(0, -0.105, 0), (0, -0.09, 0), (0, -0.05, 0), (0.004, 0.12, 0), (-0.003, 0.36, 0), (0, 0.52, 0), (0, topo, 0)], [0.018, 0.03, 0.0235, 0.0205, 0.0205, 0.023, 0.0245], cor, sides=12, flat=0.9, paint=veio, bevel=0.003)


def picareta(nome, cor, estilo):
    m = Model(nome)
    haste(m, {"prata": "6b4a3a", "ferro": "7c4f2d"}.get(estilo, MADEIRA))
    cabo(m, -0.045, 0.125, 0.0245, {"prata": "34438a", "ferro": "94352f"}.get(estilo, COURO), 8)
    if estilo == "pedra":
        aneis = []
        for i in range(9):
            t = i / 4.0 - 1.0
            fim = abs(t)
            alto, largo = 0.043 * (1 - fim ** 1.5) + 0.003, 0.036 * (1 - fim ** 1.7) + 0.003
            c = V(t * 0.285, 0.59 - 0.1 * t * t)
            anel = []
            for s in range(7):
                a = math.tau * (s + 0.5) / 7
                k = m.rng.uniform(0.84, 1.16) if 0 < i < 8 else 1.0
                anel.append(c + V(m.rng.uniform(-.008, .008), math.sin(a) * alto * k, math.cos(a) * largo * k))
            aneis.append(anel)
        m.loft(aneis, [cor, light(cor, 0.25), dark(cor, 0.12)], pick=lambda i, s: 1 if i in (0, 7) else (i * 2 + s) % 3, bevel=0.004, segments=1, angle=14)
        for giro in (-52, 52):
            for z in (-6, 6):
                volta(m, (0, 0.575, 0), 0.06, 0.043, giro=turn(z=giro + z), grosso=0.008)
        for y in (0.488, 0.503, 0.518):
            volta(m, (0, y, 0), 0.0275, 0.026)
        m.tube([(0.02, 0.5, 0.024), (0.036, 0.46, 0.03), (0.03, 0.42, 0.028)], [0.007, 0.007, 0.004], CORDA, sides=6)
        return m
    # O bico de um lado e a enxada do outro, em arco.
    corpo = lambda p, n, c: light(c, 0.5 * smooth(0.23, 0.29, abs(p.x)))
    alcance = {"bronze": 0.3, "ferro": 0.325, "prata": 0.34}[estilo]
    aneis = []
    for i in range(21):
        t = i / 10.0 - 1.0
        fim = abs(t)
        alto = 0.031 * (1 - fim ** 1.7) + 0.0025
        largo = (0.028 * (1 - fim ** 1.9) + 0.0025) if t > 0 else 0.028 + 0.017 * fim
        queda = 0.12 if estilo != "prata" else 0.135
        c = V(t * alcance, 0.595 - queda * fim ** 1.9)
        inclina = -t * queda * 1.9 / alcance * fim ** 0.6
        for_a = V(1, inclina).normalized()
        cima = V(-for_a.y, for_a.x)
        # Oito lados: o de cima e o de baixo chatos, com quina.
        aneis.append([c + cima * (y * alto) + V(0, 0, z * largo) for y, z in ((1, .55), (.55, 1), (-.55, 1), (-1, .55), (-1, -.55), (-.55, -1), (.55, -1), (1, -.55))])
    m.loft(aneis, cor, finish=METAL, angle=22, paint=corpo, bevel=0.002, segments=1)
    escuro = dark(cor, 0.42)
    m.box((0, 0.575, 0), (0.088, 0.1, 0.078), escuro, bevel=0.013, finish=METAL)
    m.lathe([(0.026, 0.505), (0.034, 0.505), (0.036, 0.53), (0.026, 0.53)], escuro, sides=12, finish=METAL, close=True, bevel=0.003)
    m.lathe([(0.0, 0.62), (0.03, 0.62), (0.027, 0.645), (0.0, 0.65)], dark(MADEIRA, 0.2), sides=10)
    for lado in (-1, 1):
        if estilo == "prata":
            pedra_preciosa(m, (0, 0.575, lado * 0.039), 0.02, SAFIRA, turn(x=90 * lado))
        else:
            for x in (-0.024, 0.024):
                m.blob((x, 0.575, lado * 0.039), 0.0095, LATAO, detail=2, finish=METAL)
        if estilo == "ferro":
            m.box((0, 0.575, lado * 0.0395), (0.014, 0.1, 0.004), LATAO, bevel=0.0015, finish=METAL)
    if estilo == "prata":
        for x in (-0.12, 0.12):
            for lado in (-1, 1):
                m.slab([(0, 0.012), (0.02, 0), (0, -0.012), (-0.02, 0)], 0.004, "4f8dff", spot=(x, 0.58, lado * (0.0265 if x > 0 else 0.0338)), bevel=0, finish=BRILHO)
    return m


def machado(nome, cor, estilo):
    m = Model(nome)
    m.tube([(-0.03, -0.125, 0), (-0.02, -0.11, 0), (0.0, -0.05, 0), (0.014, 0.14, 0), (0.0, 0.4, 0), (-0.004, 0.65, 0)], [0.018, 0.03, 0.0225, 0.02, 0.021, 0.0235], MADEIRA if estilo != "ferro" else "7c4f2d", sides=12, flat=0.82, side=(1, 0, 0))
    for i in range(7):
        y = -0.05 + i * 0.024
        m.push(place(0.002 + 0.010 * (y + 0.05) / 0.15, y, 0, rot=turn(z=8)))
        g = 0.0262
        m.lathe([(g * .86, -.012), (g, -.006), (g, .006), (g * .86, .012)], light("94352f" if estilo == "ferro" else COURO, 0.05 * (i % 2)), sides=12, angle=60)
        m.pop()
    pedra = estilo == "pedra"
    # A cabeça de perfil: o fio em leque, com barba embaixo.
    perfis = {
        "pedra": [(-0.07, 0.03, 0.03), (-0.02, 0.044, 0.038), (0.05, 0.05, 0.031), (0.11, 0.072, 0.02), (0.16, 0.098, 0.009), (0.182, 0.102, 0.001)],
        "bronze": [(-0.055, 0.03, 0.026), (-0.02, 0.043, 0.035), (0.035, 0.036, 0.027), (0.09, 0.05, 0.017), (0.15, 0.1, 0.009), (0.19, 0.125, 0.001)],
        "ferro": [(-0.075, 0.034, 0.024), (-0.02, 0.046, 0.036), (0.035, 0.038, 0.027), (0.09, 0.056, 0.017), (0.15, 0.11, 0.009), (0.2, 0.135, 0.001)],
    }[estilo]
    linhas = perfis if pedra else curve(perfis, 4)
    aneis = []
    for x, alto, fundo in linhas:
        fio = smooth(0.08, 0.19, x)
        meio = 0.56 - (0.03 * fio if estilo != "pedra" else 0.012)
        anel = []
        lados = 8 if pedra else 14
        for s in range(lados):
            a = math.tau * (s + 0.5) / lados
            k = m.rng.uniform(0.88, 1.12) if pedra and fundo > 0.002 else 1.0
            y = math.sin(a) * alto * k
            z = math.copysign(min(1.0, abs(math.cos(a)) * 1.35), math.cos(a)) * max(fundo, 0.0008) * k
            curva = -0.034 * (y / alto) ** 2 * fio
            anel.append(V(x + curva, meio + y, z))
        aneis.append(anel)
    fio_claro = lambda p, n, c: light(c, 0.55) if p.x > (0.148 if not pedra else 0.15) - 0.034 * ((p.y - 0.53) / 0.125) ** 2 else c
    m.loft(aneis, [cor, light(cor, 0.22), dark(cor, 0.1)] if pedra else cor, pick=(lambda i, s: (i + s * 2) % 3) if pedra else None, finish=FOSCO if pedra else METAL, angle=14 if pedra else 30, paint=fio_claro, bevel=0.004 if pedra else 0, segments=1)
    if pedra:
        for giro in (-28, 28):
            volta(m, (0, 0.558, 0), 0.058, 0.044, giro=turn(z=90 + giro), grosso=0.008)
        for y in (0.488, 0.503, 0.618, 0.633):
            volta(m, (0, y, 0), 0.0275, 0.026)
    else:
        m.box((-0.004, 0.56, 0), (0.062, 0.108, 0.076), dark(cor, 0.42), bevel=0.012, finish=METAL)
        m.lathe([(0.0, 0.612), (0.028, 0.612), (0.024, 0.655), (0.0, 0.66)], dark(MADEIRA, 0.2), sides=10)
        for lado in (-1, 1):
            for y in (0.533, 0.587):
                m.blob((-0.004, y, lado * 0.038), 0.0095, LATAO, detail=2, finish=METAL)
    return m


def bastao_de_madeira():
    from mathutils import noise
    m = Model("bastao_de_madeira")
    veio = lambda p, n, c: mix(c, dark(c, 0.35), 0.8 * smooth(0.05, 0.45, noise.noise(V(p.x * 32, p.y * 6, p.z * 32))))
    m.tube([(0, -0.125, 0), (0, -0.105, 0), (0, -0.07, 0), (0.008, 0.12, 0), (0.014, 0.3, 0), (0.002, 0.47, 0), (-0.008, 0.6, 0), (-0.004, 0.68, 0), (0, 0.705, 0)], [0.014, 0.032, 0.0235, 0.024, 0.038, 0.06, 0.073, 0.062, 0.03], MADEIRA, sides=14, steps=4, paint=veio, rough=0.025, angle=60)
    for x, y, z, r in ((0.052, 0.42, 0.022, 0.024), (-0.062, 0.55, 0.03, 0.028), (0.03, 0.6, 0.058, 0.025), (-0.01, 0.47, -0.058, 0.024), (0.055, 0.58, -0.038, 0.02)):
        para = V(x, 0, z).normalized()
        m.push(place(x, y, z, rot=V(0, 1).rotation_difference(para).to_matrix().to_4x4()))
        m.lathe([(r * 1.25, -0.014), (r, 0.004), (r * 0.62, 0.011), (r * 0.5, 0.004), (0, 0.003)], [dark(MADEIRA, 0.12), dark(MADEIRA, 0.45)], sides=10, paint=lambda p, n, c: dark(c, 0.45) if p.x * p.x + p.z * p.z < (r * 0.55) ** 2 else c)
        m.pop()
    cabo(m, -0.065, 0.13, 0.0285, COURO, 9, fundo=1.0, meio=(0.004, 0.0))
    for y in (0.2, 0.215, 0.23):
        volta(m, (0.011, y, 0), 0.032, 0.032)
    return m


def bastao_de_ferro():
    m = Model("bastao_de_ferro")
    aco = "87919b"
    m.tube([(0, -0.12, 0), (0, -0.1, 0), (0, -0.07, 0), (0, 0.12, 0), (0, 0.3, 0), (0, 0.46, 0), (0, 0.6, 0), (0, 0.69, 0)], [0.014, 0.03, 0.022, 0.023, 0.035, 0.055, 0.066, 0.056], "5f4032", sides=14, angle=60)
    cabo(m, -0.065, 0.13, 0.0255, COURO, 9)
    for y, r in ((0.385, 0.05), (0.53, 0.066), (0.665, 0.0655)):
        m.lathe([(r - 0.012, y - 0.024), (r, y - 0.024), (r + 0.006, y), (r, y + 0.024), (r - 0.012, y + 0.024)], aco, sides=16, finish=METAL, bevel=0.004, close=True)
    m.lathe([(0.055, 0.68), (0.05, 0.705), (0.025, 0.722), (0, 0.726)], aco, sides=16, finish=METAL)
    for fila, y in enumerate((0.457, 0.6)):
        for i in range(6):
            a = math.tau * (i + 0.5 * fila) / 6
            fora = V(math.cos(a), 0, math.sin(a))
            r = 0.052 if fila == 0 else 0.062
            pe = V(0, y) + fora * r
            m.tube([pe - fora * 0.01, pe + fora * 0.012, pe + fora * 0.052], [0.021, 0.018, 0.001], light(aco, 0.25), sides=8, steps=2, finish=METAL, angle=35)
    return m


def cajado(magia):
    m = Model({"fogo": "cajado_de_fogo", "gelo": "cajado_de_gelo", "trovao": "cajado_do_trovao", "lua": "cajado_da_lua"}[magia])
    pau = {"fogo": "74452b", "gelo": "9aa0a8", "trovao": "4e4450", "lua": "e4e0e8"}[magia]
    torto = 0.0 if magia == "lua" else 0.014
    pontos = [(math.sin(t * 9) * torto, -0.42 + t, math.cos(t * 7) * torto * 0.6) for t in [i / 8 for i in range(9)]]
    m.tube(pontos, [0.014] + [0.0175 + 0.0006 * i for i in range(8)], pau, sides=10, steps=4, rough=0.0 if magia == "lua" else 0.04, angle=60)
    ouro = {"fogo": LATAO, "gelo": "c7d4de", "trovao": LATAO, "lua": "dfe8ff"}[magia]
    couro = {"fogo": "8a3426", "gelo": "4a6f94", "trovao": "5a4a86", "lua": "34438a"}[magia]
    cabo(m, -0.02, 0.16, 0.0245, couro, 9)
    for y in (-0.024, 0.164):
        m.ring((0, y, 0), 0.0245, 0.006, ouro, finish=METAL, inner=6, sides=12)
    m.lathe([(0, -0.45), (0.012, -0.44), (0.021, -0.41), (0.021, -0.385), (0, -0.385)], ouro, sides=10, finish=METAL, bevel=0.003)
    if magia == "fogo":
        for i in range(5):
            a = math.tau * i / 5 + 0.4
            f, l = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a))
            m.tube([V(0, 0.52), V(0, 0.59) + f * 0.05, V(0, 0.68) + f * 0.088 + l * 0.012, V(0, 0.77) + f * 0.062 + l * 0.03, V(0, 0.83) + f * 0.074 + l * 0.05], [0.02, 0.0185, 0.0155, 0.01, 0.001], pau, sides=8, rough=0.05, angle=60)
        m.lathe([(0.0, 0.6), (0.032, 0.606), (0.042, 0.625), (0.03, 0.638), (0, 0.64)], ["2f2324", "ff7a22"], sides=10, paint=lambda p, n, c: mix("ff6a1a", "2f2324", smooth(0.01, 0.035, math.hypot(p.x, p.z))))
        for y in (0.5, 0.528):
            m.ring((0, y, 0), 0.0245, 0.007, LATAO, finish=METAL, inner=6, sides=12)
    elif magia == "gelo":
        m.lathe([(0.02, 0.51), (0.034, 0.53), (0.026, 0.55), (0.042, 0.59), (0.05, 0.612), (0.036, 0.618), (0.0, 0.6)], ouro, sides=12, finish=METAL, bevel=0.003)
        for ponta, r in (((0, 0.89, 0), 0.046), ((0.1, 0.78, 0.02), 0.028), ((-0.095, 0.8, 0.03), 0.029), ((0.02, 0.76, -0.095), 0.026), ((-0.03, 0.74, 0.095), 0.025)):
            p, pe = V(*ponta), V(ponta[0] * 0.15, 0.59, ponta[2] * 0.15)
            m.tube([pe, pe.lerp(p, 0.25), pe.lerp(p, 0.7), p], [r * 0.7, r, r * 0.8, 0.001], "a9e2ff", sides=6, steps=1, finish=METAL, angle=10, paint=lambda q, n, c: mix(c, "ffffff", 0.75 * smooth(0.62, 0.86, q.y)) if n.x + n.z < 0.6 else mix(c, "4f9fe0", 0.35))
    elif magia == "trovao":
        for lado in (-1, 1):
            m.tube([(0, 0.54, 0), (lado * 0.07, 0.6, 0), (lado * 0.1, 0.71, 0), (lado * 0.058, 0.8, 0), (lado * 0.085, 0.875, 0)], [(0.021, 0.018), (0.021, 0.016), (0.0185, 0.013), (0.013, 0.01), 0.001], "9aa5b5", sides=8, finish=METAL, side=(0, 0, 1), angle=40)
            m.tube([(lado * 0.095, 0.68, 0), (lado * 0.135, 0.72, 0), (lado * 0.13, 0.77, 0)], [0.012, 0.009, 0.001], "9aa5b5", sides=6, finish=METAL)
            m.slab([(0.0, 0.03), (0.012, 0.006), (0.003, 0.006), (0.006, -0.03), (-0.011, 0.0), (-0.002, 0.0)], 0.005, "ffe27a", spot=(0, 0.475, lado * 0.0245), bevel=0, finish=BRILHO)
        m.lathe([(0.021, 0.5), (0.034, 0.515), (0.034, 0.56), (0.022, 0.58), (0, 0.58)], LATAO, sides=12, finish=METAL, bevel=0.004)
    else:
        pontos, raios = [], []
        for i in range(13):
            t = i / 12
            a = -2.35 + 4.7 * t - math.pi / 2
            pontos.append((math.cos(a) * 0.118, 0.7 + math.sin(a) * 0.118, 0))
            g = 0.001 + 0.034 * math.sin(t * math.pi) ** 0.8
            raios.append((g, 0.004 + g * 0.42))
        m.tube(pontos, raios, "e9f0ff", sides=8, steps=3, side=(1, 0, 0), finish=METAL, angle=40)
        m.lathe([(0.02, 0.505), (0.036, 0.525), (0.024, 0.545), (0.034, 0.575), (0, 0.585)], "e9f0ff", sides=12, finish=METAL, bevel=0.003)
        m.blob((0, 0.7, 0), 0.04, "b9a4ff", detail=1, finish=METAL, angle=5, paint=lambda p, n, c: light(c, 0.5 * max(0, n.y)))
        for lado in (-1, 1):
            m.tube([(lado * 0.07, 0.612, 0), (lado * 0.078, 0.58, 0)], [0.002, 0.002], "e9f0ff", sides=5, steps=1, finish=METAL)
            m.blob((lado * 0.08, 0.563, 0), (0.01, 0.018, 0.01), SAFIRA, detail=1, finish=METAL, angle=5)
    return m


PONTAS_ARCO = {"caca": (0.52, 0.14), "bronze": (0.55, 0.15), "ferro": (0.56, 0.13), "prata": (0.6, 0.13)}


def arco(estilo):
    m = Model({"caca": "arco_de_caca", "bronze": "arco_de_bronze", "ferro": "arco_de_ferro", "prata": "arco_de_prata"}[estilo])
    alto, tras = PONTAS_ARCO[estilo]
    pau = {"caca": MADEIRA, "bronze": "7c4f2d", "ferro": "533a32", "prata": "ece7dc"}[estilo]
    metal = {"caca": MADEIRA, "bronze": "dc9142", "ferro": "ccd4da", "prata": "cfe0fb"}[estilo]
    tira = {"caca": COURO, "bronze": "7a3a26", "ferro": "94352f", "prata": "34438a"}[estilo]
    for lado in (-1, 1):
        p = lambda y, z: (0, lado * y, z)
        if estilo in ("caca", "bronze"):
            pontos = [p(0.03, 0), p(0.2, 0.004), p(0.38, 0.05), p(alto, tras), p(alto + 0.045, tras - 0.012)]
        else:
            pontos = [p(0.03, 0), p(0.2, -0.018), p(0.38, 0.045), p(alto - 0.06, tras + 0.01), p(alto, tras), p(alto + 0.055, tras - 0.065)]
        n = len(pontos)
        # Largo e chato, como arco de verdade.
        raios = [(0.0255 - 0.016 * i / (n - 1), 0.0165 - 0.0095 * i / (n - 1)) for i in range(n)]
        m.tube(pontos, raios, pau, sides=10, steps=5, side=(1, 0, 0), rough=0.05 if estilo == "caca" else 0, angle=50)
        # O nó da corda na ponta.
        m.ring(p(alto, tras), 0.0125, 0.0045, CORDA if estilo != "prata" else "bcd4ff", inner=6, sides=10)
        if estilo == "caca":
            for y in (0.235, 0.25, 0.265):
                volta(m, p(y, 0.0125 + (y - 0.25) * 0.2), 0.0225, 0.0185, giro=turn(x=12 * lado))
            m.tube([p(0.32, 0.026), (lado * 0.02, lado * 0.345, 0.03), (lado * 0.035, lado * 0.385, 0.03)], [0.009, 0.007, 0.004], pau, sides=7)
            m.leaf((lado * 0.034, lado * 0.38, 0.03), (lado * 0.05, lado * 0.43, 0.05), 0.024, "7ea845", up=(1, 0, 0))
        elif estilo == "bronze":
            for y, z, g in ((0.15, 0.002, 10), (0.31, 0.029, 24)):
                m.push(place(*p(y, z), rot=turn(x=g * lado)))
                m.lathe([(0.018, -0.028), (0.027, -0.028), (0.029, 0), (0.027, 0.028), (0.018, 0.028)], metal, sides=12, finish=METAL, close=True, bevel=0.003, wave=lambda _i, a, r, y: (r * (1 - 0.18 * math.sin(a) ** 2), y))
                m.pop()
            m.tube([p(alto - 0.035, tras - 0.014), p(alto + 0.02, tras), p(alto + 0.06, tras - 0.02)], [0.015, 0.0145, 0.002], metal, sides=8, finish=METAL)
        elif estilo == "ferro":
            m.tube([p(0.08, -0.016), p(0.2, -0.036), p(0.31, -0.008), p(0.36, 0.02)], [(0.02, 0.009), (0.024, 0.011), (0.017, 0.008), (0.003, 0.003)], metal, sides=8, side=(1, 0, 0), finish=METAL, angle=35)
            m.tube([p(alto - 0.01, tras - 0.004), p(alto + 0.04, tras - 0.045), p(alto + 0.075, tras - 0.105)], [0.0155, 0.013, 0.001], metal, sides=8, finish=METAL)
            for y in (0.115, 0.2):
                m.blob(p(y, -0.037 if y < 0.15 else -0.046), 0.009, LATAO, detail=1, finish=METAL)
        else:
            m.tube([p(0.09, -0.016), p(0.2, -0.075), p(0.33, -0.058), p(0.44, 0.025)], [(0.006, 0.006), (0.009, 0.026), (0.008, 0.021), (0.001, 0.002)], metal, sides=8, side=(1, 0, 0), finish=METAL, angle=30)
            m.tube([p(alto - 0.01, tras - 0.004), p(alto + 0.045, tras - 0.05), p(alto + 0.07, tras - 0.11)], [0.0135, 0.011, 0.001], metal, sides=8, finish=METAL)
            for l in (-1, 1):
                pedra_preciosa(m, (l * 0.021, lado * 0.105, 0), 0.018, SAFIRA, turn(z=-90 * l))
    m.push(place(0, 0, 0))
    cabo(m, -0.075, 0.075, 0.0265, tira, 7, meio=(0, 0))
    m.pop()
    if estilo != "caca":
        for y in (-0.08, 0.08):
            m.ring((0, y, 0), 0.026, 0.0065, metal, finish=METAL, inner=6, sides=12, squash=0.85)
    return m


PENAS = {"fogo": "d8432f", "pedra": "efe3cb", "bronze": "6aa054", "ferro": "b23c36", "prata": "7f9ff0"}


def flecha(estilo, cor):
    """Aponta para -z, com a ponta em z = -0,4 e o fim em 0,36."""
    m = Model({"fogo": "flecha_de_fogo", "pedra": "flecha_de_pedra", "bronze": "flecha_de_bronze", "ferro": "flecha_de_ferro", "prata": "flecha_de_prata"}[estilo])
    m.tube([(0, 0, 0.36), (0, 0, -0.3)], [0.008, 0.008], "a87444" if estilo != "prata" else "e4e0e8", sides=8, steps=3)
    m.tube([(0, 0, 0.365), (0, 0, 0.345)], [0.0105, 0.0105], dark(PENAS[estilo], 0.3), sides=8, steps=1)
    if estilo == "fogo":
        m.tube([(0, 0, -0.25), (0, 0, -0.28), (0, 0, -0.33), (0, 0, -0.38), (0, 0, -0.395)], [0.011, 0.026, 0.031, 0.021, 0.006], "4d352c", sides=9, rough=0.1, paint=lambda p, n, c: mix(c, "ff7a22", 0.8 * smooth(-0.34, -0.39, p.z)))
        for z in (-0.275, -0.305, -0.335):
            m.ring((0, 0, z), 0.027, 0.0055, CORDA, rot=turn(x=90, z=8), inner=5, sides=10)
    else:
        pedra = estilo == "pedra"
        w, k = 0.032 if not pedra else 0.03, 0.4
        contorno = [(0, 0.075), (w * 0.55, 0.03), (w, -0.03), (w * 0.35, -0.018), (0.006, -0.04), (-0.006, -0.04), (-w * 0.35, -0.018), (-w, -0.03), (-w * 0.55, 0.03)]
        aneis = []
        for z, s in ((0.0008, 1.0), (0.0075, 0.55), (-0.0075, 0.55)):
            aneis.append([(x * s, y * s, z) for x, y in contorno])
        m.push(place(0, 0, -0.325, rot=turn(x=-90)))
        m.loft([[V(*q) for q in aneis[2]], [V(*q) for q in aneis[0]], [V(*q) for q in aneis[1]]], [cor, light(cor, 0.4)], pick=lambda i, s: s % 2, finish=FOSCO if pedra else METAL, angle=12)
        m.pop()
        for z in (-0.265, -0.275, -0.285):
            m.ring((0, 0, z), 0.0095, 0.0045, CORDA, rot=turn(x=90), inner=5, sides=8)
    pena = PENAS[estilo]
    for i in range(3):
        m.push(place(0, 0, 0, rot=turn(z=120 * i)))
        m.slab([(0.2, 0.004), (0.215, 0.022), (0.25, 0.036), (0.335, 0.041), (0.352, 0.036), (0.34, 0.004)], 0.0035, pena, rot=turn(y=-90), bevel=0.0012, segments=1, paint=lambda p, n, c: mix(dark(c, 0.25), light(c, 0.15), smooth(0.005, 0.04, p.y)))
        m.pop()
    return m


def vara_de_pesca():
    m = Model("vara_de_pesca")
    bambu = "d2a35a"
    m.tube([(0, -0.17, 0), (0, 0.14, 0)], [0.0215, 0.02], "c08a55", sides=12, steps=3, paint=lambda p, n, c: mix(c, dark(c, 0.3), 0.6 if math.sin(p.x * 420) * math.sin(p.z * 380) > 0.4 else 0))
    m.lathe([(0, -0.19), (0.018, -0.186), (0.025, -0.172), (0.025, -0.155), (0, -0.155)], LATAO, sides=12, finish=METAL, bevel=0.003)
    m.lathe([(0.0, 0.135), (0.023, 0.135), (0.021, 0.16), (0.0, 0.16)], LATAO, sides=12, finish=METAL, bevel=0.003)
    m.tube([(0, 0.14, 0), (0, 0.7, 0), (0, 1.2, -0.008), (0, 1.62, -0.03)], [0.015, 0.012, 0.0085, 0.004], bambu, sides=8, steps=6)
    for i, y in enumerate((0.32, 0.56, 0.8, 1.02, 1.22, 1.4)):
        r = 0.0165 - 0.0018 * i
        z = -0.03 * smooth(0.7, 1.7, y)
        m.ring((0, y, z), r - 0.003, 0.0042, dark(bambu, 0.3), inner=5, sides=8)
        if i % 2 == 1:
            m.ring((0, y + 0.012, z - r - 0.008), 0.0085, 0.0022, "aab4bc", rot=turn(x=0), inner=5, sides=10, finish=METAL)
    m.ring((0, 1.622, -0.034), 0.006, 0.002, "aab4bc", rot=turn(x=70), inner=5, sides=8, finish=METAL)
    # O carretel, embaixo do cabo.
    m.tube([(0, 0.2, -0.008), (0, 0.2, -0.05)], [0.009, 0.007], "8a929a", sides=8, steps=1, finish=METAL)
    m.push(place(0, 0.2, -0.062, rot=turn(z=90)))
    m.lathe([(0, -0.032), (0.04, -0.032), (0.043, -0.027), (0.04, -0.021), (0, -0.021)], "98a2ab", sides=18, finish=METAL, bevel=0.002)
    m.lathe([(0, 0.032), (0.04, 0.032), (0.043, 0.027), (0.04, 0.021), (0, 0.021)], "98a2ab", sides=18, finish=METAL, bevel=0.002)
    m.lathe([(0.0, -0.022), (0.03, -0.022), (0.033, -0.01), (0.031, 0.0), (0.033, 0.01), (0.03, 0.022), (0, 0.022)], CORDA, sides=16)
    m.tube([(0, -0.03, 0), (0, -0.05, 0)], [0.007, 0.007], LATAO, sides=8, steps=1, finish=METAL)
    m.tube([(0, -0.048, -0.004), (0.036, -0.05, 0)], [0.0055, 0.0055], LATAO, sides=6, steps=1, finish=METAL)
    m.blob((0.036, -0.06, 0), (0.01, 0.014, 0.01), "94352f", detail=2)
    m.pop()
    return m


def tocha(nome, altura):
    """O pau da tocha; a chama é do jogo, logo acima de `altura`."""
    m = Model(nome)
    r = 0.02 if altura < 1 else 0.027
    m.tube([(0, 0.0, 0), (0.004, altura * 0.35, 0), (-0.003, altura * 0.7, 0), (0, altura, 0)], [r * 0.85, r, r, r * 1.15], "80502e", sides=10, rough=0.06, steps=5, angle=60)
    m.tube([(0, altura - 0.075, 0), (0, altura - 0.05, 0), (0, altura + 0.0, 0), (0, altura + 0.045, 0), (0, altura + 0.06, 0)], [r, 0.042, 0.05, 0.04, 0.012], "4a342b", sides=12, rough=0.08, paint=lambda p, n, c: mix(c, "ff7a22", 0.85 * smooth(altura + 0.01, altura + 0.06, p.y)))
    for i, y in enumerate((altura - 0.045, altura - 0.015, altura + 0.015)):
        m.ring((0, y, 0), (0.047, 0.052, 0.0505)[i], 0.0075, CORDA if i % 2 == 0 else dark(CORDA, 0.25), rot=turn(z=10 - 9 * i), inner=6, sides=12)
    m.lathe([(r * 0.8, altura - 0.115), (r + 0.009, altura - 0.115), (r + 0.011, altura - 0.1), (r + 0.009, altura - 0.085), (r * 0.8, altura - 0.085)], "6d7580", sides=12, finish=METAL, close=True, bevel=0.002)
    if altura < 1:
        cabo(m, 0.03, 0.17, 0.0245, COURO, 6, fundo=1.0)
    return m


TODAS = [
    espada_velha, lambda: espada_velha("espada_enferrujada", "8d8577"), espada_de_pedra, espada_de_bronze, espada_de_ferro, espada_de_prata,
    lambda: picareta("picareta_de_pedra", "8f8b99", "pedra"), lambda: picareta("picareta_de_bronze", "dc9142", "bronze"),
    lambda: picareta("picareta_de_ferro", "ccd4da", "ferro"), lambda: picareta("picareta_de_prata", "c4d9fb", "prata"),
    lambda: machado("machado_de_pedra", "9a9599", "pedra"), lambda: machado("machado_de_bronze", "dc9142", "bronze"), lambda: machado("machado_de_ferro", "ccd4da", "ferro"),
    bastao_de_madeira, bastao_de_ferro,
    lambda: cajado("fogo"), lambda: cajado("gelo"), lambda: cajado("trovao"), lambda: cajado("lua"),
    lambda: arco("caca"), lambda: arco("bronze"), lambda: arco("ferro"), lambda: arco("prata"),
    lambda: flecha("fogo", ""), lambda: flecha("pedra", "9a9599"), lambda: flecha("bronze", "dc9142"), lambda: flecha("ferro", "ccd4da"), lambda: flecha("prata", "cfe0fb"),
    vara_de_pesca, lambda: tocha("tocha_de_carvao", 0.5), lambda: tocha("tocha_fincada", 1.1),
]
