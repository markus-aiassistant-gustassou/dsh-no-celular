---
name: sincronizar-dsh-celular
description: Use quando o usuário pedir para sincronizar este DSH do celular com o computador, atualizar o perfil do celular a partir do PC, enviar mudanças do celular para o PC, consultar o estado da sincronização ou quando perguntar como usar o atalho dsh-sincronizar. Diz exatamente qual comando rodar no Termux e o que conferir, sem aplicar o perfil por dentro da sessão atual.
---

# Sincronizar este DSH com o computador

Esta é a skill local do DSH que roda dentro do celular. O DSH do computador tem uma skill de mesmo nome, com a versão de lá. Esta versão fica em `/root/.dsh/skills/sincronizar-dsh-celular/SKILL.md`, é local do celular e não é copiada para o PC.

## Regra de ouro

O atalho `dsh-sincronizar` roda no Termux, fora do Debian e fora desta sessão. Ele para o DSH local, faz backup, aplica o pacote, confere o perfil e inicia o DSH de novo.

Nesta sessão do DSH do celular:

1. Não rode `apply-phone`, `export-phone`, `apply-pc` nem `export-pc` do motor de sincronização.
2. Não pare nem reinicie o DSH por conta própria.
3. Não copie perfil, `AGENTS.md`, `package.json` nem pastas de plugins à mão.
4. Não execute `dsh-sincronizar` pelo bash de dentro do Debian; ele é um atalho do Termux.
5. Use o bash só para leituras permitidas: `test -f`, `stat`, `ls` e `node /root/.dsh-sync/sync-engine.mjs status`.
6. Nunca leia nem mostre o conteúdo de `bridge.env`, `.credentials.yaml`, pacotes `.tar.gz` ou tokens. Se precisar citar, diga apenas se o arquivo existe e qual é a permissão.
7. Não use os controles do Moto G52 nem `dsh-phone-remote` para tentar controlar este aparelho.

## Comandos do Termux

No Termux, o atalho curto é `dsh-sincronizar`. `~/bin/dsh-sincronizar` é o mesmo comando.

1. Atualizar o celular com o PC: `dsh-sincronizar`. Ele procura o pacote mais novo na ponte do PC ou em `~/storage/downloads/DSH`, faz backup, aplica o perfil e reinicia o DSH local. Demora alguns minutos. Se o pacote veio pelo chat, toque em Baixar antes; se a ponte estiver funcionando, o download pelo chat não é obrigatório. O atalho apaga os pacotes de perfil baixados depois de aplicar.
2. Enviar mudanças do celular para o PC: `dsh-sincronizar enviar`. Ele gera o pacote do celular, reinicia o DSH local e tenta enviar pela ponte. Pode demorar alguns minutos. Depois o usuário precisa pedir no chat do PC: “pega as mudanças do celular”.
3. Ver o estado: `dsh-sincronizar status`.
4. Aplicar um arquivo específico, só se necessário: `dsh-sincronizar aplicar ~/storage/downloads/DSH/NOME.tar.gz`.

## Como responder a cada pedido

### “Sincroniza”, “atualiza do PC”, “me ajuda a atualizar”

1. Faça a leitura de estado primeiro: `node /root/.dsh-sync/sync-engine.mjs status`.
2. Se o motor não existir, é a primeira vez; use a seção Primeira vez.
3. Se o motor existir, responda curto: “Abra o Termux e rode `dsh-sincronizar`. Ele para o DSH local, faz backup e aplica o pacote mais novo; depois reinicia o DSH sozinho. Demora alguns minutos e esta conversa pode piscar ou reconectar. Se o pacote veio pelo chat, toque em Baixar antes.”
4. Diga que, no fim, deve aparecer `== Resultado ==`, com arquivos atualizados, conflitos e backup. Se aparecer erro, peça um print do fim da tela e não mande ele consertar à mão.

### “Como envio minhas mudanças para o PC?”

1. Leia o estado com `node /root/.dsh-sync/sync-engine.mjs status`.
2. Diga: “Abra o Termux e rode `dsh-sincronizar enviar`. Ele gera o pacote do celular, reinicia o DSH local e envia pela ponte. Demora alguns minutos. Quando terminar, me avise aqui e vá ao chat do PC pedir: pega as mudanças do celular.”
3. Se o atalho disser que a ponte não respondeu e salvou em `~/storage/downloads/DSH/dsh-perfil-celular-para-pc.tar.gz`, avise o caminho e diga que o envio manual pode ser combinado no chat do PC; não tente enviar por conta própria.

### “Como está a sincronização?”, “status”

1. Rode `node /root/.dsh-sync/sync-engine.mjs status` e resuma em duas ou três linhas: revisão curta com os 8 primeiros caracteres, data e hora da última aplicação, conflitos e backups. Não cole o JSON cru.
2. Verifique se o atalho existe com `test -f /data/data/com.termux/files/home/bin/dsh-sincronizar` e se a ponte está configurada com `test -f /data/data/com.termux/files/home/.dsh-sync/bridge.env`. Informe “atalho instalado” ou “atalho ausente” e “ponte configurada” ou “ponte ainda não configurada”; não leia o conteúdo.
3. Conflitos ficam em `/root/.dsh-sync/conflicts/`. Diga que são versões guardadas dos dois lados e que nada foi perdido; não apague nem edite.

### “Deu erro”, “não encontrou o pacote”, “travou”

1. Não rode o motor para aplicar, não reinicie o DSH e não mexa em arquivo.
2. Confira só leitura: se `/root/.dsh-sync/sync-engine.mjs` existe, se o atalho existe e se existe a pasta `/data/data/com.termux/files/home/storage/downloads/DSH`.
3. Oriente assim: se não achou pacote, tente de novo com o PC ligado e o Tailscale do celular ligado; se o pacote veio pelo chat, toque em Baixar no arquivo e rode `dsh-sincronizar`; se continuar falhando, peça um print da última tela e traga o erro para a conversa.
4. Se a aplicação falhou, o DSH ficou parado de propósito. O backup está em `/root/backups/` dentro do Debian. Peça print e aguarde orientação; não tente restaurar por conta própria.

### Primeira vez, quando o motor não existe

Se `/root/.dsh-sync/sync-engine.mjs` não existir:

1. No chat do PC, peça “sincroniza o DSH do celular” e toque em Baixar no arquivo.
2. No Termux, rode uma linha por vez:

```bash
curl -fsSL https://raw.githubusercontent.com/markus-aiassistant-gustassou/dsh-no-celular/main/sincronizar-perfil.sh -o ~/bin/dsh-sincronizar
chmod +x ~/bin/dsh-sincronizar
ln -sfn ~/bin/dsh-sincronizar "$PREFIX/bin/dsh-sincronizar"
dsh-sincronizar
```

3. O atalho instala o motor e configura a ponte no Termux.

## O que entra e o que não entra

Entram: perfil web, plugins locais ligados por link, skills, regras gerais do `AGENTS.md`, dados dos plugins, credenciais de provedores e ferramentas e a configuração do motor.

Não entram: conversas, sessões, anexos, backups, caches locais, controles do Windows, MCP REA, pastas grandes de estudo e os trechos do `AGENTS.md` que são próprios do celular.

Conflitos de dados ou configuração não são sobrescritos em silêncio: ficam duas cópias guardadas e o resumo mostra a quantidade.

## Frases prontas

1. Se o usuário disser “sincroniza” ou “atualiza”: responda com o comando `dsh-sincronizar` do Termux e o aviso de que o DSH local reinicia. Se o pacote veio pelo chat, lembre de tocar em Baixar.
2. Se disser “manda para o PC” ou “envia”: responda com `dsh-sincronizar enviar` e depois peça para ele avisar no chat do PC “pega as mudanças do celular”.
3. Se disser “como está?”: rode o status e resuma em duas ou três linhas.
4. Se disser “não sei o comando”: entregue o comando exato em um bloco de código, um passo por vez.

Nunca diga que a sincronização foi feita só porque o status foi lido. Só diga que deu certo quando o usuário mostrar a saída do Termux com `== Resultado ==`.
