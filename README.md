# DSH rodando dentro do celular

Este projeto instala o DeepSeek Harness (DSH) Web dentro de um celular
Android, sem depender de computador ligado e sem root. O DSH roda em um
Debian ARM64 dentro do Termux, com Node.js 24 e a versão 0.3.0-rc.4 do DSH.
A interface abre no navegador do próprio aparelho em `http://127.0.0.1:3080`.

Testado em um Moto G52 (Android 13, ARM64) em 24/12/2026 com Termux 0.118.3
do F-Droid.

## Como funciona

- O Termux instala um Debian pequeno com `proot-distro`, sem permissão de root.
- Dentro do Debian entram o Node.js v24.23.0 para Linux ARM64 e o DSH
  0.3.0-rc.4 pelo npm.
- O DSH Web escuta em `127.0.0.1:3079`.
- Um proxy local em Node escuta em `127.0.0.1:3080`, cuida sozinho da sessão
  com o token do DSH e remove a marca `sec-fetch-site: cross-site` que o
  Chrome coloca quando a página é aberta a partir de outro aplicativo. Sem
  esse ajuste, o DSH responde `forbidden`.
- O atalho `~/bin/dsh-celular` sobe tudo, espera o proxy ficar pronto e abre a
  página no navegador.

## Requisitos

- Celular Android 13 ou superior, ARM64.
- Internet para a instalação e para falar com o provedor de modelo.
- Termux instalado a partir do F-Droid ou do GitHub. Não use o Termux antigo
  da Play Store.
- Não é preciso instalar o Termux:API.
- Mais ou menos 1,5 GB de espaço livre.
- Não precisa de root.

## Instalação

1. Instale o Termux pelo F-Droid: `https://f-droid.org/packages/com.termux/`.
   Se o celular pedir, libere a instalação de aplicativos desconhecidos para
   o navegador ou para o F-Droid.
2. Abra o Termux e rode os dois comandos abaixo, um depois do outro:

   ```bash
   curl -fsSL https://raw.githubusercontent.com/markus-aiassistant-gustassou/dsh-no-celular/main/instalar-termux.sh -o ~/instalar-termux.sh
   bash ~/instalar-termux.sh
   ```

   A instalação baixa o Debian, o Node.js e o DSH. Demora alguns minutos e
   precisa de internet; não feche o Termux nem deixe a tela apagar durante
   essa etapa.
3. Quando aparecer `Pronto`, rode:

   ```bash
   ~/bin/dsh-celular
   ```

   O navegador abre `http://127.0.0.1:3080`. Na primeira vez, o DSH pede para
   entrar na conta DeepSeek ou adicionar uma chave de API. Em **Faça login**, o
   DSH abre outra aba do navegador para você entrar na sua conta DeepSeek; em
   **Adicionar chave API**, você escolhe o provedor e cola a chave.

## Uso diário

- Abrir o DSH: abra o Termux e rode `~/bin/dsh-celular`.
- Se o navegador não abrir sozinho, abra o Chrome e digite
  `http://127.0.0.1:3080`.
- Parar o DSH: rode `~/bin/dsh-celular parar`.
- O Termux precisa continuar vivo em segundo plano. Para isso, libere o
  Termux da economia de bateria nas configurações do Android e mantenha a
  notificação dele. Se o Android encerrar o Termux, rode `~/bin/dsh-celular`
  de novo.

## Copiar o perfil do computador

O perfil do computador (plugins, skills, ajustes, aprendizados e chaves dos
provedores) pode ser aplicado ao DSH do celular com um arquivo `.tar.gz`
privado, entregue à parte e fora deste repositório. Depois de baixar o arquivo
para o celular:

```bash
curl -fsSL https://raw.githubusercontent.com/markus-aiassistant-gustassou/dsh-no-celular/main/aplicar-perfil.sh -o ~/aplicar-perfil.sh
bash ~/aplicar-perfil.sh ~/storage/downloads/DSH/dsh-perfil-pc-para-xiaomi.tar.gz
```

O script para o DSH, guarda um backup do perfil atual em
`/root/backups/antes-do-perfil-pc-<data>.tar.gz` dentro do Debian e aplica o
perfil. As mesmas pastas de plugins e skills do computador são recriadas no
Debian do celular; as conversas antigas e os controles do Windows não são
levados.

## O que fica diferente do computador

- As conversas antigas não são copiadas.
- O perfil, as sessões e os trabalhos ficam dentro do Debian instalado no
  Termux, na pasta `/root` do Debian. Para trabalhar com arquivos do celular,
  será preciso expor a pasta compartilhada numa etapa posterior.
- O app DSH Android continua apontando para o computador. Por enquanto, o DSH
  local é usado pelo navegador. Ligar o app a ele fica para uma etapa
  posterior.
- O proxy escuta só em `127.0.0.1`. Qualquer aplicativo do próprio celular
  consegue alcançar esse endereço, então não exponha a porta 3080 para a rede.

## Arquivos

| Arquivo | Papel |
|---|---|
| `instalar-termux.sh` | Prepara o Termux, baixa os demais arquivos, instala o Debian e chama a instalação interna |
| `instalar-debian.sh` | Instala Node.js v24.23.0 e DSH 0.3.0-rc.4 dentro do Debian |
| `dsh-local-proxy.js` | Proxy local em `127.0.0.1:3080` que cuida da sessão e do cross-site |
| `dsh-celular-run.sh` | Sobe o DSH em 3079, espera o token e inicia o proxy |
| `dsh-celular` | Atalho do Termux para iniciar, abrir o navegador ou parar |
| `aplicar-perfil.sh` | Aplica no Debian um arquivo de perfil vindo do computador, com backup antes |

## Problemas comuns

- **Página diz `forbidden`**: confira se está usando o atalho novo
  (`~/bin/dsh-celular`), que passa pelo proxy. Rode `~/bin/dsh-celular parar`
  e depois `~/bin/dsh-celular` de novo.
- **Não abriu o navegador**: abra o Chrome e digite `http://127.0.0.1:3080`.
- **Não consegui iniciar o DSH**: rode `~/bin/dsh-celular parar`, depois
  `~/bin/dsh-celular` de novo e veja as últimas linhas de `~/dsh-web.log` e
  `~/dsh-proxy.log`.
- **Parou sozinho depois de trocar de aplicativo**: libere o Termux da
  economia de bateria. O `termux-wake-lock` do atalho segura a CPU enquanto o
  servidor está de pé.
