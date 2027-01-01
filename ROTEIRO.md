# Roteiro do Fiolift

Plano das etapas do app. Atualizado ao fim de cada etapa. A ordem e o escopo de cada etapa são revistos antes de ela começar.

## Concluído

Uma linha por etapa (nome e PR); o detalhe de cada uma está em `ROTEIRO-concluido.md`.

- Fundação.
- Exercícios.
- Treinos.
- Sessão.
- Início.
- Histórico.
- S2 — Detalhe somente leitura de uma sessão concluída (PR #14).
- S3-A — Sua semana e marcação manual (PR #16).
- S3-B — Programação semanal (PR #17).
- Correções da auditoria (PR #18).
- S4-A — Tela Treinos no visual do protótipo (PR #19).
- Testes de interface mais rápidos e app somente escuro (PR #20).
- Correções da vistoria (PR #21).
- Início e Treinos no modelo final aprovado (PR #22).
- Treino em andamento no modelo final aprovado (PR #23).
- S4-B — Tela Exercícios no modelo final aprovado (PR #24).
- S4-D — Criar e editar treino no modelo novo e tipos de série (PR #25).
- S4-E — Acabamento do Início e Treinos (PR #28).
- Correções da revisão (PR #29).
- S4-G — Acabamento visual, o app igual ao protótipo (PR #30).
- S4-F — Descanso (PR #31).
- Campos de série: toque na borda (PR #32).
- CI mais rápido (PR #33).
- CI: primeiro teste de cada parte num simulador frio (PR #34).
- Lista de exercícios (PR #35).
- Lista de exercícios, parte 2 (PR #36).
- Visual novo (PR #38).
- Detalhe do exercício e Mapa dos músculos (PR #40).
- S4-C — Exercícios próprios (PR #41).
- Lista base de exercícios (PR #42).
- Ajustar o treino na hora, parte 1 — Substituir exercício e músculos à mostra (PR #43).
- S5 — Histórico completo, parte 1 (PR #44).
- Ajustar o treino na hora — parte 2: mover o treino de hoje para outro dia, atualizar o treino planejado ao concluir, deslizar a série, ordenar segurando, regiões dos músculos e "+N" dos grupos (PR #45).
- S5 — Histórico completo, parte 2: corrigir e apagar um treino concluído, filtro por treino, calendário com Mês e Ano, dia com treino que abre o treino, meses anteriores e "Desde o começo" (PR #47).
- Rodada 1A — Base firme: testes, nome Fiolift, bundle ID e toque duplo (PR #48).
- Rodada 1B-1 — Xcode 27.3 e iOS 27.2 no CI (com um job no iOS 26.5), medida da rolagem, registro dos toques e comparação automática das telas (PR #49).
- Rodada 1B-2 — todos os tamanhos de iPhone, iPhone Duo, ícone do app em 4 cores e o F dentro do app (PR #50).
- Rodada 1C — notas do exercício e do treino, bi-set e tri-set, descanso por série, drop set e rest-pause, "sem timer" por padrão e o "OK" do teclado desenhado pelo app (V10, PR #51).
- Correções da revisão de 31/12, PR 1 de 2 — telas e comportamento, e o CI do main que não repete o do PR (PR #52).

## Próximas etapas

Ordem aprovada pelo dono em 21/12: 10 rodadas até o TestFlight, nesta sequência. O protótipo de todas já está aprovado. O app é lançado grátis para todos, e a assinatura chega depois, na primeira atualização (decisão do dono, 21/12). Cada rodada começa com /clear na mesma conversa do Code. Sem recursos sociais.

Regras de todas as rodadas:
- Banco: nada foi distribuído ainda. As mudanças de banco até o TestFlight ficam numa versão nova só (V10), que cresce de rodada em rodada, com o teste de migração da V9 e o de congelamento atualizados. No primeiro envio ao TestFlight, a V10 congela.
- Ids estáveis em tudo o que é novo. A data da última mudança e a marca de exclusão entram na rodada 8, com todos os modelos prontos.
- Cada rodada fecha os Acabamentos das telas em que mexe.
- Esforço extra no Code em todas as rodadas (dono, 22/12). As rodadas de dados, conta e segurança ganham uma segunda revisão, feita por um agente que não escreveu o código.
- O treino em andamento é liso (dono, 23/12): nenhum aviso, pergunta ou sugestão no caminho de quem está treinando. O que precisa de resposta é perguntado antes ou depois do treino.
- Numa rodada que mexe no banco e nas telas, o banco vai primeiro, sozinho, com o CI completo verde, e só depois as telas (na 1C, mudar os dois juntos foi o que mais custou).
- A última revisão do app inteiro, antes do lançamento, é feita no esforço máximo (dono, 31/12). A de 31/12 já foi feita.

### Rodada 2 — Recordes e progresso

- Skills e plugins (o dono instala antes da etapa): swift-charts.
- Recordes pessoais e 1RM estimado, com o aviso de recorde na hora, durante o treino; os 3 recordes recentes do Histórico e os recordes de cada treino da lista.
- O 1RM estimado e a lista de recordes entram no detalhe do exercício (o gráfico ganha a métrica 1RM).
- Nos 4 exercícios Graviton o kg é a ajuda da máquina: o recorde é com menos kg, como a melhor série do detalhe (decisão do dono).
- São 3 PRs: primeiro, recordes e progresso; depois, as mudanças do treino; por fim, o resumo e o Histórico (os dois últimos no fim desta lista).
- M6 — Recordes pessoais comemorados e cartão do treino para os Stories.
- M8 — Resumo da semana e do mês com mapa do corpo: as séries válidas e de falha por grupo principal, semana contra semana, sem pontuar músculos secundários. Reaproveita o boneco do detalhe do exercício.
- M17 — Gráfico do peso do corpo com a linha da meta e o ritmo por semana. Para quem é novo, a meta de peso começa vazia ("Definir", sem a linha no gráfico) e o ritmo só aparece com 3 registros.
- Apagar um registro de peso errado, com confirmação (hoje só dá para mudar o de hoje, e um peso errado de outro dia fica para sempre).
- Os recordes recentes do Histórico abrem o detalhe do exercício.
- M5 — Aviso de estagnação no detalhe do exercício ("Parado há N treinos"). A sugestão de carga saiu do plano (dono, 23/12).
- Tela Recordes: últimos 30 dias e antes, com filtro por músculo.
- Barras do volume do Histórico que abrem os treinos daquela semana (ou do dia, nos 7 dias), com um valor só (dono, 23/12): o da barra mais recente com treino ou, ao tocar em outra, o dela. A barra do valor é a azul, e o valor nunca cai em cima da barra do lado.
- Mapa dos músculos com a média de séries por semana.
- Adesivos do treino para os Stories, com permissão só para adicionar às Fotos (aprovada em 10/12). O botão do Instagram fica escondido até existir o App ID da Meta.
- No detalhe do exercício, a ordem é Evolução, Recordes, Músculos e Histórico.
- Voltar redondo de vidro, de 44 pt, em todas as telas (a barra de navegação do iOS 26).
- Aquecimento automático (aprovado em 22/12): no ⋯ do exercício, no editor e no treino em andamento, "Criar aquecimento" calcula 1, 2 ou 3 séries leves a partir da carga da série válida e mostra antes de pôr; se já houver aquecimento ou preparatória, "Refazer aquecimento" troca.
  - Percentuais: 1 série = 60 % × 6 a 8; 2 = 50 % × 8 a 10 e 75 % × 3 a 5; 3 = 40 % × 8 a 10, 60 % × 5 a 6 e 80 % × 2 a 3. Com 2 ou 3, a última é Preparatória. Começa em 3 com 60 kg ou mais, senão em 2.
  - Arredonda para o que existe: barra de 2,5 em 2,5 kg e nunca abaixo de 20 (a barra vazia); halter de 1 em 1 até 10 e depois de 2 em 2; máquina e polia de 5 em 5. Cargas iguais viram uma; nada igual ou acima da carga válida.
  - Só em exercício com carga em kg; no treino, só antes da primeira série feita, com as séries já preenchidas. Ao concluir, o "Atualizar o treino?" oferece guardar o aquecimento, e as séries novas na frente não podem virar "carga nova" nas outras (usar a ligação de cada série com a do plano, com teste).
- Parte da revisão de design de 21/12: nomes dos exercícios sem o equipamento no Histórico; distância dos títulos com link; unidade perto do número.
- 2º PR — Mudanças do treino (aprovadas pelo dono em 23/12, 30/12 e 31/12):
  - Os exercícios ficam todos abertos no treino em andamento, como hoje (dono, 29/12: saiu a ideia de um exercício aberto por vez).
  - Sai o pedido "Avisar quando o descanso acabar?" depois da 1ª série. O app oferece uma vez só, fora do treino, quando a pessoa escolhe um tempo de descanso ao montar o treino. "Sem timer" não pergunta, e quem já respondeu não é perguntado de novo.
  - Aumentar o peso numa série válida, de falha ou rest-pause leva as válidas, de falha e rest-pause de baixo para o mesmo peso, no treino e no editor. Não mudam: as já feitas, as que já estavam mais pesadas e, no treino, as digitadas à mão. Ao baixar, nenhuma de baixo fica acima. Aquecimento e preparatória só puxam as do mesmo tipo que tinham a mesma carga; drop set não entra. Mudança do dono em 29/12: o peso que passa para as séries de baixo vale só entre séries do mesmo tipo.
  - Editor do treino com todos os exercícios abertos, como hoje, uma seta que fecha um (dono, 29/12), e "Iniciar" sempre à vista.
  - O movimento ao marcar a série (dono, 29/12). A troca de tela fica a do próprio iOS: só conferir que nenhuma tela desliga a animação do sistema.
  - Os mesmos nomes de músculos nos filtros de Recordes, no Novo exercício e nas etiquetas dos treinos (Costas, Posteriores e Glúteos).
  - Fora da ordem: marcar uma série de outro exercício faz dele o exercício da vez, até ele acabar. O destaque, "Exercício 1 de 4" e "Próxima" seguem o da vez. Tem de estar pronto antes da rodada 3, porque a tela bloqueada marca a série da vez.
  - Séries digitadas sem o ✓: ao concluir, a linha já marcada "Salvar também as 2 que você preencheu", com o exercício e os números das séries. Vale o que foi digitado à mão; não valem a carga que desceu sozinha, a série copiada nem o aquecimento automático. As preenchidas passam pelo mesmo caminho do ✓. O aviso das outras fica antes dos números.
  - Texto em cima do vidro: a explicação das folhas mais clara e um tom escuro no vidro da barra do descanso; mínimo de 4,5:1, medido com um botão branco atrás.
  - Barra do descanso: tempo em 26 e "Descanso" e "Próxima série" em 12; botões com 44 de toque.
  - "Ordenar exercícios" no ⋯ do treino, arrastando pelo ≡, só naquele treino. O bi-set que deixa de ser vizinho se desfaz, com aviso, como no editor.
  - Remover um exercício do treino mostra "Desfazer" por 5 s e devolve tudo no lugar, inclusive o descanso que ele tinha começado. Com série feita, continua perguntando antes.
  - Treino esquecido e marcado no dia seguinte: o horário sugerido para o fim é o da última série antes da pausa longa (mais de 3 horas), e não o da série marcada depois.
  - "Atualizar o treino": a série a mais entra no plano no lugar em que foi feita, e não sempre no fim.
- 3º PR — Resumo e Histórico:
  - Resumo ao concluir, sempre: tempo, kg, séries, comparação com o último treino igual, boneco, recordes e compartilhar. O cartão "Concluído" do Início mostra os números, "Ver resumo", "Outro treino" e o próximo treino.
  - Uma folha só ao concluir: "Diferente do planejado" e "Atualizar o treino" ficam dentro do resumo; no treino livre, "Salvar em Meus treinos". Fechar sem tocar não muda nada, e o "Ver resumo" do Início oferece de novo até começar outro treino.
  - Histórico em duas partes, Evolução e Treinos, abrindo na Evolução.
  - O gráfico de volume conta todos os dias do período: a soma das barras é igual ao volume do resumo.

### Rodada 3 — Treino fora do app: tela bloqueada, Ilha Dinâmica (Live Activity) e widgets (M1 e M2)

- Skills e plugins (o dono instala antes da etapa): activitykit e app-intents.
- Descanso, série atual e botões para usar sem abrir o app. Tocar no aviso do fim do descanso abre o treino direto (hoje o app só abre onde estava).
- Instalar o plugin context7 no Code antes de começar esta etapa.
- Tirar da Central de Notificações o aviso do fim do descanso que já foi entregue, quando o descanso acaba com o app aberto.
- O aviso do fim do descanso é "sensível ao tempo", para passar pelo modo Foco (pede uma capacidade nova do app).
- O banco continua com a proteção de arquivo padrão do iOS (ver Decisões), porque esta etapa grava séries com o iPhone bloqueado.
- Na tela bloqueada e na Ilha aberta, ajustar também a carga, e não só as repetições, com desfazer. Vale para o treino iniciado no app ou no widget.
- Siri, Busca do iPhone e botão de Ação: "Iniciar treino", "Continuar treino" e "Treino livre", com as mesmas peças (App Intents) dos botões do widget. O simulador não roda os atalhos: conferir no TestFlight.
- M2 — Widgets na tela inicial e na tela bloqueada (faz parte desta etapa):
  - Skills e plugins (o dono instala antes da etapa): widgetkit e app-intents.
  - Widget em que dá para mexer: iniciar o treino de hoje, mudar carga e repetições, marcar a série, desfazer a última, cancelar antes da primeira série e "Concluir treino" depois da última. O treino vazio abre o app na lista de exercícios. O widget aceita o modo transparente da Tela de Início.
  - O treino feito pelo widget é salvo exatamente como o feito no app: um treino só, a mesma função para iniciar, marcar e concluir, o banco num contêiner compartilhado (App Group), e o app lê o que o widget mudou (histórico do SwiftData), sem dados velhos nem séries repetidas. Botões agem uma vez só. Concluir antes da última série e escrever notas ficam no app.
  - O widget do treino tem 3 tamanhos (162×162, 342×162 e 342×358) e os casos: treino de hoje, descanso, treino vazio, sem treinos, cardio em andamento e fora da conta (o "sem assinatura" entra com a assinatura). Na tela bloqueada, depois da última série, "Concluir treino" e desfazer. Concluído fora do app, a comemoração do recorde e o "Atualizar o treino?" esperam o app abrir.
  - Ficam para depois do lançamento: widgets de descanso, peso e recordes, e o tamanho extra grande.
  - Testes: iniciar e marcar 3 séries pelo widget com o app fechado e ver as 3 no app; fechar o app à força no meio; reiniciar o iPhone; passar da meia-noite; app aberto ao mesmo tempo; cancelar antes da primeira série não deixa treino vazio no histórico.

### Rodada 4 — Ajustes e personalização (S7)

- Skills e plugins (o dono instala antes da etapa): usernotifications e healthkit.
- Perfil (peso, altura e meta de calorias pela calculadora); Treino (meta por semana, primeiro dia da semana, descanso padrão, aviso do fim do descanso, som ou só vibrar, vibrar, tela acesa, aquecimento nas estatísticas e lembrete de treino); Apple Saúde; Seus dados; Fale com a gente; Sobre e ajuda; Zona de perigo (apagar tudo, com confirmação dupla).
- Apple Saúde: gravar o treino como treino de força e ler o peso. (A antiga M10 era a mesma coisa e saiu.)
- Sem "Unidades e idioma": o app lança só com kg (decisão do dono de 07/12), e a linha do idioma volta quando o app tiver um segundo idioma. O `pt_BR` fixo (hoje em 8 arquivos) passa a ficar num lugar só do código.
- Aparência: a pessoa escolhe a cor de destaque (rosa, vermelho, amarelo, verde e outras); tudo o que hoje é azul segue a cor escolhida, inclusive o boneco dos músculos. Protótipo antes, cuidando do contraste de cada cor em cada uso e da confusão com o amarelo do aquecimento e do recorde e com o vermelho da falha (decisão do dono, 23/11).
- Fale com a gente: enviar feedback e "Seja um influenciador", pelo app de e-mail do iPhone, para um e-mail só do app (nunca um e-mail pessoal). O endereço fica num lugar só do código, com um texto provisório, até o dono comprar o domínio. O mesmo e-mail serve para o suporte da App Store e a política de privacidade.
- Os Ajustes ficam numa tela só, com tudo direto; cada escolha vale e aparece na hora do toque, e "Pronto" só fecha (dono, 23/12).
- Lembrete de treino: vem com os dias de treino da pessoa marcados. Ela marca outros ou desmarca todos, sem aviso; enquanto não mexe, os dias acompanham a Programação. Quem já treinou no dia não recebe.
- Treino em sequência (A, B, C), à escolha, no lugar dos dias da semana: o Início mostra o próximo da fila em qualquer dia. No banco (V10): o modo, a fila, a posição e os dias do lembrete.
- Início sem repetir: "Falta 1 para fechar a semana" e as semanas seguidas no lugar de "3 de 4 treinos"; de fábrica, Sequência no lugar da Altura no resumo rápido (quem já escolheu continua com os seus). O boneco dos músculos aparece só no treino de hoje do Início.
- Meus treinos em linhas de largura inteira, com "Última vez"; "Criar treino" com 3 caminhos (Treino novo, Planos prontos e Treino livre); Treinos recentes sai da aba.
- Quem treina num dia sem treino programado vê o treino feito no Início, no lugar de "Descanso hoje", com "Escolher outro" e "Treino livre".
- Personalização: ícone do app (Escuro, Sombra, Claro e Noite), cor do treino, primeiro dia da semana, "Última vez" (qualquer treino ou o mesmo treino), Minha academia, Editar Início e Editar Evolução no alto das telas, com a ordem arrastando pelo ≡.
- Meta por semana igual à programação ou um número escolhido (1 a 7), também pelo cartão da Programação semanal.
- Treino sem exercícios: "Adicionar exercícios" no lugar de iniciar, no Início, na aba Treinos e no "Escolher treino".
- "Meta de calorias" no lugar de "Calcular TMB". Sem peso ou altura, a calculadora diz o que falta e abre o campo, sem supor 80 kg e 180 cm.
- A etiqueta "PADRÃO" dos tempos de descanso acompanha o "Descanso padrão", que de fábrica é "Sem timer" (dono, 29/12). Até lá ela fica em 1:30.
- Volume do som do descanso (aprovado em 22/12): Baixo, Normal ou Alto. O iOS não deixa mudar o volume de um aviso, então cada som vai gravado em 3 volumes; com o app aberto, a sessão de áudio mistura com a música e respeita o modo silencioso. Vale também para as trocas de etapa do cardio intervalado.
- Salvar como treino (aprovado em 22/12): ao concluir um treino livre, dentro do resumo (3º PR da rodada 2, no lugar da pergunta que parava depois de 2 "Agora não"); no Histórico, pelo ⋯ do treino. Leva exercícios, ordem, tipos de série, cargas, descansos e grupos; as repetições feitas viram a meta.
- Duplicar treino (aprovado em 22/12): no ⋯ do treino, em Treinos e no editor. "Push 2" entra logo depois do original, sem cor e sem dia na Programação; mexer na cópia não muda o original.
- "Registrar" no Histórico (e no Histórico vazio), para um treino que já foi feito: escolhe o treino e abre a tela de "Corrigir treino" como "Registrar treino", já com o planejado, a data de hoje e 60 min. Conta na semana.
- "+ Adicionar exercício" em "Corrigir treino" e em "Registrar treino", com as séries da última vez.
- A linha da conta e a da assinatura entram nas rodadas delas; nenhuma tela "em breve".

### Rodada 5 — Exercícios

- Lista nova, com 111 exercícios (aprovada pelo dono em 23/12): os parecidos viram um só (Tríceps na Polia, Crossover, Remada Baixa, Rosca Direta e Rosca de Punho), entram 10, e cada músculo tem famílias, do mais comum para o menos comum. A migração muda o exercício base e a variação; o histórico, os recordes e o nome da combinação ficam. Só o "Crucifixo Alto e Baixo (Polia)" muda de nome, para Crossover, com o nome antigo como apelido na busca.
  - Nas junções, as notas dos dois exercícios ficam uma embaixo da outra e, acima de 200 letras, o fim é cortado: decidir no plano o que fazer com uma nota mais longa.
- Tela nova de Exercícios (aprovada em 23/12), na aba e no seletor: os 12 bonecos dos músculos ficam sempre no lugar, e o tocado ganha o contorno e mostra a lista embaixo; equipamento num botão ao lado da busca; a busca acha pela variação e abre já nela; só os equipamentos comuns, com os outros em "Mais". Sai o filtro por regiões.
- No seletor de um treino de plano pronto, os músculos dele vêm primeiro, sem nada marcado. Histórico vazio com uma mensagem só, no lugar de zeros.
- Os 8 que voltam: Abdominal Remador, Escalador e Caminhada Lateral (exercícios base) e as variações Afundo Reverso e Lateral, Rosca Martelo Alternada, Puxada Atrás da Nuca e Desenvolvimento Atrás da Nuca. O exercício próprio com o nome de uma combinação nova é juntado a ela, sem perder nada.
- Equipamentos comuns e em cinza de cada exercício, já revisados no protótipo.
- Troca de nomes das remadas: a "Remada Alta" de hoje vira "Puxada Articulada", e a "Remada Ombro" vira "Remada Alta". O histórico acompanha o exercício, nunca o nome.
- Exercício reserva: escolhido no editor, com "Trocar pela reserva" e "Voltar ao principal" no treino em andamento.
- Série por tempo (Prancha e Prancha Lateral): série em segundos, com carga opcional e recorde de maior tempo.
- Mais usados (ou mais comuns, para quem é novo) no topo da lista.
- "Ver vídeo" (aprovado em 22/12): no detalhe do exercício e no ⋯ do treino em andamento, abre a busca do YouTube com o nome e o equipamento ("como fazer supino reto barra"), no app do YouTube ou no navegador. O Fiolift não mostra, não guarda e não escolhe o vídeo.
- A biblioteca é lida e conferida a cada abertura, antes da primeira tela; guardar a versão aplicada e pular quando for a mesma, gravando a versão só quando a correção dos nomes terminar sem nenhum nome mantido (`keptNameKeys` vazio).

### Rodada 6 — Seus dados

- M14 — Importar o histórico do Hevy e do Strong (CSV). Regras a decidir no plano: o mesmo exercício duas vezes no treino (os outros apps permitem, e o app hoje recusa); os limites de valores (100 repetições, 1.000 kg, 60 caracteres e 2 casas decimais, que recusariam libras convertidas); um caminho próprio no serviço para gravar uma sessão já concluída com data antiga; e uma tabela que liga os nomes dos outros apps às keys da biblioteca (o resto vira exercício próprio).
- Exportar os dados em planilha (CSV).
- Backup completo: um arquivo com todos os dados, que dá para guardar fora do iPhone, e "Restaurar backup", com teste de ida e volta. O backup leva também as preferências guardadas fora do banco (indicadores escolhidos e opções do treino). O "Restaurar" confere os ids que já existem antes de gravar, porque um id repetido substituiria o registro em silêncio.
- Lembrete periódico de fazer o backup.
- O arquivo de backup e a importação do Hevy e do Strong são tratados como não confiáveis: um arquivo malfeito, gigante ou com valores absurdos não trava o app nem estraga os dados. Checagem do Claude Security.
- Com a conta, as exclusões deixam uma marca, para a sincronização apagar nos outros aparelhos.
- Segurança (plano de 27/11): todo arquivo de fora é não confiável: limite de tamanho, validação de cada valor, nada é trocado antes de tudo ser conferido; o backup avisa que leva dados pessoais e fica onde a pessoa escolher; testes com arquivo vazio, gigante, cortado, com texto no lugar de número, com datas absurdas e com ids repetidos.
- O backup leva tudo o que existe até aqui (notas, grupos de séries, tempo, reserva e ajustes); o formato tem versão e aceita o que ainda vem (cardio).
- O importador do Hevy e do Strong também traz as séries por tempo.

### Rodada 7 — Cardio (M9)

- Skills e plugins (o dono instala antes da etapa): healthkit e avfoundation (talvez corehaptics; workoutkit, se o Apple Watch entrar).
Ideia 3 do dono; desenho no protótipo, aba Treinos › Cardio.
- Aba Treinos em duas páginas lado a lado, "Musculação | Cardio" (seletor de duas partes nativo e páginas que se arrastam para o lado; abre na Musculação). Na página Cardio, as atividades em cartões como os treinos, com ▶ para começar direto, e CARDIO RECENTE.
- Atividades: corrida, caminhada, bicicleta, elíptico e natação. Corrida, caminhada e bicicleta na rua com o GPS do iPhone (distância, pace ou velocidade, voltas por km e percurso no mapa); esteira, ergométrica e elíptico só cronometram e a distância entra no fim; natação e qualquer outra se registram à mão.
- Tipos de corrida: Livre, Intervalado, Longão, Regenerativo e Prova.
- Intervalado com timer próprio (resposta 3B do dono): aquecimento opcional, tiros por tempo ou distância (na esteira, só por tempo), descanso por tempo e quantidade de tiros, com o Stepper do iOS; em andamento, a contagem da etapa, a barra de progresso, "A seguir" e "Pular"; a cada troca, vibração e um som curto que não para a música, também com o celular bloqueado; desaquecimento livre no fim; o resumo lista os tiros com o pace e o mais rápido.
- Registrar um cardio pelo Histórico ("Registrar" no bloco CARDIO), escolhendo a atividade na mesma folha.
- Ajustes › "Cardio conta na meta" (escolha da pessoa, começa desligado): ligado, um dia com cardio conta 1 no anel da semana.
- Permissão de localização só durante o cardio (pergunta do próprio iOS, com o motivo); negada, a rua explica e oferece a esteira. O percurso fica só com a pessoa.
- O tempo continua com o celular bloqueado; tempo e pace na tela de bloqueio (junto com a etapa da tela de bloqueio).
- Linhas de cardio numa linha só (tipo de corrida no lugar do local) com a duração à direita.
- Resumo com tempo, distância, pace/velocidade, voltas, mapa e calorias aproximadas pelo peso do perfil; entra no Histórico (bloco CARDIO) e pode ser apagado.
- Trazer do Apple Saúde o cardio que o Apple Watch (ou outro app) gravou, sem duplicar o que já veio do Fiolift (resposta 3A do dono).
- Novidade de banco: uma versão nova do schema para o cardio (atividade, local, tipo, início, duração, distância, voltas, percurso e, no intervalado, a configuração e os tiros), com migração e teste.
- Segurança (plano de 27/11): o percurso do GPS fica no aparelho; do Apple Saúde, só o necessário, com permissão e nunca para publicidade.
- O cardio entra no backup e na planilha.
- GPS (desenhado em 21/12): "Procurando o sinal do GPS…" até achar, com a distância em traço, e o aviso de sinal fraco. Com a localização aproximada, a folha "Localização exata desligada" oferece ligar só para aquele cardio ou a esteira.
- Corrigir um cardio digitado (data, duração e distância); o medido pelo GPS e o do Apple Watch não mudam.
- "Cardio na semana" como opção do Resumo rápido do Início (dono, 29/12).
- "Trazer cardio do Saúde", nos Ajustes: entra no Histórico com "do Apple Watch" e as calorias medidas, sem repetir; apagar no app não apaga no Saúde.
- Cardio na tela bloqueada e na Ilha: livre (tempo, distância, pace, Pausar) e intervalado (a contagem da etapa, Pausar, Pular). Finalizar fica só no app.

### Rodada 7B — Alimentação (3 PRs)

Nova (dono, 30/12): antes do lançamento e antes da Conta, para a sincronização, os testes de ataque e os textos de privacidade serem feitos uma vez só.

- 7B-1: base de alimentos dentro do app (cerca de 620, sem internet, das tabelas TACO e USDA), o Dia com as refeições, as calorias, a meta e os macros, alimento próprio pelo rótulo e "De onde vêm os números".
- 7B-2: a semana que se repete, refeições salvas e widgets.
- 7B-3: código de barras pela câmera, com a base aberta Open Food Facts.
- Tudo por 100 g; a pessoa põe a quantidade e as calorias acompanham; no que se conta (pão francês), também a unidade média. Nada para marcar: as refeições da semana já aparecem no dia.
- Tabelas novas, separadas do treino. O que vem da Open Food Facts fica numa tabela à parte (licença ODbL). Permissão nova: câmera.

### Rodada 8 — Conta e sincronização (2 PRs)

- Skills e plugins (o dono instala antes da etapa): cloudkit (se for o iCloud) e o plugin Spec Security Review.
- Antes desta etapa, o chat lembra o dono da decisão do repositório: ele fica público enquanto isso não pesa na segurança (nenhuma chave secreta no repositório) e vira privado perto do lançamento.
- Firebase ou Supabase se decide no começo desta etapa, com uma comparação feita pelo chat com os números reais do app.
- 8A: servidor, entrar, sair e apagar a conta. 8B: sincronização.
- Se for o Supabase: chaves novas (publishable e secret) desde o começo, proteção por linha (RLS) ligada na criação de cada tabela e o Security Advisor rodado.
- Precisa do dono antes de começar: conta paga do Apple Developer (o Entrar com a Apple só funciona com ela), domínio do app, conta do servidor e do serviço de e-mails, e verificação em duas etapas em todas.
- Conta obrigatória na primeira abertura, com Entrar com a Apple ou com e-mail e um código, sem senha (confirmado pelo dono em 22/12 e em 30/12).
- A sincronização precisa estar funcionando no lançamento: é ela que justifica exigir a conta na revisão da Apple (regra 5.1.1(v)). Se a Apple recusar, o plano B é "Começar sem conta", com os treinos só no aparelho até a pessoa entrar.
- O servidor guarda a data de criação de cada conta: é por ela que quem já usava o app ganha 1 mês quando a assinatura chegar.
- Autorização dos dados de saúde na conta nova, antes das boas-vindas, separada dos termos (LGPD, art. 11): para que servem, quem vê e como voltar atrás, com a caixa desmarcada. O servidor guarda a data, a versão do texto e a retirada; Ajustes › Conta mostra a data e deixa retirar (é o mesmo que apagar a conta).
- Idade mínima de 13 anos, pela faixa de idade que o iPhone informa (Declared Age Range), sem perguntar a data de nascimento. Conferir a documentação da Apple e o ECA Digital (Lei 15.211/2025) no plano da rodada.
- Quando a conta não sincroniza: servidor fora do ar, app desatualizado (o servidor sabe exigir a versão mínima) e entrada vencida; os dois últimos com selo no Início. O treino continua funcionando e salvo no iPhone em todos os casos. Entrar com outra conta avisa o que se perde.
- Download interrompido num iPhone novo continua de onde parou.
- Tela de erro ao abrir os treinos (tentar de novo, baixar da conta, falar com a gente, detalhes), com um texto simples: o erro técnico do banco fica só em "Detalhes". E iPhone sem espaço.
- O treino em andamento fica só no aparelho até concluir: dois aparelhos não brigam por ele.
- Código por e-mail: 6 números, vale 10 minutos, no máximo 5 tentativas, reenviar só depois de 30 s, limite por e-mail e por aparelho; guardado só como hash; o app não diz se o e-mail já tem conta. O mesmo e-mail pela Apple e pelo código vira uma conta só. Apagar a conta de quem entrou por e-mail pede um código novo.
- Política de privacidade e Termos de uso: a página do site aberta dentro do app (SFSafariViewController), em Ajustes, na entrada, na autorização e em Conta › Dados de saúde. Assim o texto muda sem atualizar o app. O endereço fica num lugar só do código, provisório até o site existir. Etiqueta textos.
- Três e-mails, com os textos já escritos pelo chat: código para entrar, código para apagar a conta e aviso de conta apagada. Sem imagem e sem propaganda.
- Restaurar um backup atualiza também a conta.
- Os dados também são validados no servidor.
- Nenhuma chave de administrador no app, e o arquivo de configuração do servidor fora do repositório público.
- Conferir a chegada do código por e-mail na caixa de entrada do Gmail, do Outlook e do iCloud (dono, 29/12).
- Funcionar sem sinal e sincronizar depois, sem perder nem duplicar, inclusive com dois aparelhos; sincronizar só o que mudou e tentar de novo com espera crescente.
- Sincronizar em lotes e comprimido; aviso ao dono se entrar ou sincronizar falhar muito (dono, 29/12).
- Da revisão de 31/12, para o desenho da sincronização:
  - a chave de cada linha no servidor é dono + id (a biblioteca tem o mesmo id em todos os iPhones);
  - peso, perfil, meta, programação, troca de dia e treino fora do app duplicam entre dois aparelhos: a chave é dono + dia, semana ou dia da semana;
  - treino planejado e sessão vão inteiros, num pacote só, com o total de linhas: tudo ou nada;
  - o que foi apagado precisa de marca, senão volta do servidor; o backup e a restauração respeitam essa marca;
  - lista do que falta enviar, estado da conta no aparelho (dono e até onde baixou) e a troca de conta no mesmo iPhone;
  - cada exercício do treino e da sessão guarda também o id do exercício, porque o outro iPhone pode não conhecê-lo ainda.
- Teste de carga no emulador do servidor.
- Relatório de travamentos.
- Avaliação do SDK do servidor (licença, tamanho e falhas conhecidas), com os alertas de dependências do GitHub ligados quando ele entrar.
- Checagem do Claude Security nas mudanças.
- Segurança (plano de 27/11):
  - toda linha tem dono, e a regra do banco compara o dono com o login; tudo começa negado; o servidor tira a identidade só do token e ignora qualquer id de dono que o app mande;
  - campos que só o servidor escreve (assinatura, dono, datas do servidor) ficam travados;
  - login com Entrar com a Apple, no modo nativo, com nonce contra repetição, ou com o código por e-mail; sessão no Keychain; sair apaga a sessão do aparelho;
  - apagar a conta dentro do app: revoga o login da Apple, apaga os dados do servidor e limpa o aparelho, dizendo quanto tempo leva;
  - abuso: só o app verdadeiro fala com o servidor (App Check ou equivalente), limite de pedidos e de tamanho, consultas paginadas, alerta e teto de gasto;
  - painel do servidor com verificação em duas etapas, conexão segura obrigatória, cópias automáticas do banco e um teste de restauração;
  - privacidade: política (LGPD), etiquetas da App Store e o manifesto de privacidade da Apple; treino, peso e saúde tratados como dados sensíveis;
  - testes de ataque no CI, num servidor local de teste: a pessoa A tenta ler, mudar e apagar os dados da B; sem login; token vencido; conta apagada; campo proibido; consulta gigante; texto com comando de banco. Tudo tem de ser negado.

### Rodada 9 — Primeira abertura

- M19 — Primeira abertura: entrar, a autorização dos dados de saúde e as boas-vindas (dias por semana e peso, opcional), com "Começar a treinar". São 2 passos, sem preço e sem assinatura.
- M15 — Planos prontos na aba Treinos: Corpo inteiro, Superior/Inferior, Push/Pull/Legs e 5×5. O plano cria os treinos vazios, com os nomes, e monta a semana só se ela estiver vazia; a pessoa escolhe os exercícios.
- O Início de quem ainda não tem treino: "Monte o seu primeiro treino", com "Ver planos prontos", "Criar treino" e "Treino livre".
- O número de treinos por semana escolhido nas boas-vindas vira sempre a meta da semana, com ou sem plano pronto (dono, 22/12).
- Dicas da primeira vez (TipKit), uma vez cada: primeiro treino, editor de treino e aba Exercícios.
- Os dias da semana antes da primeira abertura não contam como dias sem treino.
- Ajustes › Assinatura diz "Grátis", e a folha e as perguntas frequentes avisam que um dia vai ter assinatura e que quem já tem conta ganha 1 mês. "Seja um influenciador" só junta contatos.
- Nenhum código de assinatura no app do lançamento, nem escondido nem desligado por uma chave (regra 2.3.1 da Apple).

### Rodada 10 — Revisão final e TestFlight (S10)

- Skills e plugins (o dono instala antes da etapa): app-store-connect, Mobile Release Check, ios-accessibility, app-store-review, asodev e o Spec Security Review.
- Revisão completa do app inteiro antes do TestFlight, e de novo antes do lançamento, no esforço máximo e com uma segunda opinião do GPT-6.3 Astra, que só faz o relatório (além da de 31/12, já feita, as duas únicas revisões do app inteiro; nas outras etapas, o /code-review e as conferências olham só o que mudou).
- Varredura completa do Claude Security, com simulação de ataques, no lugar do finecomb; o plugin Mobile Release Check fica, instalado só nesta etapa.
- Nova busca por ferramentas de segurança feitas para apps de iPhone e Swift.
- Etiquetas de privacidade da App Store. O CI confere o manifesto de privacidade.
- Regra 1.4.1 da App Store: toda conta de saúde (TMB, gasto do dia, metas e macros) com a fonte e o link fácil de achar. Vale também para a calculadora de TMB que já existe.
- Regressão completa, uso offline, acessibilidade e desempenho.
- Medir no iPhone de verdade a abertura do app e a primeira vez no Histórico (no simulador do CI: 5,4 a 6,7 s e 1,4 a 1,9 s, com 3 anos de treino).
- Rodada manual dos tamanhos (375 × 812, 390 × 844, 393 × 852, 414 × 896, 420 × 912, 428 × 926, 430 × 932 e o iPhone Duo), que não estão no CI de todo dia: uma vez antes do TestFlight e outra antes do lançamento (dono, 24/12).
- Build Release, tamanho do app e envio ao TestFlight.
- No primeiro envio ao TestFlight, a V10 congela: `isLastVersionOpen` passa a `false` (`HistoricalStoreSupport.swift`), e toda mudança de banco depois disso é uma versão nova.
- `ITSAppUsesNonExemptEncryption` no projeto, para a Apple não perguntar sobre criptografia a cada envio.
- Nenhuma tela 'em breve' no envio à Apple, porque a revisão costuma recusar.
- Conferir no iPhone de verdade a seleção de texto com toque duplo e a lupa nos campos de série do editor (o CI não testa).
- Segurança (plano de 27/11):
  - revisão das regras do banco por um agente que não escreveu o código;
  - teste de ataque manual com duas contas no TestFlight;
  - chaves de produção novas e projetos de teste e produção separados;
  - varredura de segredos no arquivo do app pronto (.ipa) e no repositório;
  - plano de resposta a incidente escrito: conter, trocar as chaves, registrar e avisar as pessoas e a ANPD em até 3 dias úteis quando houver risco relevante (Resolução CD/ANPD nº 15/2024);
  - checklist final de segurança, item por item, com a prova de cada um: tabelas fechadas por padrão; testes de ataque passando; revisão independente das regras; Claude Security sem achado grave aberto; nenhuma chave secreta no app; chaves de produção novas só no servidor; login da Apple nativo com nonce e sessão no Keychain; apagar a conta funcionando com o login revogado; assinatura conferida no servidor; só o app verdadeiro fala com o servidor e limites ligados; alerta e teto de gasto testados; conexão segura obrigatória; cópias do banco e restauração testada; nada pessoal em registros e relatórios de travamento; política, etiquetas e manifesto de privacidade; verificação em duas etapas nas contas; main protegido e decisão sobre o repositório privado; alertas do Dependabot e varredura de segredos ligados; plano de incidente; teste manual com duas contas.
- Limpeza de código:
  - só usado nos testes: `SessionService.activeSession()` (com o erro `multipleActiveSessions`); o `RestTimer.isOver(at:)` é usado pelo app, no `RestController`.
  - sem tela: `WorkoutService.movePlannedSets`;
  - repetidos: `durationText` e `compactDurationText`; os nomes dos dias em `WeekSummary` e em `WeeklyPlanSummary`; as letras dos dias em `WeekSummary` e em `WorkoutListView`; a escolha em segmentos da calculadora de TMB e da folha "Concluir treino?";
  - repetidos, do /code-review do PR #29: o arredondamento da duração falada em `SessionFormatting.spokenDurationText`, e as duas funções quase iguais de criar série (`SessionService.makeSetLog`).
  - repetidos, da revisão completa de novembro: guardar o rascunho ao perder o foco (`SessionView` e `WorkoutEditorView`); as duas buscas da semana (`WeekCard` e `SummaryCards`); as sessões concluídas redeclaradas no `HistoryView` (já existem no `SessionService`); "hoje / ontem / data" (`SessionFormatting` e `SummaryIndicators`); o título de folha feito à mão no `SessionOptionsSheet` (o `SheetHeader` já faz isso).
- Com a folha "Concluir treino?" aberta por mais de 1 hora, a pergunta do treino esquecido (último registro ou agora) não aparece; ela só é feita quando a folha abre (do /code-review do PR #29).
- Diferenças antigas com o DESIGN.md nas telas ainda sem modelo, a refazer na etapa de cada uma:
  - Ajustes: a tela vazia do sistema (`ContentUnavailableView`);
  - detalhe de um treino do Histórico: o título na barra do sistema, com a fonte do sistema (o protótipo ainda não tem o detalhe);
  - tela de erro ao abrir os dados: o texto técnico em SF Mono;
  - essas telas continuam com SF Symbols até ter modelo.
- Opcional: um `.github/dependabot.yml`, para avisar de versões novas das ações do CI (hoje fixadas por SHA).
- Antes do lançamento, o dono decide se o repositório continua público ou vira privado. Se virar privado, os minutos de macOS do CI passam a ser cobrados, e o CI em paralelo usa mais minutos no total do que um CI numa máquina só. Rever o CI antes de mudar, comparando na hora o CI pago do GitHub com menos runs, o Xcode Cloud (25 h por mês com a conta de desenvolvedor) e um Mac próprio.
- Pedido de avaliação do próprio iOS depois do 5º treino concluído.
- Conta de teste só para o revisor da Apple, com treinos de exemplo. O código fixo vale só para ela, fica fora do repositório e é desligado depois da revisão.
- Página da App Store: nome, subtítulo, descrição, palavras-chave e a nota para o revisor já estão escritos pelo chat; as imagens saem dos screenshots do CI.
- Envio pelo Codemagic.
- Precisa do dono: site simples com a política de privacidade, os termos e o suporte (o chat escreve; os textos já estão prontos), App ID da Meta para o Instagram e a decisão do repositório público ou privado.

### Primeira atualização depois do lançamento — Assinatura e cupom

- Só começa com o CNPJ do dono aceito no App Store Connect: desde novembro de 2026, a Apple pede CNPJ de quem vende e mora no Brasil. Precisa também do contrato de apps pagos, banco e impostos, os dois produtos e uma oferta com código em cada um, e a inscrição no programa da Apple para pequenas empresas.
- Skills e plugins (o dono instala antes da etapa): storekit.
- Assinatura pela App Store (StoreKit), presa à conta e conferida no servidor pelos avisos da App Store: R$ 8,90 por mês ou R$ 69,90 por ano, com 2 semanas grátis para quem chega (decisões do dono, 21/12), "Restaurar compras" e "Gerenciar assinatura". Se a cobrança falhar, a pessoa continua usando enquanto a Apple tenta de novo (carência).
- Um reembolso volta ao modo só leitura.
- Uma compra de verdade antes de divulgar (dono, 29/12).
- Sem assinatura, o histórico, os recordes e a exportação continuam liberados, só para ler; qualquer ação (iniciar ou montar treino, programação, cardio, corrigir o histórico, peso) abre a tela da assinatura, e um selo no Início lembra. Sempre liberados: restaurar compras, sair, apagar a conta e os dados, Fale com a gente, termos e privacidade. Os dados nunca são apagados.
- A assinatura é sempre conferida com a Apple (transações assinadas do StoreKit), nunca por um valor salvo no iPhone.
- A conferência da assinatura fica na função que inicia o treino (hoje, um lugar só: `RootView.startSession`), e não só no botão, porque o widget também inicia.
- Checagem do Claude Security nesta etapa.
- Segurança (plano de 27/11): o servidor recebe os avisos da App Store (versão 2) e confere a assinatura digital da Apple em cada um; o estado da assinatura é gravado só pelo servidor; a chave da API da App Store fica só no servidor; testes: aviso falso recusado, aviso repetido sem efeito, app tentando gravar "assinante" recusado.
- Teste grátis: 2 semanas (oferta introdutória). Com o cupom de um influenciador, 1 mês no lugar das 2 semanas: a oferta com código fica marcada para não somar com a introdutória. O cupom só entra na tela da assinatura, antes de o teste começar, e só para quem nunca assinou.
- Quem já tinha conta: 1 mês com tudo liberado, dado pelo servidor pela data de criação da conta, contado da primeira abertura com a versão nova, sem cadastrar pagamento e sem cobrança automática. Um aviso, uma vez só. Quem ganhou esse mês não recebe também as 2 semanas (preferência assinada pelo servidor, `introductoryOfferEligibility`).
- Cupom: conferido no nosso servidor, que guarda uma vez só quem indicou; o app só recebe sim ou não, com limite de tentativas por conta e por aparelho. Tabelas de cupons e indicações fechadas por padrão, com testes de ataque (listar cupons, trocar a indicação, usar a conta de outra pessoa).
- Painel dos influenciadores: página só do dono, fora do app, com login e verificação em duas etapas; só totais, nunca quem assinou. A comissão conta só quem pagou de verdade; reembolso sai.
- Assinatura de outra conta do Fiolift na mesma conta Apple: passar para esta conta ou entrar com a outra. Uma conta por vez.
- "Sem assinatura" no widget do treino.
- Versões antigas do app: o servidor exige a atualização, senão quem não atualizar fica grátis para sempre.

### Depois
- M11 — Importar a ficha de treino por foto.
- M12 — Apple Watch.
- M13 — Strava.
- Batimentos durante o treino pelos AirPods Pro 3 ou por uma cinta, sem Apple Watch.
- Libras (lb): depois do lançamento, se alguém pedir. O app lança só com kg (decisão do dono de 07/12).
- Projeto Android, com a mesma conta e a mesma sincronização (e a assinatura valendo nos dois).
- Demonstração dos exercícios (só quando cobrir todos).

Fora do plano: desafios entre amigos, feed social e o esforço por série (RPE/RIR, "Quantas mais você faria?"; dono, 27/12). Ideias avaliadas e não escolhidas: repetições por lado, mapa de recuperação e fotos de progresso.

## Acabamentos

Detalhes pequenos achados no caminho ficam aqui e não viram etapa sozinhos: cada um entra junto da próxima etapa que mexe naquela tela, com a aprovação do dono, como o resto do escopo.

- Achados no iPhone SE (375 × 667), para conferir no app quando a etapa que cria cada tela chegar (na 1B-2, nenhuma das três existia ainda no app): em "Compartilhar treino", o adesivo aparece inteiro, com a prévia mais baixa.
- Achados na auditoria do protótipo (22/12), para conferir no app quando a etapa mexer na tela: no iPhone de 375 pt, os três botões do gráfico do exercício ficam numa linha cada um; em "Última vez", a explicação aparece inteira, sem reticências.
- Palavras quebradas no meio na maior letra, em 375 pt e no iPhone Duo fechado ("Variaç/ão", "SECU/NDÁR/IOS", "(opcion/al)", "Haltere/s"): só nos tamanhos de acessibilidade, o ícone, a etiqueta ou o boneco vai para cima do texto, em vez de ao lado (achado da 1B-2; resposta A do dono).
- Medidas acima de 1 pt contra o protótipo, achadas na etapa Visual novo (screenshots do CI contra as referências do workflow "Referências do protótipo"). Na parte 2 do "Ajustar o treino na hora", com os mesmos dados, ficaram a até 1 pt: os cartões do resumo rápido (100 pt) e o "Programar semana" do Início, os cartões da grade e o "Nenhum treino ainda" de Treinos, o cartão da meta da Programação semanal, a barra de cima do seletor e as linhas do "Ordenar exercícios". O que fica:
  - Diferenças que vêm dos dados de exemplo, e não do app: o resumo rápido com "Adicionar" no lugar dos valores (1, 30, 31, 38, 53, 83 e outras), a semana sem plano ou com outros dias feitos (31, 50, 51, 54 e 83), o "HOJE" em outro treino e os grupos de Pernas (56 e 58), os kg e os descansos do editor, o primeiro exercício do treino em andamento com 3 séries em vez de 5 e os campos com o valor sugerido (63 a 69 e 107), e o fundo das folhas 172 e 173.
  - Editor do treino (75, 95 e 106): os textos das séries ficam 0,7 pt acima no primeiro cartão e 1,3 pt no segundo; os cartões e as linhas estão no lugar.
  - Treino em andamento: com os mesmos dados (80), tudo a até 1 pt.
  - Folhas com linhas de título e explicação (o tipo da série, 76 e 164; o dia da Programação semanal, 90; "Mover … para…", 167): cada linha fica de 0,3 a 1 pt mais alta que no protótipo, e a diferença soma, até 4,3 pt no fim da folha do tipo da série. O pé das folhas, com 12 abaixo do conteúdo e 8 em volta dos botões (DESIGN), deixa 11,7 pt a mais entre o conteúdo e os botões em todas as folhas com botões no pé (o mesmo no main). Fica assim (resposta 10A do dono ao relatório da parte 2 do "Ajustar o treino na hora"): o dono ajusta o protótipo para seguir a folha nativa.
  - Folha "Avisar quando o descanso acabar?" (97): a tela bloqueada de exemplo tem a data em 13 e a hora em 52 (no protótipo, 12 e 46), e o conteúdo fica de 1,3 a 2,7 pt fora de lugar.
  - Detalhe do exercício (108 a 112, 127 e 128), medidas de novo na lista base (run 46092177996): tudo a até 1 pt do protótipo. Os textos de 11 pt, os nomes da legenda e os de 12 pt em duas linhas usam a linha do WebKit (`webKitLine`). Fica:
    - no Graviton (109), a frase "Mais kg = mais ajuda. Menos kg é progresso." quebra antes do "é", porque o iOS evita uma palavra sozinha na última linha; a altura é a mesma (aceito pelo dono).
  - Exercícios próprios (120 a 125), achadas na S4-C (a linha dos textos de 12 pt em duas linhas foi acertada na lista base):
    - folha dos músculos (120): no protótipo os chips aparecem com letra de uns 13,6 px, embora o CSS diga 13 px; no app (13 pt, como o CSS) cabem mais chips por linha, a folha tem uma linha de chips a menos e começa mais abaixo, e "Concluir" fica 15 pt mais abaixo. Decisão do dono na S4-C: fica 13 pt, como o CSS; a diferença vem do desenho da SF Pro no WebKit do Mac, sem o tracking do iOS, e não do tamanho;
    - exercício próprio de nome longo (123 e 124): o título em duas linhas (aceito pelo dono) desce o resto de 2,3 a 4 pt (medido de novo na lista base); em Meus (125) e em 71, o nome longo quebra em duas linhas no app (regra do app) e termina em "…" no protótipo.
- As diferenças dos títulos das folhas do Histórico (Mês, Ano, filtro e tipo da série) e do título do detalhe do treino (156, −3) vêm das folhas e da barra nativas do iOS: o protótipo vai copiar o app.
- Folha Personalizar do Início, com 3 indicadores marcados: as outras opções ficam a 40 % e o texto pequeno perde contraste (1,9:1). No protótipo, o texto fica a 70 %, com a descrição em #8E8E93, e só o círculo continua apagado (rodada 4).

## Pendências da vistoria

- Nome e bundle ID (decididos em 21/12, no app desde a rodada 1A): Fiolift e `br.com.fiolift.app`. O bundle ID não muda mais depois do primeiro envio à Apple. Os nomes internos do código (pastas, alvos e o arquivo do banco) ficam como estão. Com o dono: a consulta ao INPI, o nome nas redes e o domínio.
- Conferir no iPhone de verdade, no TestFlight, o que o CI não consegue testar na S4-F: o aviso do fim do descanso com o celular bloqueado e com o app fechado, a pergunta real do iPhone sobre as notificações (com o texto do sistema) e o toque na notificação.
- Com o iOS 26 mínimo, ver se dá para aproximar as linhas dos títulos de duas linhas como no protótipo (sugestão; precisa da aprovação do dono).
- Conferir no iPhone de verdade, no TestFlight, se o VoiceOver lê "Nas séries que faltam" no item "Substituir exercício" do menu ⋯ do treino em andamento, com uma série feita (o CI não consegue conferir o que o VoiceOver lê nos menus do sistema).
- Nomes de treino repetidos ficam ambíguos no VoiceOver ("Opções de Push") e no menu de iniciar.
- O banco é aberto de forma síncrona ao iniciar o app; uma migração num banco grande atrasaria a abertura. Na S5, a migração da versão 8 para a 9 com 3 anos de treino (624 treinos, 15.600 séries) levou de 5,2 a 12,1 s no simulador do CI com código otimizado (-O), em 4 runs (a velocidade das máquinas varia), e 8,5 s no build Debug, uma vez só, na primeira abertura depois da atualização; na 1C, da versão 9 para a 10, 0,08 s nos dois builds (runs 52636880230 e 52668098146); medir no iPhone antes do TestFlight.
- Antes do TestFlight, medir num iPhone de verdade, com o Instruments, a tecla, o ✓, a abertura e a migração com 3 anos de treino. No CI da S5 parte 1 (código otimizado), a velocidade das máquinas variou mais que os efeitos: a tecla foi de 38,7 a 83,1 ms com 3 anos e de 49,2 a 72,0 ms sem dados. Por isso a otimização da tecla (só a linha da série digitada é redesenhada) ficou sem ganho confirmado; o dono decidiu mantê-la (07/12).
- Após uma falha ao salvar, o rollback() do SwiftData não restaura os valores alterados nos objetos em memória. O banco fica correto e o erro é mostrado, mas a tela pode exibir o valor não salvo até o objeto ser lido de novo. No iOS 27 o próprio sistema já restaura: vale só para o iOS 26. Raro (ex.: disco cheio). Prioridade baixa: resolver antes da S10. Coberto por teste com withKnownIssue.
- No editor do treino, "‹ Treinos" e "Iniciar" ficam na tela quando um valor digitado não pode ser salvo (PR #29). Nas correções da revisão de 31/12, a folha do tipo da série também deixou de abrir, aqui e no treino. As outras ações que abrem algo (adicionar exercícios, ordenar, remover exercício) mostram o erro, mas seguem. Decidir se elas também devem parar.
- HomeUITests.testEditSummaryValues falhou uma vez por um toque perdido durante animação (run 39884902708) e falhou de novo no CI da main em db5c717 (run 40437064904, digitação antes de o campo ficar ativo); corrigido no PR #27, que também deixa mais lento o arraste do WorkoutUITests.testReorderExercises.
- Proteger o main no GitHub com uma regra (bloquear apagar e reescrever o main e exigir PR). O dono fará isso quando tiver um computador, porque pelo ambiente do Claude a alteração é bloqueada. Checks a exigir: 'Interface tests complete' e 'Unit tests and Release'. Desde a 1B-1 os nomes não levam a versão do Xcode nem do iOS (resposta 2A do dono), para a regra não quebrar a cada troca. O antigo 'Build and test' não existe mais.
- O primeiro toque nos filtros de Exercícios às vezes se perde no CI (PR #39: 2 vezes em 6 runs, cerca de 7 s depois de abrir a aba); o ajudante `tapFilter` toca de novo. Na etapa Detalhe do exercício, um diagnóstico temporário (os toques que chegam à janela, as ações dos filtros e as fases de rolagem, no commit ef18676) não reproduziu a perda em 66 toques: 60 em duas rodadas curtas (antes e depois de as linhas virarem links) e 6 em runs completos. Todo toque que chegou ao app acionou o filtro em até 4 ms, sem rolagem no meio. No run em que a perda fez o teste falhar (44635190069), o mesmo teste também perdeu o toque na barra de abas do sistema, com o app levando 20 s para abrir e cada consulta da tela até 10 s: tudo indica perda do toque sintetizado pelo simulador sob carga, não do app, mas sem prova direta. Se voltar a acontecer, rodar de novo o diagnóstico para ver se o toque chega à janela.
- App do Apple Watch e conexão com o Strava: o dono quer os dois; quando entram no plano fica para decidir depois (dono, 26/11).
- O dono liga a verificação em duas etapas no GitHub, no Apple ID e no Apple Developer (e no painel do servidor quando existir), e liga no GitHub os alertas do Dependabot e a varredura de segredos genéricos (o ambiente do Claude não pode mudar configurações do repositório).
- No CI da parte 2 do "Ajustar o treino na hora", testes antigos falharam uma vez cada, em máquinas muito lentas, sem relação com o que a etapa mudou:
  - `BMRCalculatorUITests.testChoicesUpToUsingTheGoal` não viu a escolha feita (toque perdido; run 48466234094). Voltou na rodada 1A (run 51262392866), com a folha parada havia uns 18 s: a mensagem não mudou depois do toque em "Masculino". Em 10 repetições (run 51274760279), não se repetiu. O teste continua com um toque só. A mensagem nova não separa o toque perdido da tela que não atualizou, porque o texto e a opção marcada saem do mesmo dado: quem separa é o registro dos toques da 1B;
  - `CustomExerciseUITests.testCreateFromTheTabOnAMachine` falhou ao abrir o app, com "Failed to terminate com.ironflow.app", logo depois de um teste da calculadora (run 48576014055);
  - `CustomExerciseUITests.testDeleteWithoutHistoryGoesBack`: a busca já tinha "pendulo", mas cada consulta da tela levava até 29 s e a espera de 15 s acabou antes (run 48627885624);
  - `MusclesUITests.testPickerShowsEveryMuscle`, em 375 pt: o toque em "Montar treino" não abriu o seletor, sem nenhuma animação depois dele, como o primeiro toque perdido na aba Exercícios do item acima (mesmo run);
  - `HomeUITests.testEditSummaryValues` (o mesmo do item do PR #27): o toque em "Meta de calorias", meio segundo depois de a folha da altura fechar, não abriu o editor (run 48653480181);
  - `HomeWeekUITests.testWorkoutFinishedInTheAppCountsAndTodayCannotBeMarked`: o toque em "Adicionar exercício", logo que a tela do treino livre apareceu, não abriu o seletor (run 48706414702); passou nos 2 runs seguintes.

  - `HistoryEditUITests.testCalendarYearAndTheDaysTrained`, em 375 pt, no CI do main da 1A (run 51409382231, tentativa 1): o toque no botão do calendário não abriu a folha em 10 s, com a tela parada; passou em 375 e em 430 pt ao repetir, sem mudança no código.

  Todos parecem ser do simulador sob carga, sem prova direta. O registro dos toques da 1B fica ligado para dar essa prova na próxima vez (resposta A do dono, 23/12); se o toque chegou à janela e nada aconteceu, é defeito do app e se corrige.
- Na estabilização dos testes de 375 e 430 pt, `CustomExerciseUITests.testCreateWithTheFiltersAndFromTheEmptySearch` falhou uma vez (run 48918594533, parte 3). Das teclas de "Crucifixo Sentado Livre", só o "C" chegou ao campo de busca, num simulador lento: o teclado levou 7 s para aparecer depois do toque. O teste passou ao rodar o job de novo, sem mudança no código. Parece o mesmo simulador sob carga dos casos acima; se voltar, investigar (resposta 1A do dono).
- "Failed to terminate com.ironflow.app": ao abrir o app no começo de um teste, o simulador não conseguiu fechar o app do teste anterior, e o teste falhou antes de começar (`CustomExerciseUITests.testLargeTextKeepsTheFormReadable`, run 48896209273, parte 1; antes, `CustomExerciseUITests.testCreateFromTheTabOnAMachine`, run 48576014055). É falha do simulador, sem correção no teste (resposta 3A do dono na estabilização dos testes de 375 e 430 pt); se ficar frequente, investigar.
- Registro dos toques da 1B, primeira prova: os testes do calendário e da calculadora, 10 vezes cada um em 375 pt no iOS 27.2 (run 51531792245), passaram as 30 vezes, e os 250 gestos chegaram à janela do app. O toque perdido não apareceu; se voltar, o resumo do job mostra onde ele parou.
- Primeiro toque num botão de vidro no iOS 27: no simulador do iOS 27.2, ele atrasa a tela em cerca de 100 ms, uma vez por abertura do app, com e sem os 3 anos de treino (o iOS prepara o vidro na hora do toque). Por isso o teste de desempenho passou a rolar o Início com o dedo entre os cartões (resposta 3A do dono, 24/12): com o dedo em "Treino livre", 4 medidas deram −4,5, +12,5 (reprova acima de 10), −0,9 e −1,8 ms/s; entre os cartões, −3,2, −0,3, 0,0 e 0,0. Antes do lançamento, medir num iPhone de verdade, no TestFlight, com o Instruments: se a pessoa notar, decidir o que fazer.
- Contagem de animações da ferramenta de teste no iOS 27.2: mais ou menos 1 vez a cada 30, em `ExerciseBaseUITests.testCreatingFromTheSessionKeepsTheSession`, ela não recebe o fim das animações do app, que já acabaram, e espera 60 s a cada passo. O aviso fica 120 s nesse teste, e ele passou 85 vezes em 85, 2 delas com essas esperas (run 51644399081). O resumo do CI lista os testes em que isso acontece; se aparecer em outros, investigar.
- O "OK" do teclado (resolvido na 1C): com a barra do sistema, da terceira abertura em diante o iOS 27.2 deixava o campo 48 mais baixo, atrás do OK, e a lista dava um salto ao fechar o teclado no fim dela. O app desenha o próprio OK, no mesmo lugar, e os dois problemas sumiram: em 9 aberturas seguidas no treino, no editor e em "Corrigir treino", nas duas letras, o campo fica sempre pelo menos 9 acima do OK, e a lista não sai do lugar (402, iOS 27.2). Falta ver num iPhone de verdade, no TestFlight.
- Teste do iOS 26.5 com o app do Xcode 27: os testes de unidade do Xcode 27 não abrem no simulador do iOS 26.5, então são compilados no Xcode 26.6 e rodam com o app do 27 no lugar. Isso vale enquanto o app compilar no Xcode 26.6: quando usar algo que só existe no SDK do 27, achar outro jeito de provar a unidade e a migração no iOS 26.5, ou conferir no TestFlight.
- Aquecimento do simulador no CI: custa de 25 a 87 s por parte e não mostrou ganho claro em 2 runs. Comparar o tempo do primeiro teste de cada parte nos próximos runs e decidir na próxima etapa que mexer no CI.

## Decisões

- Sem recursos sociais no início: "Privacidade e social" fica fora até nova decisão.
- O repositório é público para o CI rodar sem custo. Nunca colocar senhas, chaves ou dados pessoais nele.
- Secret Protection e Push protection estão ligados no GitHub.
- Identidade visual: preto, branco e cinza, com o azul só em detalhes, e o vidro do iOS 26 (Liquid Glass) só nos controles que flutuam sobre o conteúdo e nas folhas do sistema.
- Fonte: SF Pro, a fonte do sistema, em todo o app. A Inter saiu na etapa Visual novo (novembro de 2026).
- O protótipo aprovado fica em `design/prototipo.html`, fora do app. As imagens de referência saem do workflow manual "Referências do protótipo" (o protótipo no WebKit do macOS, com a SF Pro, no tamanho dos screenshots do CI), no run e na pasta `prototipo/` do branch `ci-prototipo`.
- O app é somente escuro: não há tema claro nem opção de tema nos Ajustes.
- Cada tela é construída a partir de um modelo visual aprovado pelo dono antes.
- Toda etapa que mudar o banco de dados cria uma nova versão do schema, com teste de migração.
- Os 6 commits iniciais com e-mail pessoal ficam como estão; commits novos usam um e-mail noreply (o do ambiente do Claude serve), nunca um e-mail pessoal.
- Conta obrigatória com Entrar com a Apple ou com e-mail e código, sem senha (19/12), com os dados na nuvem e sincronização entre aparelhos antes do lançamento (decisão do dono, 23/11).
- Lançamento grátis para todos (dono, 21/12), porque a Apple passou a exigir CNPJ de quem vende. A assinatura vem na primeira atualização: R$ 8,90 por mês ou R$ 69,90 por ano, presa à conta, com 2 semanas grátis, 1 mês com cupom e 1 mês para quem já tinha conta.
- Sem assinatura, o histórico, os recordes e a exportação ficam só para ler.
- O banco usa a proteção de arquivo padrão do iOS (protegido até o primeiro desbloqueio depois de ligar o iPhone), porque a M1 grava séries com o iPhone bloqueado.
- Sem assinatura, o histórico, os recordes e a exportação continuam liberados, só para ler; registrar treinos novos pede a assinatura. Os dados nunca são apagados.
- Sem calculadora de anilhas.
- Remover um exercício próprio (decisão 1A): com histórico, ou se estiver no treino em andamento, ele é arquivado; sem histórico, é apagado; nos dois casos, sai de todos os treinos planejados em que está, e a confirmação mostra esses treinos. O histórico continua com o nome do dia, e restaurar não o devolve aos treinos.
- Revisões: em cada etapa, o /code-review e as conferências olham só o que mudou. O app inteiro é revisado só em dois momentos, antes do TestFlight e antes do lançamento.
- O app pede o iOS 26.0 ou mais novo (app e alvos de teste). Até a rodada 1B, ele só é testado e medido no iOS 26; a partir dela, no iOS 27 e no 26.
- Nomes dos exercícios no padrão do Hevy, com o equipamento entre parênteses (os de peso do corpo ficam sem parênteses). Exceções aprovadas: a pegada ou a máquina entre parênteses quando é isso que diferencia (por exemplo, "Barra Fixa (Pegada Aberta)" e "Barra Fixa (Graviton)"), e nomes conhecidos sem parênteses (por exemplo, "Kettlebell Swing"). Cada exercício fica no grupo do músculo que ele mais trabalha.
- O openGym (licença AGPL) serve só de fonte de ideias: nenhum código nem dado dele é copiado.
- Lista base (26/11): um exercício base por nome; o equipamento e a pegada ou variação são escolhidos nas filas do detalhe e na folha de escolha; cada combinação tem histórico, evolução e recordes próprios (resposta 1A do dono). As variações que saíram da lista e tinham histórico (ou estavam num treino) viram exercícios próprios em "Meus", com o histórico.
- Exercício próprio (26/11, resposta 1A): um grupo principal (onde ele aparece no filtro da lista) e vários músculos principais e secundários; não há vários grupos.
- Cardio na meta da semana (26/11): é uma escolha da pessoa nos Ajustes, e começa desligada (resposta 1A).
- Protótipo com etapas futuras (27/11): o botão escondido [data-act="proto-app"] ("Só o app") esconde os desenhos de etapas futuras que mudam telas já construídas; o workflow "Referências do protótipo" toca nele antes de cada referência. A cada etapa construída, o Claude do chat tira dali o que ela fez.
- Plano de segurança antes do lançamento (27/11), com as 12 regras permanentes no PROJECT_RULES (seção 15, Segurança permanente).
- Respostas ao relatório da lista base (28/11): "Criar treino novo" pelo detalhe aberto no treino em andamento cria o treino e mostra o aviso, sem sair do treino (1A); na junção cuja combinação está escondida, o exercício que sairia vira um exercício próprio, em Meus, com o histórico, como os 105 que saem (2B); a biblioteca guarda a versão conferida e as aberturas normais só conferem a versão e a contagem, com a conferência completa quando a versão muda ou quando um exercício próprio é criado, renomeado, arquivado, restaurado ou apagado (3A); as folhas ficam a 96 % e as perguntas "Descartar exercício?" e "Descartar treino?" no meio da tela, como o iOS 26 desenha, e o protótipo é atualizado depois do merge (4A).
- Respostas ao relatório da parte 2 do "Ajustar o treino na hora" (PR #45, 11/12): cada série do treino guarda a série do plano de onde veio, e cada exercício do treino o exercício que o plano tinha ali no começo (campos do V9, ainda não lançado); o "Atualizar o treino" compara por essa ligação e com o plano do começo do treino, e o que mudou no plano durante o treino não volta como mudança (1A e 2A); sem carga no plano, o texto mostra "— → 20 kg". "Ordenar segurando" com o exercício sob o dedo, soltar no lugar sem mudar a ordem e a lista rolando sozinha perto das bordas, com o VoiceOver nas setas: diferença proposital do protótipo, que o dono atualiza depois do merge (3B). Ficam o "Desfazer a troca de dia" depois que o dia de origem passou (4A), a borda branca a 55 % da região aberta (5A), a linha do treino movido escondida quando o treino de hoje já foi feito e o "Não há mais dias nesta semana" com os dias seguintes em trocas (7A). Os grupos da folha do dia da Programação em #9B9BA1 (6A). O job das larguras (375 e 430 pt) roda também deslizar, mover, M4 e ordenar segurando, com prazo de 75 min, e começa depois do "Unit tests and Release", para as 3 partes começarem primeiro no limite de 5 máquinas macOS do plano grátis (8A). A linha "Programação semanal" continua escondida no Treinos sem treino; o dono atualiza o protótipo (9A).
- Ordem das 10 rodadas (dono, 21/12): o Cardio vem antes da Conta. A sincronização é feita uma vez só, com todos os dados prontos, e o que custa dinheiro fica para mais perto do lançamento.
- Ícone e logo (dono, 22/12): o F inclinado de três faixas. Ícone do app em 4 cores (Escuro, Sombra, Claro e Noite); dentro do app, o F solto, branco, sem quadrado. O haltere continua só como símbolo de exercício.
- iPhone Duo aberto (resposta do dono à 1B-2): aceito como está, com o conteúdo numa coluna no meio. Um desenho próprio fica para depois do lançamento.
- Bi-set e tri-set (dono, 29/12): ao ordenar, os exercícios do grupo que continuam vizinhos seguem juntos; se não sobrar grupo, ele é desfeito, com aviso. Substituir um exercício no treino em andamento, com séries feitas, conta o antigo e o novo como um lugar só no grupo.
- Regra do descanso, nesta ordem (dono, 29/12): meio da rodada de um grupo (nenhum), a próxima é drop set (nenhum), a próxima é rest-pause (15 s), o tempo da série, o tempo do exercício; depois da última série do treino, nenhum. Fora de um grupo, "a próxima" é a série seguinte do mesmo exercício.
- Série nova depois de um aquecimento ou de uma preparatória (dono, 29/12): nasce válida, com a carga e as repetições da última série válida do exercício; sem nenhuma, vazia.
- As 10 ideias da vistoria das telas (dono, 23/12) foram aprovadas com mudanças e estão nas rodadas 2, 4 e 5. Ficaram de fora os Ajustes em páginas, a sugestão de carga e a barra em cima do teclado.
- Lançamento como pessoa física, com o TestFlight e a App Store só quando o dono pedir.
