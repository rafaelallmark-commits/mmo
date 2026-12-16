#!/usr/bin/env bash
# Instala (ou atualiza) o Cinzas do Meridiano num VPS Ubuntu/Debian limpo, num comando só, como root.
# Faz os passos 2 a 9 de docs/10-subir-no-vps.md:
#   - firewall (libera a porta do SSH desta máquina, 80 e 443);
#   - Docker (script oficial get.docker.com);
#   - o código (git, ramo RAMO) em PASTA;
#   - o deploy/.env (segredo gerado; e-mail perguntado na hora);
#   - docker compose up -d --build --wait;
#   - a conferência pela internet (https://DOMINIO/contas/saude).
#
# Primeira vez (no VPS, como root):
#   apt-get update && apt-get install -y git && git clone --depth 1 -b claude/zen-ritchie-cwvvq3 \
#     https://github.com/rafaelallmark-commits/mmo.git /root/mmo && bash /root/mmo/deploy/instalar-vps.sh
# Depois (atualizar o jogo, ou rodar de novo): bash /root/mmo/deploy/instalar-vps.sh
#
# Variáveis opcionais:
#   DOMINIO=jogo.seudominio.com.br  domínio próprio (registro A para o IP desta máquina, sem AAAA). Sem ele, usa
#                                   IP-COM-TRACOS.sslip.io, um nome que já aponta para o IP, sem comprar domínio.
#   RECONFIGURAR=1                  refaz o deploy/.env (e-mail, domínio), mantendo o segredo do token.
#   RAMO=...  PASTA=...             ramo do git (padrão: o ramo de trabalho) e pasta (padrão: /root/mmo).
set -euo pipefail

RAMO="${RAMO:-claude/zen-ritchie-cwvvq3}"
PASTA="${PASTA:-/root/mmo}"
REPO="https://github.com/rafaelallmark-commits/mmo.git"

say() { printf '\n\033[1;33m==> %s\033[0m\n' "$*"; }
falha() { printf '\n\033[1;31mERRO: %s\033[0m\n' "$*" >&2; exit 1; }

# Portas em que o sshd desta máquina escuta (a do provedor pode não ser a 22: na HostGator é 22022).
portas_ssh() {
  {
    echo "${SSH_CONNECTION:-}" | awk 'NF==4{print $4}'
    sshd -T 2>/dev/null | awk '$1=="port"{print $2}'
    ss -Htlnp 2>/dev/null | awk '/"sshd"/{n=split($4,a,":"); print a[n]}'
  } | grep -E '^[0-9]+$' | sort -un
}

firewall() {
  say "Firewall: liberando o SSH, 80 e 443"
  local portas
  portas="$(portas_ssh || true)"
  if [ -z "$portas" ]; then
    echo "Não achei a porta do SSH desta máquina: o firewall NÃO foi ligado (ligá-lo sem ela trancaria você fora)."
    return 0
  fi
  local p
  for p in $portas; do ufw allow "$p/tcp" >/dev/null; echo "SSH: porta $p liberada"; done
  ufw allow 80/tcp >/dev/null
  ufw allow 443/tcp >/dev/null
  ufw --force enable >/dev/null
  ufw status | sed 's/^/   /'
}

docker_instalado() {
  if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
    say "Docker já instalado: $(docker --version)"
  else
    say "Instalando o Docker (script oficial get.docker.com; alguns minutos)"
    curl -fsSL https://get.docker.com | sh
  fi
  systemctl enable --now docker >/dev/null 2>&1 || true
}

codigo() {
  if [ -d "$PASTA/.git" ]; then
    say "Atualizando o código em $PASTA (ramo $RAMO)"
    git -C "$PASTA" fetch -q --depth 1 origin "$RAMO"
    git -C "$PASTA" checkout -q -B "$RAMO" FETCH_HEAD
  else
    say "Baixando o código em $PASTA (ramo $RAMO)"
    git clone -q --depth 1 -b "$RAMO" "$REPO" "$PASTA"
  fi
  echo "versão do código: $(git -C "$PASTA" log -1 --format='%h %cd' --date=short)"
}

ip_publico() {
  curl -4 -fsS --max-time 10 https://api.ipify.org 2>/dev/null \
    || curl -4 -fsS --max-time 10 https://ifconfig.me 2>/dev/null \
    || hostname -I | awk '{print $1}'
}

# Lê um valor já gravado no .env (ou vazio).
do_env() { [ -f "$1" ] && sed -n "s/^$2=//p" "$1" | tail -n 1 || true; }

pergunta() { # pergunta TEXTO VARIAVEL [secreta]
  local resposta=""
  if (: </dev/tty) 2>/dev/null; then
    if [ "${3:-}" = secreta ]; then
      read -r -s -p "$1" resposta </dev/tty || true
      echo >/dev/tty
    else
      read -r -p "$1" resposta </dev/tty || true
    fi
  fi
  printf -v "$2" '%s' "$resposta"
}

# Sem e-mail configurado, o cadastro por código não funciona: a zona passa a aceitar cadastro e entrada só com
# conta e senha (CINZAS_AUTH=password), até o e-mail ser configurado com RECONFIGURAR=1.
sem_email_sem_senha() {
  local env="$1"
  if [ "$(do_env "$env" CINZAS_EMAIL)" = arquivo ]; then
    if [ -z "$(do_env "$env" CINZAS_AUTH)" ]; then echo "CINZAS_AUTH=password" >>"$env"; fi
    echo "cadastro: só conta e senha, sem código por e-mail (sem recuperar senha)"
  else
    sed -i '/^CINZAS_AUTH=password$/d' "$env"
  fi
}

arquivo_env() {
  local env="$PASTA/deploy/.env"
  if [ -f "$env" ] && [ "${RECONFIGURAR:-}" != 1 ]; then
    say "deploy/.env já existe: mantido (RECONFIGURAR=1 para refazer)"
    if [ -n "${DOMINIO:-}" ] && [ "$DOMINIO" != "$(do_env "$env" DOMINIO)" ]; then
      sed -i "s/^DOMINIO=.*/DOMINIO=$DOMINIO/" "$env"
      echo "DOMINIO trocado para $DOMINIO"
    fi
    sem_email_sem_senha "$env"
    return 0
  fi
  say "Configurando deploy/.env"
  local dominio segredo gmail senha
  dominio="${DOMINIO:-$(do_env "$env" DOMINIO)}"
  if [ -z "$dominio" ]; then
    local ip
    ip="$(ip_publico)"
    [ -n "$ip" ] || falha "não achei o IP público desta máquina; rode de novo com DOMINIO=seu.dominio"
    dominio="$(echo "$ip" | tr . -).sslip.io"
  fi
  segredo="$(do_env "$env" CINZAS_TOKEN_SECRET)"
  [ "${#segredo}" -ge 32 ] || segredo="$(openssl rand -hex 32)"

  echo "Os códigos de cadastro saem por e-mail. Com um Gmail: ligue a verificação em duas etapas e crie uma"
  echo "senha de app em https://myaccount.google.com/apppasswords (16 letras)."
  pergunta "Gmail que vai mandar os códigos (Enter = configurar depois): " gmail
  senha=""
  if [ -n "$gmail" ]; then
    pergunta "Senha de app desse Gmail (não aparece ao digitar): " senha secreta
    senha="${senha// /}"
    [ -n "$senha" ] || falha "sem a senha de app o e-mail não sai; rode de novo"
  fi

  umask 077
  {
    echo "DOMINIO=$dominio"
    echo "CINZAS_TOKEN_SECRET=$segredo"
    if [ -n "$gmail" ]; then
      echo "CINZAS_EMAIL=smtp"
      echo "CINZAS_SMTP_HOST=smtp.gmail.com"
      echo "CINZAS_SMTP_PORT=587"
      echo "CINZAS_SMTP_USER=$gmail"
      echo "CINZAS_SMTP_PASS=$senha"
      echo "CINZAS_SMTP_FROM=Cinzas do Meridiano <$gmail>"
    else
      # sem SMTP: os códigos ficam em arquivo dentro do volume (ninguém os recebe) até rodar com RECONFIGURAR=1
      echo "CINZAS_EMAIL=arquivo"
    fi
  } >"$env"
  chmod 600 "$env"
  sem_email_sem_senha "$env"
  echo "DOMINIO=$dominio"
  [ -n "$gmail" ] && echo "e-mail: $gmail pelo smtp.gmail.com:587" || echo "e-mail: NÃO configurado (cadastro novo não recebe código)"
}

subir() {
  say "Subindo o jogo (a primeira vez constrói a imagem: alguns minutos)"
  cd "$PASTA/deploy"
  docker compose config --quiet
  docker compose up -d --build --wait </dev/null
  docker compose ps
}

conferir() {
  local dominio
  dominio="$(do_env "$PASTA/deploy/.env" DOMINIO)"
  say "Conferindo https://$dominio (o certificado pode levar até ~2 min na primeira vez)"
  local i
  for i in $(seq 1 24); do
    if curl -fsS --max-time 10 "https://$dominio/contas/saude" >/dev/null 2>&1; then
      echo "OK: https://$dominio/contas/saude respondeu pela internet, com certificado válido."
      if [ "$(do_env "$PASTA/deploy/.env" CINZAS_EMAIL)" = smtp ]; then
        (cd "$PASTA/deploy" && docker compose exec -T contas node -e "require('net').connect(587,'smtp.gmail.com').setTimeout(5000,function(){console.log('e-mail: porta 587 sem resposta (bloqueada no provedor?)');this.destroy()}).on('connect',function(){console.log('e-mail: porta 587 aberta');this.end()}).on('error',e=>console.log('e-mail: falhou:',e.message))" </dev/null) || true
      fi
      cat <<FIM

PRONTO. No cliente do jogo, tela Entrar, campo Servidor:  wss://$dominio
Página do jogo: https://$dominio/

Conta de administrador: crie a conta pelo cliente e depois rode aqui:
  cd $PASTA/deploy && docker compose exec servidor npm run conta -- --conta NOME_DA_CONTA --papel admin
Atualizar o jogo no futuro: bash $PASTA/deploy/instalar-vps.sh
FIM
      return 0
    fi
    sleep 5
  done
  cat <<FIM

O jogo subiu, mas https://$dominio ainda não respondeu pela internet. Confira:
  - o painel do provedor tem firewall? libere as portas 80 e 443 lá também;
  - o DNS: getent hosts $dominio  (tem que mostrar o IP desta máquina);
  - o certificado: cd $PASTA/deploy && docker compose logs --tail 40 proxy
Depois de corrigir: cd $PASTA/deploy && docker compose restart proxy
FIM
  return 1
}

main() {
  [ "$(id -u)" = 0 ] || falha "rode como root (ou com sudo)"
  # shellcheck disable=SC1091
  . /etc/os-release
  case "${ID:-}" in ubuntu|debian) ;; *) falha "este instalador é para Ubuntu ou Debian (achei: ${PRETTY_NAME:-?})" ;; esac
  say "Pacotes básicos"
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq </dev/null
  apt-get install -y -qq git curl openssl ufw ca-certificates </dev/null >/dev/null
  firewall
  docker_instalado
  codigo
  arquivo_env
  subir
  conferir
}

[ "${CINZAS_INSTALAR_TESTE:-}" = 1 ] || main "$@"
