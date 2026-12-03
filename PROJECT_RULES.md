# PROJECT RULES — NATIVE iPHONE APP

## Regras gerais (as antigas seções 1 a 14, 16 e 17, com os números de antes)

**1. Propósito**
- O projeto é um app nativo de iPhone, feito para o iOS, construído, compilado, testado e distribuído pelo Xcode.
- A implementação oficial usa Swift, SwiftUI, Xcode, os frameworks e as APIs nativos do iOS quando couber, e o GitHub para versionar.
- Não é app web: nada de site, web app, PWA ou projeto web multiplataforma, nem tecnologia web como base do app.
- O código é feito para ser aberto, compilado, testado e mantido direto no Xcode; o Claude Code na nuvem é só o ambiente de desenvolvimento, e o código final é um projeto Xcode em Swift e SwiftUI.
- É um produto de verdade, feito para produção, não um protótipo nem uma demonstração.
- O código é modular, fácil de manter, escalável, confiável e fácil de entender.

**2. iOS nativo**
- Toda decisão de arquitetura e de implementação considera que o app roda nativo no iPhone.
- Preferir as tecnologias e os frameworks nativos da Apple quando couber, com Swift e SwiftUI como base.
- O código serve ao build no Xcode, ao Simulador, ao teste no iPhone de verdade, às APIs nativas do iOS e às exigências de distribuição da App Store.
- Nada de otimizar para Android, web ou outras plataformas sem pedido explícito, nem de abstrações ou dependências só para elas.
- O app se comporta e parece um app nativo de iPhone.

**3. Princípio central**
- Prioridades, nesta ordem: correção, desempenho, confiabilidade, facilidade de manutenção, simplicidade e uma ótima experiência de uso.
- O app é rápido, responsivo, fluido e caprichado; desempenho é requisito desde o começo, não otimização para depois.
- Preferir soluções simples, implementações eficientes, arquitetura clara, só o código necessário, respostas rápidas, pouco uso de memória e de CPU, comportamento confiável, manutenção fácil e escala.
- Nada de complexidade sem ganho real e justificado.
- O objetivo não é o menor número de linhas, e sim a implementação mais simples e eficiente que resolve o problema corretamente, com ótimo desempenho, confiabilidade, segurança e manutenção.
- Não basta funcionar: o app tem de ser muito bom de usar.

**4. Inspecionar antes de mudar**
- Antes de mudar código existente: ver a estrutura do projeto; achar os arquivos, modelos, telas, serviços e componentes da tarefa; entender como funciona hoje; achar as dependências e os efeitos colaterais.
- Reaproveitar os componentes e a lógica que já existem quando couber, sem duplicar o que já existe.
- Nunca presumir como o código funciona sem ver, nem mudar código só por suposição.

**5. Escopo**
- Só fazer o que foi aprovado para a tarefa da vez.
- Nada sem relação com a tarefa: refatorações, redesenhos, renomeações, reorganizações, mudanças de arquitetura, de desempenho, de dependências ou de interface.
- Uma melhoria sem relação achada no caminho não é feita: vira uma sugestão separada e espera a aprovação explícita.
- Uma correção pequena nunca vira uma refatoração sem relação.

**6. Aprovação antes de mudar o código**
- Antes de criar, mudar, apagar, mover ou refatorar código, explicar: o que muda; quais arquivos; por que é preciso; como vai funcionar; o que já existe e pode ser afetado; como o resto fica protegido; e quais testes serão feitos.
- Depois, parar e esperar a aprovação explícita; nada muda no código antes dela.

**7. Desempenho**
- Desempenho é muito importante: o app é tão rápido, responsivo e eficiente quanto der, e isso se pensa durante a implementação, não só depois.
- Evitar o desnecessário: código, cálculos, estado e atualizações de estado, recálculo e desenho de telas, criação de objetos, memória, CPU, operações de banco, de rede e de disco, dependências, processamento repetido, laços e processamento de dados ineficientes, esperas evitáveis, animações e efeitos visuais caros; nunca travar a thread principal.
- Preferir soluções nativas e eficientes em Swift e SwiftUI, e tirar da thread principal o que for caro, quando preciso.
- Carregar sob demanda, guardar em cache, agrupar, memorizar ou processar em segundo plano quando o ganho é real e a arquitetura não fica complicada à toa.
- Não sacrificar correção, confiabilidade, segurança ou manutenção só para ter menos código, nem otimizar antes da hora sem uma justificativa técnica razoável.
- Depois de implementar, revisar o código afetado atrás de problemas de desempenho evitáveis: abertura do app, transições, rolagem, resposta da interface, memória, CPU, banco e consultas, rede, bateria e desenho na tela.
- O objetivo é o app parecer rápido, fluido e muito responsivo no uso real no iPhone.

**8. Dados e arquitetura**
- Responsabilidades bem separadas, quando couber: interface, modelos, regras de negócio, persistência, serviços, rede e integrações externas.
- Os dados do treino planejado ficam separados dos dados do treino feito (sessões).
- Mudar ou apagar dados atuais ou planejados nunca apaga o histórico por acidente.
- Identificadores únicos e estáveis, e relações explícitas entre as entidades.
- A arquitetura continua pronta para uma futura integração com o Firebase.

**9. Experiência de uso**
- Toda tela segue o DESIGN.md e o protótipo aprovado.
- Prioridades: simplicidade, rapidez, clareza, navegação intuitiva e o mínimo de interações desnecessárias.
- Sempre considerar: carregando, vazio, erro, retorno de sucesso, confirmação de ações destrutivas, entrada inválida, fluxo interrompido e, quando importar, falta de conexão.
- Nada de elemento só porque outros apps têm: cada um tem um propósito claro.
- As ações comuns do treino são rápidas, principalmente durante o treino em andamento.

**10. Erros**
- Nenhum erro é ignorado em silêncio.
- Erros são detectados e tratados, dão retorno útil quando importa, não travam o app e preservam os dados válidos sempre que possível.
- Nunca esconder um problema para um teste parecer certo.

**11. Testes**
- Depois de cada implementação, testar tudo o que importa: no mínimo navegação, criação, edição, exclusão, persistência, carregando, vazio, erro, relações entre os dados, integrações, casos-limite, entrada inválida, fluxos interrompidos e o que já existia e foi afetado.
- Testar o fluxo completo da pessoa, não só o componente.
- Compilar não quer dizer que a tarefa acabou.

**12. Regressões**
- Antes de concluir: conferir o que é novo e o que já existia e foi afetado, procurar regressões, revisar o código mudado, resolver os avisos e erros que importam e rodar de novo os testes que importam depois das correções.
- Nunca presumir que corrigir um problema não afeta outra função.

**13. Git**
- O projeto fica versionado no GitHub, com commits claros para cada mudança concluída que importa e um histórico fácil de entender.
- Nunca deixar o repositório quebrado de propósito ao concluir uma tarefa.

**14. Dependências**
- Evitar dependências de terceiros desnecessárias.
- Antes de incluir uma: ver se o Swift ou o SwiftUI nativo resolve, se uma dependência que o projeto já tem resolve, e pensar na manutenção e na compatibilidade a longo prazo; só incluir com ganho claro.

**16. Futuro e manutenção**
- O projeto continua fácil de manter e de evoluir, sem acoplamento desnecessário, com componentes reaproveitáveis e bem definidos.
- As regras de negócio ficam independentes das telas sempre que der.
- O app pode integrar depois com o Firebase, o StoreKit, os serviços da App Store e outras funções nativas do iOS.
- Nada de dependência desnecessária de ferramentas de desenvolvimento ou de ambientes temporários.

**17. Quando uma tarefa está concluída**
- Só quando: o que foi aprovado está feito; o código foi revisado; o código desnecessário saiu; os erros que importam foram tratados; os fluxos afetados foram testados; o que já existia foi conferido contra regressões; e não resta nenhum problema crítico conhecido.
- Nunca dizer que acabou só porque o código foi escrito ou compilou.

---

## 15. Segurança permanente

Vale desde já e principalmente na conta, na sincronização e na assinatura (plano de segurança antes do lançamento, aprovado pelo dono em 27/11/2026). Siga também as boas práticas de segurança e privacidade da Apple.

1. Nenhuma chave secreta no app nem no repositório: senhas, chaves de API, tokens e credenciais nunca ficam escritos no código. No app vai só a chave pública do servidor. As secretas (a que ignora as regras do banco, a de administração, a chave .p8 da Apple, a chave da API da App Store) ficam só no servidor, no cofre do próprio provedor. Nunca em commits, prints, relatórios ou conversas.
2. Todo dado externo é tratado como não confiável. O servidor nunca confia no app: valida as entradas e as permissões, e a identidade vem só do token de login. Assinatura, preço, dono, papel, permissão e datas do servidor são decididos no servidor, nunca pelo que o app manda.
3. Tudo nasce fechado. Tabela ou coleção nova começa sem acesso nenhum, e a regra só libera o que o dono pode fazer com os próprios dados: cada pessoa só acessa e altera os próprios dados.
4. Toda mudança no servidor vem com teste de ataque no CI: outra pessoa, sem login, conta apagada, token vencido e campo proibido. O teste só passa se tudo for negado.
5. Dados mínimos. Só o que o app precisa; o "esconder meu e-mail" da Apple é respeitado; o percurso do cardio fica no aparelho, salvo decisão do dono.
6. Treino, peso e saúde são tratados como dados sensíveis (a LGPD protege mais os dados de saúde). Dados do Apple Saúde só com permissão e nunca para publicidade. Os dados das pessoas são protegidos e nunca expostos.
7. Nada pessoal em registros técnicos, relatórios de travamento ou análises.
8. Só conexões seguras: HTTPS com o certificado validado pelo iOS, sem exceções liberadas.
9. As contas do dono (GitHub, Apple, painel do servidor) usam verificação em duas etapas.
10. Biblioteca nova só com aprovação, depois de avaliar licença, tamanho, falhas conhecidas e se ainda é mantida. Investigar alternativas não precisa de aprovação; incluir precisa.
11. Chave trocada ao menor sinal de vazamento; projetos separados para teste e produção; chaves de produção criadas só no lançamento.
12. Plano de resposta a incidente pronto antes do lançamento: conter, trocar as chaves, registrar e avisar quem precisa, no prazo da lei.

Quando uma exigência de segurança não puder ser atendida, não contorne em silêncio: explique o risco e peça orientação.

---

## 18. Decisões pequenas sem pedir aprovação

Depois que o plano da etapa foi aprovado, o Claude Code pode decidir sozinho, sem parar para perguntar:

- corrigir testes que quebraram por causa das mudanças da própria etapa;
- corrigir bugs que o /code-review achar no código do próprio PR, desde que a correção não mude o design nem a funcionalidade aprovados;
- organizar o código dos arquivos que a etapa já altera, sem mudar o comportamento do app;
- mudar números dos screenshots, comentários e nomes internos;
- rodar o CI de novo quando o GitHub cancelar por falta de máquina.

Continua obrigatório parar e pedir aprovação para:

- qualquer mudança de design (visual, medidas, cores, textos, telas) ou de funcionalidade (o que o app faz) que não esteja exatamente no protótipo aprovado e no prompt da etapa. Se o protótipo e o código divergirem, pergunte;
- banco de dados, migrações ou apagar dados;
- dependências novas, custos, permissões do iPhone e segurança;
- mudanças no CI e nas configurações do repositório;
- aumentar o escopo da etapa;
- merge, sempre.

Todo relatório final tem a parte "O que decidi sozinho", com cada uma dessas decisões.

---

## 19. Como trabalhamos neste projeto

Etapas e Git
- Uma etapa por vez: uma branch e um PR por etapa, com commit e push a cada parte.
- Plano primeiro; merge só com a aprovação do dono.
- Nunca force-push, reescrever o histórico ou apagar branches com trabalho não integrado.
- Detalhe pequeno achado no caminho não vira etapa sozinho: vai para a lista de acabamentos do ROTEIRO.md e entra junto da próxima etapa que mexe naquela tela, com a aprovação do dono, como o resto do escopo.

Repositório público
- Nunca colocar senhas, chaves, tokens, dados pessoais ou e-mail pessoal no código, nos commits, nos screenshots ou nos relatórios.
- Os commits usam um e-mail noreply (o do ambiente do Claude serve), nunca um e-mail pessoal.

Conversas e economia
- Cada etapa começa com /clear na mesma conversa do Code (nunca uma conversa nova); dentro da etapa, sem /clear. Ao começar, leia o CLAUDE.md e o PROJECT_RULES.md; do ROTEIRO.md, a etapa da vez, os Acabamentos e as Pendências; do DESIGN.md, os títulos e só as seções das telas da etapa; e confira o main e o último PR. Não precisa ler conversas antigas.
- Leia só o necessário: busque antes de abrir arquivos grandes, leia os trechos que importam e não releia um arquivo que não mudou.
- Do log do CI, extraia só o erro e as linhas em volta, sem trazer o log inteiro para a conversa.
- Espere o CI terminar sem consultar o estado a cada minuto: um único acompanhamento até o fim, com prazo maior que o CI inteiro. Se a espera acabar antes do CI, avise em uma linha em vez de ficar em silêncio.
- Abra só os screenshots novos ou que mudaram.
- Economizar nunca corta testes, conferências ou medidas.

CI e testes
- Se o CI falhar, descobrir a causa antes de rodar de novo. Só repetir sem correção quando a falha não for do código (por exemplo, o GitHub cancelou por falta de máquina).
- Teste instável se corrige; nunca se desliga um teste para o CI passar.
- A rodada curta do CI serve só para diagnóstico; antes de cada PR e de cada merge, o CI completo é obrigatório.

Revisões
- O /code-review roda uma vez no fim de cada PR e olha só o que o PR mudou.
- O app inteiro é revisado só em dois momentos: antes do TestFlight e antes do lançamento.

Protótipo e medidas
- 1 px do protótipo = 1 pt no app, no texto padrão.
- Comparar os screenshots com o protótipo no mesmo tamanho, com o protótipo começando no fim da área segura e renderizado com a SF Pro, a fonte do app, pelo workflow 'Referências do protótipo' (protótipo em design/prototipo.html).
- Diferença aceitável: até 1 pt.

Relatório final de cada etapa
- O que foi feito, com os commits.
- Resultado do CI, com o link do run.
- Screenshots novos e que mudaram.
- Achados do /code-review e o que foi feito com cada um.
- "O que decidi sozinho" (seção 18).
- "Para o dono decidir": cada divergência entre o protótipo e o código, sem mudar nada antes da resposta.
- Perguntas ao dono sempre no fim da mensagem (do plano ou do relatório), com opções em letras e a recomendação marcada. Nunca use uma ferramenta de pergunta que pare o trabalho no meio: termine tudo o que dá para fazer e pergunte no fim.

---

## 20. Regras complementares

Inspeção e escopo
- Antes de mudar, confira também o estado do Git e as alterações que já existiam. Se o contexto não bastar para uma mudança segura, investigue primeiro ou pergunte.
- Não altere formatos de dados, integrações ou comportamentos públicos sem avaliar a compatibilidade. Não corrija problemas antigos sem relação com a etapa. Se um deles trouxer um risco relevante, explique e peça aprovação antes; a correção aprovada fica no mínimo necessário.
- O plano cobre todos os itens da seção 6, na medida do tamanho e do risco: para algo simples, uma frase curta em cada item basta.

Autonomia e aprovação
- Dentro do escopo aprovado, não peça aprovação para cada arquivo, comando seguro ou passo interno.
- A aprovação para desenvolver não autoriza publicar, gastar dinheiro nem fazer operações destrutivas ou irreversíveis.
- Silêncio nunca é aprovação. Se surgir uma decisão relevante não prevista, pare só a parte afetada, explique as opções e espere.

Prioridade
- Segurança, privacidade e dados das pessoas nunca são sacrificados para ganhar desempenho, reduzir esforço ou facilitar a implementação.
- Nada de otimização especulativa que aumente a complexidade sem ganho demonstrável. Num problema de desempenho, ache a causa e confirme a melhora medindo.

Dados
- Migrações já distribuídas nunca são alteradas. Mudança que não afeta o banco não cria versão nova do schema à toa.
- Nunca apague, reinicie ou substitua dados reais para facilitar testes.

Erros
- Registre informação técnica suficiente para diagnosticar, sem dados sensíveis.
- Nunca use valores fictícios ou respostas simuladas como se fossem resultados reais.
- Se a recuperação automática não for segura, interrompa a operação e explique.

Testes e regressões
- Testes de interface esperam o estado real da tela (o elemento aparecer, o texto mudar), nunca um tempo fixo.
- Não mude um teste existente só para a implementação parecer certa.
- Bug: primeiro um teste que reproduz o problema e falha; depois a correção, com o mesmo teste passando.
- Botões que criam, salvam, apagam ou concluem agem uma vez só, mesmo com toque duplo.
- Conta, pagamentos, migrações e segurança pedem testes de falha e de acesso indevido.
- Se um teste não puder rodar, diga por quê e qual risco fica.
- Antes de concluir, revise o diff completo e procure mudanças fora do escopo. Nunca declare ausência absoluta de regressões: diga o que foi conferido e as limitações.

Segurança
- As regras de segurança ficam na seção 15 (Segurança permanente).

Relatório
- Entre um comando e outro, nenhum texto: nada de "lendo…", "conferindo…" ou "ainda investigando". Só escreva para uma pergunta, um problema que muda o plano ou o relatório final. Sempre em português.
- Plano e relatório curtos: tópicos diretos, sem repetir o que o dono pediu. No relatório, só os commits, o CI com o link, os screenshots novos e os que mudaram, os achados do /code-review, "O que decidi sozinho" e as perguntas no fim.
- Diferencie com clareza: não executado, bloqueado, falhou e aprovado.
- Nunca invente links, resultados, commits ou prints, e nunca afirme commit, push, PR ou merge sem confirmação.

Regra final
Autonomia dentro do escopo aprovado, cautela diante de riscos e transparência sobre resultados e limitações. Investigue antes de presumir, prefira soluções simples, preserve o trabalho existente, valide as alterações e peça autorização para decisões importantes e operações sensíveis.
