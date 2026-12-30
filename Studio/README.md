# Ultimate SWS Studio 0.4

Menu independente para **Ultimate SWS** em Apple Silicon com macOS 13 ou posterior. Requer a aplicação `Ultimate SWS.app` já instalada. O menu inclui ilustrações desenhadas em Swift e abre apenas este jogo.

## Como jogar

1. Abre **Ultimate SWS Studio**. Se aparecer **Localizar**, escolhe a aplicação do jogo. Podes mudar a localização no menu **…**.
2. Usa as setas, o direcional ou as teclas **1**, **2** e **3** para escolher o perfil.
3. Carrega em **Jogar**, **Return** ou **A**. Podes jogar logo durante a entrada. **Retomar** volta à partida em curso. Para aplicar outro perfil, fecha o jogo primeiro.

| Tecla | Perfil | Efeito |
| --- | --- | --- |
| 1 | Metal | Metal  ·  VSync  ·  Movimento suave |
| 2 | Pixel | Metal  ·  VSync  ·  Píxeis nítidos |
| 3 | Atual | Preferências do jogo |

**Menu original** abre o jogo sem parâmetros. **Gravações** mostra a pasta existente no Finder. As atualizações continuam a ser geridas pelo jogo. Este menu mantém preferências próprias e importa uma vez as escolhas aplicáveis da versão 0.1.

## Comparar perfis

Escolhe um perfil e observa a mudança na animação antes de carregar em **Jogar**. Para comparar exatamente a mesma jogada ou posição, carrega em **Espaço** e alterna entre **1**, **2** e **3**. Em pausa ou com **Reduzir movimento**, a imagem muda de imediato. A animação é uma ilustração do menu e não inicia o jogo.

**Metal** suaviza as arestas e desloca a câmara em passos fracionários. **Pixel** mantém cada ponto na grelha. **Atual** aproxima a jogada para veres as opções de escala e de deslocamento guardadas em `SWOS.ini`. O enquadramento mais próximo existe só no menu. Se usares as mesmas opções que em Metal ou Pixel, o tratamento da imagem coincide. Os três perfis respeitam a máscara CRT, os cantos e a vinheta guardados. O menu só lê as opções de vídeo e usa os valores de origem se o ficheiro não existir.

## Pixel art

Vista de cima, a equipa de vermelho recebe a bola, remata e obriga o guarda-redes a mergulhar. A ilustração parte de uma grelha de 320 × 114 píxeis. O título, o botão **Jogar** e o ícone do Dock usam a mesma linguagem gráfica. O desenho é próprio e dispensa ficheiros do jogo.

A mudança é exclusiva do menu. Os perfis, as gravações e a imagem durante o jogo mantêm-se.

## Movimento

A entrada dura 0,96 s e a transição de perfil dura 0,34 s. Usa **Espaço** ou o botão de pausa para parar a animação. O menu respeita **Reduzir movimento** do macOS e suspende o temporizador quando a janela fica oculta ou inativa. A transição usa uma passagem diagonal a 60 atualizações por segundo. Depois, o ritmo da animação depende do perfil. O ritmo do jogo é independente.

## Compilação e testes

A partir da raiz do projeto, com as ferramentas do Xcode e uma pasta de destino nova, executa

```sh
bash Studio/build.sh
swiftc -O Studio/Pixel.swift Studio/Scene.swift Studio/tests/Scenes.swift -o build/check-scene
build/check-scene
bash Studio/tests/handoff.sh
"build/Ultimate SWS Studio.app/Contents/MacOS/Studio" --check
"build/Ultimate SWS Studio.app/Contents/MacOS/Studio" --render /tmp/studio-sws-preview --frames
```

O teste da cena compara 480 pares de fotogramas e verifica a opacidade e o movimento. A assinatura local é ad hoc. A opção `--check` verifica o destino, os controlos e as transições sem mostrar a janela. O teste de abertura envia 5 combinações de argumentos a uma aplicação temporária sem ativá-la. O teste também compara o campo visível dos três perfis em pausa e verifica uma transição interrompida. Com `--render`, usa `--profiles` para três imagens no mesmo instante, `--frames` para 72 imagens ou `--tour` para seis segundos a 30 imagens por segundo. A exportação usa dados de exemplo. O comando `node Studio/check.js` permite verificar o manifesto noutros sistemas.

## Engine checks

The independent R8 texture and palette upload experiment is described in [the Metal checks](../tests/metal-pacing-checks.md). Building this launcher leaves the installed renderer unchanged.
