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
        ("Aco","AAB2BB",.34,.57), ("Teclas","465060",.72,0), ("Couro","2E3743",.66,0),
        ("Vermelho","AA4740",.65,0), ("Caixa_amarela","B78049",.88,0),
        ("Tecido_ocre","DC9C3F",.85,0), ("Ceramica","EBE1CF",.31,0),
        ("Cuba","A7A69F",.38,0), ("Tela_TV","232B38",.26,.21), ("Espelho","9DADC0",.18,.84),
        ("Vidro","B3D8EF",.14,.05), ("LED_ciano","4BBEDF",.39,0), ("LED_ambar","EAB982",.49,0),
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
