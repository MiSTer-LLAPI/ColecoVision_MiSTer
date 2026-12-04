# ColecoVision LLAPI 1.2 upstream — ensaio físico pendente

Aplicar este plano só depois de existir um RBF experimental proveniente do
commit revisto, com os relatórios Quartus e estados de timing identificados.
Nenhum passo abaixo foi concluído pela simulação. O futuro ficheiro deve
usar o nome distinto `ColecoVision_Upstream_LLAPI12_Experimental_20261204.rbf`
ou outra identificação inequívoca do refresh; não substituir o RBF anterior.

## Registo

Guardar modelo/revisão/firmware do adaptador, cabo, comando e porta usados,
versão do MiSTer Main, SDRAM, nome/SHA-256 do RBF, commit de fonte, relatórios
e jogo/programa de teste. A disponibilidade destes conjuntos Coleco e dos
controladores alternativos permanece por confirmar.

## Uma porta

1. Começar com P1/P2 Input em USB. Verificar controlos nativos, teclado/keypad,
   troca de jogadores e save states. Escolher manualmente o perfil P1 que
   corresponde ao comando ligado; verificar que P2 continua em USB.
2. Confirmar o nome/ID no Guide antes do OSD pausar a ligação. Mudar de comando
   mantendo o perfil: o Guide identifica o novo relatório, mas a escolha
   mantém-se e um perfil incompatível usa o USB. Selecionar depois o perfil
   correto. Não interpretar a indicação retida no menu como deteção ao vivo.
3. Verificar direções, ações e cada tecla do keypad disponível. Confirmar que
   USB só complementa os controlos ausentes do mapa e que um botão LLAPI
   largado não é reativado por um botão USB mantido. Generic raw usa o mapa
   documentado; não pressupor equivalência dos nomes dos botões de outro modelo.
4. Para Atari5200/Intellivision, registar centro, extremos e polaridade, de
   preferência com capturas raw. Os limiares50/200 são os existentes e não
   comprovam calibração do comando. SAC spinner, NTT extra e16 direções do
   disco Intellivision não fazem parte deste port.
5. Retirar o comando com tecla/direção premida e USB neutro. Confirmar
   libertação após timeout, Guide sem relatório fora do OSD e recuperação
   apenas após um relatório completo. Repetir depois de OSD, reset, seleção
   USB→LLAPI e troca manual entre perfis.

## Save states e dois jogadores

1. Com LLAPI ativo e direções diferentes das do USB, manter **Savestates no
   comando USB**. Testar esquerda/direita para slot, baixo para guardar e cima
   para carregar. As direções devem vir do USB desse jogador e o jogo deve
   deixar de receber esse input enquanto o modificador está premido.
2. Testar F1–F8 para carregar e Shift+F1–F8 para guardar nos oito slots, e as
   entradas Save/Load do OSD. Confirmar as mensagens e que o ficheiro `.sst`
   selecionado recebe os estados corretos. Verificar restauração de jogo,
   áudio e imagem, também em SG-1000 e SGM quando houver software disponível.
3. Quando houver dois conjuntos LLAPI, repetir mapas e recuperação em P1/P2,
   com direções/teclas opostas e simultâneas. Retirar um comando não deve mudar
   o perfil ou controlos do outro. Guardar/carregar pelo USB de P1 e depois
   P2 não deve bloquear o jogador que não usa o modificador.
4. Repetir com Joysticks swap. Confirmar que o teclado segue os jogadores
   lógicos como no upstream. Gravar/reabrir as definições e verificar que
   P1/P2 Input, slot e restantes opções permanecem independentes.

Para cada passo guardar **passou / falhou / não ensaiado**, resultado e
reprodução. O destino permanece `_SNAC+LLAPI Enhanced/_Experimental` até
uma revisão separada de timing, CDC e hardware; não há promoção automática.
