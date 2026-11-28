"""Mobiliário da casa principal, em coordenadas locais da casa da Cidade V3."""
import math


def office(box, beam, tube, panel, place_plant):
    # Bancada contínua e os dois núcleos de trabalho. A área de expansão fica livre.
    box("Bancada contínua de carvalho", (-4.2, 5.65, .925), (4.75, 1.03, .17), "Carvalho", .037)
    for x in (-6.04, -2.37):
        box("Gaveteiro da oficina", (x, 5.65, .48), (.87, .86, .76), "Tinta_marinho", .035)
        box("Sóculo gaveteiro", (x, 5.61, .145), (.78, .78, .10), "Metal_grafite")
        for z in (.29, .51, .73):
            box("Frente de gaveta", (x, 5.186, z), (.76, .071, .186), "Tinta_marinho", .014)
            box("Puxador de aço escovado", (x, 5.13, z + .025), (.34, .061, .038), "Aco", .011)
    box("Avental baixo da mesa", (-4.2, 6.02, .72), (2.3, .15, .22), "Metal_grafite")

    # Monitor widescreen, gabinete PC, mousepad, teclado com teclas, mouse e caixas de som.
    box("Mousepad largo", (-4.82, 5.32, 1.014), (1.26, .38, .009), "Couro", .003)
    box("Gabinete PC", (-6.12, 5.74, 1.24), (.25, .48, .48), "Metal_grafite", .024)
    box("Grade frontal gabinete", (-6.12, 5.494, 1.24), (.19, .016, .36), "Couro", .005)
    box("LED gabinete PC", (-6.12, 5.486, 1.43), (.14, .012, .014), "LED_ciano", .004)
    box("Base do computador", (-4.9, 5.83, 1.04), (.54, .33, .065), "Metal_grafite", .021)
    box("Haste do computador", (-4.9, 5.90, 1.20), (.105, .135, .29), "Metal_grafite", .019)
    box("Monitor do computador", (-4.9, 5.85, 1.52), (1.24, .122, .75), "Metal_grafite", .035)
    panel("Tela do computador", (-4.9, 5.784, 1.535), (1.15, .654), "Tela_PC")
    box("Controle e luz de presença", (-4.45, 5.779, 1.184), (.034, .011, .011), "LED_ciano", .004)
    box("Corpo do teclado", (-4.93, 5.32, 1.048), (.73, .29, .054), "Metal_grafite", .014)
    for row in range(4):
        for column in range(14):
            if row == 3 and 4 <= column < 9:
                continue
            x = -5.23 + column * .046
            y = 5.23 + row * .050
            box("Tecla", (x, y, 1.083), (.038, .036, .018), "Teclas", .004)
    box("Barra de espaço", (-4.954, 5.38, 1.083), (.222, .036, .018), "Teclas", .004)
    box("Mouse", (-4.38, 5.31, 1.075), (.125, .21, .081), "Metal_grafite", .037)
    box("Roda do mouse", (-4.38, 5.27, 1.114), (.026, .038, .015), "Aco", .006)
    for x in (-5.66, -4.14):
        box("Caixa de som", (x, 5.79, 1.19), (.18, .199, .34), "Metal_grafite", .024)
        tube("Alto-falante", (x, 5.683, 1.19), (x, 5.672, 1.19), .059, "Teclas", 16)
        tube("Tweeter", (x, 5.68, 1.299), (x, 5.67, 1.299), .030, "Teclas", 12)

    # Scanner de miniaturas com chassi, bandeja, anel de leitura, vidro e trilhos luminosos.
    x, y = -3.43, 5.67
    box("Chassi inferior do scanner", (x, y, 1.11), (1.29, .88, .216), "Metal_grafite", .044)
    box("Chassi superior do scanner", (x, y, 1.79), (1.29, .88, .133), "Metal_grafite", .043)
    box("Bandeja fosca do scanner", (x, y-.04, 1.23), (1.09, .72, .029), "Teclas", .014)
    box("Mesa rotativa", (x, y-.06, 1.251), (.77, .53, .030), "Aco", .014)
    tube("Anel luminoso do scanner", (x, y-.06, 1.266), (x, y-.06, 1.274), .24, "LED_ciano", 28)
    tube("Centro da plataforma do scanner", (x, y-.06, 1.268), (x, y-.06, 1.278), .205, "Teclas", 28)
    box("Painel frontal do scanner", (x, y-.447, 1.132), (1.14, .027, .086), "Tinta_marinho", .013)
    box("Barra de estado", (x+.30, y-.466, 1.137), (.31, .011, .024), "LED_ciano", .008)
    for b_i in range(3):
        box("Botão do scanner", (x-.42 + b_i*.07, y-.466, 1.137), (.038, .012, .028), ("LED_ciano" if b_i == 0 else "Aco"), .004)
    for side in (-1, 1):
        for depth in (-.366, .366):
            box("Montante arredondado do scanner", (x+side*.572, y+depth, 1.484),
                (.112, .109, .59), "Metal_grafite", .027)
        box("Vidro lateral do scanner", (x+side*.59, y, 1.49), (.024, .69, .49), "Vidro", .006)
        box("Guia azul do scanner", (x+side*.516, y-.394, 1.503), (.028, .018, .445), "LED_ciano", .011)
    box("Fundo translúcido do scanner", (x, y+.363, 1.49), (1.13, .034, .49), "Vidro", .008)
    box("Pórtico LED horizontal", (x, y-.385, 1.711), (1.07, .025, .027), "LED_ciano", .010)
    box("Barra superior interna do scanner", (x, y-.06, 1.716), (.84, .06, .016), "LED_ciano", .006)

    # Cadeira giratória com encosto estofado, rodízios e braços.
    box("Assento estofado", (-4.86, 4.43, .60), (.57, .58, .14), "Couro", .065)
    box("Encosto de cadeira", (-4.86, 4.135, 1.012), (.59, .16, .69), "Couro", .073)
    tube("Coluna da cadeira", (-4.86, 4.43, .16), (-4.86, 4.43, .54), .057, "Aco", 16)
    for i in range(5):
        theta = math.tau*i/5
        px, py = -4.86 + .32*math.cos(theta), 4.43 + .32*math.sin(theta)
        beam("Raio da cadeira", (-4.86, 4.43, .14), (px, py, .14), .063, .053, "Metal_grafite")
        tube("Rodízio", (px-.032, py, .104), (px+.032, py, .104), .045, "Couro", 12)
    for side in (-1, 1):
        box("Suporte do braço", (-4.86+side*.25, 4.37, .755), (.055, .085, .22), "Metal_grafite")
        box("Braço acolchoado", (-4.86+side*.27, 4.41, .865), (.079, .34, .051), "Couro", .022)

    # Estante de exposição central e duas torres para caixas e futuras miniaturas.
    def tower(cx):
        for x in (cx-.277, cx+.277):
            for y in (5.67, 6.23):
                box("Estrutura da estante vertical", (x, y, 1.57), (.045, .055, 2.81), "Metal_grafite")
        for i, z in enumerate((.28, .79, 1.31, 1.84, 2.31, 2.79)):
            box("Prateleira lateral de carvalho", (cx, 5.94, z), (.60, .63, .056), "Carvalho")
            box("Caixa com tampa", (cx+(.055 if i%2==0 else -.062), 6.034, z+.16),
                (.34, .38, .23), ("Caixa_amarela","Tinta_marinho","Vermelho")[i%3], .018)
            box("Pega das caixas", (cx+(.055 if i%2==0 else -.062), 5.834, z+.17),
                (.105, .016, .032), "Metal_grafite", .006)
    tower(-6.56)
    tower(-1.83)
    box("Estante alta de caixas", (-6.63, 3.10, 1.28), (.43, 1.14, 2.30), "Tinta_marinho", .025)
    for z in (.46, .98, 1.50, 2.02):
        box("Prateleira auxiliar", (-6.40, 3.10, z), (.36, 1.10, .066), "Carvalho")
        box("Caixa da estante auxiliar", (-6.34, 3.12, z+.21), (.32, .67, .34), "Caixa_amarela", .03)
    place_plant((-6.54, 5.95, 2.82), .57)

    # Mesa de abertura, base baixa e caixa de papelão aberta.
    box("Tampo da mesa de abertura", (-5.85, .10, .94), (1.74, 2.22, .129), "Carvalho", .037)
    for x1 in (-6.52, -5.18):
        for y1 in (-.80, .99):
            box("Pé da mesa de abertura", (x1, y1, .49), (.11, .11, .83), "Metal_grafite", .014)
    box("Prateleira baixa da mesa", (-5.85, .10, .24), (1.55, 1.96, .074), "Carvalho", .018)
    for y1, finish in ((-.55,"Tinta_marinho"),(.20,"Vermelho"),(.71,"Caixa_amarela")):
        box("Caixa sob a bancada", (-5.88, y1, .43), (.51, .43, .30), finish, .021)
        box("Tampa da caixa", (-5.88, y1, .59), (.53, .46, .063), finish, .014)
    box("Tapete de corte", (-5.86,.16,1.011), (1.22,1.45,.013), "Tapete_corte", .005, fitted=True)
    # Área distante do marcador de interação, alinhada com o tampo.
    box("Fundo de papelão", (-6.27,.68,1.028), (.52,.58,.035), "Caixa_amarela", .004)
    for x1 in (-6.52,-6.02):
        box("Lateral de papelão", (x1,.68,1.18), (.027,.58,.32), "Caixa_amarela", .007)
    for y1 in (.40,.96):
        box("Cabeceira de papelão", (-6.27,y1,1.18), (.50,.027,.32), "Caixa_amarela", .007)

    # Segunda estante ampla na parede direita da garagem (exposição extra + caixas + gaveteiro).
    rx = -1.78
    for y_post in (-2.06, -0.58, 0.90):
        for x_post in (rx - .22, rx + .22):
            box("Estrutura da estante direita", (x_post, y_post, 1.46), (.046, .048, 2.68), "Metal_grafite", .008)
    for i, z_s in enumerate((.26, .84, 1.42, 2.00, 2.58)):
        box("Prateleira direita da garagem", (rx, -.58, z_s), (.48, 3.04, .054), "Carvalho", .014)
        if i in (1, 2):
            box("Fita LED estante direita", (rx - .21, -.58, z_s - .032), (.018, 2.86, .016), "LED_ambar", .004)
    # Gaveteiros vermelhos/azuis na base da estante direita
    box("Gaveteiro vermelho da estante direita", (rx, -1.32, .54), (.44, 1.38, .50), "Vermelho", .020)
    for z_d in (.40, .64):
        box("Puxador gaveteiro direito", (rx - .235, -1.32, z_d), (.028, .86, .034), "Aco", .008)
    box("Caixa inferior estante direita", (rx, .20, .50), (.42, 1.24, .42), "Tinta_marinho", .020)
    # Caixas organizadoras e miniaturas decorativas nas prateleiras superiores da estante direita
    for y_b, z_b, col_b in (
        (-1.62, 1.06, "Caixa_amarela"), (-0.98, 1.06, "Tinta_marinho"), (0.38, 1.06, "Vermelho"),
        (-1.55, 2.22, "Tinta_marinho"), (-0.92, 2.22, "Caixa_amarela"), (0.35, 2.22, "Caixa_amarela"),
        (-1.35, 2.78, "Vermelho"), (0.15, 2.78, "Tinta_marinho"),
    ):
        box("Caixa estante direita", (rx, y_b, z_b), (.38, .46, .30), col_b, .018)
    # Quatro suportes de exposição extra na prateleira central direita
    for m_i, y_m in enumerate((-1.55, -0.92, -0.28, 0.36)):
        box("Base miniatura estante direita", (rx - .02, y_m, 1.465), (.20, .38, .026), "Metal_grafite", .006)
        box("Miniatura decorativa direita", (rx - .02, y_m, 1.525), (.14, .30, .085), ("Vermelho", "Laranja_fruta", "Tinta_marinho", "Verde_menta")[m_i], .024)
        box("Cabine miniatura direita", (rx - .02, y_m - .01, 1.585), (.11, .16, .055), "Vidro", .016)
    place_plant((rx, 0.72, 2.62), .55)

    # Banqueta redonda de oficina junto à mesa de pacotes (fora da área de interação).
    sx, sy = -4.78, -0.96
    tube("Assento da banqueta", (sx, sy, .56), (sx, sy, .63), .21, "Carvalho", 20)
    for k in range(4):
        ang = k * math.pi * .5 + .4
        beam("Pé da banqueta", (sx + .12 * math.cos(ang), sy + .12 * math.sin(ang), .56),
             (sx + .19 * math.cos(ang), sy + .19 * math.sin(ang), .09), .042, .042, "Metal_grafite", .007)
    tube("Aro da banqueta", (sx, sy, .24), (sx, sy, .27), .16, "Metal_grafite", 18)

    # Ferramentas reconhecíveis em cima do painel, sem ocupar o corredor.
    box("Painel perfurado de ferramentas", (-6.775,1.66,1.86), (.069,1.57,.91), "Painel_ferramenta", .02)
    for i in range(6):
        y1 = 1.10+i*.222
        top_z = 2.02 + (i % 2) * .11
        tube("Ferramenta pendurada", (-6.71,y1,1.61), (-6.71,y1,top_z), .022, "Aco", 10)
        if i < 3:
            # Chaves de boca com cabeça aberta
            box("Cabeça de chave", (-6.705, y1, top_z + .04), (.024, .095, .078), "Aco", .010)
            box("Boca da chave", (-6.705, y1, 1.58), (.024, .082, .062), "Aco", .008)
        else:
            # Chaves de fenda com cabo colorido
            tube("Cabo da ferramenta", (-6.69,y1,1.58), (-6.69,y1,1.80), .040, ("Vermelho" if i%2 else "Tecido_ocre"), 10)
    box("Carrinho de ferramentas", (-6.54,2.03,.55), (.58,1.05,.80), "Vermelho", .045)
    for z in (.37,.54,.71,.86):
        box("Frente gaveta carrinho", (-6.245,2.03,z), (.026,.90,.128), "Vermelho", .008)
        box("Puxador do carrinho", (-6.210,2.03,z+.01), (.048,.65,.034), "Aco", .010)
    for y1 in (1.68,2.38):
        tube("Roda do carrinho", (-6.51,y1,.14), (-6.39,y1,.14), .061, "Couro", 12)


def living(box, beam, panel, place_plant):
    # Sala azul e carvalho, com tecidos, almofadas e um rack utilizável como composição.
    box("Base do sofá", (1.0,-1.14,.36), (2.63,1.00,.50), "Tecido_azul", .12)
    for x in (-.19,2.19):
        box("Braço estofado do sofá", (x,-1.13,.65), (.27,1.03,.55), "Tecido_azul", .125)
    box("Encosto do sofá", (1.0,-1.56,.90), (2.53,.28,.73), "Tecido_azul", .11)
    for i in range(3):
        x=.21+i*.79
        box("Assento do sofá", (x,-1.04,.63), (.76,.66,.22), "Tecido_azul", .075)
        box("Almofada do encosto", (x,-1.42,.95), (.76,.18,.52), "Tecido_azul", .071,
            rotation=(math.radians(7),0,0))
    for side in (-1,1):
        x=1.0+side*.75
        box("Almofada decorativa", (x,-1.31,.90), (.43,.18,.40), ("Tecido_ocre" if side < 0 else "Laranja_fruta"), .085,
            rotation=(.21,side*.19,side*.17))
        for y in (-1.46,-.81):
            box("Pé do sofá", (1+side*1.06,y,.131), (.1,.105,.08), "Carvalho", .015)

    box("Tapete listrado da sala", (1.0,-.25,.098), (3.26,2.51,.018), "Tapete_listrado", .010, fitted=True)
    box("Tampo da mesa de centro", (1.0,.047,.51), (1.26,.72,.12), "Carvalho", .032)
    for x in (.47,1.53):
        for y in (-.23,.32):
            box("Pé da mesa de centro", (x,y,.265), (.079,.085,.42), "Carvalho", .011)
    place_plant((1.30,.08,.575), .53)
    for i in range(2):
        box("Revista sobre carrinhos", (.71,.13,.574+i*.024), (.39,.26,.022),
            ("Vermelho" if i else "Tinta_marinho"), .004, rotation=(0,0,i*.13))

    box("Corpo do rack", (1.0,1.25,.382), (2.40,.49,.58), "Carvalho", .025)
    box("Tampo do rack", (1.0,1.25,.695), (2.44,.56,.093), "Carvalho", .031)
    for x in (.18,1.82):
        box("Frente da gaveta do rack", (x,.984,.39), (.71,.052,.43), "Carvalho", .012)
        box("Puxador do rack", (x,.951,.43), (.19,.042,.038), "Metal_grafite", .011)
    box("Nicho do rack", (1.0,.979,.40), (.87,.035,.33), "Metal_grafite", .016)
    box("Console no nicho", (1.0,.946,.41), (.57,.08,.091), "Couro", .018)
    box("TV tela plana", (1.0,1.24,1.222), (1.83,.097,1.005), "Metal_grafite", .033)
    panel("Painel antirreflexo da televisão", (1.0,1.186,1.23), (1.72,.898), "Tela_TV")
    for x in (.45,1.55):
        beam("Suporte da televisão", (x-.12,1.09,.749), (x+.13,1.38,.795), .052,.04, "Metal_grafite", .01)
    box("Controle remoto", (.30,1.095,.751), (.12,.19,.026), "Couro", .012)
    box("Luz de espera da televisão", (1.76,1.188,.755), (.013,.008,.009), "LED_ciano", .003)

def kitchen(box, beam, tube, place_plant):
    # Portas da cozinha, pia, fogão, coifa e geladeira.
    box("Estrutura da cozinha", (3.09,5.88,.54), (3.72,.93,.92), "Tinta_marinho", .026)
    box("Rodapé técnico", (3.09,5.87,.141), (3.68,.84,.11), "Metal_grafite", .012)
    box("Bancada clara da cozinha", (3.09,5.87,1.049), (3.81,1.02,.099), "Pedra_areia", .029)
    for i in range(5):
        x = 1.60+i*.745
        box("Porta de armário inferior", (x,5.384,.58), (.716,.065,.70), "Tinta_marinho", .023)
        box("Puxador do armário inferior", (x+.22,5.341,.825), (.14,.039,.037), "Aco", .010)
    box("Faixa de ladrilhos da cozinha", (3.09,6.263,1.49), (3.75,.039,.755), "Ladrilho_claro", .009)
    for i in range(4):
        x=1.55+i*.88
        box("Armário suspenso", (x,6.029,2.192), (.85,.51,.66), "Tinta_marinho", .024)
        box("Porta de armário suspenso", (x,5.752,2.193), (.79,.051,.59), "Tinta_marinho", .014)
        box("Puxador do armário suspenso", (x+.24,5.718,2.056), (.034,.036,.139), "Aco", .009)
    box("Barra de luz da cozinha", (2.40,5.793,1.852), (2.25,.041,.036), "LED_ambar", .010)
    box("Pia em aço", (2.27,5.78,1.108), (.80,.53,.037), "Aco", .016)
    box("Cuba escura", (2.20,5.75,1.129), (.49,.35,.009), "Metal_grafite", .004)
    tube("Haste da torneira", (2.30,5.988,1.10), (2.30,5.988,1.395), .024, "Aco", 16)
    tube("Bico da torneira", (2.30,5.988,1.395), (2.30,5.82,1.395), .021, "Aco", 16)
    box("Chapa do fogão", (4.28,5.84,1.107), (.76,.61,.027), "Tela_TV", .012)
    for x in (4.09,4.47):
        for y in (5.68,5.99):
            tube("Boca do fogão", (x,y,1.12), (x,y,1.128), .105, "Metal_grafite", 18)
    box("Coifa", (4.62,5.97,2.065), (.73,.44,.119), "Aco", .031)
    box("Duto da coifa", (4.7,6.107,2.39), (.32,.27,.59), "Aco", .023)
    box("Geladeira", (5.45,5.89,1.185), (.81,.94,2.17), "Aco", .061)
    for z, height in ((.96,1.50),(1.98,.49)):
        box("Porta da geladeira", (5.45,5.384,z), (.79,.16,height), "Aco", .052)
        box("Puxador da geladeira", (5.716,5.274,z), (.061,.059,min(.43,height*.68)), "Metal_grafite", .019)
    place_plant((1.67,6.06,1.115), .43)
    # Utensílios da bancada: cafeteira, tábua de madeira, potes e prateleiras abertas à esquerda.
    box("Cafeteira da cozinha", (1.36, 5.95, 1.24), (.22, .26, .30), "Metal_grafite", .024)
    box("Base cafeteira", (1.36, 5.83, 1.12), (.20, .14, .04), "Aco", .008)
    tube("Jarra cafeteira", (1.36, 5.84, 1.14), (1.36, 5.84, 1.28), .068, "Vidro", 14)
    box("Tábua de corte", (3.32, 5.76, 1.114), (.42, .30, .028), "Carvalho", .009)
    for j_i, (jx, jcol) in enumerate(((2.86, "Ceramica"), (3.02, "Verde_menta"), (3.16, "Laranja_fruta"))):
        tube("Pote de cerâmica", (jx, 6.08, 1.10), (jx, 6.08, 1.25 + (j_i % 2) * .04), .055, jcol, 14)
        tube("Tampa do pote", (jx, 6.08, 1.25 + (j_i % 2) * .04), (jx, 6.08, 1.275 + (j_i % 2) * .04), .058, "Carvalho", 14)
    for sz in (1.88, 2.30):
        box("Prateleira aberta da cozinha", (.58, 6.06, sz), (.92, .34, .046), "Carvalho", .012)
        for m_i, mx in enumerate((.28, .52, .78)):
            tube("Caneca cozinha", (mx, 6.02, sz + .023), (mx, 6.02, sz + .13), .046, ("Ceramica", "Tinta_marinho", "Laranja_fruta")[(m_i + int(sz * 3)) % 3], 14)

    box("Mesa redonda do jantar", (2.90,3.48,.81), (1.46,1.02,.112), "Carvalho", .053)
    for x in (2.35,3.45):
        for y in (3.13,3.83):
            box("Pé da mesa de jantar", (x,y,.427), (.08,.08,.68), "Carvalho", .014)
    # Quatro cadeiras (2 de cada lado) mantendo x < 2.25 totalmente livre para circulação.
    for cx in (2.56, 3.24):
        for y in (2.72, 4.24):
            sign = 1 if y > 3.4 else -1
            box("Assento da cadeira de jantar", (cx,y,.49), (.46,.44,.11), "Carvalho", .028)
            box("Encosto da cadeira de jantar", (cx,y+.19*sign,.80), (.45,.075,.56), "Carvalho", .026)
            for dx in (-.16,.16):
                for dy in (-.15,.15):
                    box("Pé da cadeira", (cx+dx,y+dy,.284), (.052,.052,.39), "Carvalho", .010)
    tube("Tigela da mesa", (2.90,3.48,.864), (2.90,3.48,.926), .22, "Ceramica", 28)
    for i in range(6):
        theta = math.tau * i / 6
        r_f = .105 if i < 5 else 0.0
        z_f = .955 if i < 5 else .995
        box("Fruta da mesa", (2.90 + r_f * math.cos(theta), 3.48 + r_f * math.sin(theta), z_f),
            (.092, .092, .086), ("Laranja_fruta" if i % 2 == 0 else "Vermelho"), .038)
    tube("Cabo do pendente", (2.90,3.48,2.98), (2.90,3.48,2.58), .017, "Metal_grafite", 12)
    tube("Cúpula do pendente", (2.90,3.48,2.53), (2.90,3.48,2.63), .31, "Metal_grafite", 24)
    tube("Difusor do pendente", (2.90,3.48,2.516), (2.90,3.48,2.528), .286, "LED_ambar", 24)

    # Viga lateral inclinada + balaústres perfeitamente apoiados sobre o banzo da escada.
    beam("Banzo inclinado da escada", (4.96, -1.91, .21), (4.96, 3.75, 3.36), .11, .16, "Carvalho", .014)
    for i in range(11):
        y = -1.80 + i * .535
        z_base = .26 + (y + 1.91) * .556
        box("Balaústre extra da escada", (4.955, y, z_base + .43), (.046, .046, .86), "Metal_grafite", .008)
    for x,y,z in ((1.01,-2.35,3.037),(2.9,3.8,3.037)):
        box("Luminária de teto da sala", (x,y,z), (.49,.49,.074), "Metal_grafite", .019)
        box("Difusor quente da sala", (x,y,z-.043), (.41,.41,.024), "LED_ambar", .016)


def bedroom(box, tube, panel, sheet, place_plant):
    # A cama mantém a circulação atual do quarto e ganha quadro, enxoval e costuras.
    box("Estrado de carvalho", (.30,.10,3.673), (2.12,2.55,.47), "Carvalho", .051)
    for x in (-.61,1.21):
        for y in (-1.05,1.24):
            box("Pé do estrado", (x,y,3.514), (.134,.134,.28), "Carvalho", .020)
    box("Cabeceira maciça", (.30,1.414,4.136), (2.18,.176,1.15), "Carvalho", .049)
    box("Painel acolchoado da cabeceira", (.30,1.306,4.254), (1.83,.073,.48), "Tecido_azul", .033)
    box("Colchão com bordas macias", (.30,.094,3.985), (2.01,2.43,.259), "Linho", .093)
    for x in (-.165,.765):
        box("Travesseiro de linho", (x,.988,4.217), (.84,.55,.218), "Linho", .092,
            rotation=(.10,0,(-.07 if x<.25 else .10)))
    box("Faixa dobrada do lençol", (.30,.535,4.152), (2.055,.31,.082), "Linho", .040)
    sheet("Colcha listrada caída", (.30,-.30,4.164), (2.20,1.83), "Colcha_azul")
    box("Tapete sob a cama", (.30,-.322,3.371), (3.54,3.91,.019), "Tapete_listrado", .016, fitted=True)
    box("Criado-mudo", (1.82,1.014,3.715), (.64,.53,.62), "Carvalho", .039)
    for z in (3.58,3.85):
        box("Gaveta do criado", (1.82,.733,z), (.54,.039,.197), "Carvalho", .013)
        box("Puxador do criado", (1.82,.705,z), (.22,.043,.034), "Aco", .010)
    tube("Base do abajur", (1.82,1.01,4.03), (1.82,1.01,4.078), .143, "Metal_grafite", 20)
    tube("Haste do abajur", (1.82,1.01,4.06), (1.82,1.01,4.28), .032, "Aco", 14)
    box("Cúpula luminosa do abajur", (1.82,1.01,4.323), (.31,.31,.21), "LED_ambar", .045)

    # Segundo criado-mudo compacto + abajur à esquerda da cama + prateleira com planta (Prancha 05/07).
    box("Criado-mudo esquerdo", (-.98, 1.03, 3.715), (.39, .48, .62), "Carvalho", .032)
    for z in (3.58, 3.85):
        box("Gaveta criado esquerdo", (-.98, .775, z), (.31, .036, .195), "Carvalho", .011)
        box("Puxador criado esquerdo", (-.98, .748, z), (.14, .038, .030), "Aco", .008)
    tube("Base abajur esquerdo", (-.98, 1.02, 4.03), (-.98, 1.02, 4.075), .105, "Metal_grafite", 16)
    tube("Haste abajur esquerdo", (-.98, 1.02, 4.06), (-.98, 1.02, 4.24), .024, "Aco", 12)
    box("Cúpula abajur esquerdo", (-.98, 1.02, 4.29), (.24, .24, .18), "LED_ambar", .036)
    box("Prateleira decorativa do quarto", (-.95, 1.44, 4.94), (.46, .24, .048), "Carvalho", .012)
    place_plant((-.95, 1.43, 4.965), .48)

    # Vitrine iluminada de miniaturas no canto frontal direito (visível também pela janela da fachada!).
    sx_q = 6.50
    box("Vitrine superior fundo", (sx_q + .16, -2.68, 4.52), (.05, 1.18, 2.18), "Tinta_marinho", .010)
    for y_st in (-3.24, -2.12):
        box("Lateral vitrine superior", (sx_q, y_st, 4.52), (.38, .055, 2.20), "Carvalho", .012)
    for k_s, z_sh in enumerate((3.52, 4.00, 4.46, 4.92, 5.38)):
        box("Prateleira vitrine superior", (sx_q, -2.68, z_sh), (.36, 1.14, .048), "Carvalho", .010)
        if k_s > 0:
            box("LED vitrine superior", (sx_q - .14, -2.68, z_sh - .030), (.02, 1.06, .016), "LED_ambar", .004)
        if k_s in (1, 2, 3):
            for c_i, cy in enumerate((-2.98, -2.68, -2.38)):
                box("Miniatura vitrine quarto", (sx_q - .02, cy, z_sh + .062), (.13, .23, .072),
                    ("Vermelho", "Laranja_fruta", "Tecido_ocre", "Verde_menta")[(k_s + c_i) % 4], .020)

    box("Corpo do guarda-roupa", (3.6,5.65,4.44), (2.80,.89,2.13), "Carvalho", .036)
    box("Rodapé do guarda-roupa", (3.6,5.64,3.438), (2.74,.83,.127), "Metal_grafite", .018)
    for i in range(3):
        x=2.69+i*.91
        box("Porta do guarda-roupa", (x,5.166,4.491), (.881,.073,1.955), "Carvalho", .023)
        box("Puxador do guarda-roupa", (x+.25,5.116,4.501), (.048,.059,.333), "Metal_grafite", .012)
    for x,finish in ((2.663,"Caixa_amarela"),(3.28,"Tinta_marinho"),(4.12,"Caixa_amarela")):
        box("Organizador em cima do guarda-roupa", (x,5.56,5.694), (.54,.50,.325), finish, .028)
    place_plant((4.67,5.60,5.515), .55)

    # Cortinas onduladas laterais preservam a vista pela janela.
    for x,width in ((.7,2.2),(4.4,3.1)):
        tube("Varão da cortina", (x-width*.57,-3.20,5.677), (x+width*.57,-3.20,5.677),
             .032,"Metal_grafite", 12)
        for side in (-1,1):
            for i in range(6):
                px=x+side*(width*.51-i*.082)
                box("Prega de cortina", (px,-3.205+math.sin(i*2.1)*.033,4.835),
                    (.110,.14,1.65), "Tecido_azul", .052)
    box("Luminária do quarto", (1.45,-.42,6.201), (.61,.62,.083), "Carvalho", .029)
    box("Difusor do quarto", (1.45,-.42,6.15), (.51,.51,.026), "LED_ambar", .019)
    box("Moldura larga no quarto", (.27,1.52,5.22), (1.72,.082,.96), "Carvalho", .026)
    panel("Quadro de corrida do quarto", (.27,1.474,5.22), (1.54,.80), "Poster_corrida")


def bathroom(box, tube, panel, basin, place_plant):
    # O box usa o mesmo vão e base da planta jogável.
    box("Base do box", (-.65,5.86,3.474), (1.12,1.08,.155), "Ladrilho_claro", .039)
    box("Dreno", (-.67,5.79,3.557), (.174,.174,.012), "Aco", .015)
    for x in (-1.20,-.10):
        box("Trilho vertical do box", (x,5.298,4.437), (.046,.063,1.799), "Metal_grafite", .012)
    for z in (3.57,5.337):
        box("Barra horizontal do box", (-.65,5.296,z), (1.14,.064,.052), "Metal_grafite", .010)
    box("Painel de vidro do box", (-.65,5.305,4.449), (1.06,.020,1.69), "Vidro", .0)
    box("Puxador de vidro", (-.49,5.269,4.464), (.042,.042,.27), "Aco", .011)
    tube("Coluna da ducha", (-.875,6.292,4.22), (-.875,6.292,5.19), .030, "Metal_grafite", 14)
    tube("Braço da ducha", (-.875,6.29,5.19), (-.875,5.995,5.19), .030, "Metal_grafite", 14)
    tube("Chuveiro", (-.875,5.99,5.145), (-.875,5.99,5.205), .151, "Metal_grafite", 24)
    tube("Registro", (-.875,6.285,4.523), (-.875,6.217,4.523), .059, "Aco", 16)
    box("Nicho para sabonetes", (-.66,6.27,4.477), (.86,.17,.084), "Metal_grafite", .012)
    for i in range(3):
        x=-.91+i*.225
        tube("Frasco no chuveiro", (x,6.244,4.52), (x,6.244,4.688), .044,
            ("Tinta_marinho","Caixa_amarela","Teclas")[i], 14)
    box("Azulejo lateral azul esquerdo", (-1.292, 5.78, 4.44), (.024, 1.12, 1.92), "Ladrilho_azul", .002)
    box("Azulejo azul atrás do chuveiro", (-.64, 6.275, 4.44), (1.34, .024, 1.92), "Ladrilho_azul", .002)
    box("Faixa cerâmica atrás do vaso", (.66, 6.275, 4.02), (1.32, .024, 1.16), "Ladrilho_azul", .002)
    box("Prateleira do banheiro", (.74, 6.14, 5.04), (.62, .22, .046), "Carvalho", .012)
    place_plant((.74, 6.13, 5.065), .45)

    # Louça com pedestal, assento, junções e tampa separadas.
    box("Pedestal do vaso", (.64,5.91,3.593), (.38,.47,.405), "Ceramica", .135)
    box("Bacia arredondada", (.64,5.748,3.843), (.469,.59,.281), "Ceramica", .133)
    box("Assento do vaso", (.64,5.727,3.994), (.442,.538,.072), "Linho", .035)
    box("Caixa acoplada", (.64,6.126,4.026), (.483,.244,.54), "Ceramica", .074)
    box("Tampa da caixa acoplada", (.64,6.121,4.286), (.49,.257,.062), "Ceramica", .028)
    tube("Botão da descarga", (.64,6.116,4.31), (.64,6.116,4.325), .042, "Aco", 18)

    box("Gabinete do banheiro", (-.85,4.48,3.74), (.71,.60,.68), "Carvalho", .042)
    for z in (3.62,3.87):
        box("Frente da gaveta da pia", (-.85,4.805,z), (.61,.053,.195), "Carvalho", .018)
        box("Puxador da pia", (-.85,4.847,z), (.34,.052,.040), "Metal_grafite", .011)
    basin("Bancada de cerâmica", (-.85,4.48,4.158), (.81,.66,.175), "Ceramica")
    tube("Dreno da pia", (-.85,4.49,4.106), (-.85,4.49,4.113), .039, "Aco", 16)
    tube("Torneira da pia", (-.85,4.266,4.22), (-.85,4.266,4.445), .030, "Metal_grafite", 14)
    tube("Bico da torneira da pia", (-.85,4.265,4.445), (-.85,4.41,4.445), .023, "Metal_grafite", 14)
    box("Moldura de carvalho do espelho", (-.85,4.012,4.845), (.81,.068,.87), "Carvalho", .021)
    panel("Superfície do espelho", (-.85,4.055,4.844), (.701,.748), "Espelho", reverse=True)
    box("Base da luminária do espelho", (-.85,4.07,5.346), (.78,.157,.112), "Metal_grafite", .016)
    box("Luz do espelho", (-.85,4.152,5.329), (.71,.022,.063), "LED_ambar", .017)
    place_plant((-.535,4.42,4.247), .30)
    # Saboneteira e copo cerâmico na bancada da pia
    tube("Sabonete líquido", (-1.13, 4.35, 4.242), (-1.13, 4.35, 4.375), .036, "Tinta_marinho", 14)
    tube("Válvula sabonete", (-1.13, 4.35, 4.375), (-1.13, 4.35, 4.415), .012, "Metal_grafite", 10)
    tube("Copo escova", (-1.01, 4.33, 4.242), (-1.01, 4.33, 4.340), .032, "Laranja_fruta", 14)
    box("Tapete de banho", (.42,4.89,3.412), (.67,1.0,.017), "Tecido_azul", .009)
    tube("Barra de toalha", (.22,4.117,4.765), (1.024,4.117,4.765), .025, "Metal_grafite", 12)
    box("Toalha no suporte", (.59,4.142,4.506), (.51,.075,.528), "Tecido_azul", .031)
    box("Faixa do tecido da toalha", (.59,4.182,4.306), (.505,.014,.054), "Linho", .007)
