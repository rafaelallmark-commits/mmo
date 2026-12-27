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
    'combate': dict(arq=V + 'savi_masculino/5157455631028632402.vrm', tipo='vrm'),
    'saku': dict(arq=V + 'cc0_vroid_beta/Sakurada_Fumiriya.vrm', tipo='vrm'),
    'hs_m': dict(arq=V + 'cc0_vroid_beta/HairSample_Male.vrm', tipo='vrm'),
    'hs_f': dict(arq=V + 'cc0_vroid_beta/HairSample_Female.vrm', tipo='vrm'),
    'vivi': dict(arq=V + 'cc0_vroid_beta/Vivi.vrm', tipo='vrm'),
    'vestido': dict(arq=A + '2454/2454.vrm', tipo='vrm'),
    'shibu': dict(arq=A + '6538/6538.vrm', tipo='vrm'),
    'casaco': dict(arq=A + '2163/2163.vrm', tipo='vrm'),
    'gsan': dict(arq=A + '1365/1365.vrm', tipo='vrm'),
    'chunen': dict(arq=A + '1097/1097.vrm', tipo='vrm'),
    'paladino': dict(arq=A + '4f1c32/4f1c32.glb', tipo='pal', altura=1.98),
    'diana': dict(arq=O + 'diana_cavaleira/diana_cavaleira.glb', tipo='bip', altura=1.68),
    'elfa': dict(arq=O + 'elfa_guarda/elfa_guarda.glb', tipo='bip', altura=1.76),
    'olna': dict(arq=O + 'olna_fortaleza/olna_fortaleza.glb', tipo='solto', altura=2.0, juntas=dict(
        pelvis=(0, 1.0, .27), spine_01=(0, 1.1, .28), spine_02=(0, 1.21, .28), spine_03=(0, 1.34, .27), neck_01=(0, 1.58, .23), Head=(0, 1.67, .27),
        clavicle_=(.03, 1.55, .25), upperarm_=(.21, 1.50, .23), lowerarm_=(.48, 1.27, .24), hand_=(.66, 1.09, .38), middle_01_=(.735, 1.0, .43),
        thigh_=(.13, .93, .27), calf_=(.155, .5, .28), foot_=(.165, .12, .2), ball_=(.17, .05, .42))),
}
OURO = [[25, 58, .28, .45]]
OLHOS = lambda d, m, l: [dict(op='rampa', cores=(d, m, l), faixa=(2, 98))]
CABELO = lambda d, m, l, **k: [dict(op='rampa', cores=(d, m, l), **k)]

HEROIS = {}
HEROIS['bastion'] = dict(corpo='paladino', medidas=dict(ombros=.88), camadas=[
    dict(de='paladino', grosso={'spine_03': (.93, 1, .95), 'upperarm': .94}, pecas=[
        dict(re='weapons', tira=True),
        dict(re='cloth', regiao='a', tinta=[dict(op='rampa', cores=('5a1a18', 'a8382c', 'd8644a'))]),
        dict(re='paladin', ossos_nao='Head|neck_01', regiao='b', tinta=[dict(op='rampa', cores=('4a2a18', 'b9772f', 'ffe0a0'), faixa=(2, 99))])]),
    dict(de='majo', escala=1.16, cara={'Fcl_MTH_Fun': .4, 'Fcl_BRW_Angry': .15}, pecas=[
        dict(re='Body_00_SKIN', ossos_so='neck_01|Head', grupo='rosto'),
        dict(re='HairBack', tinta=CABELO('5a2016', 'b3552c', 'f0a25a')),
        dict(re='HAIR|Hair', tinta=CABELO('5a2016', 'b3552c', 'f0a25a'), tris=.5),
        dict(re='EyeIris', tinta=OLHOS('4a2008', 'c07a24', 'ffd27a')),
        dict(re='Face|EYE|FACE')])])
HEROIS['emberweaver'] = dict(corpo='rubra', medidas=dict(), camadas=[
    dict(de='rubra', escala=1.0, cara={'Fcl_MTH_Fun': .45}, pecas=[
        dict(re='Body_00_SKIN', coberto=True),
        dict(re='HairBack', tinta=CABELO('3a0f16', '8a2a24', 'd8623a')),
        dict(re='HAIR|Hair', tinta=CABELO('3a0f16', '8a2a24', 'd8623a'), tris=.5),
        dict(re='EyeIris', tinta=OLHOS('5a1c08', 'e07a1c', 'ffd880')),
        dict(re='Face|EYE|FACE'),
        dict(re='.')]),
    dict(de='vestido', pecas=[dict(re='007_01_Tops', corte=[('y', 0, .93)], regiao='a', cadeias=dict(colunas=8, juntas=3), tinta=[dict(op='rampa', cores=('3a0d14', '8a1f22', 'd2503a'))])])])
