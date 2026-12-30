connect_steam = Conectar usando steam
connect_steam_create = Criar lobby
connect_steam_connect = Conectar ao lobby na área de transfêrencia
connect_steam_workaround_label = Conecte-se por colar o lobby id nesse campo: (Caso você está usando Wayland e o jeito normal não funciona)
connect_steam_connect_2 = Conecte-se ao lobby do campo de texto
connect_steam_connect_invalid_lobby_id = Área de transferência não contém um código de lobby

connect_ip = Conectar usando ip

lang_picker = Escolha um idioma

button_confirm = Confirmar
button_continue = Continuar
button_retry = Tentar novamente
button_select_again = Selecione novamente
button_back = Voltar

button_set_lang = Selecionar idioma
button_open_discord = Servidor discord

modman = Gerenciador de mods
modman_found_automatically = Caminho encontrado automaticamente:
modman_use_this = Usar esse
modman_select_manually = Selecionar manualmente
modman_path_to_exe = Selecionar caminho para noita.exe
modman_invalid_path = Esse caminho não é valido
modman_downloading = Baixando mod...
modman_receiving_rel_info = Recebendo informações de lançamento...
modman_unpacking = Descompactando mod...
modman_installed = Mod foi instalado!
modman_will_install_to = Proxy vai instalar o mod em:
modman_another_path = Selecione um caminho diferente

player_host = Host
player_me = Eu
player_player = Jogador

version_latest = (ultima)
version_check_failed = (não foi possível verificar por atualizações)
version_checking = (verificando por autualizações)
version_new_available = Atualização disponível para { $new_version }

selfupdate = Autoatualização
selfupdate_confirm = Confirmar atualização
selfupdate_receiving_rel_info = Recebendo informações de lançamento...
selfupdate_updated = Proxy atualizado! Reinicie-o agora.
selfupdate_unpacking = Descompactando...

noita_not_yet = Ainda não está pronto. Por favor aguarde antes de iniciar Noita.
noita_can_connect = Esperando conexão Noita. Agora é hora de iniciar um novo jogo Noita!
noita_connected = Instância local Noita conectada.

netman_save_lobby = Salvar id do lobby para área de transferência
netman_show_settings = Mostrar tela de configurações
netman_apply_settings = Aplicar configurações para serem usadas na próxima partid
apply_default_settings = Resetar configurações para o padrão

ip_note = Nota: rede steam é mais confiável. Use ela, se possivel.
ip_connect = Conectar ao IP
ip_host = Criar um servidor

error_occured = Um erro ocorreu:
error_missing_version_field = Lobby não tem um campo de versão. O lobby foi criado por uma versão antiga do proxy.
error_version_mismatch = Lobby foi criado por um proxy com uma versão diferente: { $remote_version }. Você tem { $current_version } atualmente instalada.
error_lobby_does_not_exist = Lobby não existe.

launcher_already_started = Noita já está aberto.
launcher_no_command = Não pode iniciar noita: sem comando de inicialização
launcher_no_command_2 = Comando de inicialização pode ser especificado com a opção --launch-cmd <comando>.
launcher_no_command_3 = Você pode colocar `noita_proxy --launch-cmd "%command%"` nas opções de inicialização da steam para intereceptar qualquer comando que steam use para iniciar o jogo.
launcher_start_game = Iniciar noita
launcher_end_run = Finalizar partida
launcher_end_run_confirm = Confirmar
launcher_only_when_awaiting = Pode iniciar o jogo apenas no estado "esperando por conexão noita".

connect_settings = Configurações de jogo
connect_settings_debug = Configurações de depuração
connect_settings_debug_en = Modo Depuração/Trapaças
connect_settings_debug_fixed_seed = Usar semente fixa
connect_settings_seed = semente:
connect_settings_max_players = Máximo de jogadores
connect_settings_wsv = Versão de sincronização de mundo para usar:
connect_settings_player_tether = Tether ativada
connect_settings_player_tether_desc = Tether de jogador: Teleporta clientes para o host se ficarem longe o suficiente.
connect_settings_player_tether_length = Comprimento de tether
connect_settings_item_dedup = Deduplicar (sincronizar) itens spawnado pela geração de mundo.
connect_settings_enemy_hp_scale = Escala de vida de inimigos.
connect_settings_local = Configurações locais
connect_settings_autostart = Iniciar o jogo automaticamente

## Game settings

Player-have-same-starting-loadout = Player have same starting loadout
connect_settings_spacewars = Permitir usar rede steam mesmo se você não tem o jogo na steam, caso você tenha a versão gog do jogo. Todos jogadores precisam disso ativado para funcionar, reinicie o proxy pra fazer efeito
Health-per-player = Vida por jogador
Enable-friendly-fire = Ativar fogo amigo, permite escolher times no lobby
Have-perk-pools-be-independent-of-each-other = Fazer escolha de perks ser independente de uma a outra
Amount-of-chunks-host-has-loaded-at-once-synced-enemies-and-physics-objects-need-to-be-loaded-in-by-host-to-be-rendered-by-clients = Quantidade de chunks que host tem carregado ao mesmo tempo, inimigos sincronizados e objetos físicos precisam ser carregados pelo host para ser renderizado pelos clientes
local_health_desc_1 = Todo jogador tem a própria vida, partida termina quando todos jogadores estão mortos.
local_health_desc_2 = Tem uma mecânica de reviver.
Health-percent-lost-on-reviving = Porcentagem de vida máxima perdida ao reviver
global_hp_loss = Perder vida globalmente
revive_on_spot_desc = Jogadores mortos deixam um coração no lugar onde morreram, e ele nunca sai de lá. Um colega vivo pode revivê-los ficando ao lado dele por tempo suficiente. Se ninguém vier, eles podem voltar sozinhos depois de um tempo, na última Montanha Sagrada em que estiveram, ou no começo. Eles voltam com a vida inicial, e não perdem vida máxima. Isso só funciona enquanto outro jogador estiver vivo: quando o último morre, a partida termina.
revive_time = Segundos para reviver
self_revive_time = Segundos até os jogadores mortos poderem voltar sozinhos
self_revive_time_desc = Depois desse tempo, eles podem apertar R para voltar na última Montanha Sagrada em que estiveram, ou no começo. Não é possível durante uma luta contra um chefe, nem quando mais ninguém está vivo. A tecla pode ser trocada nas configurações do mod no Noita.
gun_drops = Inimigos com armas podem largá-las
gun_drops_desc = Hiisi com armas às vezes largam a arma ao morrer: rifles, espingardas, rifles de precisão, pistolas, submetralhadoras e revólveres. Cada arma tem sua própria cadência e um pente, aperte R para recarregar. As armas largadas em fases mais avançadas causam mais dano. Só aceitam feitiços que modificam tiros. Com as classes ativadas, eles deixam bolsas em vez de armas.
gun_drop_chance = Chance de largar
pets = Mascotes
pets_desc = Cada jogador tem um cavalo que o segue, e que voa quando não consegue andar. É só visual. Aperte P para esconder ou chamar o seu. A tecla pode ser trocada nas configurações do mod no Noita.
drop_gold = Permitir largar ouro para os companheiros
drop_gold_desc = Aperte H para largar 10 de ouro, ou segure para largar mais. Quem encostar no ouro primeiro fica com ele. A tecla pode ser trocada nas configurações do mod, no Noita.
custom_potions = Poções personalizadas
custom_potions_desc = Adiciona dois líquidos novos às poções aleatórias. Susto: quem encostar leva um susto com um rosto assustador e um barulho alto. Cura: recupera a vida de quem encostar.
custom_potion_chance = Chance de poções aleatórias serem personalizadas
classes = Classes
classes_desc = No começo da partida, cada um escolhe uma classe e depois só recebe opções feitas para ela. Guerreiro: oito tipos de armas corpo a corpo que também quebram blocos, peças para elas (B), uma investida (Q), muito mais vida e menos dano recebido. Os ataques gastam fôlego. Mago: varinhas e feitiços mais fortes. Atirador: armas de fogo com elementos como fogo, eletricidade ou buraco negro, aparências, e acessórios para elas. Invocador: cajados que chamam criaturas para lutar por você. Domador de cavalos: oito raças de cavalos para montar, cada uma com o seu próprio ataque, e nada machuca você enquanto elas correm ou saltam contra os inimigos. Druida: cajados que transformam você em oito animais, cada um com a sua própria vida, resistências, ataque, jeito de se mover e segunda habilidade (Q). Quando a vida do animal acaba, você volta a ser humano até ele se recuperar. As armas são fracas e têm poucos espaços no começo, compre níveis com mais dano e espaços, e peças para elas (B). Os outros feitiços em armas corpo a corpo, cajados, cavalos e animais são lançados a cada acerto. Os perks das Montanhas Sagradas também são escolhidos para a sua classe. Os inimigos deixam bolsas com algo para a classe de quem abrir. A classe não pode ser trocada durante a partida.
class_drop_chance = Chance de inimigos deixarem uma bolsa
class_drop_chance_desc = Existe só uma bolsa para o time todo, e quem abrir recebe algo para a sua classe: uma arma corpo a corpo, um cajado, uma varinha, um feitiço, um cavalo ou uma arma de fogo. Dá para jogar o item para um colega. Inimigos fortes deixam bolsas duas vezes mais, e chefes sempre. Inimigos com armas usam a chance de largar armas, se ela for maior.
boss_arenas = Arenas de chefe
boss_arenas_desc = Cada fase ganha um portão para uma arena de chefe, perto do portal da Montanha Sagrada. Basta um jogador no portão para começar a luta, e todos os jogadores vivos são puxados para a arena. Os chefes ficam mais fortes a cada fase e com mais jogadores. Vencer dá ouro e um item novo para cada um escolher, e revive quem morreu. Dá para pular as arenas.
sell_items = Permitir vender itens e poções
sell_items_desc = Segure G por um segundo para vender por ouro a varinha, a poção ou o item que está na sua mão. A tecla pode ser trocada nas configurações do mod, no Noita.
sell_price_percent = Preço de venda
sell_price_percent_desc = Por quanto do seu valor um item é vendido. Poções valem menos quando não estão cheias.
starting_health = Vida inicial
starting_health_desc = Só vale para partidas novas. Com vida compartilhada, esta é a vida do primeiro jogador, e "Vida por jogador" é somada para cada um dos outros.
no_material_damage = Sem dano material
perma_death = Morte permanente
physics_damage = Dano físico
shared_health_desc_1 = Vida é compartilhada, mas escala com quantidade de jogadores.
shared_health_desc_2 = Dano baseado em porcentagem e curas completas são ajustadas.
shared_health_desc_3 = O modo original.
Local-health = Vida local
Local-health-alt = Alternativa de vida local
Local-health-revive-on-spot = Vida local, reviver onde morreu
Local-health-perma = Vida local com morte permanente
Shared-health = Vida compartilhada
Game-mode = Modo de jogo
world-sync-is-pixel-sync-note = Nota: Sincronização de mundo refere a parte que sincroniza os pixels(materiais) do mundo. Inimigos e outras entidades não são afetados por isso.
Higher-values-result-in-less-performance-impact = Valores maiores resultam em um impacto de desempenho menor.
World-will-be-synced-every-this-many-frames = Mundo será sincronizado a cada esse tanto de frames.

## Savestate

New-game = Novo jogo
Continue = Continuar
savestate_desc = Estado de salvamento de uma partida anterior detectado. Você deseja continuar essa partida, ou iniciar um novo jogo (e resetar o progresso)?
An-in-progress-run-has-been-detected = Uma partida em progresso foi detectada.

## Player appearance

Gem = Gema
Amulet = Amuleto
Crown = Coroa
Cape-edge-color = Cor da borda da capa
Cape-color = Cor da capa
Forearm-color = Cor do antebraço
Arm-color = Cor do braço
Alt-color = Cor alternativa
Main-color = Cor principal
Reset-colors-to-default = Resetar cores para o padrão
Shift-hue = Mudar matiz

## Connected

Show-debug-info = Mostrar informações de Depuração/conexão
hint_spectate = Use [',' ou botão direcional esquerda] e ['.' ou botão direcional direita] para assitir outros jogadores. '/' para si mesmo
hint_ping = [Botão do meio do mouse ou analógico direito] criar sinalização
Show-debug-plot = Mostrar plot de depuração
Record-everything-sent-to-noita = Gravar TUDO enviado pro noita.

## IP Connect

ip_could_not_connect = Não foi possível conectar.
ip_wait_for_connection = Conectando ao ip...
## Info

info_stress_tests = Estamos fazendo lobbies públicos (vulgo testes de estresse) todo sábado, 18:00 UTC. Entre em nosso discord para mais informação.
Info = Informação
## Local settings

connect_settings_random_ports = Não usar uma porta predeterminada. Faz coisas serem um pouco mais robustas e permite multiplos proxies para serem iniciados no mesmo computador, mas Noita terá que ser iniciado via proxy.

## UX settings

ping-note = Parâmetros de seta de sinalização
ping-lifetime = Tempo de vida em segundos de seta de sinalização.
ping-scale = Tamanho da seta de sinalização.
ping-lifetime-tooltip = Esse parâmetro muda quantos frames (segundos*60, já que o jogo é suposto a rodar em 60fps?) a seta de sinalização vive. Intervalo: 0-60 segundos.
ping-scale-tooltip = Esse parâmentro muda o tamanho da seta de sinalização. Eu não sei quantas unidades que é, mas o intervalo é 0-1.5 unidades.

hide-cursors-checkbox = Desativar cursor dos outros
hide-cursors-checkbox-tooltip = De vez em quando você pode confundir o cursor de seus amigos com o seu. Nesse caso, você pode desativa-los totalmente com essa caixa de seleção.

## Steam connect

Switch-mode-and-restart = Switch mode and restart
Make-lobby-public = Make lobby public
## Lobby list

Open-lobby-list = Open lobby list
Only-EW-lobbies = Only EW lobbies
Join = Join
Not-Entangled-Worlds-lobby = Not Entangled Worlds lobby
No-public-lobbies-at-the-moment = No public lobbies at the moment :(
Lobby-list-pending = Lobby list pending...
Refresh = Refresh
Lobby-list = Lobby list

## Upgrade tree

roguelite = Usar a árvore de melhorias
roguelite_desc = Todos ganham moedas para o time: ao matar inimigos, pegar varinhas, escolher perks, comprar coisas em lojas e chegar a novos níveis. O host gasta as moedas em melhorias que deixam as próximas partidas mais fáceis. As moedas e as melhorias ficam salvas no computador do host, e não são perdidas quando a partida acaba.
tree_title = Árvore de Melhorias
tree_upgrades = Melhorias
tree_total_earned = Moedas ganhas até agora
tree_use = Usar a árvore neste lobby
tree_reset_view = Centralizar
tree_reset = Resetar a árvore
tree_reset_ask = O que você quer resetar?
tree_reset_upgrades = Melhorias, e receber { $v } moedas de volta
tree_reset_upgrades_desc = Remove todas as melhorias e devolve as moedas que foram pagas por elas, para você escolher outras.
tree_reset_everything = Tudo, inclusive as moedas
tree_reset_everything_desc = Recomeça sem melhorias e sem moedas. A árvore antiga fica guardada ao lado do arquivo salvo, como roguelite.ron.before_reset.
tree_reset_cancel = Cancelar
tree_off = A árvore está desligada: esta partida não usa melhorias e não dá moedas. Você ainda pode ligá-la.
tree_off_until_next_run = A árvore está desligada nesta partida. Se você ligar agora, ela começa a valer na próxima.
tree_off_client = O host não ligou a árvore nesta partida.
tree_client = Esta é a árvore do host. Todos ganham moedas para ela, e o host escolhe as melhorias.
tree_next_run = A partida já começou. O que você comprar agora começa a valer na próxima.
tree_before_run = Clique em uma melhoria para comprar. Arraste para mover, use a roda do mouse para dar zoom.
tree_now = Agora
tree_next = Próximo nível
tree_pending = Começa a valer na próxima partida
tree_max = MÁX
tree_max_desc = Nível máximo alcançado
tree_unlocked = Todos têm desde o começo
tree_buy = Clique para comprar por { $v } moedas
tree_cost = Custa { $v } moedas
tree_locked = Precisa de { $v } antes
tree_missing = { $v ->
    [one] Falta { $v } moeda
   *[other] Faltam { $v } moedas
}

tree_wand_offer = Oferenda de Varinhas
tree_wand_offer_desc = Cada jogador pode escolher uma entre várias varinhas aleatórias no começo da partida.
tree_wand_offer_effect = escolha 1 de 3 varinhas
tree_offer_choices = Mais Opções
tree_offer_choices_desc = Mais varinhas para escolher no começo.
tree_offer_choices_effect = +{ $v } { $v ->
    [one] varinha
   *[other] varinhas
}
tree_offer_tier = Varinhas Melhores
tree_offer_tier_desc = O que é oferecido é como o que se encontra mais fundo no mundo. Só uma melhoria vale na primeira fase da partida, duas na segunda, e assim por diante.
tree_offer_tier_effect = varinhas de { $v } { $v ->
    [one] nível
   *[other] níveis
} mais fundo
tree_start_spells = Bolsa de Feitiços
tree_start_spells_desc = Todos começam com feitiços aleatórios no inventário.
tree_start_spells_effect = { $v } { $v ->
    [one] feitiço
   *[other] feitiços
}
tree_mana_max = Mana Profunda
tree_mana_max_desc = As varinhas ganham mais mana quando alguém as pega pela primeira vez.
tree_mana_max_effect = +{ $v }% de mana máxima
tree_mana_charge = Fluxo de Mana
tree_mana_charge_desc = As varinhas recarregam mana mais rápido, a partir da primeira vez que alguém as pega.
tree_mana_charge_effect = +{ $v }% de recarga de mana
tree_cast_speed = Mãos Rápidas
tree_cast_speed_desc = Menos espera entre os tiros, com todas as varinhas.
tree_cast_speed_effect = -{ $v }% de atraso e de tempo de recarga
tree_wand_slots = Varinhas Longas
tree_wand_slots_desc = As varinhas ganham mais espaços para feitiços quando alguém as pega pela primeira vez.
tree_wand_slots_effect = +{ $v } { $v ->
    [one] espaço
   *[other] espaços
}
tree_max_health = Vitalidade
tree_max_health_desc = Todos começam com mais vida.
tree_max_health_effect = +{ $v } de vida máxima
tree_resist = Manto Grosso
tree_resist_desc = Todos recebem menos dano.
tree_resist_effect = -{ $v }% de dano recebido
tree_levitation = Pés Leves
tree_levitation_desc = A levitação dura mais.
tree_levitation_effect = +{ $v }% de levitação
tree_move_speed = Botas Velozes
tree_move_speed_desc = Todos correm mais rápido.
tree_move_speed_effect = +{ $v }% de velocidade
tree_start_potion = Presente do Alquimista
tree_start_potion_desc = Todos começam com poções aleatórias, além da poção de sempre.
tree_start_potion_effect = +{ $v } { $v ->
    [one] poção
   *[other] poções
}
tree_damage = Força Bruta
tree_damage_desc = Tudo o que os jogadores atiram causa mais dano.
tree_damage_effect = +{ $v }% de dano
tree_crit = Pontos Fracos
tree_crit_desc = Tudo o que os jogadores atiram tem mais chance de acerto crítico.
tree_crit_effect = +{ $v }% de chance de crítico
tree_bounty = Caçador de Recompensas
tree_bounty_desc = Inimigos mais difíceis e chefes dão mais moedas.
tree_bounty_effect = +{ $v } { $v ->
    [one] moeda
   *[other] moedas
} por cada um
tree_start_gold = Herança
tree_start_gold_desc = Todos começam com um pouco de ouro.
tree_start_gold_effect = { $v } de ouro
tree_gold_bonus = Toque de Ouro
tree_gold_bonus_desc = As pepitas de ouro valem mais.
tree_gold_bonus_effect = +{ $v }% de ouro
tree_perk_reroll = Deuses Amigáveis
tree_perk_reroll_desc = Trocar os perks começa com um preço menor. Ele ainda dobra a cada vez.
tree_perk_reroll_effect = { $v ->
    [1] metade do preço
   *[other] um quarto do preço
}
tree_extra_perk = Deuses Generosos
tree_extra_perk_desc = Mais perks para escolher em cada Montanha Sagrada.
tree_extra_perk_effect = +{ $v } { $v ->
    [one] perk
   *[other] perks
} para escolher
tree_start_perk = Abençoado
tree_start_perk_desc = Cada jogador pode escolher um entre três perks no começo da partida.
tree_start_perk_effect = escolha 1 de 3 perks{ $v ->
    [one] {""}
   *[other] , { $v } vezes
}
tree_coin_gain = Ganância
tree_coin_gain_desc = Tudo dá mais moedas para esta árvore.
tree_coin_gain_effect = +{ $v }% de moedas
tree_level_coins = Desbravador
tree_level_coins_desc = Chegar a um novo nível dá mais moedas.
tree_level_coins_effect = +{ $v } moedas por nível
