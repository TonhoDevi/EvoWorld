# EvoWorld — Asset Manifest

Auditoria visual de 2026-12-29; áudio G7 de 2026-12-30. Este documento registra
direitos, procedencia e limites tecnicos dos assets.

## Escopo e objetivo visual

- Plataforma atual: Godot 4.x Compatibility, diorama isométrico low-poly.
- Meta principal: ate 1.000 criaturas simultaneas, instanciadas e visiveis sob
  regras configuraveis de carga, nao Node por criatura. No close-up existe um
  pool limitado de oito rigs articulados.
- Prioridade: assets procedurais ou criados pelo proprietario; packs licenciados
  somente com termos claros. Nenhuma API paga ou geracao remota foi usada.
- Nenhum modelo, textura externa ou pack licenciado esta atualmente presente em
  `assets/`.

## Inventario atual

| Asset | Tipo | Origem/direitos | Licenca/prova | Status |
|---|---|---|---|---|
| `assets/fonts/SpaceGrotesk.ttf` | Fonte TTF externa | [Space Grotesk](https://github.com/floriankarsten/space-grotesk), projeto da Space Grotesk Project Authors | SIL OFL 1.1; `licenses/fonts/OFL-SpaceGrotesk.txt`; metadata interna `Version 2.000`; SHA-256 `ACAD6DE1FC93436F5C0F1F4137751EF04F1AEA3063E7036535970FFCFBD79F72` | Aprovado; commit/release exato ainda nao registrado |
| `assets/fonts/JetBrainsMono.ttf` | Fonte TTF externa | [JetBrains Mono](https://github.com/JetBrains/JetBrainsMono), JetBrains Mono Project Authors | SIL OFL 1.1; `licenses/fonts/OFL-JetBrainsMono.txt`; metadata interna `Version 2.211`; SHA-256 `48715A42EC242C21E9F02692891E147D022299A52E48D5E413E1A942193FFEDA` | Aprovado; commit/release exato ainda nao registrado |
| `assets/fonts/*.ttf.import` | Metadados gerados pelo Godot | Derivados dos TTF locais; nao sao conteudo autonomo | Herdam a licenca das fontes originais | Gerado |
| `icon.svg` | Icone vetorial original | Criado para EvoWorld; direito confirmado pelo proprietario do projeto | Sem dependencia externa; sem licenca third-party | Aprovado como original |
| Ilha e habitats | Malhas, cores de vértice e shaders | Geometria procedural original de EvoWorld, desenvolvida com assistência de IA, sem modelo ou textura externa | `src/3d/world_3d.gd`, `src/shaders/` | Verificação em OpenGL3, 1280×720 |
| Mamífero, réptil e ave próximos | Partes articuladas e animação procedural | Primitivas originais e poses derivadas da decisão real; sem modelo, rig, captura ou animação de terceiros | `src/3d/detailed_creature_rig.gd` | Headless + captura OpenGL3 |
| `docs/screenshots/island-*.png` | Capturas de jogo | Renderizações locais, sem edição ou geração externa | Evidência visual, não textura em jogo | Seed 4242, temperado |
| `G7-SCORE` e `G7-SHORE` | Trilha, stingers e ambiente procedurais | Composição e síntese originais para EvoWorld | `src/audio/sound_bank.gd`, sem gravações externas | Testado com Dummy; escuta pendente |
| `G7-CUES` | 12 efeitos de interface, ferramentas e criaturas | Síntese original para EvoWorld | `src/audio/sfx_pool.gd` e `src/audio/sound_bank.gd`, sem samples externos | Testado com Dummy; escuta pendente |

Os arquivos de fonte nao foram modificados. Os imports `.import` nao alteram a
licenca ou a procedencia do binario de origem.

## Áudio procedural G7

Origem: pedido de áudio original para o marco G7, implementado com assistência
do GitHub Copilot em 2026-12-30. Não há downloads, bibliotecas, composições,
gravações ou licenças de áudio de terceiros. O código do projeto é a fonte:
nenhum arquivo de áudio é importado ou salvo. SHA-256 das receitas desta
revisão (UTF-8, LF):

- `src/audio/sound_bank.gd`: `C240B9BF05328C142BC54B172BD99F9E3C8B858355F40B3C68146BDB422291BB`
- `src/audio/sfx_pool.gd`: `E2AEDCD75207724FA565D72F94A17D9D3114EFA521D17466A3AFC00C75F38B7B`

`AudioManager` mantém oito players, não um por criatura. Dois trabalhos de
síntese preparam os efeitos curtos e a partitura separadamente, fora da thread
principal. O cache por instância ocupa menos de 2 MiB de PCM mono a 12 kHz e
16 bits, sem contar buffers de trabalho e mixer. Durante a preparação fica
pendente no máximo um evento por pool e um stinger.

| Saída | Players | Conteúdo e limites |
|---|---:|---|
| `Music → MusicDuck → Master` | 1 | Oito compassos de 4/4 a 60 BPM. Acordes e celesta em ré maior com pulso grave sincronizado. `set_instability(0..1)` traz o pulso e reduz a base até 3 dB em 1,25 s, sem reiniciar o loop. |
| `Ambience → Master` | 1 | Margem de água: ruído filtrado e gorjeios, ciclo independente de 11 s. |
| `UI → Master` | 2 | `hover` e `confirm` automáticos em `BaseButton`, `cancel`, `focus`, `tree`. |
| `SFX → Master` | 1 + 2 | Uma voz para `tool_ok`/`tool_error` e duas para `birth`, `feed`, `drink`, `reproduction`, `death`. Sem fila de multidão; excesso descartado. |
| `SFX → Master` | 1 | Stingers `candidate`, `confirmed`, `extinct` com intervalo mínimo de 3 s por evento. A candidata não interrompe outro stinger. |

`default_bus_layout.tres` reserva `Voice` sem conteúdo e limita o Master a
−1,5 dB. `apply_settings` recebe `music`, `sfx`, `ambience` e `ui` em 0..1;
ganho linear = valor², com mute explícito no zero. Durante um stinger audível,
apenas `MusicDuck` desce 8 dB (ataque 80 ms, retorno 500 ms). Efeitos curtos
variam o pitch em até ±3,5% e o ganho entre −1 e 0 dB, com intervalos de
80–1.200 ms por evento, sem usar o RNG nem o relógio da simulação.

Em `--headless`, `AudioManager.new()` não cria players, workers ou conexões.
O teste `& $Godot --headless --path . --script .\tests\ui\test_audio.gd`
usa `AudioManager.new(true)` para exercitar o driver Dummy e capturar o Master.
O teste comprova presença de sinal, silêncio e roteamento, não qualidade
perceptiva nem desempenho da cena gráfica com 1.000 criaturas.

## Auditoria de fontes externas

| Fonte | Licenca confirmada | Procedencia registrada | Observacao |
|---|---|---|---|
| Eigenwesen | MIT | Revisao `8dcd3781f10ddc9909d448523b2d80409ab2f30b`; texto original em `THIRD_PARTY_NOTICES.md` | Fonte de conceito/codigo; nao e asset visual |
| PETRI | MIT | Revisao corrigida `81470fc8aac5c2a19b9d9983d8dd464822cabc58`; texto original em `THIRD_PARTY_NOTICES.md` | Fonte de conceito/codigo; nao e asset visual |
| awesome-gamedev-agent-skills | Apache-2.0 | Revisao `07bce98d05ba2a91b191a1e5fc543d9ea53dc6d1`; texto em `licenses/gamedev-skills/` | Ferramenta de desenvolvimento; nao e runtime dependency |
| Space Grotesk | SIL OFL 1.1 | Repositorio upstream registrado | Licenca presente; release/commit exato do binario pendente |
| JetBrains Mono | SIL OFL 1.1 | Repositorio upstream registrado | Licenca presente; release/commit exato do binario pendente |

### Lacunas identificadas

1. Nao foi encontrada uma licenca externa faltante para os assets atualmente
   presentes: os dois arquivos de fonte possuem OFL 1.1 salvo no repositorio e o
   `icon.svg` foi identificado como original.
2. O release ou commit exato que produziu cada TTF nao esta registrado. Preserve
   o binario existente e adicione o identificador upstream antes de uma nova
   substituicao, para completar a cadeia de procedencia.
3. O registro anterior de PETRI continha um caractere errado no SHA da revisao.
   O valor corrigido foi validado contra o arquivo `LICENSE` dessa revisao.
4. Nenhum modelo 3D, textura raster, sprite, fonte adicional, audio ou pack
   terceiro precisa de licenca no estado atual. Essa ausencia nao autoriza
   incorporar esses arquivos no futuro sem registrar fonte e termos.

## Direcao de arte 3D PS2 low-poly

- Silhueta: simples, arredondada e reconhecivel como herbivoro amistoso.
- Geometria: formas primarias legiveis, facetas leves, sem detalhe anatomico
  micro-realista.
- Material: cores planas ou texture atlas pequena; vertex colors sao preferidos
  antes de mapas PBR separados.
- Paleta: 16 a 32 cores discriminadas por papel visual; sem gradientes suaves,
  texturas dithered ou brilhar excessivo.
- Render: render Compatibility conservador, sem feature de Ray Tracing ou
  pos-processamento caro.
- Luz: direcional simples e ambientacao baixa; sem dependencia de mapas de
  reflexao ou high-dynamic-range textures.
- Camera: perspectiva 3D ortogonalmente legivel; escala, pivôs e facing devem
  permanecer consistentes para instancias e LOD.
- Contornos: nao usar contornos pesados por instancia; distinguir estado por cor,
  silhueta ou animacao curta.
- Antialiasing e bordas: verificar aliasing em camera real; filtros de textura
  nearest com silhuetas legíveis de era PS2, sem texturas decorativas caras.

## Orcamentos tecnicos para 1.000 criaturas

O orcamento abaixo e um contrato de producao, nao uma promesa de desempenho
em hardware nao medido. A integracao deve validar o pior caso em headless ou
captura real antes de aprovar expansao visual.

| Item | Limite recomendado | Criterio de aprovacao |
|---|---:|---|
| Criatura LOD0 | <= 450 triangulos | Silhueta completa e legivel em camera de jogo |
| Criatura LOD1 | <= 180 triangulos | Transicao sem perda da silhueta principal |
| Criatura LOD2 | <= 60 triangulos | Apenas forma, cor e escala reconheciveis |
| Criatura skeletal rig | 0 no MVP; <= 24 bones somente se houver necessidade medida | Preferir mesh/pose simples e dados compartilhados |
| Pior caso 1000 visiveis | <= 450 mil triangulos de criaturas | Mais ambiente e efeitos ficam fora desse teto |
| Ambiente | <= 50 mil triangulos | Uma familia de chunks/tiles reutilizavel |
| Textura creature | 128x128 ou 256x256 compartilhada | Uma albedo atlas, nearest filtering, no mipmaps no MVP |
| Textura ambiente | <= 512x512 por atlas | Cores sRGB, canais PBR nao usados no MVP |
| Criatura: material | 1 material compartilhado | Vertex colors ou uma albedo; sem normal map |
| Criatura: draw calls | 1 ou 2 com instancing/MultiMesh | Nenhum MeshInstance por criatura |
| Shadow de criatura | 1 textura blob 64x64 ou 128x128, compartilhada | Sem shadow map por instancia no MVP |
| Ambiente: draw calls | <= 4 por chunk comum | Compatibilidade com batching e reuse |
| Memoria de arte 3D | <= 32 MiB VRAM | Texturas, meshes e dados repetidos; medir por frame |
| Resposta visual | 1280x720 e 1920x1080 | Sem aliasing que esconda criaturas ou recursos |
| Formato runtime | `.glb`/`.gltf` 2.0 | Sem dependencias externas embutidas |

### LOD e instanciacao

- LOD0: aproximacao ate 18 unidades de camera.
- LOD1: 18 a 45 unidades.
- LOD2: 45 a 80 unidades.
- Culling: acima de 80 unidades, ou limite configuravel por densidade.
- Uma unica geometria e uma unica material por especie devem ser reutilizadas
  por todas as instancias.
- Pivo: posicao no centro da pegada ou na base dos pes, com escala aplicada em
  1 unidade Godot = 1 metro.
- Colisao: colisores simples, preferencialmente esferas ou capsulas;
  nunca usar o mesh de renderizacao detalhado como colisao.
- Normalizacao: aplicar escala/rotacao no autor e exportar sem transformacoes
  negativas, sem vertices internos ou faces acidentais.

### Texturas e formato

- Usar albedo 128x128 ou 256x256, em potencias de dois; extrair bordas/bleed
  para evitar seams em atlas.
- Usar `sRGB` apenas para albedo; nao marcar mapas de dados como sRGB.
- Nao armazenar lighting, sombras ou efeitos de camera dentro da textura.
- Nao usar normals, roughness ou ambient occlusion no MVP salvo necessidade
  visual medida.
- No formato runtime, manter um nome e metadado material por familia; nao
  embarcar texturas com origem externa sem registrar a licenca.

## Politica de sourcing

- Procedural, original ou pack/licenciado: somente estes caminhos sao aceitos.
- Modelos gerados por IA nao devem ser aprovados sem uma prova de licenca ou
  direito de uso compativel com comercializacao e redistribuicao.
- Nenhum modelo, textura, fonte ou logotipo pode ser copiado de repositorio,
  buscador ou preview de marketplace sem verificar a pagina/licenca original.
- Cada novo arquivo deve registrar:
  1. ID estavel e caminho.
  2. URL ou registro do pedido da fonte.
  3. Data de aquisicao.
  4. Licenca, versao, restricoes e texto salvo.
  5. Autor e pessoa responsavel pela modificacao.
  6. Hash SHA-256 e status de aprovacao.
- Assets pagos devem manter prova de compra fora do repositorio publico quando
  houver dados pessoais ou conta.
- Attribution e restricoes devem sobreviver a renames, atlases e conversoes.

## Gate de aprovacao

Antes de marcar um asset como `production-ready`, revisar:

- [ ] silhueta legivel em tamanho de jogo e contra o terreno;
- [ ] geometria, UV, pivô, normals e transformacoes validadas;
- [ ] colisores separados do mesh visual;
- [ ] formato, filtragem, color space e textura verificados no renderer;
- [ ] procedencia e licenca completas;
- [ ] asset testado em contexto e em 1000 instancias com a carga prevista;
- [ ] nenhuma dependencia em API paga, rede ou conteudo ao vivo;
- [ ] alteracoes desta etapa isoladas de codigo GDScript.
