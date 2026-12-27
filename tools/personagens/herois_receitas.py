"""Receitas dos heróis e moradores (montar_herois.py). Cada herói é um conjunto fechado: o jogador não escolhe peças do
VRoid. FONTES: arquivo, leitura e, nas peças sem esqueleto, as juntas medidas à mão (metros).
Camada: "de" (fonte), "pecas" (a primeira regra que casa com "malha|material|índice" vale), "escala" (tamanho das peças em volta
das juntas), "grosso" (por osso), "cara" (expressão fixa). Peça: "tinta", "regiao" (a, b, c: o que o equipamento tinge),
"tris", "pesos", "corte", "coberto" (some onde a roupa cobre), "parte" (malha separada, que o jogo liga e desliga)."""
V = 'herois/vrm/'
O = 'herois/outros/'
A = 'herois/ampliacao/'
FONTES = {
    'majo': dict(arq=V + 'aventureira_majo/5063585635226846051.vrm', tipo='vrm'),
    'jade': dict(arq=V + 'aventureira_jade/7441780578416454958.vrm', tipo='vrm'),
    'rubra': dict(arq=V + 'bruxa_rubra/2338813411564378208.vrm', tipo='vrm'),
    'azul': dict(arq=V + 'bruxa_azul/7641493879527461940.vrm', tipo='vrm'),
    'celestio': dict(arq=V + 'celestio_tunica/324760453172233956.vrm', tipo='vrm'),
    'leo': dict(arq=V + 'leonidas_fidalgo/7750876252842035605.vrm', tipo='vrm'),
    'nobre': dict(arq=V + 'savi_masculino/1927570257473516371.vrm', tipo='vrm'),
    'capa': dict(arq=V + 'savi_masculino/867335588203213060.vrm', tipo='vrm'),
    # capa solta CC0 (KayKit, Black Knight): a que o equipamento liga; nenhuma peça que o jogador troca vem do VRoid
    'manto': dict(arq='monstros/kk/BlackKnight.glb', tipo='solto', veste=('capa', (.235, .32, .26), (0, .515, .0))),
    'combate': dict(arq=V + 'savi_masculino/5157455631028632402.vrm', tipo='vrm'),
    'saku': dict(arq=V + 'cc0_vroid_beta/Sakurada_Fumiriya.vrm', tipo='vrm'),
    'hs_m': dict(arq=V + 'cc0_vroid_beta/HairSample_Male.vrm', tipo='vrm'),
    'hs_f': dict(arq=V + 'cc0_vroid_beta/HairSample_Female.vrm', tipo='vrm'),
    'vivi': dict(arq=V + 'cc0_vroid_beta/Vivi.vrm', tipo='vrm'),
    'vestido': dict(arq=A + '2454/2454.vrm', tipo='vrm'),
    'casaco': dict(arq=A + '2163/2163.vrm', tipo='vrm'),
    'gsan': dict(arq=A + '1365/1365.vrm', tipo='vrm'),
    'trancas': dict(arq=A + '729/729.vrm', tipo='vrm'),
    'vento': dict(arq=A + 'h216/h216.vrm', tipo='vrm'),
    # crânio do gsan com o cabelo e a barba feitos por nós (mechas.py): castanho-escuro com fios grisalhos
    'veterano': dict(arq=A + '1365/1365.vrm', tipo='vrm', mechas=('4a352b', '523c30', '5a4335', '42302a', '6f5f55', '7b6d64', '63503f', '887b71')),
    'chunen': dict(arq=A + '1097/1097.vrm', tipo='vrm'),
    'paladino': dict(arq=A + '4f1c32/4f1c32.glb', tipo='pal', altura=1.98, metal={'0': 1, '3': 4}),
    'diana': dict(arq=O + 'diana_cavaleira/diana_cavaleira.glb', tipo='bip', altura=1.68),
    'elfa': dict(arq=O + 'elfa_guarda/elfa_guarda.glb', tipo='bip', altura=1.76, imagem={'body': 0, 'head': 2}),
    'olna': dict(arq=O + 'olna_fortaleza/olna_fortaleza.glb', tipo='solto', altura=2.0, juntas=dict(
        pelvis=(0, 1.0, .27), spine_01=(0, 1.1, .28), spine_02=(0, 1.21, .28), spine_03=(0, 1.34, .27), neck_01=(0, 1.58, .23), Head=(0, 1.67, .27),
        clavicle_=(.03, 1.55, .25), upperarm_=(.21, 1.50, .23), lowerarm_=(.48, 1.27, .24), hand_=(.66, 1.09, .38), middle_01_=(.735, 1.0, .43),
        thigh_=(.13, .93, .27), calf_=(.155, .5, .28), foot_=(.165, .12, .2), ball_=(.17, .05, .42))),
}
OURO = [[25, 58, .28, .45]]
OLHOS = lambda d, m, l: [dict(op='amplia'), dict(op='iris', cores=(d, m, l))]
CILIOS = [dict(op='amplia'), dict(op='traco', cores=('140a10', '3a1a1c'), dil=3, alfa=.75)]
SOBRANCELHA = lambda e, c, dil=11: [dict(op='amplia'), dict(op='traco', cores=(e, c), dil=dil, alfa=.45)]
CABELO = lambda d, m, l, fios=.17, **k: [dict(op='rampa', cores=(d, m, l), **k), dict(op='fios', forca=fios)]

GALAO = [25, 58, .28, .40]
def tecido(d, m, l, poupa=None, **k):
    return [dict(op='rampa', cores=(d, m, l), poupa=[GALAO] if poupa is None else poupa, **k)]
def prata_ouro(d, m, l, v=.40, **k):
    """pano escuro com galões prateados: os galões viram ouro, o pano toma a cor"""
    return [dict(op='rampa', cores=('7a4a18', 'e0a546', 'fff0b8'), so=[0, 360, 0, v], faixa=(2, 98), gama=1.1)] + tecido(d, m, l, **k)
MAOS = 'hand_|index|middle|ring|pinky|thumb'
COURO = ('2c1a14', '7a4c2e', 'c08a58')


def PINTURA(sob, grossa=11):
    return [dict(re='Face_00_SKIN', nitidez=1.3), dict(re='FaceMouth', nitidez=.5), dict(re='EyeWhite', nitidez=.4),
            dict(re='Brow', tinta=SOBRANCELHA(*sob, grossa), nitidez=1.5), dict(re='Face|EYE|FACE', tinta=CILIOS, nitidez=1.7)]


def rosto(de, escala, cabelo, olho, cara=None, pele=None, tris=.45, extra=(), corpo='Body_00_SKIN', corte_cabelo=(), gama=1.35, iris='EyeIris', sob=('2a1614', '4a2a22'), grossa=11, fios=.2, sem_comp=('^$', []), **k):
    """camada da cabeça: pescoço, rosto, olhos e cabelo de um VRoid"""
    pt = pele or []
    c = CABELO(*cabelo, gama=gama, fios=fios) if cabelo else []
    return dict(de=de, escala=escala, cara=cara or {'Fcl_MTH_Fun': .4}, pecas=list(extra) + [
        dict(re=corpo, ossos_so='neck_01|Head', corte=[('ax', 0, .16)], grupo='rosto', tinta=pt, nitidez=.5),
        dict(re='HairBack', tinta=c), dict(re='HAIR|Hair', tinta=c and [dict(op='amplia')] + c, nitidez=2.0, tris=tris, corte=list(corte_cabelo), sem_comp=sem_comp),
        dict(re=iris, tinta=OLHOS(*olho) if olho else [], nitidez=2.0), dict(re='EyeHighlight|EyeExtra', tira=True)] + PINTURA(sob, grossa), **k)


def tiara(escala, sobe=0.0, frente=0.0):
    """diadema (coroa da Olna) do equipamento de cabeça: parte à parte, o jogo liga e tinge"""
    return dict(de='olna', escala=escala * .9, molas='x', grosso={'Head': (1, .6, 1)}, desvio={'Head': (0, sobe, frente)}, pecas=[dict(re='Crown', pesos=['Head'], parte='tiara', grupo='corpo', regiao='c', tris=1400, tinta=OURO), dict(re='.', tira=True)])
def pano_capa(d, m, l):
    return [dict(op='espelha', y=.46), dict(op='rampa', cores=(d, m, l), faixa=(1, 99), gama=1.1)]
CADEIA_CAPA = dict(colunas=5, juntas=3, osso='spine_03', y0=1.38, arco=(180, 62), segue=0, tipo='capa')
def capa(cores, escala=1.0, tras=.022, **k):
    """capa que o equipamento de faixa alta acrescenta, na cor da classe"""
    return dict(de='manto', escala=escala, molas='x', pecas=[dict(re='Cape', pesos=['spine_03'], parte='capa', grupo='corpo', regiao='a', fora=tras, fora_ate=.42, tinta=pano_capa(*cores)[1:], cadeias=CADEIA_CAPA), dict(re='.', tira=True)], **k)
OURO = [dict(op='rampa', cores=('6a3f18', 'd8a040', 'fff0b4'), faixa=(3, 99))]

HEROIS = {}
BRONZE = [dict(op='rampa', cores=('43210f', 'a8652c', 'ffd98c'), faixa=(8, 99.5), gama=.85, metal=1), dict(op='rampa', cores=('2a1a16', '6e4630', 'a97a52'), metal=0, faixa=(2, 98))]
HEROIS['bastion'] = dict(corpo='paladino', medidas=dict(ombros=.86), camadas=[
    dict(de='paladino', grosso={'spine_03': (.93, 1, .95), 'spine_02': (.94, 1, .95), 'spine_01': (.92, 1, .95), 'upperarm': .92, 'thigh': .93, 'calf': .95}, pecas=[
        dict(re='weapons', tira=True),
        dict(re='cloth', regiao='a', nitidez=.7, tinta=[dict(op='rampa', cores=('4a1614', '9c3228', 'd8664a'), faixa=(3, 90)), dict(op='rampa', cores=('7a4a18', 'd89a40', 'ffe6a0'), so=[0, 360, 0, .95])]),
        dict(re='paladin', ossos_nao='Head|neck_01', regiao='bc', nitidez=1.25, tinta=BRONZE)]),
    rosto('majo', 1.2, ('280c08', '5e2214', 'aa5834'), ('4a1e06', 'd07f1e', 'ffe08a'), {'Fcl_MTH_Fun': .75, 'Fcl_BRW_Angry': .2}, tris=.7, corte_cabelo=[('y', 1.2, 9)], gama=1.6, sob=('4a1c10', '7a3018'), grossa=17, fios=.4),
    tiara(1.13, 0, .01), capa(('4a1216', '9a2c26', 'd8604a'), 1.12, .03)
])
S = [0, 1]
def lados(ossos):
    return ossos + '_{s}'
def olna(nome, *ossos, **k):
    r = []
    for s, S_ in (('l', 'L'), ('r', 'R')):
        r.append(dict(re='^' + S_ + '_' + nome, pesos=[o + '_' + s if o in ('clavicle', 'upperarm', 'lowerarm', 'hand', 'thigh', 'calf', 'foot', 'ball') else o for o in ossos], **k))
    return r
PELE_V = [dict(op='mul', cor='f6d8c0')]
ACO = [dict(op='rampa', cores=('2f3038', '8b8f9c', 'eef0ee'), so=[150, 280, .02], faixa=(3, 99)), dict(op='mul', cor='ffffff')]
LARANJA = [dict(op='rampa', cores=('5a1d10', 'b9481e', 'f2a24a'), so=[190, 250, .25], faixa=(2, 98), gama=1.1)]
HEROIS['breaker'] = dict(corpo='olna', medidas=dict(ombros=1.0), camadas=[
    dict(de='olna', molas='x', grosso={'spine_03': (1.02, 1, 1.0)}, pecas=[
        dict(re='M_Body|M_Hair|Crown|Material|Glove|Hand-buckle|^Eyes', tira=True)]
        + olna('Shoulder', 'spine_03', 'upperarm', dureza=14, regiao='b') + olna('Elbow', 'lowerarm', regiao='b') + olna('Gauntlet', 'lowerarm', regiao='b') + olna('Hand-dorsal', 'hand', regiao='b') + olna('Arm-buckle', 'upperarm')
        + olna('Hip', 'pelvis', 'thigh', dureza=6, regiao='b') + olna('Thigh', 'thigh', regiao='b') + olna('Knee', 'calf', 'thigh', dureza=9, regiao='b') + olna('Sheen', 'calf', regiao='b') + olna('Calf', 'calf')
        + olna('Dorsal-foot', 'foot', regiao='b') + olna('Leg', 'pelvis', 'thigh', 'calf', 'foot', 'ball', dureza=45)
        + [dict(re='^default', pesos=['pelvis', 'thigh_l'], dureza=6, regiao='b'),
           dict(re='^Bust|^Back|Chest-belt', pesos=['spine_03'], regiao='b'), dict(re='^Abdomen', pesos=['spine_01', 'spine_02', 'spine_03'], regiao='b'),
           dict(re='^Chainmail', pesos=['pelvis', 'spine_01', 'spine_02', 'spine_03'], dureza=30, regiao='b'),
           dict(re='^Body', pesos=['pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck_01', 'clavicle_l', 'upperarm_l', 'lowerarm_l', 'clavicle_r', 'upperarm_r', 'lowerarm_r', 'thigh_l', 'thigh_r'], dureza=45, regiao='a', corte=[('y', -9, 1.40)], tinta=LARANJA),
           dict(re='^Dress', pesos=['pelvis'], regiao='a', tinta=LARANJA, cadeias=dict(colunas=8, juntas=3, segue=.3)),
           dict(re='^Crotch|^Butt|^Lumbar|Waist|Buckles', pesos=['pelvis'], regiao='b'), dict(re='.', pesos=['pelvis'])]),
    # gola de couro por baixo da barba
    dict(de='olna', molas='x', grosso={'spine_03': (1.02, 1, 1.0)}, pecas=[dict(re='^Body', corte=[('y', 1.40, 9)], pesos=['spine_03', 'neck_01', 'clavicle_l', 'upperarm_l', 'clavicle_r', 'upperarm_r'], dureza=45, tinta=[dict(op='rampa', cores=('1c1210', '4a3024', '86603f'), faixa=(2, 98))]), dict(re='.', tira=True)]),
    dict(de='combate', molas='x', pecas=[dict(re='Body_00_SKIN', ossos_so=MAOS, tinta=[dict(op='rampa', cores=COURO)])], grosso={'hand': 1.12, 'index': 1.1, 'middle': 1.1, 'ring': 1.1, 'pinky': 1.1, 'thumb': 1.1}),
    dict(de='veterano', escala=1.19, molas='x', cara={'Fcl_EYE_Surprised': .45, 'Fcl_BRW_Angry': .5}, pecas=[
        dict(re='Mecha_', grupo='cabelo', nitidez=1.6, tris=.6),
        dict(re='Body_00_SKIN', ossos_so='neck_01|Head', corte=[('ax', 0, .16), ('y', 1.42, 3)], grupo='rosto', tinta=PELE_V),
dict(re='EyeIris', tinta=OLHOS('2a1408', '9a5f28', 'f0bc70'), nitidez=2), dict(re='EyeHighlight|EyeExtra', tira=True)] + PINTURA(('2a1e1c', '5a4840'), 3) + [dict(re='.', tira=True)]),
    tiara(1.0), capa(('4a2a18', '94552c', 'd8a060'), 1.16, .045)
])
AZUL = ('14203f', '33589a', '86b0e6')
PLACA = [dict(op='rampa', cores=('252c42', '7484a6', 'dfe8fa'), faixa=(1, 99.5), gama=1.5)]
HEROIS['pikeman'] = dict(corpo='nobre', medidas=dict(ombros=1.06), camadas=[
    dict(de='nobre', escala=1.04, grosso={'upperarm': 1.05}, pecas=[
        dict(re='Body_00_SKIN', ossos_so=MAOS, tinta=[dict(op='rampa', cores=COURO)]),
        dict(re='Body_00|HAIR|Hair|Face|EYE|FACE|Shoes', tira=True),
        dict(re='CLOTH_01.*7$|Tops_01_CLOTH_01', regiao='b', tinta=[dict(op='rampa', cores=('5a1418', 'a82c30', 'e0644e'), so=[320, 20, .3])]),
        dict(re='CLOTH_03', regiao='a', tinta=[dict(op='rampa', cores=('6a1a1c', 'b8323a', 'e8705a'), so=[330, 20, .3])] + tecido(*AZUL, poupa=[GALAO, [330, 20, .35, .2]])),
        dict(re='CLOTH_04', tinta=[dict(op='nivel', ganho=1.2)]), dict(re='Bottoms', corte=[('y', .40, 9)], tinta=tecido('1c2238', '36425e', '6f80a0')), dict(re='.')]),
    dict(de='capa', escala=1.04, pecas=[
        dict(re='Shoes', tinta=[dict(op='rampa', cores=('241a20', '5a4038', 'b08a68'))]),
        dict(re='007_03_Tops_01_CLOTH_02', regiao='b', fora=.012, tinta=pano_capa('5a1018', 'a8262c', 'e05a48'), cadeias=CADEIA_CAPA),
        dict(re='.', tira=True)]),
    dict(de='diana', molas='x', grosso={'clavicle': 1.12, 'upperarm': 1.18, 'lowerarm': 1.2, 'calf': 1.25, 'thigh': 1.15, 'pelvis': 1.2}, pecas=[
        dict(re='Object023_B', ossos_nao='spine|Prop|hand|lowerarm', corte=[('ax', 0, .27)], regiao='c', tinta=PLACA), dict(re='.', tira=True)]),
    rosto('nobre', 1.10, ('120f1a', '342c42', '8f7a96'), ('14264e', '3f78c8', 'b8e4ff'), {'Fcl_MTH_Fun': .3, 'Fcl_BRW_Angry': .3}, sob=('1a141c', '3a3038'), grossa=5),
    tiara(1.13, 0, .01)
])
VERDE = ('16301c', '3f7a3c', '9cc46a')
HEROIS['warden'] = dict(corpo='capa', medidas=dict(), camadas=[
    dict(de='capa', escala=1.02, pecas=[
        dict(re='CatEar|FoxTail|HAIR|Hair|Face|EYE|FACE', tira=True),
        dict(re='Body_00_SKIN', ossos_so=MAOS, tinta=[dict(op='rampa', cores=COURO)]), dict(re='Body_00', tira=True),
        dict(re='007_01_Tops_01_CLOTH_02', regiao='a', tinta=prata_ouro(*VERDE, v=.62)),
        dict(re='007_03_Tops_01_CLOTH_01', regiao='b', tinta=prata_ouro('2c1c12', '6e4a2a', 'b8844c')),
        dict(re='007_03_Tops_01_CLOTH_03', tira=True), dict(re='007_03_Tops_01_CLOTH_02', regiao='b', tinta=pano_capa('1c4024', '33703a', '74a856'), cadeias=dict(CADEIA_CAPA, y0=1.30)),
        dict(re='007_01_Tops_01_CLOTH_01', tinta=[dict(op='mul', cor='fff2d8')]),
        dict(re='Onepiece', regiao='c', tinta=prata_ouro('2a1c14', '6a4a30', 'a88258')), dict(re='Shoes', regiao='c', tinta=[dict(op='rampa', cores=('2a180f', '7c4e2c', 'd09a5e'))]), dict(re='.')]),
    rosto('saku', 1.0, ('2c1810', '6e4226', 'c08a54'), ('1c4020', '58a050', 'c8f098'), {'Fcl_ALL_Fun': .35, 'ALL_Fun': .35}, tris=.6, sob=('3a2014', '6a4028'), grossa=9),
    tiara(1.0)
])
BRONZEADO = [dict(op='matiz', sat=.62, val=1.42)]
HEROIS['dawnshield'] = dict(corpo='celestio', medidas=dict(ombros=1.04), camadas=[
    dict(de='celestio', escala=1.0, pecas=[
        dict(re='HAIR|Hair|Face|EYE|FACE|Shoes', tira=True), dict(re='Body_00_SKIN', ossos_so=MAOS + '|lowerarm', tinta=[dict(op='rampa', cores=COURO)]), dict(re='Body_00', tira=True),
        dict(re='CLOTH_01', regiao='a', tinta=[dict(op='mul', cor='fff6e2', poupa=[GALAO])]), dict(re='CLOTH_02', regiao='b', tinta=tecido('13204a', '2f4c8e', '6f94d6')), dict(re='CLOTH_03', regiao='b'), dict(re='.')]),
    dict(de='capa', escala=1.0, pecas=[dict(re='Shoes', tinta=[dict(op='rampa', cores=('4a2c18', 'b07c46', 'f6dca0'))]), dict(re='.', tira=True)]),
    dict(de='nobre', escala=.98, pecas=[dict(re='Bottoms', corte=[('y', .40, 9)], tinta=tecido('9a8670', 'dccdb2', 'fffaf0', poupa=[])), dict(re='.', tira=True)]),
    dict(de='elfa', molas='x', grosso={'clavicle': 1.15, 'upperarm': 1.25, 'lowerarm': 1.3, 'calf': 1.3}, pecas=[
        dict(re='character_body', comp=[3, 21], regiao='c'), dict(re='.', tira=True)]),
    rosto('celestio', 1.05, ('8a5426', 'd8a552', 'fff0b0'), ('4a2410', 'c8842c', 'ffe08a'), iris='EyeHighlight', cara={'Fcl_MTH_Fun': .55}, tris=.6, sob=('6a3c18', 'a06a30')),
    tiara(1.0), capa(('13204a', '30508f', '7ea2e0'), 1.02)
])
TEAL = ('0f4650', '2f9a98', 'a6e6d6')
HEROIS['windwalker'] = dict(corpo='jade', medidas=dict(), camadas=[
    dict(de='jade', escala=1.0, max_molas=12, pecas=[
        dict(re='HAIR|Hair|Face|EYE|FACE|Shoes|Bottoms', tira=True), dict(re='Body_00_SKIN', ossos_so=MAOS + '|lowerarm|clavicle|spine_03|upperarm', coberto=True),
        dict(re='Body_00', tira=True),
        dict(re='007_01_Tops_01_CLOTH_01', regiao='a', tinta=tecido(*TEAL)), dict(re='002_03_Tops_01_CLOTH_0[34]', regiao='b', tinta=[dict(op='rampa', cores=('17323e', '2e6470', '7fb8b4'), poupa=[GALAO, [0, 360, 0, .8]])]), dict(re='.')]),
    dict(de='majo', escala=1.0, pecas=[dict(re='010_01_Onepiece', regiao='c', tinta=tecido('2e1c14', '80543a', 'd0a070')), dict(re='002_03_Tops_01_CLOTH_02', tinta=tecido(*TEAL)), dict(re='Shoes', tinta=tecido('2e1c14', '80543a', 'd0a070')), dict(re='.', tira=True)]),
    dict(de='nobre', escala=.92, grosso={'thigh': .92, 'pelvis': .9}, pecas=[dict(re='Bottoms', corte=[('y', .62, 9)], tinta=tecido('7a6a5a', 'd8cab0', 'fff6e4', poupa=[])), dict(re='.', tira=True)]),
    rosto('vento', 1.05, ('5e6a86', 'c6cedc', 'ffffff'), ('0c4a50', '2a988c', 'a8f0e0'), {'Fcl_MTH_Fun': .8, 'Fcl_BRW_Angry': .45}, tris=.55, sob=('3e4358', '666e88'), grossa=1, sem_comp=('^Hair', [45])),
    tiara(.95), capa(('0f3a44', '257c80', '86d0c4'), .97)
])
LILAS = ('43307a', '8c70c8', 'dccaf8')
HEROIS['veilsinger'] = dict(corpo='azul', medidas=dict(), camadas=[
    dict(de='azul', escala=1.0, pecas=[
        dict(re='HAIR|Hair|Face|EYE|FACE|Glasses', tira=True), dict(re='Body_00', coberto=True, ossos_nao='neck_01|Head|thigh', tinta=[dict(op='mul', cor='ffe4da', ganho=1.03)]),
        dict(re='007_03_Tops', regiao='b', tinta=tecido('b9a4d8', 'efe4fa', 'ffffff')), dict(re='002_03_Tops_01_CLOTH_02', regiao='a', tinta=tecido(*LILAS)), dict(re='007_01_Tops|002_03_Tops_01_CLOTH_03', tira=True),
        dict(re='Onepiece_00_CLOTH_01', aberto=True), dict(re='Onepiece_00_CLOTH_02', tinta=tecido('8a78b8', 'd8cbee', 'fbf6ff')), dict(re='Shoes', tinta=tecido(*LILAS)), dict(re='.')]),
    dict(de='vestido', pecas=[dict(re='007_01_Tops', corte=[('y', 0, .93)], regiao='a', cadeias=dict(colunas=8, juntas=3, segue=.92, canela=.6), degrade=[(.1, '5c5878'), (.45, '7a7888'), (.9, '8c8890')], tinta=[dict(op='rampa', cores=('3a2a6a', '7a62b4', 'e2d0f8'), faixa=(5, 97), gama=.85), dict(op='dobras')]), dict(re='.', tira=True)]),
    rosto('azul', 1.03, None, ('3a2070', '8a5cc8', 'e8c0f8'), {'Fcl_MTH_Fun': .1, 'Fcl_BRW_Fun': .5}, sob=('54407c', '8472ac'), grossa=1, extra=[dict(re='HAIR|Hair|Glasses', tira=True)]),
    dict(de='trancas', escala=1.03, desvio={'Head': (0, .010, 0)}, max_molas=14, pecas=[dict(re='Hair|HAIR', tris=.6, degrade=[(1.05, 'c0b8d0'), (1.20, '9c94b4'), (1.38, '84809a'), (1.52, '808080'), (1.60, '686090')], nitidez=2.0, tinta=[dict(op='amplia')] + CABELO('2e2468', '6c5cb8', 'a49ae8', .46, gama=1.6)), dict(re='.', tira=True)]),
    tiara(.95), capa(('34245e', '6a4fa6', 'b8a0e6'), .97, .025)
])
BRASA = ('3a0f16', '8a2420', 'e0683a')
HEROIS['emberweaver'] = dict(corpo='rubra', medidas=dict(), camadas=[
    dict(de='rubra', escala=1.0, max_molas=10, pecas=[
        dict(re='HAIR|Hair|Face|EYE|FACE', tira=True), dict(re='Body_00_SKIN', coberto=True, ossos_nao='thigh'),
        dict(re='002_01_Tops_01_CLOTH_0[12]', regiao='a', tinta=[dict(op='rampa', cores=('5a1016', 'a02a20', 'dc6436'), so=[320, 20, .4])]),
        dict(re='007_03_Tops', regiao='b', tinta=tecido('2c1016', '6a2426', 'b8583c')), dict(re='.')]),
    dict(de='vestido', pecas=[dict(re='007_01_Tops', corte=[('y', 0, .93)], regiao='b', cadeias=dict(colunas=8, juntas=3, segue=.92, canela=.6), degrade=[(.1, 'a05a48'), (.4, '7c7070'), (.9, '5a5060')], tinta=[dict(op='rampa', cores=('3c1016', '7a2226', 'f0b060'), gama=.7), dict(op='dobras')]), dict(re='.', tira=True)]),
    rosto('rubra', 1.03, ('3a0f16', '8a2a24', 'e07040'), ('5a1c08', 'e07a1c', 'ffd880'), {'Fcl_MTH_Fun': .45}, tris=.5, sob=('3a1214', '6a2420'), grossa=3,
          extra=[dict(re='HAIR_12', tris=.28, parte='chapeu', tinta=[dict(op='rampa', cores=('2a0a12', '7a2024', 'd2683a'))])]),
    tiara(.95), capa(('360c14', '84221e', 'd2583a'), .97)
])

# pintura do rosto (pintar_rosto.py): tom da pele, lábios e até onde a franja desce (0 = pé da sobrancelha, 1 = alto)
for n, d in dict(bastion=dict(tom='f8d0b0', fem=True, labio='c25a4c'), breaker=dict(tom='e8b490', labio='a8604c'), pikeman=dict(tom='f2ccb0', labio='b87060'),
                 warden=dict(tom='f0c4a0', labio='b06a54'), dawnshield=dict(tom='cf9468', labio='9a5440'), windwalker=dict(tom='fadcc8', fem=True, labio='d06a6a'),
                 veilsinger=dict(tom='fbdccf', fem=True, labio='c8607a'), emberweaver=dict(tom='f8d2bc', fem=True, labio='b83a38')).items():
    HEROIS[n]['rosto'] = d

# proporções do rosto e franja inteira (sem recolher) nas três cabeças refeitas
HEROIS['veilsinger'].update(franja=False, ajuste=dict(olhos=(.88, .76), sob=(.5, .003), longo=1.03))
HEROIS['windwalker'].update(franja=False, ajuste=dict(olhos=(.90, .78), longo=1.05))
HEROIS['breaker'].update(franja=False, ajuste=dict(olhos=(1.06, 1.10)))

# ---------------- moradores ----------------
# corpos sem cabeça (a, b: panos; c: pele das mãos e braços) e cabeças à parte: o jogo junta um corpo, uma cabeça e as
# cores pela semente do morador. Pintura clara e neutra, para a tinta do jogo dar a cor.
SEM = dict(re='HAIR|Hair|Face|EYE|FACE|CatEar|FoxTail|Glasses', tira=True)
PELE_C = dict(re='Body_00_SKIN', ossos_nao='Head|neck_01|foot|ball', regiao='c', coberto=True)
BOTAS = lambda e=1.0, **k: dict(de='capa', escala=e, pecas=[dict(re='Shoes', tinta=[dict(op='rampa', cores=('2a180f', '7c4e2c', 'd09a5e'))]), dict(re='.', tira=True)], **k)
CLARO = ('8a7a6c', 'cdbfa8', 'fff8ea')
def morador(corpo, *camadas, **k):
    return dict(corpo=corpo, atlas=dict(corpo=1024), medidas=k.get('medidas', {}), camadas=list(camadas))
HEROIS['aldea'] = morador('vestido',
    dict(de='vivi', molas='x', pecas=[SEM, dict(PELE_C), dict(re='Shoes', tira=True), dict(re='Tops', regiao='a', tinta=[dict(op='nivel', ganho=1.0)])]),
    dict(de='vestido', molas='x', pecas=[dict(re='007_01_Tops', corte=[('y', 0, .93)], regiao='b', cadeias=dict(colunas=6, juntas=3, segue=.85, canela=.5), degrade=[(.1, '6a6a6a'), (.5, '787878'), (.9, '6c6c6c')], tinta=[dict(op='rampa', cores=CLARO), dict(op='dobras', forca=.7)]), dict(re='.', tira=True)]),
    BOTAS())
HEROIS['dama'] = morador('vestido',
    dict(de='vestido', molas='x', pecas=[SEM, dict(PELE_C), dict(re='007_01_Tops', regiao='a', cadeias=dict(colunas=6, juntas=3, segue=.85, canela=.5), tinta=[dict(op='rampa', cores=CLARO), dict(op='dobras', forca=.7)]), dict(re='Tie', regiao='b'), dict(re='Shoes', tinta=tecido('2e1c14', '80543a', 'd0a070')), dict(re='.')]))
HEROIS['viajante'] = morador('majo',
    dict(de='majo', pecas=[SEM, dict(PELE_C), dict(re='007_01_Tops|002_03_Tops_01_CLOTH_02', regiao='a', tinta=tecido(*CLARO)), dict(re='002_03_Tops', regiao='b'), dict(re='Bottoms|Onepiece|Shoes', tira=True), dict(re='.')]),
    dict(de='nobre', escala=.95, pecas=[dict(re='Bottoms', regiao='b', corte=[('y', .42, 9)], tinta=[dict(op='rampa', cores=('4a3c34', '8a7464', 'c8b49c'))]), dict(re='.', tira=True)]), BOTAS(.97))
HEROIS['campones'] = morador('capa',
    dict(de='chunen', escala=.93, pecas=[SEM, dict(PELE_C), dict(re='Tops', regiao='a'), dict(re='Bottoms', regiao='b', corte=[('y', .40, 9)], tinta=[dict(op='rampa', cores=('4a3c34', '8a7464', 'c8b49c'))]), dict(re='.', tira=True)]),
    BOTAS(1.0))
HEROIS['fidalgo'] = morador('nobre',
    dict(de='leo', pecas=[SEM, dict(PELE_C), dict(re='Tops_01_CLOTH_0[24]', regiao='a'), dict(re='Tops', regiao='b'), dict(re='Bottoms', corte=[('y', .44, 9)], tinta=tecido('2c2420', '5e4c40', 'a08c74')), dict(re='Shoes', tira=True)]),
    BOTAS(1.0))
HEROIS['casaca'] = morador('casaco',
    dict(de='casaco', pecas=[SEM, dict(PELE_C), dict(re='Tops', regiao='a', tinta=tecido(*CLARO)), dict(re='Bottoms', regiao='b', corte=[('y', .40, 9)], tinta=[dict(op='rampa', cores=('3a3430', '7a6c60', 'c0b09c'))]), dict(re='Shoes', tira=True)]), BOTAS(1.04))
HEROIS['guarda'] = morador('casaco',
    dict(de='casaco', pecas=[SEM, dict(re='Body_00_SKIN', ossos_so=MAOS, tinta=[dict(op='rampa', cores=COURO)]), dict(re='Body_00', tira=True), dict(re='Tops', regiao='a', tinta=tecido('1c4a52', '3f8f94', 'a8dcd4')), dict(re='Bottoms', corte=[('y', .42, 9)], tinta=tecido('2a2838', '5a5670', '9a96b0')), dict(re='Shoes', tira=True)]), BOTAS(1.04),
    dict(de='diana', molas='x', grosso={'clavicle': 1.2, 'upperarm': 1.3, 'lowerarm': 1.35, 'calf': 1.35, 'thigh': 1.25, 'pelvis': 1.3}, pecas=[dict(re='Object023_B', ossos_nao='spine|Prop|hand|lowerarm', corte=[('ax', 0, .27), ('y', .7, 9)], regiao='b', tinta=PLACA), dict(re='.', tira=True)]),
    capa(('1c4a52', '2f7f88', '8ecfc8'), 1.04, .015))
NEUTRO = ('5a4c48', 'a89c94', 'f4ece4')
def cabeca(de, olho, cara=None, **k):
    """só a cabeça de um VRoid, com o cabelo claro e neutro para a tinta do jogo"""
    return dict(corpo=de, atlas=dict(cabelo=1024, rosto=1024), camadas=[rosto(de, 1.0, NEUTRO, olho, cara or {'Fcl_MTH_Fun': .4, 'Fcl_ALL_Fun': .15}, **k)], cabeca=True)
CASTANHO, VERDE_O, AZUL_O, MEL = ('2a1408', '8a5524', 'd8a060'), ('1c4020', '58a050', 'c8f098'), ('1a2a4a', '4a78b8', 'b8dcff'), ('4a2410', 'c8842c', 'ffe08a')
HEROIS['cab_lia'] = cabeca('vivi', CASTANHO)
HEROIS['cab_rosa'] = cabeca('azul', MEL, extra=[dict(re='HAIR_02|Glasses', tira=True)])
HEROIS['cab_nina'] = cabeca('hs_f', AZUL_O, extra=[dict(re=r'\|(16|17|18|19|20|21)$', tira=True)])   # sem as orelhas de gato
HEROIS['cab_clara'] = cabeca('vestido', VERDE_O)
HEROIS['cab_iris'] = cabeca('majo', CASTANHO)
HEROIS['cab_tomas'] = cabeca('leo', CASTANHO)
HEROIS['cab_davi'] = cabeca('chunen', CASTANHO)
HEROIS['cab_leo'] = cabeca('combate', VERDE_O)
HEROIS['cab_nuno'] = cabeca('hs_m', AZUL_O)
_gsan = lambda corte: [dict(re='Hair001', encurta=corte, degrade=[(1.72, '5a4a48'), (1.86, '908884')], grupo='cabelo', tinta=CABELO(*NEUTRO), tris=.35),
        dict(re='Body_00_SKIN', ossos_so='neck_01|Head', corte=[('ax', 0, .16)], grupo='rosto'),
        dict(re='EyeIris', tinta=OLHOS(*CASTANHO), nitidez=2), dict(re='EyeHighlight|EyeExtra', tira=True)] + PINTURA(('4a3a34', '7a6a60'), 9) + [dict(re='.', tira=True)]
HEROIS['cab_velho'] = dict(corpo='gsan', atlas=dict(cabelo=1024, rosto=1024), cabeca=True, camadas=[dict(de='gsan', escala=1.0, molas='x', pecas=_gsan((1.53, .6, .3)))])
HEROIS['cab_barbado'] = dict(corpo='gsan', atlas=dict(cabelo=1024, rosto=1024), cabeca=True, camadas=[dict(de='gsan', escala=1.0, molas='x', pecas=_gsan((1.52, .16, .085))),
    dict(de='celestio', escala=1.0, molas='x', pecas=[dict(re='Hair|HAIR', tris=.5, tinta=CABELO(*NEUTRO, gama=1.6)), dict(re='.', tira=True)])])

for n in ('cab_lia', 'cab_rosa', 'cab_nina', 'cab_clara', 'cab_iris'):
    HEROIS[n]['rosto'] = dict(fem=True)
