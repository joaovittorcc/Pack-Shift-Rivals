"""Refine and rig the supplied Treinador_Rivals_V2.glb in Blender.

Run Blender with --background --python this_file -- source.glb output.glb.
Use the original ZIP layout with referencia.png next to source.glb.
"""

import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree


def smooth_surface(mesh):
    """Remove the voxel stair steps and subtly pinch waist/armpit silhouette."""
    count = len(mesh.vertices)
    positions = np.empty(count * 3, dtype=np.float32)
    mesh.vertices.foreach_get("co", positions)
    positions = positions.reshape((-1, 3))

    edges = np.empty(len(mesh.edges) * 2, dtype=np.int32)
    mesh.edges.foreach_get("vertices", edges)
    first, second = edges.reshape((-1, 2)).T
    source = np.concatenate((first, second))
    target = np.concatenate((second, first))
    degree = np.maximum(1, np.bincount(target, minlength=count))

    for step in (0.50, -0.52) * 6:
        averages = np.column_stack([
            np.bincount(target, weights=channel[source], minlength=count) / degree
            for channel in positions.T
        ])
        positions += step * (averages - positions)

    positions[:, 2] -= positions[:, 2].min()
    positions *= 1.80 / positions[:, 2].max()

    # Give the cheeks and cap more of the rounded profile seen in the concept,
    # and gently taper the diagonal SDF webbing between torso/hips and arms.
    x, y, z = positions[:, 0], positions[:, 1], positions[:, 2]
    head = np.clip((z - 1.41) / 0.12, 0, 1)
    x *= 1 + 0.055 * head
    y *= 1 + 0.035 * head

    corner = np.exp(-((np.abs(x) - 0.20) / 0.045) ** 2) * np.clip((z - 0.68) / 0.10, 0, 1) * np.clip((1.12 - z) / 0.10, 0, 1)
    y *= 1 - 0.28 * corner

    mesh.vertices.foreach_set("co", positions.ravel())
    mesh.update()


def _estimate_foreground_mask(crop_rgb, view_idx):
    """Separa o personagem do fundo cinza-escuro e da base do palco em referencia.png."""
    h, w, _ = crop_rgb.shape
    edges = np.concatenate([crop_rgb[:, :4], crop_rgb[:, -4:]], axis=1)
    bg = np.median(edges, axis=1)
    diff = np.linalg.norm(crop_rgb - bg[:, None, :], axis=2)
    fg = diff > 0.085
    yy, xx = np.indices((h, w))
    # Excluir plataforma escura do chão abaixo dos tênis
    floor = (yy > int(h * 0.965)) & (crop_rgb[:, :, 0] < 0.45) & (crop_rgb[:, :, 1] < 0.42)
    fg &= ~floor
    if view_idx in (0, 3):
        # Vão entre os dois tênis na frente e costas
        fg[(yy > int(h * 0.96)) & (np.abs(xx - w * 0.5) < w * 0.08)] = False
    return fg


def _nearest_fg_rgb(crop_rgb, fg, u, v):
    """Amostragem bilinear restrita a pixels de foreground (evita halo cinza de borda)."""
    h, w, _ = crop_rgb.shape
    ui = np.clip(np.rint(u).astype(np.int32), 0, w - 1)
    vi = np.clip(np.rint(v).astype(np.int32), 0, h - 1)

    # Preenche pixels de borda fora da máscara usando busca radial curta no crop
    padded = crop_rgb.copy()
    bg_mask = ~fg
    if bg_mask.any():
        filled = padded.copy()
        valid = fg.copy()
        for _ in range(10):
            if not (~valid).any():
                break
            acc = np.zeros_like(filled)
            cnt = np.zeros((h, w), dtype=np.float32)
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                sv = np.roll(valid, (dy, dx), axis=(0, 1))
                sc = np.roll(filled, (dy, dx), axis=(0, 1))
                acc += sc * sv[:, :, None]
                cnt += sv.astype(np.float32)
            upd = (~valid) & (cnt > 0)
            filled[upd] = acc[upd] / cnt[upd, None]
            valid |= upd
        padded = filled

    u_c = np.clip(u, 0.0, w - 1.001)
    v_c = np.clip(v, 0.0, h - 1.001)
    left = u_c.astype(np.int32)
    top = v_c.astype(np.int32)
    dx = (u_c - left)[:, None]
    dy = (v_c - top)[:, None]
    upper = padded[top, left] * (1 - dx) + padded[top, left + 1] * dx
    lower = padded[top + 1, left] * (1 - dx) + padded[top + 1, left + 1] * dx
    rgb = upper * (1 - dy) + lower * dy
    in_fg = fg[vi, ui]
    return rgb, ui, vi, in_fg


def reproject_orthographic_colors(mesh, rgba, domain, reference):
    """Reprojeta apenas as 4 vistas ortográficas reais (0°, 90°, 180°, 270°).

    Elimina o efeito fantasma de duas caras/braços causado pelas vistas 3/4 inclinadas.
    """
    image = bpy.data.images.load(str(reference))
    width, height = image.size
    if (width, height) != (1536, 1024):
        raise ValueError("Use a prancha original referencia.png do Treinador_Rivals_V2.")
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape((height, width, 4))[::-1, :, :3]

    v_count = len(mesh.vertices)
    positions = np.empty(v_count * 3, dtype=np.float32)
    normals = np.empty_like(positions)
    mesh.vertices.foreach_get("co", positions)
    mesh.vertices.foreach_get("normal", normals)
    pos = positions.reshape((-1, 3))
    nrm = normals.reshape((-1, 3))
    x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]

    # Compensa o leve ajuste de largura da cabeça antes da projeção
    head = np.clip((z - 1.41) / 0.12, 0, 1)
    px = x / (1 + 0.055 * head)
    py = y / (1 + 0.035 * head)

    # Cortes originais da prancha: (l, r, c, t, b, angle_deg, view_idx, flip)
    ortho_specs = [
        (503, 711, 606, 23, 475, 0.0, 0, False),     # Frente (-Y)
        (953, 1081, 1023, 28, 475, 90.0, 2, False),  # Perfil esquerdo (+X)
        (1101, 1309, 1207, 24, 475, 180.0, 3, False),# Costas (+Y)
        (953, 1081, 1023, 28, 475, 270.0, 2, True),  # Perfil direito espelhado (-X)
    ]

    accum_rgb = np.zeros((v_count, 3), dtype=np.float32)
    accum_w = np.zeros(v_count, dtype=np.float32)

    for l, r, c, t, b, angle_deg, view_idx, flip in ortho_specs:
        crop = pixels[0:477, l:r].copy()
        fg = _estimate_foreground_mask(crop, view_idx)
        cx_local = c - l
        if flip:
            crop = crop[:, ::-1, :].copy()
            fg = fg[:, ::-1].copy()
            cx_local = crop.shape[1] - 1 - cx_local

        scale = (b - t) / 1.80
        rad = math.radians(angle_deg)
        right_vec = np.array([math.cos(rad), math.sin(rad), 0.0], dtype=np.float32)
        cam_vec = np.array([math.sin(rad), -math.cos(rad), 0.0], dtype=np.float32)

        u = (px * right_vec[0] + py * right_vec[1]) * scale + cx_local
        v = b - z * scale
        depth = pos @ cam_vec

        rgb, ui, vi, in_fg = _nearest_fg_rgb(crop, fg, u, v)

        # Depth buffer com dilatação 3x3 para rejeitar oclusão (ex.: orelhas atrás do rosto)
        ch, cw = crop.shape[:2]
        db = np.full((ch, cw), -10.0, dtype=np.float32)
        np.maximum.at(db, (vi, ui), depth)
        max_d = db.copy()
        for dv in (-1, 0, 1):
            for du in (-1, 0, 1):
                if dv != 0 or du != 0:
                    max_d = np.maximum(max_d, np.roll(db, (dv, du), axis=(0, 1)))
        vis = np.clip((0.022 - np.maximum(0.0, max_d[vi, ui] - depth)) / 0.018, 0.0, 1.0)

        facing = np.clip(nrm @ cam_vec, 0.0, 1.0)
        wt = (facing ** 3.5) * (0.30 + 0.70 * vis) * np.where(in_fg, 1.0, 0.08)

        if view_idx == 0:
            face_front = np.clip((0.145 - np.abs(x)) / 0.045, 0.0, 1.0) * np.clip((-nrm[:, 1] - 0.10) / 0.35, 0.0, 1.0)
            wt = np.maximum(wt * 1.45, face_front * vis * 2.6)
        elif view_idx == 2:
            # Reduz suavemente a contribuição lateral sobre olhos/boca frontais sem zerar (evita cinza)
            front_face_zone = (z > 1.46) & (y < -0.05) & (np.abs(x) < 0.105)
            wt = np.where(front_face_zone, wt * 0.15, wt)
        elif view_idx == 3:
            wt *= 1.40

        accum_rgb += rgb * wt[:, None]
        accum_w += wt

    valid_w = accum_w > 1e-6
    vertex_rgb = np.full((v_count, 3), 0.25, dtype=np.float32)
    vertex_rgb[valid_w] = accum_rgb[valid_w] / accum_w[valid_w, None]

    # Converte espaço sRGB da imagem para linear antes de gravar no canal de vértices glTF
    vertex_rgb = np.where(
        vertex_rgb <= 0.04045,
        vertex_rgb / 12.92,
        ((vertex_rgb + 0.055) / 1.055) ** 2.4,
    )

    out_rgb = rgba.reshape((-1, 4))[:, :3]
    if domain == "CORNER":
        indices = np.empty(len(mesh.loops), dtype=np.int32)
        mesh.loops.foreach_get("vertex_index", indices)
        out_rgb[:] = vertex_rgb[indices]
    else:
        out_rgb[:] = vertex_rgb
    bpy.data.images.remove(image)


def prepare_model(source):
    bpy.ops.import_scene.gltf(filepath=str(source))
    body, = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    body.name = "Treinador_Malha"
    body.data.name = "Treinador_Corpo"
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    smooth_surface(body.data)

    for polygon in body.data.polygons:
        polygon.use_smooth = True

    colors = body.data.color_attributes.active_color
    rgba = np.empty(len(colors.data) * 4, dtype=np.float32)
    colors.data.foreach_get("color", rgba)
    reproject_orthographic_colors(body.data, rgba, colors.domain, source.with_name("referencia.png"))
    colors.data.foreach_set("color", rgba)

    material = bpy.data.materials.new("Treinador_Cores")
    material.use_nodes = True
    shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Roughness"].default_value = 0.82
    shader.inputs["Specular IOR Level"].default_value = 0.24
    vertex_color = material.node_tree.nodes.new("ShaderNodeVertexColor")
    vertex_color.layer_name = colors.name
    material.node_tree.links.new(vertex_color.outputs["Color"], shader.inputs["Base Color"])
    body.data.materials.clear()
    body.data.materials.append(material)
    return body


def accessory_mesh(name, points, faces, color, roughness, rig, bone):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.update()
    part = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(part)
    part.parent = rig
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    mesh.materials.append(material)
    part.vertex_groups.new(name=bone).add(list(range(len(points))), 1.0, "REPLACE")
    part.modifiers.new("Esqueleto do treinador", "ARMATURE").object = rig
    return part


def rounded_outline(width, height, radius):
    points = []
    for corner in range(4):
        x = (width / 2 - radius) * (1 if corner in (0, 3) else -1)
        z = (height / 2 - radius) * (1 if corner < 2 else -1)
        for step in range(5):
            angle = (corner + step / 4) * math.pi / 2
            points.append((x + radius * math.cos(angle), z + radius * math.sin(angle)))
    return points


def build_accessories(body, rig):
    """Model the cheek bandage and the credential as separate visible parts."""
    surface = BVHTree.FromPolygons(
        [vertex.co for vertex in body.data.vertices],
        [polygon.vertices[:] for polygon in body.data.polygons],
        all_triangles=True,
    )

    def front(x, z):
        hit, _, _, _ = surface.ray_cast((x, -1.0, z), (0.0, 1.0, 0.0), 2.0)
        if hit is None:
            raise ValueError(f"Detalhe fora da superfície: {x:.4f}, {z:.4f}")
        return hit.y

    accessories = []

    # Curativo na bochecha direita (-X) seguindo a curvatura do rosto
    x, z = -0.078, 1.573
    rotation = math.radians(43)
    for name, width, height, radius, depth, color in (
        ("Curativo", 0.044, 0.022, 0.005, 0.0017, (0.73, 0.42, 0.28)),
        ("Curativo_Almofada", 0.016, 0.019, 0.003, 0.0024, (0.83, 0.53, 0.38)),
    ):
        outline = rounded_outline(width, height, radius)
        points = [(x, front(x, z) - depth, z)]
        for fraction in (0.5, 1.0):
            for u, v in outline:
                px = x + fraction * (u * math.cos(rotation) - v * math.sin(rotation))
                pz = z + fraction * (u * math.sin(rotation) + v * math.cos(rotation))
                points.append((px, front(px, pz) - depth, pz))
        count = len(outline)
        faces = [(0, 1 + i, 1 + (i + 1) % count) for i in range(count)]
        for i in range(count):
            following = (i + 1) % count
            faces.append((1 + i, 1 + count + i, 1 + count + following, 1 + following))
        accessories.append(accessory_mesh(name, points, faces, color, 0.94, rig, "head"))

    # Crachá encostado rente ao centro do peito (evita flutuar de lado)
    x, z = 0.024, 1.097
    width, height = 0.105, 0.124
    y = front(x, z) - 0.0055

    def badge_face(name, outline, color, depth, thickness=0.0):
        points = [(x + u, y - depth, z + v) for u, v in outline]
        count = len(points)
        faces = [tuple(range(count))]
        if thickness:
            points.extend((px, py + thickness, pz) for px, py, pz in points[:])
            faces.append(tuple(reversed(range(count, count * 2))))
            for i in range(count):
                following = (i + 1) % count
                faces.append((i, count + i, count + following, following))
        return accessory_mesh(name, points, faces, color, 0.55, rig, "spine")

    accessories.append(badge_face("Cracha_Moldura", rounded_outline(width, height, 0.010), (0.61, 0.075, 0.028), 0, 0.006))
    card = [(u, v - 0.008) for u, v in rounded_outline(0.088, 0.090, 0.005)]
    accessories.append(badge_face("Cracha_Cartao", card, (0.70, 0.63, 0.54), 0.0016))
    clip = [(u, v + 0.055) for u, v in rounded_outline(0.022, 0.021, 0.004)]
    accessories.append(badge_face("Cracha_Presilha", clip, (0.17, 0.13, 0.12), 0.002))
    car = [
        (-0.031, -0.026), (0.031, -0.026), (0.031, -0.009), (0.023, -0.005),
        (0.013, 0.010), (-0.012, 0.010), (-0.024, -0.006), (-0.031, -0.010),
    ]
    charcoal = (0.15, 0.107, 0.104)
    accessories.append(badge_face("Cracha_Silhueta", car, charcoal, 0.0027))
    accessories.append(badge_face("Cracha_Vidro", [(-0.017, -0.006), (0.016, -0.006), (0.010, 0.004), (-0.010, 0.004)],
                                  (0.76, 0.66, 0.54), 0.0033))
    for side, offset in (("L", 0.019), ("R", -0.019)):
        tire = [(offset + u, v - 0.026) for u, v in rounded_outline(0.014, 0.014, 0.006)]
        accessories.append(badge_face(f"Cracha_Roda_{side}", tire, charcoal, 0.0034))

    for side, x in (("L", 0.133), ("R", -0.108)):
        z = 1.267
        outline = rounded_outline(0.039, 0.013, 0.003)
        points = [(x + u, front(x + u, z + v) - 0.0045, z + v) for u, v in outline]
        accessories.append(accessory_mesh(f"Colete_Trava_{side}", points, [tuple(range(len(points)))],
                                          (0.69, 0.36, 0.037), 0.48, rig, "chest"))
    return accessories


def create_rig(body):
    skeleton = bpy.data.armatures.new("Treinador_Esqueleto")
    rig = bpy.data.objects.new("Treinador_Rig", skeleton)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent=None):
        joint = skeleton.edit_bones.new(name)
        joint.head = head
        joint.tail = tail
        if parent is not None:
            joint.parent = skeleton.edit_bones[parent]

    bone("root", (0, 0, 0), (0, 0, 0.20))
    bone("pelvis", (0, 0.02, 0.80), (0, 0.02, 0.97), "root")
    bone("spine", (0, 0.02, 0.97), (0, 0.01, 1.18), "pelvis")
    bone("chest", (0, 0.01, 1.18), (0, 0.02, 1.39), "spine")
    bone("neck", (0, 0.02, 1.39), (0, 0.01, 1.47), "chest")
    bone("head", (0, 0.01, 1.47), (0, 0.01, 1.73), "neck")
    for side, sign in (("L", 1), ("R", -1)):
        shoulder = (sign * 0.186, 0.010, 1.345)
        elbow = (sign * 0.287, 0.015, 1.101)
        wrist = (sign * 0.310, -0.018, 0.899)
        hip = (sign * 0.113, 0.040, 0.839)
        knee = (sign * 0.145, -0.031, 0.496)
        ankle = (sign * 0.173, 0.018, 0.166)
        bone(f"upper_arm.{side}", shoulder, elbow, "chest")
        bone(f"forearm.{side}", elbow, wrist, f"upper_arm.{side}")
        bone(f"hand.{side}", wrist, (sign * 0.312, -0.036, 0.756), f"forearm.{side}")
        bone(f"thigh.{side}", hip, knee, "pelvis")
        bone(f"shin.{side}", knee, ankle, f"thigh.{side}")
        bone(f"foot.{side}", ankle, (sign * 0.175, -0.15, 0.065), f"shin.{side}")

    bpy.ops.object.mode_set(mode="OBJECT")
    body.parent = rig
    deform = body.modifiers.new("Deformação pelo rig", "ARMATURE")
    deform.object = rig
    deform.use_deform_preserve_volume = True
    return rig


def smoothstep(start, end, value):
    t = min(1.0, max(0.0, (value - start) / (end - start)))
    return t * t * (3 - 2 * t)


def bind_model(body, rig):
    groups = {joint.name: body.vertex_groups.new(name=joint.name) for joint in rig.data.bones}

    for vertex in body.data.vertices:
        x, _, z = vertex.co
        side = "L" if x >= 0 else "R"
        # Limita o peso dos braços estritamente aos ombros/braços externos (nunca puxa quadril/bolsos)
        arm = smoothstep(0.245, 0.295, abs(x)) * smoothstep(0.79, 0.90, z)
        arm *= 1 - smoothstep(1.30, 1.42, z)
        hand = 1 - smoothstep(0.85, 0.96, z)
        forearm = 1 - smoothstep(1.04, 1.17, z)
        head = smoothstep(1.405, 1.505, z)
        neck = smoothstep(1.33, 1.42, z)
        chest = smoothstep(1.07, 1.30, z)
        spine = smoothstep(0.88, 1.065, z)
        leg = 1 - smoothstep(0.72, 0.875, z)
        shin = 1 - smoothstep(0.42, 0.56, z)
        foot = 1 - smoothstep(0.12, 0.22, z)
        body_weight = 1 - arm

        weights = {
            "head": body_weight * head,
            "neck": body_weight * (1 - head) * neck,
            "chest": body_weight * (1 - head) * (1 - neck) * chest,
            "spine": body_weight * (1 - chest) * spine,
            "pelvis": body_weight * (1 - spine) * (1 - leg),
            f"upper_arm.{side}": arm * (1 - forearm),
            f"forearm.{side}": arm * forearm * (1 - hand),
            f"hand.{side}": arm * forearm * hand,
            f"thigh.{side}": body_weight * leg * (1 - shin),
            f"shin.{side}": body_weight * leg * shin * (1 - foot),
            f"foot.{side}": body_weight * leg * shin * foot,
        }
        strongest = sorted(weights.items(), key=lambda item: item[1], reverse=True)[:4]
        total = sum(weight for _, weight in strongest)
        for name, weight in strongest:
            if weight > 0:
                groups[name].add([vertex.index], weight / total, "REPLACE")


def _push_nla_action(rig, track_name, action_name):
    slot = rig.animation_data.action_slot
    action = rig.animation_data.action
    action.name = action_name
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = track_name
    strip = track.strips.new(track_name, 0, action)
    strip.action_slot = slot
    track.mute = True


def animate_counter_idle(rig):
    """Build Idle_A (looping breathing/glance) and Interact (welcoming wave/nod) NLA tracks."""
    bpy.context.scene.render.fps = 30
    rig.animation_data_create()
    poses = rig.pose.bones

    idle_action = bpy.data.actions.new("Idle_A")
    rig.animation_data.action = idle_action
    for frame in range(0, 241, 6):
        seconds = frame / 30
        phase = math.tau * seconds / 8
        breath = (1 - math.cos(3 * phase)) / 2
        glance = max(0, math.sin(phase)) ** 5 - 0.65 * max(0, -math.sin(phase)) ** 5
        nod = max(0, math.cos(phase - 4.1)) ** 16
        angles = {
            "spine": (0.65 * breath, 0, 0.65 * math.sin(phase)),
            "chest": (-1.5 * breath, 1.5 * glance, -0.25 * math.sin(phase)),
            "neck": (0, 2.0 * glance, 0),
            "head": (4.2 * nod + 0.45 * breath, 11.0 * glance, -2.3 * glance),
            "upper_arm.L": (-2.2 * breath, 0, -1.35 + 0.35 * math.sin(phase)),
            "upper_arm.R": (-1.8 * breath, 0, 1.35 + 0.35 * math.sin(phase)),
            "forearm.L": (-2.0 - breath, 0, 0),
            "forearm.R": (-2.0 - 0.6 * breath, 0, 0),
            "hand.L": (0.5 * breath, 0, 0),
            "hand.R": (0.5 * breath, 0, 0),
        }
        for name, rotation in angles.items():
            joint = poses[name]
            joint.rotation_mode = "XYZ"
            joint.rotation_euler = tuple(math.radians(angle) for angle in rotation)
            joint.keyframe_insert(data_path="rotation_euler", frame=frame)
    _push_nla_action(rig, "Idle_A", "Treinador_Idle_A")

    # Interact: cumprimento caloroso com inclinação amigável e aceno suave voltando à pose inicial
    interact_action = bpy.data.actions.new("Interact")
    rig.animation_data.action = interact_action
    end_frame = 33
    for frame in range(0, end_frame + 1, 3):
        t = frame / end_frame
        bell = math.sin(math.pi * t) ** 1.35
        wave = math.sin(2.5 * math.pi * t) * bell
        angles = {
            "spine": (3.8 * bell, -2.0 * bell, 0),
            "chest": (5.5 * bell, -5.0 * bell, 0),
            "neck": (3.0 * bell, -3.0 * bell, 0),
            "head": (10.5 * bell, -6.0 * bell, 3.5 * wave),
            "upper_arm.L": (-2.5 * bell, 0, -1.5 * bell),
            "upper_arm.R": (-3.5 * bell, 0, 2.0 * bell),
            "forearm.L": (-2.5 * bell, 0, 0),
            "forearm.R": (-5.0 * bell, 0, -2.0 * wave),
            "hand.L": (0, 0, 0),
            "hand.R": (2.0 * bell, 0, 0),
        }
        for name, rotation in angles.items():
            joint = poses[name]
            joint.rotation_mode = "XYZ"
            joint.rotation_euler = tuple(math.radians(angle) for angle in rotation)
            joint.keyframe_insert(data_path="rotation_euler", frame=frame)
    _push_nla_action(rig, "Interact", "Treinador_Interact")

    for track in rig.animation_data.nla_tracks:
        track.mute = False
    bpy.context.scene.frame_set(0)


def main():
    source, output = (Path(arg).resolve() for arg in sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body = prepare_model(source)
    rig = create_rig(body)
    bind_model(body, rig)
    accessories = build_accessories(body, rig)
    animate_counter_idle(rig)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in [rig, body] + accessories:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig

    # Blender -Y exports to Godot +Z, the city NPC factory's forward axis.
    bpy.ops.export_scene.gltf(
        filepath=str(output),
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_frame_range=False,
        export_optimize_animation_size=True,
    )
    print(f"Treinador exportado: {len(body.data.polygons)} triângulos, {len(rig.data.bones)} ossos.")


if __name__ == "__main__":
    main()
