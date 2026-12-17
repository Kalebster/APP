# Roteiro do Iron Flow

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

## Próximas etapas

Ordem aprovada pelo dono até o lançamento, nesta sequência. Cada etapa tem protótipo aprovado antes de qualquer tela nova e começa com /clear na mesma conversa do Code. Sem recursos sociais.

### Notas e esforço
- M3 — Nota fixa por exercício.
- Notas do treino e RPE/RIR por série.

### Séries avançadas
- M7 — Bi-set e tri-set.
- Descanso por série: cada série pode ter o próprio tempo de descanso (por exemplo, 1:30 nas primeiras e 3:00 na última), com o tempo do exercício como padrão.
- M16 — Tipos de série drop set e rest-pause.
- Os três mudam as regras do descanso e o banco, então ficam juntos: um protótipo e uma migração.

### Recordes e progresso
- Recordes pessoais e 1RM estimado, com o aviso de recorde na hora, durante o treino; os 3 recordes recentes do Histórico e os recordes de cada treino da lista.
- O 1RM estimado e a lista de recordes entram no detalhe do exercício (o gráfico ganha a métrica 1RM).
- Nos 4 exercícios Graviton o kg é a ajuda da máquina: o recorde é com menos kg, como a melhor série do detalhe (decisão do dono).
- M6 — Recordes pessoais comemorados e cartão do treino para os Stories.
- M8 — Resumo da semana e do mês com mapa do corpo: as séries válidas e de falha por grupo principal, semana contra semana, sem pontuar músculos secundários. Reaproveita o boneco do detalhe do exercício.
- M17 — Gráfico do peso do corpo com a linha da meta e o ritmo por semana.
- Apagar um registro de peso errado, com confirmação (hoje só dá para mudar o de hoje, e um peso errado de outro dia fica para sempre).
- Os recordes recentes do Histórico abrem o detalhe do exercício.
- M5 — Sugestão de carga e estagnação (faz parte desta etapa):
  - Sugestão de carga: subir a carga quando todas as séries válidas chegam ao topo da faixa de repetições. Ela diz o porquê ("bateu 12 em todas") e nunca troca um valor sozinha.
  - Aviso de estagnação: um exercício que parou de progredir.

### M1 e M2 — Treino na tela bloqueada, na Ilha Dinâmica (Live Activity) e widgets
- Skills e plugins (o dono instala antes da etapa): activitykit e app-intents.
- Descanso, série atual e botões para usar sem abrir o app. Tocar no aviso do fim do descanso abre o treino direto (hoje o app só abre onde estava).
- Instalar o plugin context7 no Code antes de começar esta etapa.
- Tirar da Central de Notificações o aviso do fim do descanso que já foi entregue, quando o descanso acaba com o app aberto.
- Decidir se o aviso do fim do descanso fica "sensível ao tempo", para passar pelo modo Foco (pede uma capacidade nova do app; decisão do dono).
- O banco continua com a proteção de arquivo padrão do iOS (ver Decisões), porque esta etapa grava séries com o iPhone bloqueado.
- M2 — Widgets na tela inicial e na tela bloqueada (faz parte desta etapa):
  - Skills e plugins (o dono instala antes da etapa): widgetkit e app-intents.
  - Mesma base técnica da M1. O widget roda em outro processo e só lê um contêiner compartilhado (App Group): o app grava ali um resumo pequeno, sem mover o banco.

### S7 — Ajustes
- Skills e plugins (o dono instala antes da etapa): usernotifications.
- Desenho no protótipo 'Iron Flow — visual novo': Conta e assinatura; Perfil (peso, altura e meta de calorias pela calculadora); Treino (meta por semana, primeiro dia da semana, descanso padrão, aviso do fim do descanso, som ou só vibrar, vibrar, tela acesa, aquecimento nas estatísticas e lembrete de treino); Apple Saúde; Seus dados; Fale com a gente; Sobre e ajuda; Zona de perigo (apagar tudo, com confirmação dupla).
- Apple Saúde: gravar o treino como treino de força e ler o peso. (A antiga M10 era a mesma coisa e saiu.)
- Sem "Unidades e idioma": o app lança só com kg (decisão do dono de 07/12), e a linha do idioma volta quando o app tiver um segundo idioma. O `pt_BR` fixo (hoje em 8 arquivos) passa a ficar num lugar só do código.
- Aparência: a pessoa escolhe a cor de destaque (rosa, vermelho, amarelo, verde e outras); tudo o que hoje é azul segue a cor escolhida, inclusive o boneco dos músculos. Protótipo antes, cuidando do contraste de cada cor em cada uso e da confusão com o amarelo do aquecimento e do recorde e com o vermelho da falha (decisão do dono, 23/11).
- Fale com a gente: enviar feedback e "Seja um influenciador", pelo app de e-mail do iPhone, para um e-mail só do app que o dono vai criar antes desta etapa (nunca um e-mail pessoal). O mesmo e-mail serve para o suporte da App Store e a política de privacidade.

### Seus dados
- M14 — Importar o histórico do Hevy e do Strong (CSV). Regras a decidir no plano: o mesmo exercício duas vezes no treino (os outros apps permitem, e o app hoje recusa); os limites de valores (100 repetições, 1.000 kg, 60 caracteres e 2 casas decimais, que recusariam libras convertidas); um caminho próprio no serviço para gravar uma sessão já concluída com data antiga; e uma tabela que liga os nomes dos outros apps às keys da biblioteca (o resto vira exercício próprio).
- Exportar os dados em planilha (CSV).
- Backup completo: um arquivo com todos os dados, que dá para guardar fora do iPhone, e "Restaurar backup", com teste de ida e volta. O backup leva também as preferências guardadas fora do banco (indicadores escolhidos e opções do treino). O "Restaurar" confere os ids que já existem antes de gravar, porque um id repetido substituiria o registro em silêncio.
- Lembrete periódico de fazer o backup.
- O arquivo de backup e a importação do Hevy e do Strong são tratados como não confiáveis: um arquivo malfeito, gigante ou com valores absurdos não trava o app nem estraga os dados. Checagem do Claude Security.
- Com a conta, as exclusões deixam uma marca, para a sincronização apagar nos outros aparelhos.
- Segurança (plano de 27/11): todo arquivo de fora é não confiável: limite de tamanho, validação de cada valor, nada é trocado antes de tudo ser conferido; o backup avisa que leva dados pessoais e fica onde a pessoa escolher; testes com arquivo vazio, gigante, cortado, com texto no lugar de número, com datas absurdas e com ids repetidos.

### Conta e sincronização
- Skills e plugins (o dono instala antes da etapa): cloudkit (se for o iCloud) e o plugin Spec Security Review.
- Antes desta etapa, o chat lembra o dono da decisão do repositório: ele fica público enquanto isso não pesa na segurança (nenhuma chave secreta no repositório) e vira privado perto do lançamento.
- Firebase ou Supabase se decide no começo desta etapa, com uma comparação feita pelo chat com os números reais do app.
- Conta obrigatória na primeira abertura, com Entrar com a Apple, sem guardar senhas no app.
- Os dados também são validados no servidor.
- Nenhuma chave de administrador no app, e o arquivo de configuração do servidor fora do repositório público.
- Funcionar sem sinal e sincronizar depois, sem perder nem duplicar, inclusive com dois aparelhos; sincronizar só o que mudou e tentar de novo com espera crescente.
- Teste de carga no emulador do servidor.
- Relatório de travamentos.
- Avaliação do SDK do servidor (licença, tamanho e falhas conhecidas), com os alertas de dependências do GitHub ligados quando ele entrar.
- Checagem do Claude Security nas mudanças.
- Segurança (plano de 27/11):
  - toda linha tem dono, e a regra do banco compara o dono com o login; tudo começa negado; o servidor tira a identidade só do token e ignora qualquer id de dono que o app mande;
  - campos que só o servidor escreve (assinatura, dono, datas do servidor) ficam travados;
  - login só com Entrar com a Apple, no modo nativo, com nonce contra repetição; sessão no Keychain; sair apaga a sessão do aparelho;
  - apagar a conta dentro do app: revoga o login da Apple, apaga os dados do servidor e limpa o aparelho, dizendo quanto tempo leva;
  - abuso: só o app verdadeiro fala com o servidor (App Check ou equivalente), limite de pedidos e de tamanho, consultas paginadas, alerta e teto de gasto;
  - painel do servidor com verificação em duas etapas, conexão segura obrigatória, cópias automáticas do banco e um teste de restauração;
  - privacidade: política (LGPD), etiquetas da App Store e o manifesto de privacidade da Apple; treino, peso e saúde tratados como dados sensíveis;
  - testes de ataque no CI, num servidor local de teste: a pessoa A tenta ler, mudar e apagar os dados da B; sem login; token vencido; conta apagada; campo proibido; consulta gigante; texto com comando de banco. Tudo tem de ser negado.

### Assinatura
- Skills e plugins (o dono instala antes da etapa): storekit.
- Assinatura pela App Store (StoreKit), presa à conta e conferida no servidor pelos avisos da App Store: 30 dias grátis e depois pago, "Restaurar compras" e "Gerenciar assinatura". O preço é decidido pelo dono perto do lançamento.
- Um reembolso volta ao modo só leitura.
- Sem assinatura, o histórico, os recordes e a exportação continuam liberados, só para ler; registrar treinos novos pede a assinatura. Os dados nunca são apagados.
- A assinatura é sempre conferida com a Apple (transações assinadas do StoreKit), nunca por um valor salvo no iPhone.
- Um único lugar inicia sessões (`RootView.startSession`): é ali que entra a conferência da assinatura.
- Checagem do Claude Security nesta etapa.
- Segurança (plano de 27/11): o servidor recebe os avisos da App Store (versão 2) e confere a assinatura digital da Apple em cada um; o estado da assinatura é gravado só pelo servidor; a chave da API da App Store fica só no servidor; testes: aviso falso recusado, aviso repetido sem efeito, app tentando gravar "assinante" recusado.

### Primeira abertura e planos prontos
- M19 — Boas-vindas na primeira abertura: meta por semana, peso (opcional) e começar por um plano pronto.
- M15 — Planos prontos: Push/Pull/Legs, Superior/Inferior, Corpo inteiro e 5×5.
- O fluxo começa com Entrar com a Apple (conta obrigatória) e termina na tela da assinatura: a pessoa começa o teste grátis de 30 dias (ou assina) antes de usar o app, sem pular.

### M9 — Cardio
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
- Trazer do Apple Saúde o cardio que o Apple Watch (ou outro app) gravou, sem duplicar o que já veio do Iron Flow (resposta 3A do dono).
- Novidade de banco: uma versão nova do schema para o cardio (atividade, local, tipo, início, duração, distância, voltas, percurso e, no intervalado, a configuração e os tiros), com migração e teste.
- Segurança (plano de 27/11): o percurso do GPS fica no aparelho; do Apple Saúde, só o necessário, com permissão e nunca para publicidade.

### S10 — Revisão final e TestFlight
- Skills e plugins (o dono instala antes da etapa): app-store-connect, Mobile Release Check, ios-accessibility, app-store-review, asodev e o Spec Security Review.
- Revisão completa do app inteiro antes do TestFlight, e de novo antes do lançamento (as duas únicas revisões do app inteiro; nas outras etapas, o /code-review e as conferências olham só o que mudou).
- Varredura completa do Claude Security, com simulação de ataques, no lugar do finecomb; o plugin Mobile Release Check fica, instalado só nesta etapa.
- Nova busca por ferramentas de segurança feitas para apps de iPhone e Swift.
- Etiquetas de privacidade da App Store.
- Regressão completa, uso offline, acessibilidade e desempenho.
- Build Release, tamanho do app e envio ao TestFlight.
- Nome novo do app e bundle ID novo antes do envio (ver Pendências).
- `ITSAppUsesNonExemptEncryption` no projeto, para a Apple não perguntar sobre criptografia a cada envio.
- Nenhuma tela 'em breve' no envio à Apple, porque a revisão costuma recusar.
- Conferir no iPhone de verdade a seleção de texto com toque duplo e a lupa nos campos de série do editor (o CI não testa).
- Ícone do app.
- Mensagem amigável na tela de erro ao abrir os dados.
- A biblioteca de 1.525 exercícios é lida e conferida a cada abertura, antes da primeira tela; guardar a versão aplicada e pular quando for a mesma, gravando a versão só quando a correção dos nomes terminar sem nenhum nome mantido (`keptNameKeys` vazio).
- Revisar, com o dono, quais equipamentos são comuns e quais ficam em cinza em cada exercício da lista base: alguns estão trocados (ex.: máquina em cinza onde é comum). O funcionamento fica como está (dono, 26/11).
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

### Depois do lançamento
- M11 — Importar a ficha de treino por foto.
- M12 — Apple Watch.
- M13 — Strava.
- Libras (lb): depois do lançamento, se alguém pedir. O app lança só com kg (decisão do dono de 07/12).
- Projeto Android, com a mesma conta e a mesma sincronização (e a assinatura valendo nos dois).

Fora do plano: desafios entre amigos e feed social. Ideias avaliadas e não escolhidas: exercício reserva, repetições por lado, mapa de recuperação, fotos de progresso, rodízio A/B/C e instruções de execução dos exercícios.

## Acabamentos

Detalhes pequenos achados no caminho ficam aqui e não viram etapa sozinhos: cada um entra junto da próxima etapa que mexe naquela tela, com a aprovação do dono, como o resto do escopo.

- Botão principal desligado nas telas de antes da S4-C: o `SheetButton` primário das folhas de antes (por exemplo, "Salvar" do editor das métricas com o campo vazio) fica com opacidade 0,4 e o estilo `.plain`, que escurece o texto de novo e o deixa quase invisível (o "Adicionar" do seletor e as folhas novas já passaram ao `PrototypeButtonStyle` na lista base, e "Escolher treino" e a folha do dia da Programação na parte 2 do "Ajustar o treino na hora"; nas folhas de antes, basta `usesPrototypeStyle: true` no `SheetButton`). No protótipo, o botão branco inteiro fica a 35 % (`button:disabled { opacity: .35 }`), com o texto preto legível; o `PrototypeButtonStyle`, usado no formulário do exercício próprio e no "Restaurar" desde a S4-C, faz isso (achado do dono na S4-C).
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
- Programação semanal com o maior texto, em 375 pt (171-375): o título quebra no meio da palavra ("Programaçã" / "o semanal"), porque "Programação" não cabe numa linha. Em 402 e 430 pt cabe. Achado nos screenshots das larguras da parte 2 do "Ajustar o treino na hora"; vem de antes da etapa.
- "Remover série" da folha do tipo, no treino em andamento: ao remover a série que começou o descanso, o descanso continua (o "Apagar" do deslizar já encerra o descanso e limpa o aviso de descanso pronto, como pede o protótipo). Achado do /code-review na parte 2 do "Ajustar o treino na hora"; vem de antes da etapa.
- Editor do peso no Início, no teste `HomeUITests.testWeightEditorShowsTheLatestRecords`: o toque no "+" se perdeu uma vez (run 48896209273, parte 1) e o peso salvo ficou 80,4 kg em vez de 80,5. Usar no "+" desse teste o toque confirmado (`tap(_:in:until:_:)`: espera o botão parado e toca de novo só se o campo não mudou), na próxima etapa que mexer no Início (resposta 3A do dono na estabilização dos testes de 375 e 430 pt).
- Testes de interface instáveis, de antes da S5 parte 2, que falharam às vezes no CI sem relação com a etapa. Vão para uma etapa própria de estabilização (resposta 5A do dono ao relatório do PR #47):
  - `HomeScreenUITests.testNothingPlannedInvitesToPlanTheWeek`: "Início not shown again" (o Início não volta a aparecer depois da Programação);
  - `MoveWorkoutUITests.testTheWorkoutOfTheOtherDayComesToTodayAndThePlanShowsTheSwap`: "Back button not reachable" (já tinha falhado numa etapa anterior). A causa, vista na árvore da tela do run 49308631890 (falhou em 4 de 5 execuções): o 2º toque do toque duplo em "Desfazer" cai na linha de segunda-feira, que sobe para o lugar do aviso que sumiu, e abre a folha "Segunda"; a área de fechar dessa folha cobre o voltar. Uma pessoa que toca duas vezes no "Desfazer" também abre essa folha;
  - `HomeWeekUITests.testMarkAndUnmarkToday`: o toque no "Desmarcar" se perdeu (run 49070158184, 1ª tentativa);
  - `ExerciseBaseUITests.testRowsChooseTheCombination`: "Fechada not chosen" (run 49308631890, 3ª tentativa): o toque na pegada Fechada se perdeu; o teste usa o toque simples, sem o toque confirmado (`tap(_:in:until:_:)`).
- Defeito real no Mover treino (resposta K do dono ao 2º relatório do PR #47; entra na etapa dos testes instáveis): o toque duplo em "Desfazer" abre a folha de "Segunda", porque o 2º toque cai na linha de segunda-feira, que sobe para o lugar do aviso que sumiu. Regra: botões agem uma vez só. É a causa do teste instável do Mover treino acima.
- Histórico, medidas acima de 1 pt contra o protótipo v84 (resposta B do dono ao 2º relatório do PR #47), para a próxima etapa que mexer no Histórico. Δ = app − protótipo, em 402 pt:
  - detalhe do treino (156): título −2,7; data −1,7; cartões de exercício +1 pt a cada um (97,3 × 97 de altura e 10,7 × 10 entre eles), de +1,7 no 2º até +4,7 no 5º;
  - "Desde o começo" (152, 153, 185 e 186): a linha embaixo do número +1,4 e o cartão 1,3 pt mais alto;
  - as diferenças dos títulos das folhas (Mês, Ano, filtro e tipo da série) vêm das folhas nativas do iOS: o protótipo vai copiar o app.
- Detalhe do treino (156): o número da série válida não tem círculo; no protótipo tem um círculo cinza (resposta J do dono ao 2º relatório do PR #47).
- Medida de rolagem do job de desempenho mais estável (resposta L do dono ao 2º relatório do PR #47; muda o CI, aprovado): com o mesmo código, a "Rolagem do Início" variou de 0 a 66 ms/s com 3 anos e de 0 a 54 sem dados, e derrubou 4 rodadas (por exemplo, run 49974012232: +12,6 ms/s na 1ª tentativa e −3,2 na 2ª). Usar mais rolagens ou a mediana de cada rolagem.

## Pendências da vistoria

- O app precisa de um nome novo antes do lançamento, porque já existe na App Store o "IronFlow: Gym Strength Tracker". O dono decide o nome depois. Antes do TestFlight, trocar também o bundle ID `com.ironflow.app`, que é o mesmo de um app de Android com esse nome. Os nomes internos do código (pastas, alvos e o arquivo do banco) ficam como estão.
- Conferir no iPhone de verdade, no TestFlight, o que o CI não consegue testar na S4-F: o aviso do fim do descanso com o celular bloqueado e com o app fechado, a pergunta real do iPhone sobre as notificações (com o texto do sistema) e o toque na notificação.
- Com o iOS 26 mínimo, ver se dá para aproximar as linhas dos títulos de duas linhas como no protótipo (sugestão; precisa da aprovação do dono).
- Conferir no iPhone de verdade, no TestFlight, se o VoiceOver lê "Nas séries que faltam" no item "Substituir exercício" do menu ⋯ do treino em andamento, com uma série feita (o CI não consegue conferir o que o VoiceOver lê nos menus do sistema).
- Nomes de treino repetidos ficam ambíguos no VoiceOver ("Opções de Push") e no menu de iniciar.
- O banco é aberto de forma síncrona ao iniciar o app; uma migração num banco grande atrasaria a abertura. Na S5, a migração da versão 8 para a 9 com 3 anos de treino (624 treinos, 15.600 séries) levou de 5,2 a 12,1 s no simulador do CI com código otimizado (-O), em 4 runs (a velocidade das máquinas varia), e 8,5 s no build Debug, uma vez só, na primeira abertura depois da atualização; medir no iPhone antes do TestFlight.
- Antes do TestFlight, medir num iPhone de verdade, com o Instruments, a tecla, o ✓, a abertura e a migração com 3 anos de treino. No CI da S5 parte 1 (código otimizado), a velocidade das máquinas variou mais que os efeitos: a tecla foi de 38,7 a 83,1 ms com 3 anos e de 49,2 a 72,0 ms sem dados. Por isso a otimização da tecla (só a linha da série digitada é redesenhada) ficou sem ganho confirmado; o dono decidiu mantê-la (07/12).
- Após uma falha ao salvar, o rollback() do SwiftData não restaura os valores alterados nos objetos em memória. O banco fica correto e o erro é mostrado, mas a tela pode exibir o valor não salvo até o objeto ser lido de novo. Raro (ex.: disco cheio). Prioridade baixa: resolver antes da S10. Coberto por teste com withKnownIssue.
- No editor do treino, "‹ Treinos" e "Iniciar" ficam na tela quando um valor digitado não pode ser salvo (PR #29). As outras ações que abrem algo (adicionar exercícios, tipo da série, ordenar, remover exercício) mostram o erro, mas seguem. Decidir se elas também devem parar.
- HomeUITests.testEditSummaryValues falhou uma vez por um toque perdido durante animação (run 39884902708) e falhou de novo no CI da main em db5c717 (run 40437064904, digitação antes de o campo ficar ativo); corrigido no PR #27, que também deixa mais lento o arraste do WorkoutUITests.testReorderExercises.
- Proteger o main no GitHub com uma regra (bloquear apagar e reescrever o main e exigir PR). O dono fará isso quando tiver um computador, porque pelo ambiente do Claude a alteração é bloqueada. Checks a exigir: 'Interface tests complete' e 'Unit tests and Release (Xcode 26.6, iPhone 17, iOS 26.5)'. O antigo 'Build and test' não existe mais.
- O primeiro toque nos filtros de Exercícios às vezes se perde no CI (PR #39: 2 vezes em 6 runs, cerca de 7 s depois de abrir a aba); o ajudante `tapFilter` toca de novo. Na etapa Detalhe do exercício, um diagnóstico temporário (os toques que chegam à janela, as ações dos filtros e as fases de rolagem, no commit ef18676) não reproduziu a perda em 66 toques: 60 em duas rodadas curtas (antes e depois de as linhas virarem links) e 6 em runs completos. Todo toque que chegou ao app acionou o filtro em até 4 ms, sem rolagem no meio. No run em que a perda fez o teste falhar (44635190069), o mesmo teste também perdeu o toque na barra de abas do sistema, com o app levando 20 s para abrir e cada consulta da tela até 10 s: tudo indica perda do toque sintetizado pelo simulador sob carga, não do app, mas sem prova direta. Se voltar a acontecer, rodar de novo o diagnóstico para ver se o toque chega à janela.
- App do Apple Watch e conexão com o Strava: o dono quer os dois; quando entram no plano fica para decidir depois (dono, 26/11).
- O dono liga a verificação em duas etapas no GitHub, no Apple ID e no Apple Developer (e no painel do servidor quando existir), e liga no GitHub os alertas do Dependabot e a varredura de segredos genéricos (o ambiente do Claude não pode mudar configurações do repositório).
- No CI da parte 2 do "Ajustar o treino na hora", testes antigos falharam uma vez cada, em máquinas muito lentas, sem relação com o que a etapa mudou:
  - `BMRCalculatorUITests.testChoicesUpToUsingTheGoal` não viu a escolha feita (toque perdido; run 48466234094);
  - `CustomExerciseUITests.testCreateFromTheTabOnAMachine` falhou ao abrir o app, com "Failed to terminate com.ironflow.app", logo depois de um teste da calculadora (run 48576014055);
  - `CustomExerciseUITests.testDeleteWithoutHistoryGoesBack`: a busca já tinha "pendulo", mas cada consulta da tela levava até 29 s e a espera de 15 s acabou antes (run 48627885624);
  - `MusclesUITests.testPickerShowsEveryMuscle`, em 375 pt: o toque em "Montar treino" não abriu o seletor, sem nenhuma animação depois dele, como o primeiro toque perdido na aba Exercícios do item acima (mesmo run);
  - `HomeUITests.testEditSummaryValues` (o mesmo do item do PR #27): o toque em "Meta de calorias", meio segundo depois de a folha da altura fechar, não abriu o editor (run 48653480181);
  - `HomeWeekUITests.testWorkoutFinishedInTheAppCountsAndTodayCannotBeMarked`: o toque em "Adicionar exercício", logo que a tela do treino livre apareceu, não abriu o seletor (run 48706414702); passou nos 2 runs seguintes.

  Todos parecem ser do simulador sob carga; se voltarem, investigar.
- Na estabilização dos testes de 375 e 430 pt, `CustomExerciseUITests.testCreateWithTheFiltersAndFromTheEmptySearch` falhou uma vez (run 48918594533, parte 3). Das teclas de "Crucifixo Sentado Livre", só o "C" chegou ao campo de busca, num simulador lento: o teclado levou 7 s para aparecer depois do toque. O teste passou ao rodar o job de novo, sem mudança no código. Parece o mesmo simulador sob carga dos casos acima; se voltar, investigar (resposta 1A do dono).
- A medida "Rolagem do Início" do job "Desempenho com 3 anos" varia muito entre runs da mesma máquina: com 3 anos, de 0 a 66,2 ms atrasados por segundo; sem dados, de 0 a 144 ms/s. Na rodada 2 da parte 2 do "Ajustar o treino na hora", ela passou do limite (2× 5 ms/s) em 2 runs seguidos (+56,7 e +11,3 ms/s), sem mudança no Início entre eles e o run anterior (+6,8 com 3 anos, dentro do limite), e passou ao rodar o job de novo, sem mudança no código (32,9 ms/s com 3 anos e 97,4 sem dados; run 48721591791). Medir mais rolagens ou repetir a medida ficaria para uma etapa que mexa no CI, com a aprovação do dono.
- "Failed to terminate com.ironflow.app": ao abrir o app no começo de um teste, o simulador não conseguiu fechar o app do teste anterior, e o teste falhou antes de começar (`CustomExerciseUITests.testLargeTextKeepsTheFormReadable`, run 48896209273, parte 1; antes, `CustomExerciseUITests.testCreateFromTheTabOnAMachine`, run 48576014055). É falha do simulador, sem correção no teste (resposta 3A do dono na estabilização dos testes de 375 e 430 pt); se ficar frequente, investigar.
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
- Conta obrigatória com Entrar com a Apple, com os dados na nuvem e sincronização entre aparelhos antes do lançamento (decisão do dono, 23/11).
- Assinatura pela App Store presa à conta, com 30 dias grátis e "Restaurar compras"; a primeira abertura termina na tela do teste grátis, sem pular.
- Sem assinatura, o histórico, os recordes e a exportação ficam só para ler.
- O banco usa a proteção de arquivo padrão do iOS (protegido até o primeiro desbloqueio depois de ligar o iPhone), porque a M1 grava séries com o iPhone bloqueado.
- Sem assinatura, o histórico, os recordes e a exportação continuam liberados, só para ler; registrar treinos novos pede a assinatura. Os dados nunca são apagados.
- Sem calculadora de anilhas.
- Remover um exercício próprio (decisão 1A): com histórico, ou se estiver no treino em andamento, ele é arquivado; sem histórico, é apagado; nos dois casos, sai de todos os treinos planejados em que está, e a confirmação mostra esses treinos. O histórico continua com o nome do dia, e restaurar não o devolve aos treinos.
- Revisões: em cada etapa, o /code-review e as conferências olham só o que mudou. O app inteiro é revisado só em dois momentos, antes do TestFlight e antes do lançamento.
- O app pede o iOS 26.0 ou mais novo (app e alvos de teste): ele só é testado e medido no iOS 26.
- Nomes dos exercícios no padrão do Hevy, com o equipamento entre parênteses (os de peso do corpo ficam sem parênteses). Exceções aprovadas: a pegada ou a máquina entre parênteses quando é isso que diferencia (por exemplo, "Barra Fixa (Pegada Aberta)" e "Barra Fixa (Graviton)"), e nomes conhecidos sem parênteses (por exemplo, "Kettlebell Swing"). Cada exercício fica no grupo do músculo que ele mais trabalha.
- O openGym (licença AGPL) serve só de fonte de ideias: nenhum código nem dado dele é copiado.
- Lista base (26/11): um exercício base por nome; o equipamento e a pegada ou variação são escolhidos nas filas do detalhe e na folha de escolha; cada combinação tem histórico, evolução e recordes próprios (resposta 1A do dono). As variações que saíram da lista e tinham histórico (ou estavam num treino) viram exercícios próprios em "Meus", com o histórico.
- Exercício próprio (26/11, resposta 1A): um grupo principal (onde ele aparece no filtro da lista) e vários músculos principais e secundários; não há vários grupos.
- Cardio na meta da semana (26/11): é uma escolha da pessoa nos Ajustes, e começa desligada (resposta 1A).
- Protótipo com etapas futuras (27/11): o botão escondido [data-act="proto-app"] ("Só o app") esconde os desenhos de etapas futuras que mudam telas já construídas; o workflow "Referências do protótipo" toca nele antes de cada referência. A cada etapa construída, o Claude do chat tira dali o que ela fez.
- Plano de segurança antes do lançamento (27/11), com as 12 regras permanentes no PROJECT_RULES (seção 15, Segurança permanente).
- Respostas ao relatório da lista base (28/11): "Criar treino novo" pelo detalhe aberto no treino em andamento cria o treino e mostra o aviso, sem sair do treino (1A); na junção cuja combinação está escondida, o exercício que sairia vira um exercício próprio, em Meus, com o histórico, como os 105 que saem (2B); a biblioteca guarda a versão conferida e as aberturas normais só conferem a versão e a contagem, com a conferência completa quando a versão muda ou quando um exercício próprio é criado, renomeado, arquivado, restaurado ou apagado (3A); as folhas ficam a 96 % e as perguntas "Descartar exercício?" e "Descartar treino?" no meio da tela, como o iOS 26 desenha, e o protótipo é atualizado depois do merge (4A).
- Respostas ao relatório da parte 2 do "Ajustar o treino na hora" (PR #45, 11/12): cada série do treino guarda a série do plano de onde veio, e cada exercício do treino o exercício que o plano tinha ali no começo (campos do V9, ainda não lançado); o "Atualizar o treino" compara por essa ligação e com o plano do começo do treino, e o que mudou no plano durante o treino não volta como mudança (1A e 2A); sem carga no plano, o texto mostra "— → 20 kg". "Ordenar segurando" com o exercício sob o dedo, soltar no lugar sem mudar a ordem e a lista rolando sozinha perto das bordas, com o VoiceOver nas setas: diferença proposital do protótipo, que o dono atualiza depois do merge (3B). Ficam o "Desfazer a troca de dia" depois que o dia de origem passou (4A), a borda branca a 55 % da região aberta (5A), a linha do treino movido escondida quando o treino de hoje já foi feito e o "Não há mais dias nesta semana" com os dias seguintes em trocas (7A). Os grupos da folha do dia da Programação em #9B9BA1 (6A). O job das larguras (375 e 430 pt) roda também deslizar, mover, M4 e ordenar segurando, com prazo de 75 min, e começa depois do "Unit tests and Release", para as 3 partes começarem primeiro no limite de 5 máquinas macOS do plano grátis (8A). A linha "Programação semanal" continua escondida no Treinos sem treino; o dono atualiza o protótipo (9A).
