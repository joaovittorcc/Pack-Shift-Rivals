"""Paleta PBR e imagens procedurais próprias da casa."""
import math
import numpy as np


def configure(palette, folder, material, texture_material, write_texture):
    size = 256
    iy, ix = np.mgrid[:size, :size]
    u, v = ix / size, iy / size
    rng = np.random.default_rng(2042)
    grain = rng.normal(0.0, 0.008, (size,size))
    weave = .020*(np.cos(93*u*math.tau) * np.cos(82*v*math.tau)) + grain
    for name, color, roughness, metallic in (
        ("Aco","AAB2BB",.32,.62), ("Teclas","465060",.72,0), ("Couro","2E3743",.66,0),
        ("Vermelho","C8423A",.58,0), ("Caixa_amarela","C98D46",.84,0),
        ("Laranja_fruta","E87C2B",.42,0), ("Verde_menta","5BA38B",.48,0),
        ("Tecido_ocre","E6A43E",.84,0), ("Ceramica","F2EAE0",.26,0),
        ("Cuba","B0B4BA",.34,.25), ("Tela_TV","1E2736",.18,.28),
        ("Vidro","B8DDF2",.12,.05), ("LED_ciano","4BBEDF",.36,0), ("LED_ambar","F2C288",.46,0),
        ("Forro_claro","EFE4D6",.86,0), ("Capacho","A6784B",.94,0),
    ):
        palette[name] = material(name, color, roughness, metallic)
    for name,color in (("LED_ciano",(.16,.73,1.0)),("LED_ambar",(1.0,.72,.39))):
        shader = next(n for n in palette[name].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Emission Color"].default_value = (*color,1.0)
        shader.inputs["Emission Strength"].default_value = 1.75 if name=="LED_ciano" else 1.45
    glass = palette["Vidro"]
    shader = next(n for n in glass.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Alpha"].default_value = .22
    glass.diffuse_color = (*glass.diffuse_color[:3], .22)
    glass.surface_render_method = "DITHERED"
    glass.use_backface_culling = False

    grout = ((ix%64 < 2) | (iy%64 < 2))
    tiles = grain-.27*grout+.021*np.cos(math.tau*(np.floor(ix/64)+np.floor(iy/64))/5)
    stripes = (.30*(np.abs(u-.5) < .10) + .14*(np.abs(v-.5) < .16))
    checker_border = (np.abs(u-.5)>.40) | (np.abs(v-.5)>.40)
    pegboard = ((ix%32-16)**2 + (iy%32-16)**2) < 10
    cutting_mat = ((ix%16==0) | (iy%16==0))
    plank_row = iy//40
    wood_seams = (iy%40<2) | ((ix+plank_row*67)%256<2)
    floor_wood = grain - .18*wood_seams + .032*np.sin(5*plank_row)
    floor_wood += .022*np.sin(v*257+np.sin(u*13)) + .018*np.cos(v*109+u*5)
    for name,color,variation,roughness in (
        ("Tecido_azul","455C80",weave,.88),("Linho","DDD5C4",weave,.90),
        ("Colcha_azul","3F5680",weave+.15*(np.cos(5*u*math.tau)>0.38),.86),
        ("Tapete_listrado","626F83",weave+stripes-.21*checker_border,.94),
        ("Ladrilho_claro","D6CAB9",tiles,.47),("Ladrilho_azul","55769C",tiles+.20*grout,.37),
        ("Painel_ferramenta","A07451",grain-.38*pegboard,.86),
        ("Tapete_corte","2F6871",grain+.13*cutting_mat,.83),
        ("Piso_madeira","AD7F57",floor_wood,.65),
    ):
        mat=material(name,color,roughness)
        texture_material(mat,color,variation,folder,4.0)
        palette[name]=mat

    def image_material(name, image, emission=0.0):
        mat=material(name,"FFFFFF",.61)
        nodes=mat.node_tree.nodes
        texture=nodes.new("ShaderNodeTexImage")
        texture.image=write_texture(name,image,folder)
        shader=next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
        mat.node_tree.links.new(texture.outputs["Color"],shader.inputs["Base Color"])
        if emission:
            mat.node_tree.links.new(texture.outputs["Color"],shader.inputs["Emission Color"])
            shader.inputs["Emission Strength"].default_value=emission
        palette[name]=mat

    screen=np.stack((.06+.14*v, .19+.35*v, .38+.46*v),axis=2)
    check = ((ix//21+iy//21)%2==0)&(u>.36)&(u<.74)&(v>.38)&(v<.79)
    screen[check]=(.32,.70,.96)
    for row in range(3):
        bar = (v>.17+.040*row)&(v<.18+.040*row)&(u>.14)&(u<.42+.13*row)
        screen[bar]=(.50,.82,.97)
    screen[(u>.13)&(u<.30)&(v>.80)&(v<.83)]=(.58,.90,.98)
    image_material("Tela_PC",screen,.80)

    # Cartaz com ilustração original de uma miniatura fictícia em perfil.
    poster=np.stack((.13+.21*v,.18+.25*v,.29+.31*v),axis=2)
    poster[(v<.47+.07*np.sin(9*u))& (v>.22)]=(.23,.30,.40)
    poster[v<.30]=(.29,.31,.36)
    poster[(v>.17)&(v<.19)]=(.79,.71,.54)
    for row in range(3):
        line=(v>.79+row*.031)&(v<.806+row*.031)&(u>.09)&(u<.38+row*.08)
        poster[line]=(.78,.84,.87)

    def polygon(points,color):
        inside=np.zeros_like(u,dtype=bool)
        for a,b in zip(points,points[1:]+points[:1]):
            ax,ay=a
            bx,by=b
            if ay==by:
                continue
            inside^=((v>ay)!=(v>by)) & (u<(bx-ax)*(v-ay)/(by-ay)+ax)
        poster[inside]=color

    polygon([(.12,.36),(.16,.46),(.36,.51),(.47,.64),(.64,.64),(.74,.50),(.91,.43),(.90,.32),(.17,.31)],(.84,.24,.15))
    polygon([(.415,.51),(.48,.613),(.63,.612),(.701,.503)],(.16,.28,.41))
    polygon([(.16,.47),(.36,.51),(.76,.49),(.91,.43),(.87,.41),(.19,.42)],(.97,.45,.24))
    for cx in (.29,.76):
        wheel=(u-cx)**2+(v-.328)**2
        poster[wheel<.066**2]=(.09,.11,.15)
        poster[wheel<.039**2]=(.62,.66,.68)
        poster[wheel<.017**2]=(.22,.26,.30)
    image_material("Poster_corrida",poster)

    # Espelho estilizado com brilho suave para nunca ficar preto em ambiente interno.
    mirror = np.stack((.70 + .16 * v, .78 + .15 * v, .86 + .11 * v), axis=2)
    sheen1 = np.exp(-((u + v * 0.55 - 0.68) ** 2) / 0.008) * 0.16
    sheen2 = np.exp(-((u + v * 0.55 - 0.86) ** 2) / 0.003) * 0.11
    tile_band = (v < 0.34)
    mirror[tile_band] = np.clip(mirror[tile_band] * np.array([0.78, 0.86, 0.96]), 0.0, 1.0)
    mirror = np.clip(mirror + (sheen1 + sheen2)[:, :, None], 0.0, 1.0)
    image_material("Espelho", mirror, emission=0.28)
    espelho_shader = next(n for n in palette["Espelho"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    espelho_shader.inputs["Roughness"].default_value = 0.10
    espelho_shader.inputs["Metallic"].default_value = 0.32

    # Segundo cartaz automotivo (azul esportivo + listra dourada) para variedade nas paredes.
    poster2 = np.stack((.10 + .16 * v, .20 + .24 * v, .34 + .32 * v), axis=2)
    poster2[v < .30] = (.24, .27, .33)
    poster2[(v > .17) & (v < .195)] = (.96, .76, .28)
    for row in range(4):
        for col in range(4):
            if (row + col) % 2 == 0:
                sq = (u > .06 + col * .045) & (u < .105 + col * .045) & (v > .68 + row * .065) & (v < .745 + row * .065)
                poster2[sq] = (.92, .94, .97)
    inside2 = np.zeros_like(u, dtype=bool)
    car2 = [(.14,.35),(.19,.45),(.38,.50),(.49,.63),(.67,.63),(.78,.49),(.90,.42),(.89,.32),(.17,.31)]
    for a, b in zip(car2, car2[1:] + car2[:1]):
        ax, ay = a
        bx, by = b
        if ay == by:
            continue
        inside2 ^= ((v > ay) != (v > by)) & (u < (bx - ax) * (v - ay) / (by - ay) + ax)
    poster2[inside2] = (.96, .66, .16)
    win2 = np.zeros_like(u, dtype=bool)
    glass2 = [(.42,.50),(.49,.60),(.65,.60),(.72,.50)]
    for a, b in zip(glass2, glass2[1:] + glass2[:1]):
        ax, ay = a
        bx, by = b
        if ay == by:
            continue
        win2 ^= ((v > ay) != (v > by)) & (u < (bx - ax) * (v - ay) / (by - ay) + ax)
    poster2[win2] = (.14, .26, .42)
    for cx in (.30, .75):
        wheel = (u - cx) ** 2 + (v - .325) ** 2
        poster2[wheel < .065 ** 2] = (.08, .10, .14)
        poster2[wheel < .038 ** 2] = (.70, .74, .78)
    image_material("Poster_corrida_amarelo", poster2)
