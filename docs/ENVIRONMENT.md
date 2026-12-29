# Ambiente

## Geração do mapa

O mapa é gerado por seed e preset. A borda externa é um oceano infranqueável.
Entre o oceano e a terra existe uma faixa de praia. O interior contém lagos
de água doce e biomas contínuos: gramado, floresta e área seca.

O preset temperado cria:

- oceano ao redor;
- praia em duas células;
- lagos interiores;
- três regiões florestais;
- uma zona seca;
- recursos concentrados por tipo de terreno.

## Oceano e praia

- Oceano não pode ser atravessado.
- Criaturas próximas da faixa segura recebem uma direção de retorno ao interior.
- Praia não é água doce e não hidrata.
- O oceano não causa dano progressivo no MVP atual.

## Recursos

- Floresta tem maior densidade e crescimento de alimento.
- Gramado possui renovação média.
- Praia possui renovação baixa.
- Área seca possui renovação baixa e depende de chuva.
- Lagos interiores fornecem água doce.
- Oceano não possui alimento ou água doce utilizável.

## Campo contínuo de alimento

Cada célula possui capacidade ecológica e nível atual de alimento. O alimento
segue o nível de capacidade do bioma, espalha-se por difusão para vizinhos
e recebe pulsos locais controlados pelo gerador da seed.

## Ciclo dia/noite

O ciclo usa uma fase de 0 a 1. A duração padrão é 180 segundos de simulação
e pode ser configurada. Luz inicial:

- manhã crescente;
- pico diurno;
- noite reduzida;
- mínimo noturno respeitado pelo renderer.

O snapshot da simulação registra fase, luz, temperatura e chuva.

## Clima

O ciclo alterna entre:

- céu claro;
- nublado;
- chuva;
- seca.

Chuva aumenta renovação dos recursos. Secas reduzem renovação, especialmente
nas áreas secas. O clima pode ser ampliado sem mudar o núcleo da grade.
