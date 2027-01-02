// Página de cadastro (GET /contas/cadastro): fala só com o serviço de contas, nas mesmas rotas do jogo.
'use strict';
const $ = (id) => document.getElementById(id);
let conta = '';

async function pedir(rota, corpo) {
  try {
    const r = await fetch(rota, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(corpo) });
    return await r.json();
  } catch {
    return { ok: false, erro: 'Não consegui falar com o servidor. Confira sua internet e tente de novo.' };
  }
}

function erro(id, texto, campo) {
  $(id).textContent = texto;
  $(id).hidden = !texto;
  if (texto && campo) $(campo).focus();
}

function mostrar(passo) {
  for (const p of ['conta', 'codigo', 'pronto']) $(`passo-${p}`).hidden = p !== passo;
  $(`passo-${passo}`).scrollIntoView({ block: 'nearest' });
}

function pronto() {
  $('nome-pronto').textContent = conta;
  $('form-conta').reset();
  mostrar('pronto');
  $('passo-pronto').focus();
}

$('form-conta').addEventListener('submit', async (ev) => {
  ev.preventDefault();
  const email = $('email').value.trim(), usuario = $('usuario').value.trim(), senha = $('senha').value;
  erro('erro-conta', '');
  if (!$('email').checkValidity()) return erro('erro-conta', 'Digite um e-mail válido.', 'email');
  if (!/^[a-zA-Z0-9_]{3,20}$/.test(usuario)) return erro('erro-conta', 'Nome de usuário: 3 a 20 letras sem acento, números ou _.', 'usuario');
  if (senha.length < 8) return erro('erro-conta', 'A senha precisa de pelo menos 8 caracteres.', 'senha');
  if (senha !== $('senha2').value) return erro('erro-conta', 'As duas senhas estão diferentes.', 'senha2');
  if (!$('aceite').checked) return erro('erro-conta', 'Para continuar, marque a confirmação de idade e o aceite dos termos.', 'aceite');
  const botao = ev.target.querySelector('button');
  botao.disabled = true;
  const r = await pedir('contas', { conta: usuario, email, senha, aceite: true });
  botao.disabled = false;
  if (!r.ok) return erro('erro-conta', r.erro || 'Não foi possível criar a conta.');
  conta = usuario;
  if (r.confirmada) return pronto();
  $('aviso-codigo').textContent = `${r.mensagem || 'Enviamos um código para o seu e-mail.'} O código vale por 30 minutos; confira também o lixo eletrônico.`;
  mostrar('codigo');
  $('codigo').focus();
});

$('form-codigo').addEventListener('submit', async (ev) => {
  ev.preventDefault();
  erro('erro-codigo', '');
  const r = await pedir('contas/verificar', { conta, codigo: $('codigo').value.trim() });
  if (!r.ok) return erro('erro-codigo', r.erro || 'Código incorreto.', 'codigo');
  pronto();
});

$('reenviar').addEventListener('click', async () => {
  erro('erro-codigo', '');
  const r = await pedir('contas/reenviar', { conta });
  if (!r.ok) return erro('erro-codigo', r.erro || 'Não foi possível reenviar.');
  $('aviso-codigo').textContent = r.mensagem;
});
