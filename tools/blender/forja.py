"""As formas com que os modelos do jogo são montados no Blender (modelos.py).

Tudo aqui usa os eixos do Godot (x para o lado, y para cima, z para trás), em
metros. Cada peça é uma malha com quinas chanfradas; no fim, `Model.save`
junta todas, grava na cor dos vértices a sombra dos cantos e o claro das
quinas, e exporta um .glb. O nome do material diz o acabamento (fosco, metal
ou brilho): quem põe o material de verdade é scripts/world/crafted.gd.
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

FOSCO, METAL, BRILHO = 0, 1, 2
FINISHES = ["fosco", "metal", "brilho"]
RAYS = 40


def V(x, y, z=0.0):
    return Vector((x, y, z))


def rgb(color):
    """"8a5a32" -> (r, g, b), nos valores sRGB que o Godot converte."""
    if isinstance(color, str):
        return tuple(int(color[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return tuple(color)


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def light(color, t):
    return mix(color, "ffffff", t)


def dark(color, t):
    return mix(color, "000000", t)


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def curve(points, steps):
    """Passa uma curva macia (Catmull-Rom) por tuplas de números."""
    out = []
    count = len(points)
    for i in range(count - 1):
        p = [points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, count - 1)]]
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(*p)))
    out.append(tuple(points[-1]))
    return out


def turn(x=0.0, y=0.0, z=0.0):
    """Um giro em graus, na ordem do Godot (y, x, z)."""
    return Matrix.Rotation(math.radians(y), 4, "Y") @ Matrix.Rotation(math.radians(x), 4, "X") @ Matrix.Rotation(math.radians(z), 4, "Z")


def place(x=0.0, y=0.0, z=0.0, rot=None, scale=1.0):
    size = scale if isinstance(scale, tuple) else (scale,) * 3
    return Matrix.Translation((x, y, z)) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((*size, 1.0))


def _evaluated(mesh, modifiers):
    """A malha com os modificadores aplicados."""
    thing = bpy.data.objects.new("peca", mesh)
    bpy.context.scene.collection.objects.link(thing)
    for kind, values in modifiers:
        modifier = thing.modifiers.new(kind, kind)
        for key, value in values.items():
            setattr(modifier, key, value)
    graph = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(thing.evaluated_get(graph), depsgraph=graph)
    bpy.data.objects.remove(thing)
    bpy.data.meshes.remove(mesh)
    return done


class Model:
    def __init__(self, name, seed=1):
        self.name = name
        self.rng = random.Random(name + str(seed))
        self.points, self.faces, self.normals, self.colors, self.kinds, self.bend, self.alpha = [], [], [], [], [], [], []
        self.stack = [Matrix.Identity(4)]
        self.floor = None

    # Tudo o que se põe entre push e pop entra por esta transformação.
    def push(self, matrix):
        self.stack.append(self.stack[-1] @ matrix)
        return self

    def pop(self):
        self.stack.pop()

    def add(self, bm, colors, finish=FOSCO, bevel=0.0, sub=0, angle=38.0, paint=None, segments=2, alpha=1.0):
        """Junta uma peça. `colors` é uma cor ou a lista escolhida por
        face.material_index; `paint(ponto, normal, cor)` pinta por cima, nas
        medidas da peça; `alpha` 0 é louça, que as mordidas não comem."""
        if isinstance(colors, str) or isinstance(colors[0], float):
            colors = [colors]
        colors = [rgb(c) for c in colors]
        # Os giros não refazem as normais, e a conta de fora e dentro parte delas.
        bm.normal_update()
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for face in bm.faces:
            face.smooth = True
        mesh = bpy.data.meshes.new("peca")
        bm.to_mesh(mesh)
        bm.free()
        steps = []
        if bevel > 0.0:
            steps.append(("BEVEL", {"width": bevel, "segments": segments, "limit_method": "ANGLE", "angle_limit": math.radians(28.0)}))
        if sub:
            steps.append(("SUBSURF", {"levels": sub}))
        if steps:
            mesh = _evaluated(mesh, steps)
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        mesh.set_sharp_from_angle(angle=math.radians(angle))
        if bevel > 0.0:
            mesh = _evaluated(mesh, [("WEIGHTED_NORMAL", {"keep_sharp": True})])
        matrix = self.stack[-1]
        spin = matrix.to_3x3().inverted().transposed()
        base = len(self.points)
        # Quanto cada ponto é uma quina para fora.
        bend = [0.0] * len(mesh.vertices)
        ends = [0] * len(mesh.vertices)
        for edge in mesh.edges:
            a, b = (mesh.vertices[i] for i in edge.vertices)
            along = a.co - b.co
            if along.length > 1e-7:
                along.normalize()
                bend[a.index] += a.normal.dot(along)
                bend[b.index] -= b.normal.dot(along)
                ends[a.index] += 1
                ends[b.index] += 1
        for vertex in mesh.vertices:
            self.points.append(matrix @ vertex.co)
            self.bend.append(bend[vertex.index] / max(ends[vertex.index], 1))
        corner_normals = [n.vector.copy() for n in mesh.corner_normals]
        for face in mesh.polygons:
            self.faces.append([base + i for i in face.vertices])
            self.kinds.append(finish)
            color = colors[min(face.material_index, len(colors) - 1)]
            for loop, index in zip(face.loop_indices, face.vertices):
                self.normals.append((spin @ corner_normals[loop]).normalized())
                self.colors.append(rgb(paint(mesh.vertices[index].co, corner_normals[loop], color)) if paint else color)
                self.alpha.append(alpha)
        bpy.data.meshes.remove(mesh)

    # --- Formas ---------------------------------------------------------------

    def loft(self, rings, colors, pick=None, caps=True, **how):
        """Liga anéis com o mesmo número de pontos; `pick(anel, lado)` escolhe a cor."""
        bm = bmesh.new()
        rows = [[bm.verts.new(p) for p in ring] for ring in rings]
        sides = len(rings[0])
        for i in range(len(rows) - 1):
            for s in range(sides):
                face = bm.faces.new((rows[i][s], rows[i][(s + 1) % sides], rows[i + 1][(s + 1) % sides], rows[i + 1][s]))
                face.material_index = pick(i, s) if pick else 0
        if caps:
            bm.faces.new(rows[0]).material_index = pick(0, 0) if pick else 0
            bm.faces.new(rows[-1]).material_index = pick(len(rows) - 2, 0) if pick else 0
        self.add(bm, colors, **how)

    def tube(self, points, radii, color, sides=10, steps=4, flat=1.0, side=None, rough=0.0, **how):
        """Um tubo macio pelos pontos. Cada raio é um número ou (largura,
        espessura); `side` é para onde vai a largura."""
        rows = curve([(*p, *(r if isinstance(r, tuple) else (r, r * flat))) for p, r in zip(points, radii)], steps)
        spots = [Vector(r[:3]) for r in rows]
        across = None
        rings = []
        for i, row in enumerate(rows):
            along = (spots[min(i + 1, len(spots) - 1)] - spots[max(i - 1, 0)]).normalized()
            if across is None:
                across = Vector(side) if side is not None else along.cross(V(0, 1) if abs(along.y) < 0.9 else V(1, 0))
            across = (across - along * across.dot(along)).normalized()
            other = along.cross(across)
            ring = []
            for s in range(sides):
                a = math.tau * (s + 0.5) / sides
                k = 1.0 + (self.rng.uniform(-rough, rough) if rough else 0.0)
                ring.append(spots[i] + (across * math.cos(a) * max(row[3], 2e-4) + other * math.sin(a) * max(row[4], 2e-4)) * k)
            rings.append(ring)
        self.loft(rings, color, **how)

    def lathe(self, profile, colors, sides=24, wave=None, close=False, **how):
        """Uma peça torneada em volta de y: [(raio, altura, cor)]."""
        bm = bmesh.new()
        rows = []
        for i, stop in enumerate(profile):
            if stop[0] < 1e-5:
                rows.append([bm.verts.new((0, stop[1], 0))])
                continue
            row = []
            for s in range(sides):
                a = math.tau * s / sides
                r, y = wave(i, a, stop[0], stop[1]) if wave else stop[:2]
                row.append(bm.verts.new((math.cos(a) * r, y, math.sin(a) * r)))
            rows.append(row)
        pairs = list(zip(rows, rows[1:]))
        if close:
            pairs.append((rows[-1], rows[0]))
        for i, (a, b) in enumerate(pairs):
            tint = profile[i][2] if len(profile[i]) > 2 else 0
            for s in range(sides):
                n = (s + 1) % sides
                ring = [a[0]] if len(a) == 1 else [a[s], a[n]]
                ring += [b[0]] if len(b) == 1 else [b[n], b[s]]
                bm.faces.new(ring).material_index = tint
        if not close:
            for row in (rows[0], rows[-1]):
                if len(row) > 1:
                    bm.faces.new(row)
        self.add(bm, colors, **how)

    def blob(self, spot, size, color, detail=2, rough=0.0, freq=3.0, rot=None, chip=0, **how):
        """Uma bola, amassada por ruído (`rough`) ou lascada por `chip` cortes planos."""
        size = size if isinstance(size, tuple) else (size,) * 3
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1.0)
        shift = Vector([self.rng.uniform(-50, 50) for _ in range(3)])
        for vert in bm.verts:
            vert.co *= 1.0 + rough * noise.noise(vert.co * freq * 0.5 + shift) * 1.6
        for _ in range(chip):
            out = Vector([self.rng.gauss(0, 1) for _ in range(3)]).normalized()
            cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=out * self.rng.uniform(0.62, 0.84), plane_no=out, clear_outer=True)
            edges = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            bmesh.ops.contextual_create(bm, geom=edges)
        if chip:
            bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(9), verts=bm.verts[:], edges=bm.edges[:])
        bm.transform(place(*spot, rot=rot, scale=size))
        self.add(bm, color, **how)

    def box(self, spot, size, color, rot=None, bevel=0.01, **how):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bm.transform(place(*spot, rot=rot, scale=tuple(size)))
        self.add(bm, color, bevel=bevel, **how)

    def slab(self, outline, thick, color, spot=(0, 0, 0), rot=None, bevel=0.004, **how):
        """Um contorno no plano xy com espessura em z."""
        bm = bmesh.new()
        front = [bm.verts.new((x, y, thick * 0.5)) for x, y in outline]
        back = [bm.verts.new((x, y, -thick * 0.5)) for x, y in outline]
        bm.faces.new(front)
        bm.faces.new(back[::-1])
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            bm.faces.new((front[i], back[i], back[j], front[j]))
        bm.transform(place(*spot, rot=rot))
        self.add(bm, color, bevel=bevel, **how)

    def ring(self, spot, radius, thick, color, rot=None, sides=18, inner=8, squash=1.0, tall=None, **how):
        """Um aro em volta de y (`rot` o deita)."""
        rows = [(radius + math.cos(math.tau * i / inner) * thick, math.sin(math.tau * i / inner) * (tall or thick)) for i in range(inner)]
        self.push(place(*spot, rot=rot, scale=(1.0, 1.0, squash)))
        self.lathe(rows, color, sides=sides, close=True, **how)
        self.pop()

    def leaf(self, root, tip, width, color, up=(0, 1, 0), arch=0.02, thick=0.004, **how):
        root, tip, up = Vector(root), Vector(tip), Vector(up)
        along = tip - root
        side = along.cross(up).normalized()
        lift = side.cross(along).normalized()
        points = [root + along * t + lift * arch * math.sin(t * math.pi) for t in (0.0, 0.3, 0.62, 1.0)]
        self.tube(points, [(width * 0.12, thick * 0.6), (width * 0.5, thick), (width * 0.42, thick), (0.0004, 0.0004)], color, sides=6, steps=2, side=side, angle=70, **how)

    # --- Pintura e exportação -------------------------------------------------

    def _shade(self, reach, depth, edge, speckle):
        """A sombra dos cantos, o claro das quinas e a variação da tinta."""
        tree = BVHTree.FromPolygons(self.points, self.faces)
        low = [min(p[i] for p in self.points) for i in range(3)]
        high = [max(p[i] for p in self.points) for i in range(3)]
        size = max(h - l for h, l in zip(high, low))
        far = reach * size
        rays = []
        for i in range(RAYS):
            y = 1.0 - (i + 0.5) / RAYS
            a = i * 2.399963
            r = math.sqrt(1.0 - y * y)
            rays.append(V(math.cos(a) * r, y, math.sin(a) * r))
        known = {}
        out = []
        loop = 0
        for face, kind in zip(self.faces, self.kinds):
            for index in face:
                normal, color = self.normals[loop], self.colors[loop]
                if kind == BRILHO:
                    out.append((*color, self.alpha[loop]))
                    loop += 1
                    continue
                key = (index, round(normal.x, 2), round(normal.y, 2), round(normal.z, 2))
                if key not in known:
                    spin = V(0, 1).rotation_difference(normal)
                    start = self.points[index] + normal * size * 0.002
                    closed = 0.0
                    for ray in rays:
                        hit = tree.ray_cast(start, spin @ ray, far)
                        if hit[0] is not None:
                            closed += (1.0 - hit[3] / far) * (0.4 + ray.y)
                    known[key] = min(1.0, closed / (RAYS * 0.9) * 1.7)
                shut = known[key] * depth
                wear = smooth(0.22, 0.62, self.bend[index]) * edge
                grain = 1.0 + noise.noise(self.points[index] / size * 9.0) * speckle
                # O canto escuro puxa para o vinho, não para o preto.
                done = [c * grain * (1.0 - shut * k) for c, k in zip(color, (0.62, 0.72, 0.66))]
                done = [c + (min(1.0, c * 1.25 + 0.16) - c) * wear for c in done]
                out.append((*[max(0.0, min(1.0, c)) for c in done], self.alpha[loop]))
                loop += 1
        return out

    def save(self, folder, reach=0.3, depth=0.85, edge=0.75, speckle=0.12):
        if self.floor is not None:
            # O que afunda no prato não aparece por baixo dele.
            for point in self.points:
                point.y = max(point.y, self.floor)
        colors = self._shade(reach, depth, edge, speckle)
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.points, [], self.faces)
        used = sorted(set(self.kinds))
        for kind in used:
            material = bpy.data.materials.get(FINISHES[kind]) or bpy.data.materials.new(FINISHES[kind])
            mesh.materials.append(material)
        mesh.polygons.foreach_set("material_index", [used.index(k) for k in self.kinds])
        mesh.polygons.foreach_set("use_smooth", [True] * len(self.faces))
        attribute = mesh.color_attributes.new("Cor", "FLOAT_COLOR", "CORNER")
        attribute.data.foreach_set("color", [c for color in colors for c in color])
        mesh.color_attributes.active_color = attribute
        mesh.normals_split_custom_set([tuple(n) for n in self.normals])
        thing = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(thing)
        bpy.ops.object.select_all(action="DESELECT")
        thing.select_set(True)
        bpy.context.view_layer.objects.active = thing
        os.makedirs(folder, exist_ok=True)
        bpy.ops.export_scene.gltf(
            filepath=os.path.join(folder, self.name + ".glb"), export_format="GLB", use_selection=True, export_yup=False,
            export_apply=False, export_animations=False, export_texcoords=False, export_tangents=False, export_vertex_color="ACTIVE",
            export_all_vertex_colors=False, export_extras=False, export_materials="EXPORT",
        )
        triangles = sum(len(f) - 2 for f in self.faces)
        bpy.data.objects.remove(thing)
        bpy.data.meshes.remove(mesh)
        print("MODELO %s %d triangulos" % (self.name, triangles))
