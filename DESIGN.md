# DESIGN.md — Guia de estilo do Fiolift

Este guia diz como o Fiolift deve parecer e se comportar. Ele vale para toda tela nova e para toda mudança visual. Leia junto com o `CLAUDE.md` e o `PROJECT_RULES.md`.

## 1. De onde vêm as medidas

1. **O protótipo aprovado é a referência.** O protótipo "Iron Flow — visual novo" fica em `design/prototipo.html` (fora do app) e mostra cada tela aprovada. Quando este guia e o protótipo divergirem, vale o protótipo, e o guia deve ser corrigido no mesmo PR.
2. **As imagens de referência saem do workflow "Referências do protótipo"** (manual, `.github/workflows/prototype-references.yml`): ele abre o protótipo no WebKit do macOS, com a SF Pro de verdade, e salva uma imagem de cada tela e estado que tem screenshot no CI, com o mesmo nome e o mesmo tamanho, com o protótipo começando no fim da área segura. Os passos de cada imagem ficam em `ci/prototype-references.json`; as imagens ficam no run e na pasta `prototipo/` do branch `ci-prototipo`.
3. **1 px do protótipo = 1 pt no app**, no tamanho de texto padrão do iPhone. Os prints do CI usam o iPhone 17 (402 × 874 pt).
4. **O prompt de cada etapa traz as medidas exatas das telas daquela etapa.** Este guia traz o que é comum a todas: cores, fonte, tamanhos de texto, espaçamentos, cantos e componentes.
5. **Nada de valores soltos.** Use sempre `Theme.Colors`, `Theme.Metrics`, `scaledFont` e os componentes da seção 6. Uma cor ou um componente novo entra primeiro aqui e no `DesignSystem/`, e só depois na tela.
6. **As notas do protótipo não entram no app.** As frases cinzas no pé das telas do protótipo (10, `--faint`), como "Protótipo · os números são exemplos" ou "Toque no ✓ para marcar a série · …", são notas para quem testa o protótipo e nunca entram no app.
7. **Mudanças neste guia só com a aprovação do dono do projeto.**

## 2. Princípios

- **Só modo escuro.** O app ignora a aparência do aparelho: cada cor tem um valor só no catálogo.
- **SF Pro, a fonte do sistema, em todos os textos do app**, sempre por `scaledFont(_:weight:)`, que mantém o Dynamic Type (o texto cresce com a configuração do iPhone). A fonte do sistema acompanha sozinha o "Texto em negrito" do iPhone. O app não leva nenhum arquivo de fonte.
- **Os componentes do próprio iOS continuam os do sistema:** barra de abas, alertas, menus, folhas de confirmação e teclado.
- **Preto, branco e cinza, com o azul só em detalhes.** O botão principal é branco com texto e ícone pretos (`primaryButton` e `primaryButtonText`). O azul (`AccentColor`) fica só nos detalhes: anel da semana, ponto de dia programado, barra de progresso do treino, anel do descanso, ✓ da série feita (fundo azul, ✓ branco), contorno e marca do exercício escolhido no seletor, marcas de Personalizar, interruptores, os músculos principais do boneco e a linha e os pontos do gráfico de evolução. Nada de azul escrito direto no código: sempre a cor `AccentColor` do catálogo, porque a cor do destaque vai poder ser escolhida (etapa S7). `Color.accentColor` segue o tint em volta, e dentro das abas o tint é o branco da aba escolhida; o que precisa do azul ali (o boneco e o gráfico do detalhe do exercício) usa `Theme.Colors.accent`, a cor do catálogo sem depender do tint. O cinza-claro (`LightAccent`) é para links, ícones e o "‹ Voltar".
- **Vidro do iOS 26 (Liquid Glass) só no que flutua sobre o conteúdo:** a barra de abas do sistema, a barra "Treino em andamento", a barra do descanso, os botões redondos (⌄ e ⋯ do treino, ⋯ do editor e ⋯ do detalhe do exercício), os botões secundários do "Treino de hoje" e as folhas do sistema. Nada de vidro em cartões, linhas, fundos de tela ou avisos. Com "Reduzir transparência", o próprio iOS deixa o vidro fosco; o app não troca o vidro por cor sólida.
- **Números com largura fixa** (`.monospacedDigit()`) onde mudam enquanto a pessoa olha: cronômetro, descanso, kg, contagens.
- **Área de toque de pelo menos 44 × 44 pt** em tudo que se toca, mesmo quando o desenho é menor. A exceção são as séries do editor do treino (ver Acessibilidade).
- **Toda lista e toda tela que carrega dados tem estado vazio**, e toda ação que apaga algo pede confirmação, com a opção perigosa em vermelho.

## 3. Cores

Todas ficam em `Resources/Assets.xcassets` e são lidas por `Theme.Colors` (ou `Color.accentColor`). Os valores são os do protótipo "Iron Flow — visual novo" (novembro de 2026).

### Base

| `Theme.Colors` | Hex | Protótipo | Uso |
|---|---|---|---|
| `screenBackground` | #000000 | `--bg` | Fundo das telas; também o texto preto sobre as cores dos tipos de série |
| `cardBackground` | #121214 | `--card` | Cartões |
| `cardBorder` | #232326 | `--border` | Borda de 1 pt dos cartões e dos avisos; trilho do anel e −15/+15 do descanso |
| `rowSeparator` | #1E1E21 | `--sep` | Linha entre as linhas de um cartão |
| `brightText` | #F5F5F7 | `--fg` | Texto principal |
| `mediumText` | #C8C8CD | `--dim` | Texto entre o principal e o secundário (durações, contagens) |
| `secondaryText` | #9B9BA1 | `--muted` | Texto secundário, explicações, rótulos |
| `dimText` | #8C8C92 | `--faint` | Texto apagado: setas ›, datas, letras de dia sem treino |
| `futureDayText` | #7D7D83 | `--future` | Dias que ainda vão chegar, coluna ÚLTIMA |
| `Color.accentColor` | #3D7BF0 | `--accent` | O azul dos detalhes (seção 2) |
| `lightAccent` | #D1D1D6 | `--accent-soft` | Links, ícones, "‹ Voltar", ✓ da série atual, ponto da barra do treino |
| `primaryButton` / `primaryButtonText` | #F5F5F7 / #000000 | `--white` / `--bg` | Botão principal: "Iniciar", "Criar treino", "Concluir", os ▶, "Pular", "Adicionar", o botão de ação das folhas; também o dia treinado, o número da série válida atual e o chip de grupo escolhido |
| `selectedTab` | #FFFFFF | `.tab[aria-current]` | A aba escolhida da barra de abas do sistema (o `tint` da `TabView`) |
| `iconTileBackground` | #1E1E21 | `--chip` | Quadradinho atrás dos ícones |
| `setFieldBackground` | #1E1E21 | `--input` | Campos, botões cinza das folhas, avisos |
| `unplannedDayBackground` | #1E1E21 | `--field` / `--plan-off` | Dia sem treino programado |

### Destaque (treino de hoje, meta da semana)

| `Theme.Colors` | Valor | Protótipo | Uso |
|---|---|---|---|
| `highlightBackground` | #0A0A0B | `--hero` | Fundo do destaque |
| `highlightBorder` | branco 14% | `--hero-border` | Borda do destaque, por dentro |
| `highlightLine` | branco 18% | `--hero-line` | Contornos dentro do destaque (chips), escolha de uma grade, cartão do exercício atual |
| `highlightText` | #F2F2F4 | `--hero-text` | Texto no destaque |
| `highlightSecondaryText` | #A6A6AC | `--hero-sub` | Texto secundário no destaque; coluna ÚLTIMA da série atual |
| `highlightLabel` | #A6A6AC | `--hero-eyebrow` | "TREINO DE HOJE" |
| `highlightBadge` | branco 10% | `--pill` | Cápsulas "Programado", "HOJE", "Abrir ˄"; escolha de uma grade |
| `highlightGlow` | branco 10% | `inset 0 1px 0` | Brilho de 1 pt na borda de cima do "Treino de hoje" do Início, por dentro (`highlightStyle(…, glow: true)`) |

### Semana

| `Theme.Colors` | Hex | Protótipo | Uso |
|---|---|---|---|
| `ringTrack` | #232326 | `--track` | Trilho do anel e dias passados sem treino |
| `markedDayBackground` / `markedDayNumber` / `markedDayBorder` | #1C1C1F / #D1D1D6 / #8E8E94 | `--manual-bg` / `--manual-text` | Dia marcado como treinado (tracejado de 1,5 pt) |
| `plannedDayBackground` / `plannedDayLetter` | #2A2A2D / #F2F2F4 | `--plan-on` / `--plan-on-text` | Dia com treino programado |

O dia treinado no app é um círculo `primaryButton` com o número em `primaryButtonText`. O ponto azul do dia programado e o arco do anel usam `accent` (o `Color.accentColor` fica branco dentro das abas, que têm o `tint` branco; por isso, dentro delas, o azul é sempre `accent`).

### Treino em andamento e editor

| `Theme.Colors` | Hex | Uso |
|---|---|---|
| `currentSetBackground` | #1C1C1F | Linha da série atual |
| `currentSetBorder` | branco 35% | Contorno de 1,5 pt da linha da série atual, por dentro |
| `currentCheckBorder` | branco 55% | Contorno de 2 pt do ✓ da série atual ainda não marcada (o ✓ em `lightAccent`) |
| `currentFieldBackground` | #2C2C30 | Campos da série atual |
| `currentSuggestionText` | #9B9BA1 | Sugestão nos campos da série atual |
| `suggestionText` | #84868B | Sugestão (da última vez ou do plano) num campo vazio |
| `controlBorder` | #34363C | Contorno de 1,5 pt do ✓ das séries que não são a atual |
| `selectedCardBackground` | #1C1C1F | Exercício escolhido no seletor (contorno azul) |
| `dashedBorder` | #3A3D44 | Borda tracejada de "Adicionar exercícios" |

### Regiões dos músculos e caixas de marcar

| `Theme.Colors` | Valor | Uso |
|---|---|---|
| `muscleBoxBackground` | branco 4,5 % | Caixa dos músculos da região aberta, nos filtros de Exercícios e do seletor (borda de 1 `cardBorder`) |
| `openRegionBorder` | branco 55 % (o mesmo valor de `currentCheckBorder`) | Contorno da região cujo músculo está escolhido |
| `checkboxBorder` | #5A5A60 | Anel de 2 pt da caixa não marcada ("Atualizar o treino Push?", "Filtrar treinos"); marcada, círculo `accent` com o ✓ branco. Também o fundo do escolhido em "Mês \| Ano" |

### Histórico (Corrigir, filtro e Ano)

| `Theme.Colors` | Hex | Uso |
|---|---|---|
| `raisedControlBackground` | #2A2A2E | O círculo do número da série em Corrigir treino, o trilho de "Mês \| Ano", os dias sem treino no Ano e o "Salvar" desligado (com o texto em `dimText`) |
| `accent` 14 % e 45 % | — | Fundo e contorno da faixa "Só Push" do filtro; o botão do filtro ligado é `accent` com o ícone branco |
| `failureSet` 12 % | — | O círculo do − das séries em Corrigir treino (o − em `failureSet`); o contorno de 2 pt do campo inválido e o aviso embaixo também em `failureSet` |

### Tela bloqueada de exemplo ("Avisar quando o descanso acabar?")

| `Theme.Colors` | Valor | Uso |
|---|---|---|
| `lockScreenTop` / `lockScreenMiddle` | #2C2C30 / #141416 | Luz de cima da tela bloqueada, sobre preto (`radial-gradient(120% 90% at 50% 0%)`) |
| `noticeBackground` | #30343E a 82% | Fundo do aviso |
| `noticeText` / `noticeSecondaryText` | #DDE1EA / #AEB4C2 | Texto do aviso e "agora" |
| `appIconTop` / `appIconBottom` / `appIconBorder` | #26262B / #060607 / branco 16% | O ícone do app no aviso |

### Detalhe do exercício (boneco e gráfico)

| `Theme.Colors` | Valor | Protótipo | Uso |
|---|---|---|---|
| `accent` | #3D7BF0 (a `AccentColor` do catálogo) | `--m-pri`, `--accent` | Músculos principais no boneco e o quadradinho de PRINCIPAL; linha e pontos do gráfico; o fundo da linha é a mesma cor a 12% |
| `muscleSecondary` | #30569C | `--m-sec` | Músculos secundários no boneco e o quadradinho de SECUNDÁRIOS |
| `muscleInactive` | #2C2C30 (o mesmo valor de `currentFieldBackground`) | `--m-off` | Músculo que o exercício não usa |
| `figureBase` | #1E1E21 (o mesmo valor de `iconTileBackground`) | `--m-skin` | Cabeça, pescoço, mãos, joelhos e pés |
| `chartRule` | #3A3A3F | `#3A3A3F` | Risquinho dos meses e linha vertical do ponto escolhido |
| `sheetListSeparator` | branco 8% | `rgba(255, 255, 255, .08)` | Linha entre os tipos da folha "Tipos de máquina" |

As linhas horizontais do gráfico são `cardBorder`; os valores do eixo e os meses, `dimText`; o ponto escolhido é `brightText` com contorno azul, e os outros pontos têm contorno `cardBackground`.

### Tipos de série

| `Theme.Colors` | Hex | Fundo do número |
|---|---|---|
| `warmupSet` (aquecimento) | #F5B83D | a mesma cor a 16% |
| `feederSet` (preparatória) | #A98BF5 | a mesma cor a 17% |
| `failureSet` (falha) | #F36367 | a mesma cor a 16% |
| `dropSet` (drop set) | #FF8A3D | a mesma cor a 16% |
| `restPauseSet` (rest-pause) | #FF6FAE | a mesma cor a 16% |
| válida | `mediumText` | `unplannedDayBackground` |

Na série atual, o número fica na cor do tipo, cheia, com o número preto; a válida atual fica em `primaryButton`. No detalhe do treino (Histórico) e no histórico do exercício, o número da válida fica num círculo cinza (`unplannedDayBackground`, com o número em `secondaryText`), como no protótipo. A legenda do editor só mostra Drop set e Rest-pause quando o treino usa; 12 entre os itens e 6 entre as linhas.

`exerciseGroup` (#30D5C8, verde-água) é a cor do bi-set e do tri-set: a faixa de 3 à esquerda dos cartões e o "BI-SET" ou "TRI-SET".

O vermelho de ações perigosas ("Excluir", "Descartar") é o mesmo `failureSet` (#F36367).

## 4. Tipografia

### Fonte e pesos

SF Pro, a fonte do sistema (`.system(size:weight:)` dentro do `scaledFont`), só nestes cinco pesos:

| Peso no código | No protótipo |
|---|---|
| `.regular` | 400 |
| `.medium` | 500 |
| `.semibold` | 600 |
| `.bold` | 700 |
| `.heavy` | 800 |

Todo texto usa `scaledFont(tamanho, weight:)`. Nunca `.font(.headline)`, `.font(.system(...))` direto na tela ou tamanho fixo. O "Texto em negrito" do iPhone deixa a fonte do sistema mais pesada sozinha; o app não faz nada para isso. O espaçamento entre letras (`.tracking`) é o `letter-spacing` do protótipo.

**Altura de linha.** O `normal` do CSS é a altura de linha da própria SF Pro, que muda com o tamanho: o desenho troca de Text para Display a partir de 20 pt. Os textos que têm `line-height` próprio no CSS do protótipo passam o mesmo valor em `scaledFont(tamanho, weight:, lineHeight:)`: 1,05 nos títulos grandes, 1 no número do anel da semana, 1,4 nos textos das folhas e no treino sem exercícios, 1,35 no aviso e nos textos pequenos das linhas de Treinos, da meta e do tipo da série. A sobra (o que a linha ganha ou perde) é calculada sobre a altura real da SF Pro naquele tamanho e peso (`SystemFont.lineHeight`), nunca sobre uma razão fixa: metade acima e metade abaixo do texto, e toda ela entre duas linhas. Quando um título com altura de linha menor que a da fonte (1,05) quebra em duas linhas ou mais, as linhas ficam com a altura própria da SF Pro entre elas, uns 4 pt a mais por linha num título de 29: o SwiftUI não aproxima as linhas além disso, e o dono aceitou assim. O espaço acima da primeira linha e abaixo da última segue o protótipo. Os ícones não são texto: vêm do catálogo `Icons` pelo `AppIcon`, no tamanho do protótipo, e crescem com o texto (seção 6, Ícones).

**Linha do WebKit (`webKitLine`).** O WebKit do protótipo guarda a altura de linha em pixels inteiros, arredondada para baixo: 16 num texto de 12 a 1,4 (16,8 no iOS), 18 num de 13 a 1,4, 17 num de 14 a 1,25 e 13 na linha normal de 11 (13,33 no iOS). Nas telas da lista base (aba Exercícios, seletor, detalhe do exercício, formulário do exercício próprio e as folhas novas), os textos de 11 pt, os de 12 pt em duas linhas e os nomes da legenda dos músculos usam `scaledFont(_:webKitLine: true)` (e `SectionTitle(_:webKitLine: true)`), e ficam a até 1 pt do protótipo. As outras telas continuam com a linha do iOS até a etapa de cada uma.

### Papéis de texto (tamanho em pt no texto padrão)

| Papel | Tamanho e peso | Detalhes | Exemplo |
|---|---|---|---|
| Título de tela | 29 heavy | espaçamento −0,5; altura de linha 1,05 | "Treinos", nome no editor, "Programação semanal" |
| Nome do treino de hoje | 26 heavy | altura de linha 1,05 | Destaque do Início |
| Número grande | 46 heavy | unidade em 17 | Editor de peso e altura |
| Número de cartão | 19 heavy | unidade em 12 semibold `secondaryText` | Resumo do Início, "3 de 4 treinos" |
| Marca | 17 heavy | espaçamento 0,5 | "FIOLIFT" no topo do Início ("Fiolift" para o VoiceOver) |
| Título de folha | 17 heavy | `brightText` | "Concluir treino?" |
| Texto de folha | 13 regular | `secondaryText`; altura de linha 1,4 | Explicação abaixo do título |
| Nome de treino em cartão | 15 heavy | | Grade de Treinos |
| Botão | 15 bold | | Botões das folhas e "Iniciar" do destaque |
| Título de linha | 14 bold | | Linhas de lista |
| Subtítulo de linha | 12 (Início) / 11 (Treinos e folhas) | `secondaryText`; altura de linha 1,35 nos cartões de Treinos | "5 exercícios · 55 min" |
| Link / ação de seção | 13 semibold | `lightAccent` | "Personalizar", "Ver tudo" |
| Botão de vidro do destaque | 13 semibold | `highlightText` | "Escolher outro", "Treino livre" |
| Aviso (toast) | 13 semibold | altura de linha 1,35 | "Peso salvo" |
| Rótulo de seção (tela) | 11 heavy | caixa alta, espaçamento 2,1 | "SUA SEMANA" (`SectionTitle`) |
| Rótulo de seção (folha) | 10 heavy | caixa alta, espaçamento 1,8, `secondaryText` | "ÚLTIMOS REGISTROS" (`SheetSectionTitle`) |
| Rótulo do destaque | 10 bold | caixa alta, espaçamento 1,7, `highlightLabel` | "TREINO DE HOJE" |
| Cápsula | 10 semibold | "HOJE": 10 bold, espaçamento 0,9; nas folhas, 9 | "Programado" |

## 5. Espaçamentos, cantos e tamanhos

### Espaçamentos (`Theme.Metrics`)

| Medida | Valor | Uso |
|---|---|---|
| `screenPadding` | 16 | Margem lateral das telas e das folhas |
| `cardSpacing` | 12 | Entre cartões |
| `cardPadding` | 16 | Dentro dos cartões das telas antigas |
| Cartões do Início e de Treinos | Linhas (Programação, Treino livre, recentes): 12 em cima e embaixo, 14 dos lados; grade de Treinos: 12 em cima, 9 à direita, 10 embaixo, 12 à esquerda; resumo: 12 e 10 | `cardStyle(padding:cornerRadius:)` |
| Folhas | 29 do topo da folha ao título; 12 abaixo do conteúdo; 8 em volta dos botões | `SheetStyle`, `sheetContentPadding()`, `sheetButtonBar()` |
| Cartões do editor do treino | 12 da borda do cartão ao ícone; nas linhas das colunas, das séries e de "+ Adicionar série", 12 de cada lado (o número da série começa 14 depois da borda) | `cardSegmentRow(_:gap:leading:trailing:)`; o treino em andamento usa 8 |

Espaços internos comuns: 4, 6, 8, 10 e 12.

### Medir nos screenshots

- **Folhas no iOS 26:** as folhas que não ocupam a tela toda ficam soltas das bordas, e o sistema as desenha em escala de cerca de 0,957. Quem medir folhas nos screenshots precisa descontar essa escala (dividir a medida por 0,957) antes de comparar com o protótipo.
- **Borda de 1 pt dos cartões:** é desenhada por dentro (`strokeBorder`) e não muda o tamanho do cartão. O protótipo foi ajustado para fazer igual.
- **Referências:** compare cada screenshot com a imagem de mesmo nome do workflow "Referências do protótipo" (seção 1), lado a lado e no mesmo tamanho. Os componentes do sistema (barra de abas, a folha em si, menus, alertas, confirmações e teclado) não são medidos contra o protótipo, que só os imita.

### Cantos (sempre `style: .continuous`)

| Elemento | Canto |
|---|---|
| Destaque do Início | 20 |
| Cartões do Início e de Treinos | 17 |
| Cartões do editor, do treino em andamento e da Programação, barra de descanso | 15–17 (o do protótipo da tela) |
| Botões de folha, botões grandes | 13 |
| Campos de série | 8–9 |
| Quadradinho de ícone | 10 (36 pt) e 9 (29–32 pt) |
| Cápsulas, chips, "Criar", "Concluir" | `Capsule()` |

### Tamanhos fixos

| Elemento | Tamanho |
|---|---|
| Botão de folha | 46 de altura (`SheetButton`) |
| Botão "Iniciar" do destaque | 42 de altura, `primaryButton` com texto `primaryButtonText` |
| Botão de vidro do destaque | 34 de altura |
| "Criar treino" / "Concluir" | 38 / 36 de altura |
| ▶ de iniciar | 32–34 |
| Quadradinho de ícone | 36 (listas), 29 (resumo) |
| Dia da semana | 31 |

## 6. Componentes (em `DesignSystem/` e `Features/Shared/`)

Use estes antes de criar outro. Se precisar de uma variação, acrescente um parâmetro ao componente existente.

| Componente | Para quê | Regras |
|---|---|---|
| `cardStyle(padding:cornerRadius:)` | Cartão com borda de 1 pt | Fundo `cardBackground`, borda `cardBorder` |
| `highlightStyle(padding:cornerRadius:glow:)` | Destaque quase preto | Fundo `highlightBackground` e borda `highlightBorder` por dentro; `glow` (brilho de 1 pt branco 10% na borda de cima) só no "Treino de hoje" do Início. Para o treino de hoje e a meta da semana |
| `SectionTitle` / `SectionHeader` | Rótulo de seção e rótulo com ação à direita | A ação tem 44 pt de toque |
| `AppIcon` | Ícone do protótipo (catálogo `Icons`) | No tamanho do protótipo, crescendo com o texto; a cor vem de `foregroundStyle`; decorativo: escondido do VoiceOver |
| `IconTile` | Ícone do protótipo (catálogo `Icons`) num quadradinho | Decorativo: escondido do VoiceOver |
| `TextBackButton` | "‹ Treinos", "‹ Início" | Seta e texto em `lightAccent`, 44 pt de toque |
| `CapsuleBadge` | "Programado", "HOJE" | Fundo `highlightBadge`, texto `highlightText` |
| `SheetHeader`, `SheetSectionTitle`, `SheetButton`, `FittedSheet` | Folhas | A folha do sistema, de vidro, sem fundo próprio (nada de `presentationBackground`), com a altura do conteúdo; os botões do pé numa `safeAreaBar` (`sheetButtonBar()`), sem fundo, legíveis com o efeito de borda do iOS 26 quando o conteúdo rola por baixo; botão branco (`primaryButton`) para a ação, cinza para sair e cinza com texto vermelho (`failureSet`) para a ação perigosa; desabilitado = 35 %, e 70 % pressionado, o botão inteiro (`PrototypeButtonStyle`, em todas as folhas; seção 7) |
| Vidro (`glassEffect(_:in:)`) | Barra "Treino em andamento" (`ActiveSessionBar`, cantos 18), barra do descanso (`RestTimerBar`, cantos 17), botões redondos de 32 (⌄ e ⋯ do treino, ⋯ do editor, ⋯ do detalhe do exercício), botões secundários do "Treino de hoje" (34 de altura, cantos 11) | O vidro do sistema na forma de cada um, sem fundo, contorno ou sombra próprios. `.regular.interactive()` no que responde ao toque (a barra "Treino em andamento", os botões redondos e os botões do destaque); `.regular` na barra do descanso, que não é um botão (só o −15, o +15 e o "Pular" dentro dela respondem). Os que ficam juntos vão num `GlassEffectContainer` (os dois do cabeçalho do treino, os dois do destaque). Por cima do vidro, só preenchimentos (a cápsula "Abrir", os botões −15 e +15) e o botão branco, nunca outro vidro. A barra de abas é a do sistema, sem fundo próprio, com a aba escolhida em branco |
| `toast(_:)` (`ToastMessage`) | Aviso curto de confirmação | No alto da tela, some em 2,5 s (em 4 s quando o texto tem mais de 40 caracteres), não bloqueia toques, não cobre o que mudou, o VoiceOver lê |
| `VanishingButton`, `repeatedTapShield()` | Botão que some, ou sai do lugar, ao ser tocado, com outro alvo no lugar dele ("Desfazer", "Pular", "Mostrar mais", "−" do Corrigir treino) | Só a área do botão fica 0,5 s sem receber toques; o primeiro toque age na hora e um toque em outro lugar também. Não desenha nada e não aparece para o VoiceOver |
| `GroupFilterChip`, `EquipmentFilterChip`, `FilterChipFlow`, `FilterChipRow` | Filtros da tela Exercícios e do seletor | Os grupos em linhas que quebram (`FilterChipFlow`, com o `FlowLayout`), todos à mostra: a partir da margem, 6 entre os chips e 12 entre as cápsulas de duas linhas; cada chip com 44 de toque, que não entra na linha de baixo. Os chips rolam com a lista. O equipamento fica numa fila só, que rola de lado (`FilterChipRow`) |
| `FlowLayout` | Chips que quebram a linha | `spacing` entre os itens de uma linha e entre as linhas; `lineSpacing` quando o espaço entre as linhas é outro (as filas do exercício: 6 e 12) |
| `ExerciseOptionRows`, `ExerciseOptionLabel` | Filas EQUIPAMENTO e PEGADA ou VARIAÇÃO de um exercício base, no detalhe e na folha de escolha | Rótulo 10 heavy, espaçamento 1,4, linha de 12, `secondaryText`, 10 acima dos botões; 18 entre as duas filas. Botões só com texto, na ordem da base (nunca muda com os toques), em linhas que quebram e nunca rolam: 6 entre eles e 12 entre as linhas; cápsula de 32 (44 de toque), 10 dos lados, 12 semibold. Comum: fundo `cardBackground`, borda de 1 `cardBorder`, texto `brightText`; menos comum (cinza): sem fundo, borda tracejada (3 e 3) `cardBorder`, texto `secondaryText`, e o VoiceOver diz "menos comum"; escolhido: `primaryButton` com texto `primaryButtonText` e o traço "selecionado". Trocar o equipamento mantém a pegada ou variação. A combinação escondida (o nome é de um exercício próprio) fica no lugar, desligada a 35 %, e o VoiceOver diz "indisponível: você já tem um exercício com este nome" |
| `ExerciseChoiceSheet` | Folha de escolha do seletor, para um exercício base | `FittedSheet`: o nome da base, a explicação ("Escolha o equipamento…" ou "…e a pegada/variação…", "Em cinza, os menos comuns neste exercício."), as filas (4 acima do primeiro rótulo), 18 abaixo a combinação mostrada (bloco `screenBackground`, cantos 14, 12 em cima e embaixo e 14 dos lados; quadradinho de 32 com cantos 9 e ícone de 18; "Polia · Triângulo" 15 bold e, embaixo, "Última vez: dd/mm" ou "Nunca feito" e o tipo de máquina, menos o Graviton, 12 `secondaryText`), "Também escolhido: …" 12 `secondaryText` 1,4, 8 abaixo; no pé, "Escolher" (branco; escolhe e fecha), "Desmarcar" (cinza; fica aberta) ou "Já está no treino" (desligado), e "Fechar". No "Substituir exercício", "Substituir" (branco; substitui e fecha o seletor), "É o exercício atual" ou "Já está no treino" (desligados), e "Fechar" |
| `AddToWorkoutSheet` | "Adicionar a um treino", pelo detalhe e pelo "Continuar" do "Montar treino" | `FittedSheet`: título, "X entra no fim do treino que você escolher." (ou "N exercícios entram…"), e um bloco `screenBackground` com cantos 14 e linha `rowSeparator` entre as linhas: "Criar treino novo" no alto e os treinos na ordem da aba Treinos. Cada linha com 12 em cima e embaixo, 14 à esquerda e 12 à direita: nome 15 bold, embaixo 11 `secondaryText` (o resumo do treino, "1 já está neste treino · entra 1", ou "Já está neste treino" / "Todos já estão neste treino") e o + preto num círculo branco de 32. O treino que já tem tudo fica a 45 % e desligado. "Cancelar" no pé |
| "Montar treino" | Primeira linha da aba Exercícios (fora da busca) | 14 abaixo dos filtros; `cardBackground` com cantos 15, 10 em cima e embaixo e 12 dos lados; quadradinho branco de 36 (cantos 10) com o + preto de 16; "Montar treino" 14 bold `brightText` e a frase 11 `secondaryText` 1,35; o › 13 `futureDayText`. Abre o seletor com o título "Montar treino" e "Continuar (n)" |
| `BalancedTextLayout` | Título com as linhas do mesmo tamanho (o `text-wrap: balance` do protótipo) | O texto fica com a largura mais estreita que mantém o número de linhas; numa linha só, nada muda. Usado no título do detalhe do exercício |
| `BodyFigure` | Boneco de frente e de costas do detalhe do exercício | Desenho original do protótipo (caminhos do `FIG`, viewBox 18 2 84 228, cada região desenhada do lado esquerdo e espelhada em x = 120), 81 × 220 pt (52 × 141 no formulário do exercício e 58 × 157 nas folhas dos músculos), desenhado de uma vez com `Canvas`; escondido do VoiceOver (o cartão lê os músculos) |
| `OptionGroup`, `OptionRow`, `OptionToggle` | Linhas de opções numa folha ("Opções do treino") | Grupo com fundo `screenBackground`, cantos 14 e linha `rowSeparator` entre as linhas; cada linha com 11 em cima e embaixo e 14 dos lados, título 14 bold, explicação 11 `secondaryText` que quebra linha, e à direita o `Toggle` do iOS na cor de destaque (rótulo lido pelo VoiceOver, não mostrado) ou um link em `lightAccent` com 44 pt de toque |
| `ExerciseFormView`, `CancelTopBar`, `MainActionBar`, `ExerciseFormSectionTitle` | Formulário do exercício próprio (novo, editar, duplicar e minha versão) | Tela cheia, como o seletor de exercícios: topo de 36 a 8 do fim da área segura, com "Cancelar" (15, `lightAccent`, 44 de toque) e o título (16 heavy); blocos a 24 (18 abaixo do topo); título de bloco 11 heavy, espaçamento 2,1, em linha de 14, `brightText`; nome num campo de 46, cantos 12, fundo `unplannedDayBackground`, 16 semibold, exemplo 16 medium `dimText`, anel de 1,5 `lightAccent` ao digitar; nome repetido 12 `failureSet`, 4 mais perto do campo; nota da cópia num bloco `cardBackground` sem borda (cantos 17, 12 e 14 de margem, título 14 bold, texto 12 `secondaryText` 1,4); MÚSCULOS num bloco `cardBackground` sem borda (cantos 17; 12 em cima, embaixo e à esquerda, 4 à direita) com o boneco de 52 × 141 de frente e de costas (2 entre eles) e as linhas PRINCIPAIS e SECUNDÁRIOS (64 de altura, quadradinho de 9 da cor da lista, rótulo 10 heavy espaçamento 1,4, músculos 14 semibold 1,3, ou 14 medium `secondaryText` quando falta, e o ›); dicas 12 `secondaryText` 1,4; no pé, sobre `screenBackground` com a linha `rowSeparator`, "Falta: …" (12 `secondaryText`, linha de 16, 8 acima do botão) e o botão principal de 46. "Cancelar" com mudanças pergunta pelo `confirmationDialog` do iOS ("Descartar" em vermelho e "Continuar editando"; no iOS 26 o sistema mostra só "Descartar", e tocar fora da pergunta a fecha e continua a edição, como nas outras confirmações do app: decisão do dono na S4-C, manter assim). A pergunta aparece no meio da tela, como o iOS 26 desenha (no protótipo, no pé): decisão do dono na lista base, e o protótipo é atualizado depois. O botão principal desligado segue o protótipo: o botão branco inteiro a 35 % (`PrototypeButtonStyle`) |
| `FormChip`, `ExerciseFormChips`, `FormChipOption` | Fichas do formulário (grupo, equipamento, tipo de máquina e músculos) | Cápsula de 36 (44 de toque), 14 dos lados, 8 entre elas; `cardBackground` com borda de 1 `cardBorder` e texto 14 semibold `mediumText`; escolhida: `primaryButton` com texto e ícone `primaryButtonText`; o ícone do equipamento com 15 em `lightAccent`; bloqueada (músculo da outra lista): tracejada, sem fundo, texto `secondaryText` com "principal" ou "secundário" 11 semibold `dimText`, sem ação. Nas folhas dos músculos, 13 com 12 dos lados |
| `MusclesSheet` | "Músculos principais" e "Músculos secundários" | Folha do sistema (`FittedSheet`): título, explicação, o boneco de 58 × 157 de frente e de costas (12 entre eles, centralizado, 14 abaixo da explicação), que muda a cada toque, as 21 fichas de cima para baixo no corpo (`Muscle.bodyOrder`), 14 abaixo do boneco, e "Concluir" |
| Selos MEU e ARQUIVADO | O exercício próprio na lista, no seletor e no detalhe | `CapsuleBadge` 10 bold, espaçamento 0,8, `highlightText` sobre `highlightBadge`; na linha da lista, 3 e 8 de margem; no detalhe, 2 e 8, 8 depois de "grupo · equipamento" e 1 acima da linha de base. Na lista, o nome do arquivado fica em `mediumText` |
| `ArchivedExerciseCard` | "Exercício arquivado" no alto do detalhe de um arquivado | `cardStyle` com 14 de margem e cantos 17: título 14 bold, texto 12 `secondaryText` 1,4 e "Restaurar" 8 abaixo (cápsula `primaryButton` de 34, texto 13 bold `primaryButtonText`, 16 dos lados, 44 de toque) |
| `ExerciseEmptyCard` | "Nenhum exercício encontrado" | Com busca, "+ Criar "texto"": cápsula de 34 contornada de 1 `accentColor`, texto 12 bold `lightAccent`, 14 dos lados, 4 a mais acima; abre o formulário com o nome |
| `RegionFilterChip` | As regiões nos filtros de grupo ("Tronco ⌄", "Costas", "Braços", "Pernas") | Na primeira linha, com "Todos", "Meus" e os grupos sem região ("Corpo inteiro"): a cápsula dos `GroupFilterChip` com o ⌄ (6 depois do nome em Exercícios, 7 no seletor), que vira para cima com a região aberta. Tocar na região filtra a região inteira e abre, 12 abaixo, a caixa dos músculos dela (`muscleBoxBackground`, cantos 18, 9 de margem, chips com 6 entre eles e 12 entre as linhas); tocar num músculo filtra só ele, e a região fica com o nome branco e o contorno `openRegionBorder`; tocar na região escolhida volta a "Todos". O VoiceOver diz se está aberta e lê a caixa como "Músculos de Costas" |
| `WorkoutDetailLine` | "4 exercícios · 15 séries · Peito · Ombros +1" | Linha de 11 nas linhas de "Escolher treino" e da Programação: o resumo e, mais apagados (`dimText`), os grupos que cabem e "+N" pelos outros (na folha do dia da Programação, os grupos em `secondaryText`, como o resumo, como no protótipo); só corta no fim quando nem o "+N" cabe. Com texto de acessibilidade, quebra a linha com todos os grupos. O VoiceOver lê todos os grupos. O cartão da aba Treinos mostra até 3 grupos e "+N" |
| `undoToast(_:top:onUndo:)` (`UndoMessage`) | "Série 3 apagada · Desfazer" | A cápsula dos avisos (`setFieldBackground`, borda de 1 `cardBorder`; 16 antes do texto 13 semibold, 14 entre ele e o botão, 6 em volta) com "Desfazer" branco (13 bold, 14 dos lados, 44 de toque). No alto, 14 abaixo da área segura, por 5 s, ou 20 s com o VoiceOver ligado; ao contrário dos outros avisos, recebe toques (só na cápsula). Quando o texto não cabe ao lado do botão (na letra maior), fica inteiro, com "Desfazer" embaixo. "Desfazer" fecha o aviso antes de agir, então o toque duplo desfaz uma vez só. O VoiceOver lê o aviso e que dá para desfazer ("Série 3 apagada. Dá para desfazer.") |
| `SetSwipeRow` (`SetSwipe`) | Deslizar uma série do treino em andamento | Para a esquerda, "Apagar" (`failureSet`); para a direita, "Copiar" (`accent`), cada um com o ícone de 18 (trash, copy) e o texto 11 bold, num fundo de cantos 10. Os pontos contam desde onde o dedo encostou, como no protótipo, e não desde que o iOS reconhece o gesto. Solta depois de 60, a fila fica aberta com o botão de 84 à mostra; arrastada além da metade, age na hora (depois da metade, a fila segue o dedo só em parte). Com a fila já aberta, a conta parte dos 84. Volta ou abre em 0,2 s (com "Reduzir movimento", abre, volta e age na hora). Apagar some na hora, com o "Desfazer"; copiar põe a cópia logo abaixo, com o "Desfazer". Com VoiceOver, as ações "Apagar série" e "Copiar série" da fila |
| `keyboardOK(isTyping:onOK:)` | O "OK" do teclado e o lugar dele no treino em andamento, no editor e em "Corrigir treino" | Desenhado pelo app, no lugar e no desenho do que o iOS punha acima do teclado: cápsula de vidro de 56 × 48 encostada no teclado, na margem direita do sistema (16, ou 20 nos iPhones mais largos), com "OK" 17 na cor de destaque da tela; não cresce com o texto (segurar mostra maior). A lista termina 70 acima do teclado, só enquanto se digita, porque o iOS traz para a vista a linha do texto, e não o campo inteiro: o campo fica pelo menos 9 acima do "OK". Nos tamanhos de acessibilidade, 94, porque os campos são mais altos. O do sistema deixava o campo atrás dele da terceira vez em diante (iOS 27.2) |
| `MoveWorkoutSheet` | "Mover Push para…", pelo ⋯ do "Treino de hoje" | `FittedSheet`: título, "Só nesta semana. A Programação semanal não muda." e um bloco `screenBackground` com cantos 14 e linha `rowSeparator` entre as linhas: os dias seguintes desta semana que não estão numa troca ("Sábado, 17", 14 bold, e embaixo "Tem Pull: ele vem para hoje" ou "Descanso: hoje fica sem treino", 11 `secondaryText`; 10 em cima e embaixo, 14 dos lados) e "Cancelar" (`PrototypeButtonStyle`). Escolher um dia troca os dois dias só nesta semana, uma vez só, e a folha fecha |
| `WeekMoveNotice` | A troca de dia na Programação semanal | Um aviso por troca, 8 entre eles: cartão `cardBackground` com contorno de 1 `accent`, cantos 14, 13 de margem (15 à esquerda); "NESTA SEMANA" 11 bold e "Push vai de sexta para sábado, e Pull vem para sexta." 13 `mediumText` (linhas de 18) e, 12 depois do texto, "Desfazer" branco (13 bold, 14 dos lados, 44 de toque). Com texto de acessibilidade, o botão vai para baixo do texto |
| `PlanUpdateSheet` | "Atualizar o treino Push?", ao salvar um treino feito diferente do planejado | `FittedSheet`: título, "Hoje você fez diferente do planejado. Marque o que deve valer das próximas vezes." e um bloco `screenBackground` com cantos 14 e linha entre as mudanças, todas marcadas: a caixa (22, `accent` com ✓ ou anel `checkboxBorder`), o título 14 bold ("Supino Reto (Barra): carga nova", "+1 série", "Trocar…", "Novo no treino: …") e o detalhe 11 `secondaryText` ("Série 1 · 40 → 20 kg", sem carga no plano "— → 20 kg"; "45 kg × 6", "2 séries · 12 reps, 10 × 10"); 10 em cima e embaixo e 14 dos lados. No pé, "Atualizar o treino" ("Atualizar o treino (2)" com mais de uma; "Nada marcado" e desligado sem nenhuma) e "Só desta vez", os dois com `PrototypeButtonStyle`. Aparece depois que o treino em andamento fecha; atualiza uma vez só. Aviso: "Push atualizado · 1 mudança" |
| `EditorLiftCard`, `EditorHoldGesture` | "Ordenar segurando" no editor | Meio segundo no ícone ou no nome do exercício (o ⋯ fica de fora), sem mover mais de 8, mostra a lista de "Ordenar exercícios" por cima, com o exercício levantado sob o dedo, onde ele estava: 3 % maior, fundo `unplannedDayBackground` e sombra preta 50 % (raio 14, 10 abaixo); os outros abrem espaço em 0,18 s (sem animação com "Reduzir movimento"). A lista começa rolada para o exercício ficar sob o dedo (diferença proposital do protótipo, em que ela começa do topo; aprovada pelo dono, que vai atualizar o protótipo); soltar sem mover não muda a ordem. Com o dedo a 64 pt do alto ou do pé da tela, depois de mover mais de 10, a lista rola sozinha, mais rápido perto da borda (até 12 pt a cada 16 ms), até o começo ou o fim, para todas as posições serem alcançadas. Ao soltar, a ordem fica gravada, os cartões voltam e a tela leva o exercício ao meio. Mover antes do meio segundo rola a tela. Com VoiceOver, o gesto fica desligado (as setas de "Ordenar exercícios" continuam) |
| `ExerciseGroupLabel` | "BI-SET  2 exercícios seguidos, sem descanso entre eles" | Em cima do primeiro cartão do grupo, no editor e no treino: 10 heavy com espaçamento 1,4 em `exerciseGroup` e a explicação 12 `secondaryText`; 4 a mais à esquerda, 8 (editor) ou 10 (treino) até o cartão. Os cartões do grupo têm a faixa de 3 em `exerciseGroup` à esquerda, seguindo o canto; os cantos entre eles são de 6 e o espaço, de 6 (editor) ou 10 (treino). O VoiceOver diz "Bi-set, 1 de 2" em cada exercício |
| `ExerciseNoteButton`, `ExerciseNoteSheet` | A nota do exercício | Embaixo do nome, no editor e no treino: um bloco `unplannedDayBackground` de cantos 10, com o ícone `note` (12, `dimText`) e o texto 13 `highlightSecondaryText`, até 2 linhas, 44 de toque; tocar abre a folha. Folha "Nota do exercício": o nome e "Aparece neste exercício em todos os treinos.", o campo de 3 linhas de 22 (`NoteField`, 88 de altura; 66, com 2, ao concluir), que rola por dentro depois delas, já com o teclado (contorno `accent`), "N de 200 letras", Salvar, "Apagar nota" (vermelho, só com nota) e Cancelar. Salvar vazio apaga. Fechar a folha arrastando ou tocando fora dela, com o texto mudado, pergunta "Descartar a nota?" ("Descartar" em vermelho e "Cancelar"); o Cancelar da folha fecha direto. Avisos: "Nota salva", "Nota apagada", "Nada salvo" |
| `OwnRestSheet`, `OwnRestRow` | "Descanso depois desta série" | A linha fica na folha do tipo, depois dos tipos, com o valor à direita ("Padrão · 2:00", "3:00", "Sem timer"). A folha "Descanso depois da série N" tem os 9 tempos e "Sem timer" (`RestOptions`) e "Padrão do exercício". No editor, a série com tempo próprio mostra "⏱ Descanso 3:00" embaixo dos campos; no treino, a mudança vale só para o treino da vez |
| `RestCapsuleButton` | "⏱ Descanso 1:30" do editor | 28 de altura, 44 de toque (o "Descanso 3:00" de uma série só, entre duas séries, tem 34: ver Acessibilidade); texto 12 bold com números de largura fixa em `mediumText` ("Sem timer" em `dimText`), fundo `unplannedDayBackground`; contorno `lightAccent` por 0,9 s depois de escolher |

### Ícones

- Os ícones do app são os do protótipo, em `Assets.xcassets/Icons`: vetoriais, desenhados em 24 × 24 e usados como "template" (a cor vem do código).
- Cada ícone é usado no tamanho do protótipo. Os principais:
  - 12: chevron-right (linhas), chevron-up ("Abrir"), clock (cabeçalho do treino e cápsula de descanso), play ("Escolher treino"), plus ("Adicionar série"), check (exercício terminado);
  - 13: chevron-right-list (Exercícios), play (cartões de Treinos), check (séries do treino e marcas das folhas);
  - 14: play-hero ("Iniciar" do destaque), plus ("Criar treino", "Novo"), chevron-down (exercício terminado), eq-* (filtros de equipamento);
  - 15: metric-* (resumo), search, more-vertical;
  - 16: chevron-left (voltar), chevron-down (minimizar), more (⋯), target, metric-* (Personalizar);
  - 17: calendar, filter (Histórico), bolt, eq-* (editor e ordenar);
  - 18: menu-close ("Remover série"), menu-arrow-up e menu-arrow-down (ordenar);
  - 19: eq-* (listas de exercícios);
  - 24: tab-* (barra de abas);
  - 28: logo (o F solto do Início, em `brightText`).
- No detalhe do exercício: info 20 (ⓘ do tipo de máquina, em `mediumText`), chart 18 (exercício nunca feito), chevron-down 11 (menu de período) e chevron-right 12 (cartões do histórico); o › das linhas de Exercícios é o chevron-right-list 13 em `futureDayText` (#7D7D83), como no protótipo.
- "Outro": eq-outro (4 quadrados de 6,5 com cantos de 1,5), no lugar do equipamento de um exercício próprio sem equipamento, no tamanho dos eq-* de cada lugar (listas, seletor, editor e a ficha "Outro").
- Ícones iguais do protótipo ficam num arquivo só: clock (também no lugar de timer), calendar (também em "Treinos no mês"), eq-halteres (também em "Kg na semana") e plus (também no lugar de plus-small).
- Ícones do sistema (SF Symbols) só nos componentes do próprio iOS (alertas, menus, teclado) e nas telas que ainda não têm modelo aprovado (Ajustes, tela de erro), até a etapa delas. O Histórico usa os ícones do protótipo (filtro e calendário 17, chevron-down 14 nos meses, chevron-right 12 nos treinos, close-bold 12 no ✕ da faixa do filtro; em Corrigir treino, trash 16 no exercício e minus 14 nas séries); o menu ⋯ do detalhe é o do iOS, com SF Symbols.
- O − e o + do editor de peso e altura são texto, em SF Pro Medium 26, como no protótipo.

### Logo e ícone do app

- **O F:** três faixas de canto 56, inclinadas 14° para a direita em volta do centro, num quadro de 1024: de cima para baixo, 536, 406 e 190 de largura, cada uma com 176 de altura. É o mesmo desenho no ícone do app e dentro dele. O haltere continua só como símbolo de exercício (a aba Exercícios e os equipamentos).
- **Início:** o F solto, 28 × 28, em `brightText`, sem fundo, alinhado com a borda dos cartões, a 10 de "FIOLIFT". O cabeçalho continua com 34 de altura. O F é decorativo: o VoiceOver lê só "Fiolift".
- **"Avisar quando o descanso acabar?":** no aviso de exemplo, o ícone do app (Escuro), 34 × 34, desenhado no próprio app com o degradê de `appIconTop` a `appIconBottom` e o contorno de 1 em `appIconBorder`.
- **Ícone do app:** 4 arquivos em camadas, no formato do Icon Composer, em `Resources/AppIcons`: o fundo em degradê de cima para baixo e o F, sem brilho, sombra ou transparência. O iPhone cuida dos modos escuro, transparente e tingido. A tela de escolher o ícone entra na rodada 4.

| Ícone | Arquivo | Fundo | Faixas, de cima para baixo |
|---|---|---|---|
| Escuro (de fábrica) | `AppIcon.icon` | #26262B → #060607 | #F5F5F7 |
| Sombra | `Sombra.icon` | #1E2122 → #040505 | #4A4F51, #3E4244 e #323638 |
| Claro | `Claro.icon` | #FFFFFF → #E3E4E9 | #121216 |
| Noite | `Noite.icon` | #0B0B0D → #000000 | #3D7BF0 |

### Padrões de tela

- **Telas das abas:** título grande próprio ou o topo do modelo; a barra de abas é a do iOS.
- **Detalhe do exercício:** num exercício da lista, o título é o nome da base e o subtítulo o grupo; 15 abaixo do subtítulo, as filas EQUIPAMENTO e PEGADA ou VARIAÇÃO (`ExerciseOptionRows`), que escolhem a combinação mostrada, cada uma com os músculos, o tipo de máquina, a evolução e o histórico dela (a tela fica no lugar); 17 abaixo, "+ Adicionar a um treino" (botão branco de 44, cantos 12, + de 14 e texto 15 bold pretos), que leva a combinação escolhida (não aparece num arquivado). A linha da aba abre a combinação feita por último, ou a primeira da base. O ⋯ no alto, à direita, abre o menu do iOS: "Criar minha versão" num exercício da lista; "Editar", "Duplicar" e, separado e em vermelho, "Apagar exercício" (sem histórico) ou "Arquivar exercício" (com histórico) num próprio; "Restaurar", "Editar" e "Duplicar" num arquivado. As confirmações saem do ⋯. O arquivado tem o `ArchivedExerciseCard` no alto. Abre pela linha da aba Exercícios (com a barra de abas e Exercícios marcada; tocar na aba volta à lista) e pelo "Ver exercício" (ícone `info.circle`, primeiro item do menu ⋯ do exercício) do editor e do treino em andamento, sem a barra de abas e com o nome do treino no "‹". O treino continua correndo; o fim do descanso aparece no alto, como nas outras telas. Seções MÚSCULOS (boneco, legenda e tipo de máquina, que abre a folha "Tipos de máquina"), EVOLUÇÃO (ÚLTIMA VEZ, MELHOR SÉRIE ★ e o gráfico em Swift Charts, com o menu de período do iOS e os botões de métrica de 32 de altura e 44 de toque) e HISTÓRICO (5 treinos e "Mostrar mais"; cada cartão abre o detalhe do treino). Com texto de acessibilidade, a legenda vai para baixo do boneco, os dois blocos e as séries do histórico ficam em uma coluna, e os botões de métrica do gráfico quebram em linhas, com o nome inteiro.
- **Exercícios e seletor (lista base):** uma linha por exercício base, com o nome da base e "Grupo · Barra, Halteres, Máquina +3" (os equipamentos comuns, até 3 e "+N"); o ícone é o da combinação feita por último, ou o da primeira. O filtro de equipamento olha só os comuns de cada base; a busca acha o nome, as palavras extras (nomes populares), as opções da segunda fila, as combinações comuns e os nomes antigos ("Remada Alta (Barra)" acha a Remada Ombro). No seletor, tocar na base abre a folha de escolha; com o filtro de equipamento ligado, uma base sem segunda fila e com um só comum daquele equipamento fora do treino é escolhida direto. A linha diz o que foi escolhido ("Polia · Triângulo", 11 semibold `highlightText`) ou o que já está no treino ("No treino: Barra", `dimText`). Os exercícios próprios continuam com o toque direto.
- **Substituir exercício:** no menu ⋯ de cada exercício, no editor e no treino em andamento, logo depois de "Ver exercício", com o ícone de duas setas (`arrow.right.arrow.left`); no treino em andamento, com uma série feita, o item tem embaixo "Nas séries que faltam", e o cartão concluído não tem o item. Abre o seletor com o título "Substituir exercício", no grupo do exercício e sem o "Adicionar"; embaixo do título, centralizado (13 `secondaryText` 1,4, 24 acima da busca): "No lugar de <nome>. As séries planejadas ficam." (editor), "No lugar de <nome>. O treino planejado não muda." (treino em andamento) ou "As séries feitas ficam com <antigo>. O novo entra logo depois, com as séries que faltam. O treino planejado não muda." (com uma série feita). O toque direto, o "Substituir" da folha de escolha e o exercício próprio criado ali substituem, uma vez só, e o seletor fecha. No editor, as séries planejadas ficam; no treino em andamento, ficam o número e o tipo das séries, sem as cargas, e o treino planejado não muda; com uma série feita, as feitas ficam com o exercício antigo, o novo entra logo depois com as que faltam, e o histórico guarda os dois. Aviso: "Substituído por <nome>" ou "<novo> entrou nas séries que faltam".
- **Histórico:** o topo é o da aba Treinos: "Histórico" (29 heavy) e embaixo "Últimos N dias" (13 `secondaryText`), com o filtro e o calendário (ícones de 17, toques de 44, 27 entre os ícones) à direita; com um filtro ligado, o botão do filtro fica azul, com o ícone branco. Logo abaixo, os períodos 7, 30, 60 e 90 dias (cápsulas de 34 de altura com 6 entre elas e toque de 44; a escolhida em `primaryButton`); 30 dias no padrão, e o período escolhido fica guardado. Com um filtro ligado, 10 abaixo dos períodos, a faixa "Só Push" (cápsula de 36, `accent` a 14 % com contorno a 45 %, 13 semibold; os nomes separados por vírgula) com o ✕ (círculo de 28 branco a 8 %, toque de 44), que tira o filtro. Seções, 24 entre elas: RESUMO DO PERÍODO, com "Personalizar", em cartões de 2 colunas (9 entre eles, cantos 17; valor 22 heavy com a unidade 13 semibold e a legenda 12), os 4 indicadores escolhidos na ordem em que foram marcados (Treinos, Tempo de treino, com menos de 1 hora só em minutos ("13 min"), Volume e Séries no padrão); VOLUME POR SEMANA (VOLUME POR DIA em 7 dias), o gráfico de barras do protótipo, com a semana ou o dia de hoje destacado; e TREINOS, um cartão por mês (o atual e os 3 anteriores, só os que têm treino; o atual aberto, os outros fechados), com "Outubro" (15 bold; o ano só fora do ano atual) e "7 treinos · 6 h 26 · 48,7 t" (12), e o chevron que gira ao abrir. Cada treino do mês aberto: nome (14 bold), "qui, 15" à direita, "55 min · 8,1 t" e os exercícios com série feita (12), e o › que abre o detalhe. Os textos de 12 dos meses e dos treinos têm linhas de 15, como o WebKit do protótipo as desenha (no iOS, 14,3), e os títulos de seção ficam 1 pt mais baixos na linha, tirado do espaço abaixo deles. Com treinos mais antigos, "Mostrar meses anteriores" (cápsula de 44 com contorno `cardBorder`, 14 semibold `lightAccent`, 10 abaixo do último mês) traz os 4 meses seguintes com treino, pulando os vazios, e some quando não há mais. Sem treino nos meses da lista: "Nenhum treino realizado" ou, com treinos mais antigos, "Nenhum treino nos últimos 4 meses" e "Os treinos mais antigos estão no calendário."; com o filtro ligado e nenhum treino dele, "Nenhum treino de Push ainda.". Por último, DESDE O COMEÇO: um cartão com as toneladas levantadas em todos os treinos ("427 t", ou "1,2 mil t" a partir de 1.000 t; 26 heavy) e "levantadas" (14 semibold `secondaryText`) ao lado, e "74 treinos · 68 h de treino · desde 24 de abril de 2026" (12) embaixo; não muda com o período nem com o filtro. O filtro vale para o resumo, o gráfico, a lista e o calendário, e fica enquanto o app está aberto. Os dias marcados como "treinei fora do app" não entram no Histórico.
  - **Filtrar treinos:** folha "Filtrar treinos" com "Mostre só alguns treinos. Vale para o resumo, o gráfico, a lista e o calendário."; um bloco `screenBackground` (cantos 14, linha entre as linhas) com cada nome com que os treinos aparecem na lista, na ordem do treino mais recente: a marca redonda de 22 (`accent` com ✓ branco, ou anel `checkboxBorder`), o nome (14 bold) e "25 treinos" (11), linhas de 56. Um treino renomeado aparece com cada nome; um apagado guarda o nome; os sem treino são "Treino livre". No pé, "Mostrar N treinos" ("Mostrar todos" sem nenhum marcado) e "Cancelar", que vira "Tirar o filtro" com um filtro ligado.
  - **Calendário:** folha "Calendário" com "Mês | Ano" no alto (trilho `raisedControlBackground` de cantos 10 e 2 de margem; botões de 32, cantos 8, 13 semibold; o escolhido em `checkboxBorder` com `brightText`, o outro `mediumText`; toques de 44). Mês: o mês (15 bold) entre ‹ e › (toques de 44; sem › no mês atual), a grade de segunda a domingo (dias de 13; os com treino num círculo cheio em `primaryButton`, o de hoje com contorno de 2, os futuros em `dimText`), "N treinos em <mês>" (12, linha de 1,4) e "Fechar". Vai a qualquer mês com treino. Tocar num dia com treino fecha o calendário e abre o treino; com dois ou mais no dia, a folha "15 de outubro" com os treinos dele (nome 14 bold e "55 min · 8,1 t" 11, o ›) e "Fechar". Ano: o ano entre ‹ e › (do ano do primeiro treino ao atual), os 12 meses em 3 colunas (12 entre elas, 14 entre as linhas), cada um com "Jan" (12 bold) e os dias em pontos, 7 por linha com 2 entre eles (com treino em `brightText`, sem treino em `raisedControlBackground`, os que vão chegar em `currentSetBackground`, hoje com o anel azul de 1,5); os meses que vão chegar ficam a 40 % e não abrem; tocar num mês abre esse mês em Mês. Embaixo, "74 treinos em 2026" (e " · só Push" com o filtro).
  - **Personalizar:** folha "Personalizar resumo do período", "Escolha até 4. Eles aparecem no Histórico na ordem em que você marcar.", a lista dos indicadores (nome 15 bold e explicação 11) com a ordem (1 a 4) num círculo azul, e um círculo vazio nos não marcados; com 4 marcados, os outros ficam desativados; "Pronto". A escolha fica guardada no aparelho. Sem nenhum: "Nenhum indicador escolhido. Toque em Personalizar.".
  - **Detalhe do treino:** a barra do sistema com o nome do treino e "‹ Histórico"; a data e a hora do começo ("15 de outubro, 18:00", 13 `secondaryText`), os cartões da duração ("55 min de treino", "1 h 02") e do volume ("8.100 kg de volume", só das séries válidas, de falha, drop set e rest-pause); com nota, o cartão "NOTA DO TREINO" (cantos 17; o título 10 heavy com espaçamento 1,4 em `secondaryText` e o texto 14 `brightText`, inteiro); depois um cartão por exercício, com as séries feitas como no histórico do exercício: o número na cor do tipo e "100 kg × 8" (ou "12 reps" sem carga), em 2 colunas; o Graviton com "kg é a ajuda", como era ao concluir o treino. Mostra o que o treino gravou: mudar ou apagar o treino planejado ou o exercício não muda o detalhe. O ⋯ (more 16, `secondaryText`) no alto, à direita, abre o menu do iOS com "Corrigir treino" (lápis) e, em vermelho, "Apagar treino" (lixeira); o mesmo detalhe aberto pela aba Treinos e pelo detalhe do exercício tem o ⋯. "Apagar treino" pergunta no alerta do iOS "Apagar este treino?" / "Ele sai do histórico, dos totais e da meta da semana. Não dá para desfazer." (Apagar em vermelho e Cancelar), volta para a tela de onde o detalhe abriu e avisa "Treino apagado".
  - **Corrigir treino:** no lugar do detalhe, com o título "Corrigir treino", "Cancelar" (15 `lightAccent`) e "Salvar" (cápsula branca de 32, 14 bold; desligado em `raisedControlBackground` com `dimText`) na barra, sem voltar arrastando. Embaixo do título, "Pernas · as mudanças refazem os totais do Histórico." (13 `secondaryText`); 12 abaixo, o cartão da Data (o seletor de data do iOS, até hoje) e da Duração (campo de 64 × 34 e "min"), linhas de 48, e a Nota do treino (de 2 a 7 linhas de 20, 56 de altura com 2, até 500 letras); 24 abaixo, um cartão por exercício (9 entre eles): o nome (15 bold) com a lixeira (círculo de 32, toque de 44), "SÉRIE KG REPS" (10 bold, espaçamento 1, `dimText`) e cada série: o número na cor do tipo num círculo de 28 (`raisedControlBackground`; tocar abre a folha "Série N" com os 6 tipos e "Tirar esta série"), o campo dos kg, "×", o campo das repetições e o − vermelho (círculo de 28, toque de 44); "+ Adicionar série" (44, 14 semibold `lightAccent`) copia a última; depois de um aquecimento ou de uma preparatória, põe uma válida como a última válida, ou vazia. Corrigir não acrescenta exercício. Um campo inválido fica com o contorno vermelho de 2, "Salvar" desliga e o aviso aparece 12 abaixo (13 `failureSet`): "Confira os campos em vermelho: repetições de 1 a 100 e kg até 1.000, com até 2 casas decimais.", "A duração vai de 1 a 600 minutos." ou "O treino precisa de pelo menos 1 série. Para tirar o treino todo, use Apagar treino.". A duração só é conferida quando a pessoa a muda: um treino antigo gravado com mais de 600 minutos (deixado aberto) é corrigido mantendo a duração dele. "Cancelar" com mudanças pergunta "Descartar as correções?" (Descartar em vermelho), e tocar na aba em que a correção está aberta (Histórico, Treinos ou Exercícios) também: "Descartar" vai para a primeira tela da aba. Sem mudanças, a aba volta direto; as outras abas guardam a correção. Tirar um exercício de um bi-set desfaz o grupo que ficou com um só; de um tri-set, sobra um bi-set. "Salvar" grava tudo de uma vez, refaz os totais e avisa "Treino corrigido". Se o fim do treino passar de agora, o começo recua para terminar agora, e o dia é o do começo. Nos tamanhos de acessibilidade, Data e Duração ficam com o título em cima do valor (o seletor de data cresce só até o primeiro desses tamanhos, para caber na tela) e cada série em duas linhas, como no treino em andamento: o número e o − em cima, kg × reps embaixo, com só "KG" e "REPS" de título. Quando o teclado sobe a tela e o título grande para no meio do caminho para a barra, em cima do "Cancelar", a tela termina de subir sozinha, como quando se rola com o dedo.
  - **Texto grande:** os indicadores e os cartões do detalhe em uma coluna, os períodos em 2 × 2, o filtro e o calendário embaixo do título, "Personalizar" embaixo de RESUMO DO PERÍODO e os textos das linhas quebrando, sem cortar.
- **Exercícios › Meus:** sem busca e sem equipamento, os arquivados ficam no fim: ARQUIVADOS (`SectionTitle`) com a quantidade à direita (12 `secondaryText`), 26 abaixo dos cartões; a explicação (12 `secondaryText` 1,4) 6 abaixo; os cartões 10 abaixo dela. Com filtros, os cartões ficam 8 abaixo da contagem.
- **Telas empilhadas (editor, Programação):** "‹ Treinos" ou "‹ Início" no alto, à esquerda, sem barra de navegação do sistema.
- **Voltar arrastando:** toda tela empilhada volta arrastando da borda esquerda (com o `InteractivePopEnabler` quando a barra é própria, como no editor). As telas que abrem por cima (seletor, formulário, treino em andamento, folhas) e as abas não voltam assim.
- **Folhas:** a folha do sistema, de vidro; título, explicação, conteúdo e botões no pé. Os botões ficam fixos no fim quando o conteúdo rola. Dentro das folhas, os blocos (grupos de opções, grades, campos) seguem o protótipo, com os fundos sólidos dele. No iOS 26, a folha que não ocupa a tela toda flutua, com uma margem em volta, e o sistema desenha o conteúdo dela a 96 % (no protótipo, a 100 %): fica assim, como o iOS 26 desenha (decisão do dono na lista base; o protótipo é atualizado depois). Por isso, nas folhas, a comparação com o protótipo é das posições e proporções, não das medidas em pontos.
- **Menu ⋯ (ou ⋮):** abre o menu do próprio iOS (`Menu`), com SF Symbols e os textos do protótipo. A exceção é o ⋯ do treino em andamento, que abre a folha "Opções do treino" (as opções e "Descartar treino"), como no protótipo.
- **Grade de escolhas numa folha ("Descanso entre séries" e "Descanso depois da série N", `RestOptions`):** 3 colunas com 8 entre elas (2 nos tamanhos de acessibilidade, para "PADRÃO" não quebrar), cada opção com 48 de altura, cantos 12, texto 16 bold em `mediumText` sobre `screenBackground`; a escolhida em `highlightText` sobre `highlightBadge` com contorno de 1 pt `highlightLine`.
- **Confirmação de apagar:** "Apagar este treino?", no detalhe do Histórico, é o alerta do iOS, como pedem o protótipo e a etapa; as outras são o `confirmationDialog` do iOS (o balão que sai do botão; sem um botão de origem, no meio da tela, como "Descartar exercício?" e "Descartar treino?"), com os textos do protótipo: o título diz o que sai ("Excluir “Push”?"), a mensagem explica, e a opção perigosa fica em vermelho (`role: .destructive`), com o botão de voltar ("Cancelar", ou "Voltar ao treino" ao descartar um treino).
- **Ordenar:** botões ↑ ↓ (quadrados de 36, ícones de 18, toque de 44; o ↑ do primeiro e o ↓ do último ficam desativados) e também tocar, segurar e arrastar o exercício para qualquer posição, sem a alça ≡ do iOS. No editor, segurar o ícone ou o nome de um exercício começa a ordenar direto dos cartões (`EditorLiftCard`), com "Concluir" no alto enquanto o exercício está levantado.
- **Mover para outro dia:** o ⋯ do "Treino de hoje" (no Início) abre o menu do iOS com "Mover para outro dia" (ou, sem dias livres, o item desligado com "Não há mais dias nesta semana") e, num dia já trocado, "Desfazer a troca de dia". Cada dia fica em uma troca só, e a semana pode ter várias. A troca aparece nos pontos de "Sua semana", no "HOJE" de "Escolher treino" e na aba Treinos; a Programação semanal continua com o plano e mostra o aviso de cada troca (`WeekMoveNotice`). Avisos: "Push foi para sábado" e "Troca de dia desfeita".
- **Remover série:** no editor e no treino em andamento, com 1 série só, o "Remover série" da folha do tipo da série fica desligado, com "O exercício precisa ter pelo menos 1 série." embaixo.

### Tamanhos de iPhone

- **Conferidos:** 375 × 667, 375 × 812, 390 × 844, 393 × 852, 402 × 874, 414 × 896, 420 × 912, 428 × 926, 430 × 932 e 440 × 956, e o iPhone Duo. Os iPhones 18 Pro e 18 Pro Max têm 402 × 874 e 440 × 956.
- **Sempre no CI:** 402 (todos os testes), 375 × 667 e 440 × 956 (`ScreenSizeUITests` e os testes das telas que dependem do tamanho). Os outros, na rodada manual "tamanhos".
- **O que se confere em cada tamanho,** no texto padrão e no maior: nada cortado, coberto ou fora do alcance, as folhas rolando até o fim, os botões de 44 e, com o teclado aberto, o campo em uso e o botão principal ao alcance.
- **iPhone Duo:** fechado, 466 × 678; aberto, 951 × 669 (deitado, mesmo com o app só em pé: é o iOS que decide). Fechado ou aberto, o iOS põe as abas e a hora numa faixa de 84 ao lado. O conteúdo é uma coluna de até 466 no centro do que sobra (`contentColumn()`, com a largura em `Theme.Metrics.contentColumnWidth`), que toda tela ganha pelo `screenBackground()`; a barra do treino em andamento tem a mesma largura. As barras e as folhas ficam como o iOS fizer; só a barra de Corrigir treino fica parada (`toolbarMinimizationBehavior(.never)`), porque ali o iOS leva embora, junto com o título, os botões que são palavras. Ao abrir e ao fechar no meio do uso, nada se perde; para isso, as folhas e telas cheias do Treinos, do Exercícios e do Histórico se prendem à pilha (`NavigationStack`) da aba, e não à tela de dentro, cujas folhas o iOS refaz do zero ao abrir. Ao lado de outro app, a janela é estreita e o conteúdo ocupa tudo, como num iPhone fechado. Nunca pelo nome do aparelho nem por `UIScreen`: só pelo espaço que a tela dá.

## 7. Estados e retorno para a pessoa

- **Avisos curtos** (`toast`) para confirmar o que acabou de acontecer: "Treino salvo · 5 séries · 2.640 kg", "Treino descartado", "Série removida", "Nome salvo", "Exercício criado", "Exercício criado e marcado", "Sua versão foi criada", "Cópia criada", "Exercício salvo", "Exercício arquivado", "Exercício apagado", "Exercício restaurado", "Adicionado a “Pull”", "2 exercícios adicionados a “Push”", "Treino criado com 1 exercício", "Substituído por Supino Inclinado", "Crucifixo entrou nas séries que faltam", "Push foi para sábado", "Troca de dia desfeita", "Push atualizado · 1 mudança", "Treino corrigido", "Treino apagado" e outros. O que pode ser desfeito na hora ("Série 3 apagada", "Série 2 copiada abaixo") usa o `undoToast`, com "Desfazer". Frases curtas, e um aviso por vez.
- **Descanso:** quanto tempo e se começa sai de um lugar só (`RestRule`), nesta ordem: meio da rodada de um grupo (nenhum), a próxima é drop set (nenhum), a próxima é rest-pause (15 s), o tempo da série, o tempo do exercício; depois da última série do treino, nenhum. No fim da rodada, "a próxima" é a do grupo. Uma rodada começada vai até o fim: o destaque e a tela ficam no grupo, mesmo com um exercício de antes por fazer. Exercício novo entra sem timer. Desmarcar ou remover a série que começou o descanso o encerra, mesmo com o "Pronto" à mostra; desmarcar outra série não mexe nele. O "+15" no "Pronto" continua contando como o descanso daquela série.
- **Tela ligada:** com "Manter a tela ligada" (Opções do treino), a tela fica ligada durante o treino, com o app à mostra, até 1 h depois da última série marcada (ou do começo do treino, antes da primeira); depois disso, pode apagar como o iOS faz, e marcar uma série a mantém ligada de novo.
- **Erros de digitação** aparecem com a mensagem de `UserFacingError`, e o valor anterior é mantido.
- **Estados vazios** dizem o que falta e oferecem o próximo passo ("Nenhum treino criado" + "Iniciar treino livre").
- **Botão desabilitado:** sem ação. Como no protótipo (`button:disabled { opacity: .35 }` e `button:not(:disabled):active { opacity: .7 }`), o botão inteiro, fundo e texto juntos, fica a 35 % desligado e a 70 % pressionado: `PrototypeButtonStyle`, usado a partir da S4-C no botão do formulário do exercício próprio e no "Restaurar", e na lista base no "Adicionar (n)" e "Continuar (n)" do seletor, nos botões da folha de escolha e de "Adicionar a um treino", em "+ Adicionar a um treino" e nas filas do exercício; nesta etapa, também em "Escolher treino", na folha do dia da Programação, em "Mover Push para…" e em "Atualizar o treino Push?" (as folhas novas já nascem com ele). Desde a 1C, todos os `SheetButton` usam o `PrototypeButtonStyle`.

## 8. Movimento

- As transições padrão do iOS: empurrar a tela, abrir a folha, fade do aviso.
- O ponto cinza-claro pulsando da barra do treino em andamento é a única animação contínua, e para quando "Reduzir movimento" estiver ligado.
- Nada de animação em cada toque. Vibração só onde o protótipo ou o prompt da etapa pedir: hoje, uma vibração leve, sem som, no fim do descanso, ao apagar ou copiar uma série deslizando e ao levantar e soltar um exercício no "Ordenar segurando", e a vibração de sucesso do sistema ao marcar uma série com o ✓ (só ao marcar, não ao desmarcar).
- A fila da série segue o dedo ao deslizar; o exercício levantado segue o dedo, e os outros abrem espaço em 0,18 s (sem animação com "Reduzir movimento").

## 9. Acessibilidade

- **Dynamic Type:** todo texto cresce com `scaledFont`. Com letra grande, as linhas quebram ou empilham, sem cortar texto. Nos tamanhos de acessibilidade, a ação de seção ("Personalizar", "Ver tudo") fica embaixo do título, à esquerda (`SectionHeader`), no Início, nos Treinos e no Histórico.
- **O que fica parado na tela** (o topo e a barra do descanso do treino, o topo e o botão de baixo do seletor e do formulário de exercício, os botões da folha do nome do treino) para de crescer no primeiro tamanho de acessibilidade, como as barras do iOS, para sobrar tela para o conteúdo; segurar um botão mostra o nome dele grande. Nesses tamanhos, o título do seletor e do formulário fica embaixo do "Cancelar".
- **Toque de 44 pt** em tudo que se toca, mesmo quando o desenho é menor: a área a mais não ocupa lugar na tela. As exceções são do iOS (o interruptor e o seletor de data), os dias da semana do Início em 375 de largura (43, a coluna inteira) e as séries do editor do treino:
  - os campos de kg e de repetições têm 39, porque as séries ficam a 39 uma da outra, e duas áreas de toque não podem ficar uma em cima da outra;
  - o "Descanso 3:00" embaixo de uma série tem 34, tudo o que sobra entre os campos das duas séries, e os campos ao lado dele têm de 32 a 36;
  - chegar a 44 pede afastar as séries, o que muda o desenho (resposta 3A do dono, 31/12). Nos tamanhos de acessibilidade, a série em duas linhas dá os 44.
- **"Reduzir movimento":** abrir e fechar cartões, meses e séries, reordenar, deslizar a série e trocar o gráfico acontecem sem animação.
- **VoiceOver:** botões só com ícone têm rótulo; ícones decorativos ficam escondidos; avisos são anunciados. Gráficos têm um resumo ("Maior carga: de 56 kg em qui, 23 jul a 62 kg em sex, 9 out") e a acessibilidade do Swift Charts (cada ponto com a data e o valor, e o gráfico de áudio).
- **Contraste** (texto normal precisa de 4,5:1; texto grande ou negrito de 14 pt para cima, de 3:1; ícones e contornos que dizem algo, de 3:1). Cores do visual novo, cada texto sobre cada fundo em que aparece:

| Texto sobre fundo | Contraste | Situação |
|---|---|---|
| `brightText` sobre `cardBackground` / sobre `screenBackground` | 17,2 / 19,3 | ok |
| `mediumText` sobre `cardBackground` / sobre `cardBorder` (−15, +15) / sobre `setFieldBackground` | 11,2 / 9,4 / 10,0 | ok |
| `secondaryText` sobre `cardBackground` / `setFieldBackground` / `screenBackground` / `currentSetBackground` | 6,8 / 6,0 / 7,6 / 6,2 | ok |
| `dimText` sobre `cardBackground` / `unplannedDayBackground` / `screenBackground` | 5,6 / 5,0 / 6,3 | ok |
| `futureDayText` sobre `cardBackground` / `screenBackground` | 4,6 / 5,1 | ok |
| `suggestionText` sobre `setFieldBackground` | 4,6 | ok |
| `currentSuggestionText` sobre `currentFieldBackground` | 5,0 | ok |
| `highlightSecondaryText` (ÚLTIMA da série atual) sobre `currentSetBackground` | 7,0 | ok (era 4,0 com `futureDayText`) |
| `highlightText` / `highlightSecondaryText` e `highlightLabel` sobre `highlightBackground` | 17,7 / 8,2 | ok |
| `highlightText` sobre `highlightBadge` (no destaque / num cartão) | 14,2 / 12,8 | ok |
| `lightAccent` sobre `cardBackground` / `screenBackground` | 12,3 / 13,8 | ok |
| `primaryButtonText` sobre `primaryButton` (botões principais, também "Tentar novamente" da tela de erro) | 19,3 | ok (o "Tentar novamente" era branco sobre o azul novo, 4,0) |
| Número de ordem em Personalizar: `primaryButtonText` sobre `accentColor` | 5,3 | ok (era #F5F5F7 sobre o azul, 3,65) |
| `markedDayNumber` sobre `markedDayBackground` / `plannedDayLetter` sobre `plannedDayBackground` | 11,2 / 12,8 | ok |
| `failureSet` sobre o próprio fundo de 16% num cartão / sobre `setFieldBackground` ("Descartar") | 4,9 / 5,4 | ok |
| `warmupSet` e `feederSet` sobre o próprio fundo num cartão | 7,6 e 5,3 | ok |
| `dropSet` e `restPauseSet` sobre o próprio fundo num cartão / o número preto sobre a cor cheia (série atual) | 6,2 e 5,7 / 9,0 e 8,1 | ok |
| `exerciseGroup` sobre `screenBackground` ("BI-SET") | 11,5 | ok |
| ✓ branco sobre `accentColor` (ícone, 3:1) / anel azul sobre `cardBackground` | 4,0 / 4,7 | ok |
| Detalhe do exercício: ★ (`warmupSet`) / mudança (`lightAccent`) / ▼ e textos secundários (`secondaryText`) / eixo do gráfico (`dimText`) sobre `cardBackground` | 10,5 / 12,3 / 6,8 / 5,6 | ok |
| › das linhas de Exercícios (`futureDayText`, ícone) / linha do gráfico (`accentColor`) sobre `cardBackground` | 4,6 / 4,7 | ok |
| "ESTE" (`primaryButtonText` sobre `primaryButton`) / textos da folha "Tipos de máquina" (`secondaryText` sobre `screenBackground`) | 19,3 / 7,6 | ok |
| Formulário do exercício: fichas (`mediumText` sobre `cardBackground`) / nome repetido (`failureSet` sobre `screenBackground`) / exemplo do nome (`dimText` sobre `unplannedDayBackground`) / "+ Criar" (`lightAccent` sobre `cardBackground`) / nome do arquivado (`mediumText` sobre `cardBackground`) | 11,2 / 6,8 / 5,0 / 12,3 / 11,2 | ok |
| Boneco: principal / secundário sobre músculo sem uso; principal sobre secundário | 3,5 / 1,9; 1,8 | o boneco é decorativo: a legenda escreve os músculos e o VoiceOver lê o cartão, então a cor não é a única forma de saber |

Sobre o vidro, o contraste depende do que passa por baixo; os valores abaixo foram medidos nos screenshots do CI (o pior caso de cada um):

| Texto sobre vidro | Contraste medido (pior / típico) | Situação |
|---|---|---|
| Barra do descanso: "DESCANSO" / "PRÓXIMA SÉRIE" (`secondaryText`, 8 bold) | 4,9 / 6,7 | ok (o pior é com texto claro do cartão passando por baixo) |
| Barra do descanso: o tempo e "Pronto" (`brightText`, 16 heavy) | 9,4 / 16,7 | ok |
| Barra "Treino em andamento": nome (`brightText`) / "Descanso 1:24" (`highlightSecondaryText`) | 17,1 / 5,4 (típico 7,7) | ok |
| Barra "Treino em andamento": "Abrir" (`highlightText` sobre `highlightBadge`) | 10,3 / 12,7 | ok |
| Botões de vidro do destaque (`highlightText`) | 13,5 / 16,3 | ok |
| Folhas: título (`brightText`) / explicação (`secondaryText`) / nota da calculadora (`dimText`) | 14,8 / 5,2 (típico 6,0) / 5,0 | ok (o vidro das folhas fica em cerca de #1C1C1E sobre o app escurecido) |
| Tela bloqueada de exemplo: texto do aviso (`noticeText`) / "agora" (`noticeSecondaryText`) / data (`lightAccent`) | 10,7 / 6,7 / 11,4 | ok |

Medidos nos screenshots do CI de `bfed25c` (iPhone 17, iOS 26.5, simulador), com o fundo logo acima e abaixo de cada linha de texto; o vidro muda com o que passa por baixo, então estes valores valem para os estados dos screenshots.

`dimText`, `futureDayText` e `suggestionText` foram clareados em 29/10/2026, com aprovação do dono do projeto, para chegar a 4,5:1. Toda cor de texto nova precisa de pelo menos 4,5:1 sobre o fundo em que aparece.
