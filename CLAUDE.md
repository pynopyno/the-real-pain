# The Real Pain

Dungeon crawler survival horror in prima persona, cooperativo fino a 8, in caverne verticali procedurali. Godot **4.6.3** standard, GDScript, Forward+, fisica Jolt. Il committente parla italiano: rispondi in italiano, UI e commenti in italiano. Il concept completo è un PDF che ha lui (chiediglielo se serve).

## Avviare e provare
- Editor: importa `project.godot`, F5. Scena unica `main.tscn`: tutto il resto è costruito da codice.
- Test senza finestra, tempo accelerato (gli argomenti dopo `--` li legge `scripts/dev.gd`):
  `godot --headless --path . --fixed-fps 60 -- --seed=1000 --script=res://tests/meccaniche.gd`
- `tests/`: `meccaniche` (parete, picchetto, cordino, corda), `bordi_scale_nube`, `scalata` (quota di incastri), `foto` (schermate in `user://`, `--only=pozzo,abisso,...`), `prestazioni` (disegni e triangoli, `--q=0..2`). Le ultime due vogliono una finestra.
- `rete_host` e `rete_client`: due processi, host prima, **senza** `--fixed-fps`.
- `rete_hall`: controlla ogni discesa sicura e che tutte le hall portino a un rifugio: `godot --headless --path . -s res://tests/rete_hall.gd -- 1000 1019` (primo e ultimo seed). `acqua`: laghi, corrente, tempo per blocco.
- `nemici` (`--parte=caccia|lotta|armi|esplo|vermi|incontri|spalle|torcia|mani|tiri|resa`): bersagli per taglia, luce, esploratori. `rete_nemici`: due processi, `--ruolo=host` e `--ruolo=ospite`. `foto_nemici`, `foto_rocce`, `foto_buio`: schermate, con finestra.
- `foto_corpi` (pose; `--schiera=1` tutti e cinque, con `--nemici=1` in tenuta da nemici), `foto_compagni` (corpi in grotta e loro costo), `foto_menu2`: con finestra.
- `bot` (`--parte=strada|lotta|numeri`): compagni bot e difficolta'. `foto_bot`, `foto_mani` (`--corpo=N`, `--parete=1`), `foto_roccia`: con finestra.
- `mappa` (`--seed= --taglia=0|0.2..2`, con finestra): sezione e pianta della caverna in PNG. `passaggi`: vie a piedi chiuse da solidi, **deve dare FALLITI 0**: `godot --headless --path . -s res://tests/passaggi.gd -- 1000 1012 0.2`. `cammino` (`--da= --quante= --lato=`): il giocatore vero percorre le gallerie.
- `tratti` (quanto si cammina in tunnel), `buchi` (buchi e nicchie aperti): `-- primo ultimo lunghezza`. `presa`: aggrapparsi cadendo. `salto`: salto tenuto, breve, anticipato. `foto_sale`: schermate, con finestra.
- I test scrivono in `user://`, cioe' nel profilo vero del giocatore: lanciarli su una copia con un altro `config/name`.
- `livelli`: progressione di botola in botola (`--sandbox=0.5`, `--livelli=4`, anche in due con `--ruolo=`). `rete_hall` accetta la lunghezza come terzo numero, `uscita_raggiungibile` come secondo, le prove di gioco con `--taglia=0.2`.
- `zaino`: griglia, mouse, ricette, schiuma, rampino, piccozza, borsa, protezioni. `rete_zaino`: le stesse cose tra due processi (`--ruolo=host|ospite`). `incastro`: ragni in caccia fermi. `fuga`: dove scappano gli esploratori. `ragni_schivi`, `bestiario`, `rete_bestiario` (`--role=host|ospite`), `menu_bestiario` e `foto_bestiario` (con finestra): mostri della 0.51. `foto_menu`, `foto_attrezzi`, `foto_ragni`, `mappa`: con finestra.
- Grotta: `a_piedi` (quanto si scende senza attrezzi), `salti` (i salti si superano con la corda), `traversate` (le voragini: mai a piedi, si' in parete), `passaggi` (nulla chiude una via). `cammino` e' superato.
- `uscita_raggiungibile`, `passaggi_stretti`: `godot --headless --path . -s res://tests/uscita_raggiungibile.gd -- 1003`. **Rilanciali su 15+ seed a ogni modifica di `cave_gen.gd`.**
- Falsi allarmi noti: `meccaniche` puo' fallire "sale in parete" o "picchetto piantato" o "risale" se il punto scelto e' una cengia o uno strapiombo forte (seed 1000, 1002 e 1005): provare altri seed; `passaggi_stretti` segnala i cunicoli r1.1 delle cascate, stretti apposta; `rete_hall` da' circa 3 seed su 100 con un salto di 6-7 m o un gradino di 6 m, superabili; "il cordino ferma la caduta" fallisce se il giocatore atterra su una cengia; "C in superficie" è una corsa tra i due script di rete.
- Esportazione: preset "Windows". `strumenti/` ha un `.gdignore`, tests e dev.gd sono esclusi dall'exe.
- `strumenti/mappa/`: sezione trasparente della caverna e percorso con meno salita (Linux, gcc, numpy, scipy, Pillow). Percorsi da adattare: puntano a `/home/claude/map`.

## Struttura
| File | Ruolo |
|---|---|
| `balance.gd` | tutti i numeri di bilanciamento |
| `cave_gen.gd` | livello dal solo seed, come SDF (`d<0` aria). Primitive a capsula + solidi (cenge, colonne, ponti) |
| `cave_world.gd` | blocchi 16 m su thread, surface nets, dettagli fusi nella mesh, visibilità tra blocchi |
| `player.gd` | cammino, arrampicata, corda a pendolo con spigoli (`tie.piv`), picchetti, scale |
| `bag.gd`, `bag_ui.gd` | zaino a griglia (`Bag`: dati puri) e la sua finestra (`BagUi`: trascinare, costruire, smontare) |
| `game.gd` | oggetti piazzati, mira, nube, luci, spettatore |
| `net.gd` (autoload) | ENet porta 7777, annuncio LAN 7778, tutti gli RPC e lo stato condiviso |
| `enemies.gd` | ragni, vermi, tane, linea di tiro (`trace`), spari visti da tutti |
| `outline.gd` | contorno grigio di cio' che si puo' prendere, da vicino, e dei picchetti piantati (ambra, fino a `PITON` metri, 0.45) (stencil 7, mesh saldata) |
| `zombies.gd` | zombie: a piedi, solo da vicino |
| `bosses.gd` | i tre boss |
| `critters.gd` | bestiole, veleno, asino al bivacco |
| `raiders.gd` | esploratori nemici: sparano ai mutanti, poi a voi |
| `shots.gd` | ragnatele e sputi: li lancia l'host, ognuno decide sul proprio schermo se e' stato colpito |
| `mates.gd` | compagni bot, simulati dall'host |
| `director.gd` | regista degli incontri: quando, quanti e da dove arrivano i nemici |
| `dread.gd` | paura e apparizioni, locali a ogni giocatore, non attaccano |
| `body.gd` | corpo animato di compagni, esploratori nemici, cadaveri e figura del menu |
| `viewmodel.gd`, `avatar.gd`, `hud.gd`, `main.gd`, `sfx.gd` | mani, corpi, interfaccia, menu/lobby/profilo, suoni |

## Come e' fatta la rete (`cave_gen.gd`)
- `halls` (nodi) su fasce di profondita' ogni ~112 m; `links` (archi) con `kind`: galleria, pozzo, abisso (salta una fascia), strettoia, camino (si risale), fiume. `_spread()` allarga la rete fino a ~1150 m a meta' discesa e la richiude sull'unica botola.
- **Garanzia:** ogni hall ha almeno un arco `safe` verso la fascia sotto, con risalite di 13 m al massimo. Dalla 0.12 `safe` vuol dire "si passa con corda e picchetti", **non** "a piedi": `_descend()` mette salti e voragini lungo la via, e a piedi non si scende per piu' di una ventina di metri. Quindi da qualunque punto si arriva alla botola, ma con gli attrezzi. Gli archi sicuri si piazzano per primi; gli altri solo se `_hits()` non trova urti.
- **Sale nei tunnel** (`_rooms()`, `rooms`): camere di 5-18 m infilate nelle gallerie; `Bal.TUNNEL` = metri di tunnel tra una e l'altra. Il pavimento e' lo stesso piano inclinato della galleria (`te >= 100` in `_prim`): sulla via sicura mai gradoni, si sommano alla pendenza.
- **Buchi** (`_holes()`, `kind: "buco"`): pozzi da 18-33 m nel pavimento di hall e sale, lontani dai passaggi, verso sale nuove che possono bucarsi ancora e poi ritrovano la rete. **Nicchie** (`_niches()`): solo scalando, spesso con tesoro, senza sbocco. `marks` = funghi pallidi (orlo) e ambrati (nicchia).
- Tutti e tre usano RNG propri. Non cercare fra tutti i `links` per ogni sala: sono migliaia, usa griglie (`_bcell`).
- Le discese ripide usano giri completi tangenti (`_curve`). Non sommare rotazione e avanzamento: viene una cicloide, con cuspidi che sfondano il pavimento.
- **Lunghezza** (`size`, da `Bal.SIZES`): scala profondita', larghezza, ristori e nube. La decide l'host e viaggia con `_level`. In spedizione sale di un gradino a livello, in sandbox (`Net.sandbox`) resta fissa. `gen.danger(y)` e' la difficolta' da usare ovunque, non la quota divisa per la profondita'.
- **Voragini** (`_chasm()`, `gaps` nel dizionario dell'arco, quante in `Bal.CROSSINGS`): il pavimento manca da parete a parete, 20-28 m di vuoto, si passa solo in orizzontale sulla roccia. Funghi ambrati sull'orlo. I loro pozzi sono esclusi dal controllo d'urto con la propria galleria.
- **Mucchi** (`_scatter()`, `piles`): rifiuti da frugare, id `Bal.HEAP + i`. Si aprono solo a colpi (richiesta del committente). `pools`: pozze di melma, stesso posto.
- `path` e' la via sicura piu' corta, calcolata dal grafo: la usano bivacco, foto e test.
- `hidden`: imbocco in alto sulla parete, o dietro un cumulo di rifiuti (`heaps`).
- Acqua: `lakes` (oltre 1,25 m si galleggia), `rivers` (`push` = corrente: controcorrente si passa solo di corsa), cascate da cunicoli impraticabili. `water_at()` serve al giocatore, i nastri dei fiumi nascono nei blocchi. Mai un fiume con corrente su un arco sicuro.

## Nemici e armi
- **Host:** simula ragni ed esploratori con `gen.sdf()` a passi piccoli e manda a ciascuno solo cio' che ha vicino (`_packet`, 8 numeri l'uno, 12 Hz). Tane, zone dei vermi e gruppi nascono dal seed, quindi non viaggiano.
- **Chi spara decide** cosa ha colpito sul proprio schermo (`Enemies.trace`); la vita la tiene l'host (`Net.strike`). I morsi e i colpi ricevuti li decide l'host, il client applica il danno (`Net.hit_player`).
- **Ragni:** tre taglie, vita 50/100/200. Evitano le zone illuminate (`light_on`: melma, bracieri, bivacco). La torcia non e' un rifugio: il fascio (`in_beam`) abbaglia piccoli e medi per meno di un secondo. Se si bloccano dietro una sporgenza saltano (`_leap`): senza, meta' non arrivava mai.
- **Esploratori** (`mood`): finche' ci sono mutanti sparano a quelli; dopo 2 s di calma, se vedono qualcuno, HUNT, FIGHT o RUN. `nest.mad` fa ignorare la luce ai ragni contro di loro. Si disegnano con `Avatar.ext`.
- **Vermi:** agitazione `ag` per zona (chi sta in parete, martellate, spari). A 0,55 avviso, a 1 attacco con `WORM_WARN` secondi per spostarsi.
- **Regista** (`director.gd`): fasi casuali (calma, stillicidio, fitta, branco, pattuglia), dopo una fase dura c'e' respiro. Numeri in `MEET_*`. `step()` e' pura, si prova senza caverna. I ragni "wild" seguono `nest.way`, la strada dal punto di nascita, allungata mentre la preda si sposta.
- **Quanti:** `MEET_STEEP` in verticale (0,3), `MEET_WALK` sulla via a piedi (1,6, `gen.on_trail`), `HOLE_FOES` per tane e vermi nei buchi.
- **Ragni finiti** (0.12): le tane non si riempiono piu', ogni zona di `ZONE` m ha una scorta (`ZONE_STOCK`) e poi e' ripulita. Tane anche nelle gallerie (`TUNNEL_NESTS`).
- **Fuga degli esploratori** (`_way_out`): verso l'imbocco di un tunnel, non a caso.
- **Mira** (`Player.spread`, `_steady`): apertura da movimento piu' colpi recenti; il mirino disegna in scala vera il cono dei colpi. Rinculo `_rc`: sale e torna, ne resta `RECOIL_KEEP`.
- **Ragni colpiti:** l'host manda `spider_hit`, la posa e' tutta in `creature.gdshader` (`hit`, `hit_dir`): non tocca posizione ne' sagoma da colpire. `tests/mira.gd` (`--foto=1` con finestra).
- **Resa** (`_weary`): dopo `SPIDER_LOST` s senza vederti o `SPIDER_CHASE` s di caccia rinunciano (`quit`), tornano sui loro passi (`way_back`), si nascondono e spariscono solo se nessuno guarda.
- **Tiri** (`_shoot`): `skill` web o spit, deciso alla nascita. Avviso di `SHOT_AIM` s, mira ferma negli ultimi `SHOT_LOCK`: e' li' che si schiva. La ragnatela non trascina mai nel vuoto (`Player.reel`).
- **Nascite:** mai in vista (`_unseen`); di preferenza nelle pieghe dei tunnel (`gen.nooks`, `_folds()`), per il 20% alle spalle lungo le briciole del giocatore.
- **Luce:** torcia = `Player.chest_lamp()`, durata calcolata in `_ready` (`TORCH_PATH` della via sicura a `TRAVEL_SPEED`). Funghi guida: `_mark_trail()`, solo sugli archi `safe`. Occhi: parametro `eyes` di `creature.gdshader`.
- `_rubble()` in `cave_gen.gd`: rocce e crateri, ultimo passo e RNG separato. Tenerli lontani dai collegamenti.

## Repo e launcher
- Repo pubblica su GitHub. `strumenti/scheletro.glb` (originale Quaternius) resta fuori dal git: non si ridistribuisce da solo. Mai email o dati personali nei commit: si usa l'indirizzo noreply di GitHub.
- `launcher/Launcher.cs` (C# 5, `compila.ps1`): legge l'ultima release, scarica `TheRealPain.zip`, controlla lo sha256 dichiarato da GitHub, installa in `%LOCALAPPDATA%\TheRealPain` e avvia. Si aggiorna da solo se la release contiene `TheRealPain-Launcher.exe`. Senza rete avvia la versione che c'e'.
- Dopo una pubblicazione GitHub risponde con la versione vecchia per circa un minuto: non e' un guasto.
- Repo `pynopyno/the-real-pain`, account personale. Non usare altre organizzazioni o repo.
- Ogni release: tag `v0.NN`, file `TheRealPain.zip` (exe e LEGGIMI.md alla radice) e `TheRealPain-Launcher.exe`.

## Prove senza toccare il profilo vero
- Ogni copia del progetto usata per le prove deve avere un altro `config/name` in `project.godot` (es. "TRP Rete"): con "The Real Pain" le prove scrivono nel `profilo.json` di chi gioca su questo PC.

## Scudo e parata (0.32, dal concept)
- Tutto in `player.gd`, sezione "parata": `_guard` (alza e abbassa), `_parried` (quanto passa), `shield()`, `guard_with()`. Numeri in `Bal`, sezione Parata.
- **Il destro: clic breve o tenuto (0.33, `Player._right`, soglia `Bal.CLICK`).** `clicked` = afferra o lascia, `held` = guardia; in aria la presa parte alla pressione. Si para anche da appesi (`hang`), mai in parete ne' mentre si sale la corda.
- In parete `drawn` (`_draw`): destro tenuto, sparo o ricarica tirano fuori l'arma e ci si regge con la sinistra; si ripone ripartendo senza destro. `one_hand()` lo dice a mani e avatar; in rete +100 nell'ultimo numero dello stato = due mani sulla roccia.
- `struck(..., guard)`: 0 non si para (schianti, vermi), 1 con tutto, 2 solo con lo scudo (proiettili, sputi, boss). Rende falso se il colpo e' stato fermato: chi avvelena lo controlla.
- La parata la giudica chi e' colpito, sul proprio schermo; quella perfetta avvisa l'host (`Net.parry`), che lascia scoperto il mostro. Boss e razziatori no.
- Scudi: `wear: "shield"`, solo nel posto `handl`, `block` = quota fermata, `uses` = danni che regge. Lo stato di rete ha in fondo un numero: 1 assi, 2 lamiera, +10 guardia alzata.
- `add_item`: cio' che si indossa e non entra nelle tasche va addosso, se il posto e' libero.
- I bot non parano. Prove: `tests/parata.gd` (`--foto=1` con finestra: pa_*, `--parte=figure` per i corpi), `tests/rete_parata.gd` (due processi).

## Razze (0.31, dal concept)
- `Hero.RACES`: dono, pregi, pesi, effetti (`fx`, si sommano come gli attributi; anche negativi), occhi, statura, pelle. La razza sta in `profile.hero.race`; chi non ce l'ha e' umano. L'ordine delle razze non si cambia: il numero viaggia in rete.
- **La capsula che urta la roccia e' uguale per tutti**: una razza non deve mai restare bloccata dove un'altra passa. Cambiano solo occhi e aspetto.
- In rete un numero solo: indice del corpo = posizione della razza in `Hero.RACES` = posizione in `Body.NAMES` (`Body.fix` lo tiene fra 0 e 3). L'host legge la razza con `Net.race(id)` (serve per la furtivita' del goblino, in `zombies.gd`).
- Dalla 0.33 ogni razza ha il suo modello (vedi Corpi).
- Abilita': `quiet`, `raw`, `regrow`, `firm`, `sense` (`Hud._tremors`), `dark` (luce ambiente in `Game`).
- Prove: `tests/razze.gd` (`--foto=1` con finestra: ra_*), `tests/rete_razze.gd` (due processi).

## Magia (0.30, dal concept)
- `magic.gd` (`Magic`, in `game.magic`): lancio, braci in volo, lumi, altari, segni delle rune (`GLYPH`, usati da icona, pietra in mano e altare). Numeri in `Bal.RUNES` e accanto. Mana, piuma e scorza stanno in `Player` (`_arcane`).
- Rune e bastone sono oggetti normali (`THINGS`, `HAND_ITEMS`), le rune non si consumano. Ventaglio `rune`, tasto B.
- In rete: effetti "r_*" in `Net.effect` (li smista `Game._on_effect`). I danni li decide chi lancia (`_wound` -> `Net.strike`); cure, piuma e scorza se le applica chi riceve, se e' nel raggio. Altari: `Net.open_cache(Bal.ALTAR + i)`.
- Gli altari (`CaveGen.altars`) hanno il loro seme e nessun corpo: non chiudono mai un passaggio. Almeno uno per livello.
- Runa nuova: riga in `RUNES`, `THINGS`, `HAND_ITEMS`, `WHEELS.rune`, `GLYPH`, `Camp.PRICE`, un ramo in `cast` ed `effect`.
- I bot non usano rune. Una maestria nuova si aggiunge da sola agli esploratori salvati (`Hero._init`).
- Prove: `tests/magia.gd` (`--foto=1` con finestra: ma_*), `tests/rete_magia.gd` (due processi).

## Campo base (0.29, dal concept)
- `camp.gd` (`Camp`, in `main.camp`): regole e tabelle. `camp_ui.gd` (`CampUi`, in `main.camp_ui`): schermate Deposito, Mercante, Contratti, fatte coi mattoni di `main.gd` (`_page`, `_row`, `_btn`). L'Officina resta in `main._workshop`.
- Tutto nel profilo (`stash`, `jobs`, `taken`, `sold`, `day`, `salt`, `story`, `tale`), personale di ogni combattente e perso con lui (0.62). Nessun passaggio in rete. **I numeri riletti dal profilo sono con la virgola: usare `int()`.**
- I tesori tornano nel deposito (`Camp.unload`), non diventano crediti: si vendono o si consegnano. Il resto resta nello zaino.
- Cio' che il campo regala (dotazione, armi di professione) non si rivende: `worth()` = 0. Costruire per rivendere non deve rendere: lo controlla la prova.
- Bacheca e arrivi escono da `salt` + `day`; `day` cresce a ogni spedizione conclusa (`next_day`).
- Contratti e storia (`STORY`) avanzano con `main._deed(tipo, cosa)`: morti dagli effetti "*_die", bracieri, casse, livello. Contano per tutto il gruppo se si e' vivi. Un compito nuovo: tipo in `Camp.ask`, frasi in `TALK`, aggancio a `_deed`.
- `Hud.draw_icon` (statica) disegna l'icona di un oggetto ovunque.
- Prove: `tests/campo.gd` (`--foto=1` con finestra: ca_*), `tests/rete_campo.gd` (due processi).

## Bisogni e cucina (0.28, dal concept)
- Tutto locale a ogni giocatore (`Player._needs`): `hunger`, `thirst` 100→0, `temp` -100..100, `wet`. Regole e numeri in `balance.gd` (da `FOOD` a `ROOTS`). Da soli non uccidono: la vita si ferma a `NEED_FLOOR`.
- `Game.climate(p)` da' il freddo o il caldo del posto: bioma per `Bal.CLIMATE`, piu' forte in fondo e nei livelli dopo. L'ordine dei biomi cambia col seme: si puo' partire dal ghiaccio.
- `Game.fire_far(p)` = distanza dal fuoco acceso piu' vicino (bivacco, `Net.lit`, `fires`). `FIRE_R` scalda, `COOK_R` cucina.
- Falo' da campo: oggetto di rete "fire", come la lampada (sta anche in `lamps`: luce e ragni lontani), dura `FIRE_LIFE`.
- Piatti: dalla 0.42 composizione libera, vedi "Cucina e liquidi". "water" in una ricetta sono sorsi (`sips()`, uso `d` della borraccia).
- Pasto in corso: `digest(fx, nome, secondi)` → `Hero.eat(fx)`. Uno solo per volta.
- Funghi e radici: `digs` di tipo "shroom" e "root" (`Junk.PICK`: si raccolgono con E, non si rompono), con un RNG a parte.
- Prove: `tests/bisogni.gd` (`--foto=1` con finestra: bi_*), `tests/rete_bisogni.gd` (due processi).

## Inventario ed equipaggiamento (0.27, disegni del concept)
- **Regola del committente:** "riadatta tutto al concept e come torna meglio, siamo flessibili": dove concept e regole vecchie si scontrano vince il concept. Quindi i tasti 1-8 sono gli slot della cintura e non piu' armi fisse; chi torna tiene vestiti, zaino e oggetti.
- `Bag`: colonne -2..7, righe 0..9 (-1 = miglioria tasche). `STEPS` dice cosa aggiunge ogni grandezza (1-5), `belt` e' una maschera (1 sinistra, 2 destra), `HANGS` cio' che va alla cintura e li' non pesa (`Bag.hung`, 0.47: basta una casella). Peso: niente quota fissa (0.49), `Player.load_walk/load_climb`, dettaglio in `BagUi.load_text`. Impugnare da terra (0.50): E tenuto -> `Player.grasp/_seize/wished`; la pila sta in `Bag.st` con `x == Bag.HELD`, fuori griglia, e cambiando oggetto va via con `_put_away`. Prova: `impugna`. Gli angoli CHARM si aprono con un ninnolo in una casella PLUS.
- `Gear` (`scripts/gear.gd`): cio' che si indossa. I capi sono in `Bal.THINGS` con `wear`, `fx` (stessi nomi degli effetti di `Hero`) e `quick`. Dopo ogni cambio chiamare `Player.geared()`. `Player.armor` legge e scrive il capo sul corpo.
- Al campo restano in `hero.d`: `gear`, `bag`, `sack`, `quick`. `Main.packed()` completa la dotazione senza raddoppiarla.
- Vestiti e accessori **non si vedono addosso ai personaggi** e non viaggiano in rete.
- **Colori, in tutto il gioco:** "ogni colore dovrebbe tendere ad avere quelle tonalita' escludendone altre". Niente viola, blu, giallo o rossi accesi. `palette()` in `post.gdshader` porta ogni tinta su caldi spenti o verdi-petrolio a pari luminosita'; luci e materiali nuovi vanno comunque scelti gia' dentro. I "funghi blu" ora sono petrolio. Prova: `foto_tinte` con finestra. Tavolozza nelle costanti di `Hud` (NIGHT, BLOOD, OCHRE, MINT, GREEN, LEAF, TEAL, MOSS, PETROL, DEEP). HUD molto tetro: niente colori accesi nuovi, usare quelle.
- Prova: `equip` (`--foto=1` con finestra).

## Esploratore e maestrie (0.26, dal concept del committente)
- `scripts/hero.gd` (`Hero`): dati puri e regole. `ATTR` 8 attributi, `MAST` 9 maestrie, `JOBS` 6 professioni, `PERKS`, `CAPS`. Tutto si somma in effetti con nome, letti con `hero.v("climb_cost")`; senza esploratore vale 0 e il gioco e' quello di prima (cosi' girano le prove: `dev.gd` mette un `Hero` vuoto senza toccare quello salvato).
- Vive in `profile.hero`, **in rete non viaggia**: chi colpisce manda gia' il danno finale (`Player.power`). La vita nello stato e' in percentuale.
- `Player.learn(maestria, esperienza)`; ogni 5 livelli una scelta di 3 carte (`pend`), al 50 epica garantita, si puo' bandire. Boost +50% per punto iniziale, massimo +200%.
- `scripts/sheet_ui.gd`: scheda (tasto K, o pulsante nel menu e al campo), disegnata a mano come `BagUi`.
- **Morte (decisione del committente, cambiata nella 0.62):** il combattente si perde con tutto: livelli, perk, bottino, deposito, Officina. Crediti, schemi, trofei, contratti e storia seguono la stessa regola (scelta nostra, per coerenza). Rianimato in tempo, resta. `d.down` si salva alla morte, `Main._bury()` lo seppellisce al campo, nel menu, a inizio livello e all'avvio.
- **Partenza (decisione del committente):** mani nude per tutti (0.39) piu' l'arma o gli attrezzi della professione (`JOBS.kit`); il veterano ha la pistola.
- **Tappe ancora da fare, d'accordo col committente:** bisogni e cucina (fame, sete, freddo, caldo, moodle), campo base e quest (magazzino, mercante, storia), magia (mana, sciamano, rune), altre razze (goblino, troll, uomo talpa). Prova: `esploratore` (`--foto=1` con finestra).
- **Fendenti:** pose in `ViewModel.CUTS` (prima persona) e `Body.CUTS` (da fuori), tre in sequenza, scia in `_sweep`. La terza posa cade a `BLOW_LAND`. Foto: `foto_swing`.
- **Sassi:** `Bal.PEBBLES`, modelli `cob*`, senza urto. Un masso `rock*` ha 240 vertici, un sasso 60-75: non usare i massi per i sassi piccoli.

## Menu e decisione sulle grotte infinite (0.61, committente)
- **Le grotte saranno sempre infinite, la modalita' a livelli sparisce** (committente, 1 gennaio 2027). Tolta la scelta (Sandbox e lunghezza); `Net.sandbox` e `start_expedition(seme, taglia)` restano solo per le prove. La discesa continua usa le caverne vere, cucite una sotto l'altra (sotto), non il generatore semplice di `scripts/abisso/`.
- Menu: `Main._menu(sezione)`, sezioni "", eroe, unisci, extra, opzioni; `_voice` = voce di solo testo. Regole dell'host in `_rules_page` (dal campo). Una regola nuova va li', non nella lobby. Prove `menu_voci`, `foto_menu_principale` (con finestra: mp_*).

## Il passaggio fra le caverne (0.61, allargato nella 0.63 su decisione del committente)
- **La grotta non deve mai convogliare in un'unica via.** Ogni caverna e' un tratto da 1 km (`Bal.KM * SPAN`, sempre uguale); in fondo ha 2-10 rifugi (`Bal.REFUGES`), sparsi e a quote diverse entro `REFUGE_RISE`. `CaveGen.refuges(chiave, taglia)` li calcola dal seme della caverna **di sotto**: quella sopra ci mette i rifugi, quella sotto le entrate, negli stessi punti.
- `tops` = entrate (sale 0..n-1, `rests[k]` = il loro bivacco), `fins` = rifugi (ultime sale, da `fin0()`), `inner()` = le sale in mezzo. Mai piu' usare `halls[-1]` come "l'uscita" o la sala 0 come "la partenza". `start_pos`, `exit_pos`, `path` valgono per l'entrata scelta con `enter(Net.via)`. Distanze dalla partenza: `off_top(p)`, dai rifugi `off_fin(p)`. Le quote seguono `_slant()`; i settori occupano solo un pezzo di fascia, attorno ci sono sale normali.
- Ogni sala d'uscita cerca discese che non bucano altre vie (`_safe_way`), e circa meta' ne ha una seconda (`Bal.FORKS`).
- `passaggio.gd` (`Passaggio`, solo dati) scava una stanza di misure sempre uguali per ogni rifugio ed entrata (`gates[].n`); `stanza.gd` la disegna **identica ogni volta**. Mai metterci qualcosa che dipenda dal seme: si vedrebbe il cambio. `gate_near()` = li' niente rifiuti, case, insenature. Assi: +Z verso la caverna sopra.
- Tutti i vivi nello **stesso** rifugio (`Game._passage` -> `Net.set_ready(v, k)`) e caverna sotto pronta per tutti (`players[id].map`) -> `Net._descend`, `_begin`; `Net.via` = rifugio scelto. Il giocatore rinasce nello stesso punto della stanza (`carry.room`), gli oggetti a terra seguono (`Game.carry_over`), anche il corpo di chi e' morto li'.
- Scavo in un filo: la prima mentre si e' al campo (`Main._scout_first`, solo host e ospiti in attesa), le altre mentre si gioca (`_look_ahead`), 18-35 s. Cio' che e' lento e dipende solo dal seme va cercato li' dentro (`Bottega.scout`), non in `Game._ready`. **Lavori di gruppo nello scavo solo con `CaveGen.spread`**: prendendo tutti i processori la fisica aspettava e lo schermo si fermava un secondo.
- **Decorazioni con `Game.later(punto, distanza, come)`**: si costruiscono avvicinandosi (casse, bracieri, acqua, ragnatele, buchi dei vermi). Tutte insieme fermavano il cambio quasi 6 s; ora circa 2 s, a porte chiuse.
- `Net.deep` = metri gia' scesi: la profondita' mostrata e' `deep - y`. `Net.level` resta come indice della caverna (difficolta', semi), ma non si mostra.
- Limiti attuali: si scende solo insieme, dallo stesso rifugio, e non si torna su. Passi dopo, decisi col committente: 2 ripartire pagando da un rifugio gia' raggiunto, 3 gruppo a profondita' diverse, nube, boss, difficolta' e contratti lungo la discesa; poi si toglie il prototipo Abisso.
- `Net.VERSION` 52. Prove: `uscite` (`-s`, `-- 1000 1002 0.667 2` = semi, taglia, caverna), `passaggio_gen` (`-s`), `passaggio` e `rete_passaggio` (senza `--fixed-fps`; la prima con `--async=1`), `chilometro` (con finestra, `--async=1 --campo=1 --foto=1`: fluidita' e scatto a grandezza vera), `mappa --taglia=0`. Le altre prove non scavano in anticipo, salvo `--async=1`.

## Corpi Mozo e ceppi della fauna (0.61, da Codex, unito qui)
- `assets/mozo/`: umano, goblin, troll, talpa, i loro infetti `z_*`, `guardiano`, `colosso`. `Body.make(indice, colore, variante)`: con `Body.ZED` usa gli infetti. Se mancano si torna a `assets/corpi`. Base "Mozo" di BlenderKit, licenza royalty free: nel gioco si', ma i file non devono potersi estrarre facilmente, quindi fuori dal repository.
- Occhi degli infetti: `Body.make_eyes`, piu' grandi di come li aveva fatti Codex: al buio non si notavano. Lenti dell'orco senza luce propria: sembravano occhi accesi sugli esploratori nemici.
- `scripts/ceppi.gd` + `assets/varianti/*.res` + `shaders/ceppi_*.gdshader`: seconda forma per ogni specie, Matriarca e Verme Antico, solo aspetto, `FREQUENZA` 33%. Decide seme, caverna e numero del mostro: uguale per tutti senza rete. Derivano dal bestiario, nel repository anche loro.
- **Per esportare servono entrambe le cartelle** (`mozo` resta fuori dal repository). Rifare i corpi: `strumenti/` dentro `Mozo-Claude.zip` di Codex. Non usare gli archivi `Mozo-Azioni`: animazioni estratte da un `.rpack`, provenienza da accertare.
- Prove: `mozo.tscn` (F6), `verifica_mozo.tscn`, `foto_bestiario`, `foto_corpi`.

## Tre combattenti (0.62, richiesta del committente)
- `Main.MINE` = le voci del profilo che sono di uno solo; `profile.slots` (3) e `profile.slot` = chi e' scelto. Il resto del codice legge sempre `profile.stash`, `profile.credits` ecc.: sono quelli di chi e' scelto, e `save()` li ricopia nel suo posto. Una voce personale nuova va aggiunta a `MINE` e a `profile`.
- `choose(i)`, `_empty_slot()` (morte, congedo, creazione), `_fighters(poi)` = schermata, dal menu e dal campo. Un profilo vecchio diventa il primo combattente. Nome da proporre, colore, record, caduti e opzioni restano comuni.
- Prova `combattenti` (`--foto=1` con finestra: co_*).

## Novita' (0.23)
- **A ogni uscita aggiungere una voce in cima a `News.LIST` (`news.gd`)**, stesso numero di `config/version`: "+" verde per cio' che si aggiunge o migliora, "-" rosso per cio' che si toglie o si indurisce, bilanciamenti compresi. Compare le prime 3 aperture di ogni versione (`profile.news`), con le versioni saltate, e dal tasto "Novita'". La prova `novita` fallisce se manca la voce.
- `Net.VERSION` si alza solo se cambia cio' che i giocatori si scambiano o il mondo generato: la 0.23 si collegava con la 0.22, la 0.24, la 0.25, la 0.26, la 0.27 e la 0.28 no, la 0.29 si' (con la 0.28), la 0.30 no (27: rune e altari), la 0.31 no (28: razza nel corpo), la 0.32 no (29: parata e scudi), la 0.33 no (30: case, rifiuti, corpi, stato in parete), la 0.34 no (31: rifiuti), la 0.35 no (32: villaggi), la 0.36 no (33: porte e trappole), la 0.37 no (34: canti, fiale, zaini al campo), la 0.38 no (35: frecce, incantesimi, sciamani), la 0.39 no (36: fibra, mani nude, vene); la 0.41 no (37: erba bassa da tagliare, numeri nuovi), la 0.42 no (38: piatti, pozze, pentola a terra, boss garantito), la 0.43 no (39: armi a gradini, tempi della nube), la 0.44 e la 0.45 si' (con la 0.43), la 0.46 no (40: mischia a tre livelli), la 0.47, la 0.48, la 0.49 e la 0.50 si' (con la 0.46), la 0.51 no (42: carica delle rune negli effetti `r_*`, specie e corazza nei pacchetti dei ragni), la 0.52 no (43: insenature, 40 nello stato = sdraiato).

## Bestiole (0.22)
- `critters.gd`: host simula, pacchetti da `BASE` 50000 (numero * 4 + tipo), cinque piu' vicine per giocatore. Costanti `Bal.PET_*`, `Bal.VENOM_*`. Scorpione e serpente avvertono (`PET_PATIENCE`), poi `Net.hit_player(.., "venom", ..)` e `Player.poison()`. Tre `meat` = una `ration`.
- **Modelli in `assets/animali/`: Frontier Animals di iStep, fuori dal git** (licenza: si' nel gioco, no ridistribuire i file). Chi clona la repo gioca senza bestiole (`has_model`). Per esportare servono: copiarli dal pacchetto (glb e png di Armadillo, Scorpion, Lizard, Rattlesnake, Mule).
- `gen.drop` si ferma fino a 25 cm sopra il pavimento: per cose basse usare `Critters.floor_at`.
- Prove: `bestie`, `foto_bestie`, `rete_bestie` (due processi).

## Progressione, boss e ventaglio (0.21)
- **Profilo:** `Main.profile` tiene `credits`, `up` (livelli di `Bal.UPGRADES`), `know` (schemi) e `trophies` (uno per tipo di boss). `Main.up()/buy()/knows()/learn()`, pagina `_workshop` ("Officina"). `Bag.pockets` = colonne di tasche in piu'. Leggendo dal JSON i numeri tornano float: usare `int()`.
- **Schemi:** `Bal.SCHEMAS` sono le ricette bloccate. `Enemies._schemas()` li mette (1 o 2 per livello) nelle nicchie da scalare; aprendo la cassa li imparano **tutti** quelli in partita, ognuno fra quelli che gli mancano. Restano anche da morti.
- **Boss (`bosses.gd`):** uno per livello dal secondo in poi, sempre in sandbox, a rotazione. `lair_of()` sceglie la hall (mai partenza, arrivo o bivacco; meglio con un'alternativa nella stessa fascia): non e' mai obbligatorio ucciderlo. Matriarca (morso, ventaglio di sputi, covata al 70% e 40%), Colosso (pugno a terra: chi salta o e' in parete la scampa; carica: contro la roccia resta stordito e prende danni doppi; massi), Verme Antico (colpibile solo fuori). I colpi ad area li giudica ogni client. `Bosses.force` sceglie il tipo nelle prove.
- **Q e G:** un tocco prende i picchetti / l'ultimo accessorio, tenuti premuti aprono il ventaglio (`Bal.WHEELS`, `Player._wheel`, `Hud._fan`). Dalla 0.60 G non ha ventaglio: vedi "Borsa porta melma".
- Prove: `premi`, `boss --parte=0..2`, `tane`, `rete_boss` (due processi), `foto_boss`.

## Mai dentro la roccia (0.20)
- La mesh ferma solo da fuori: chi l'attraversa precipita. `Player._mantle_way` controlla tutto il percorso prima di issarsi, `_stay_out` riporta all'ultimo punto all'aria. Prova: `compenetra` (con `--fixed-fps 60`, `--prove=n`); `scalata` per verificare che si salga come prima.

## Zaino, creazione, schiuma (0.12)
- **Corda (0.20, richiesta del committente):** si recupera solo entro `ROPE_UNTIE` dal picchetto (mirando corda o picchetto); lo controlla anche l'host in `_take_req`.
- **Tasche e zaino (0.19, richiesta del committente):** si parte con `Bag` tipo 0 (tasche, zona 0). `FIRST_PACK` = 3 stoffa e 1 legno. Alla morte `Bag.split()`: le tasche restano al corpo, lo zaino cade (`worn` 0) e se un altro lo prende chi si rialza resta senza. `Player.wear` / `doff` (H con Tab aperto).
- `Bag`: lista `st` di pile {k, n, x, y, r girata, d usura}. Forme in `SHAPES`: 0-3 gli zaini, 10 la borsa in mano. Misure e pile massime in `Bal.ITEMS`. Niente RPC dentro: in rete viaggia `data()`.
- `Bal.info(k)` vale per oggetti, bottino e materiali. Ricette in `RECIPES`, cosa rende uno smontaggio in `SCRAP`.
- **Cio' che si rompe** (0.24): modelli, contenuto e rumore in `scripts/junk.gd` (`KINDS`, `THEMES` per i cumuli, `ALONE` per gli oggetti singoli). `CaveWorld._trash` e `_plants` li numerano (`digs`, id da `Bal.DIG`: blocco + ordine, 7 bit). Finito, l'id va in `Net.opened`; `clear_dig` schiaccia i vertici nella mesh fusa. Non cambiare l'ordine di `_dig()`: e' l'identita' in rete. Tutto si rompe in **al massimo 2 colpi**; solo la quota `Bal.LOOTS[Net.loot]`, scelta dall'host, contiene qualcosa (`Junk.lucky`), e solo quella ha il contorno e la scritta. **Niente lamiere o assi lunghe**, nessun pezzo oltre 60 cm: entravano nella roccia. Gli oggetti poggiano sui triangoli veri (`CaveWorld.Ground`), non sulla sdf.
- **Verde:** muschio, erba, cespugli dove `CaveWorld.green()` e' alto. I colori delle piante con alfa 1 vengono scritti con alfa 0: nello shader l'alfa e' luce propria.
- **Statue** (0.25): `CaveGen._statues()` sceglie il posto dal seed (`Bal.STATUES`), `scripts/statues.gd` ha modelli, ingombro a fette e nodo. Stanno in `sdf()` (roccia per nemici, sguardi, oggetti che cadono) ma non in `bare()`/`sdf_with()`: la mesh della caverna e `Player._stay_out` usano `bare`. Mai sulle vie: prova `tests/statue.gd`; solide e scalabili: `tests/statue_corpo.gd`; schermate `foto_statue` (`--luce=1`). **Colossi (0.52):** cercati fino a 150 volte per hall e con le figure piu' strette; almeno uno in quasi ogni mappa, di solito due o tre fra 10 e 30 m (prima meta' delle mappe non ne aveva).
- **`assets/statue/` e' nel repository** (EmacEArt: la licenza normale lo vieta, ma il committente dichiara di avere il permesso anche per i file, 2/1/2027). Si rifanno con `strumenti/cuoci_statue.gd` dal pacchetto `CemeteryStatuesPack`. Senza, al loro posto ci sono cippi di pietra uguali per misura. **Per esportare servono.**
- **Roccia** (0.25): massi squadrati in `sdf_with`; `_quad` taglia sulla diagonale che piega meno; tinta unica per faccia; `_scree` mette le frane ai piedi delle pareti (solide solo le grosse e solo dove c'e' spazio); lo shader divide di netto terra in piano e strati in parete. Low Poly Terrain Builder (richiesto dal committente) fa solo terreni a quota singola nell'editor: se ne riprende la tecnica, non il codice.
- **Funghi della traccia:** ai lati, contro la parete, mai in mezzo alla strada, pochi e poco luminosi (richiesta del committente).
- **Colpi** (0.24): il danno arriva `BLOW_LAND` dopo il clic (`Player._impact`). Chi colpisce manda l'effetto "blow" ("felt" senza suono di lama, e la lista in "shot" per le armi da fuoco): `Enemies.felt` fa reagire **ogni** tipo di mostro, subito e su tutti gli schermi. Un mostro nuovo va aggiunto li'.
- **Pietre:** `Game._update_rocks`, il colpo lo decide chi lancia. Un ospite posa oggetti con `Net.place`, mai con `Net.drop_items` (solo host).
- Cio' che non entra resta a terra (`Player.add_item`). Zaini e borse a terra sono oggetti `bag`; chi muore lascia i suoi.
- La finestra (`hud.ui`) non ferma il gioco. Ogni Control creato da codice vuole `set_anchors_and_offsets_preset`: con `set_anchors_preset` resta grande zero, cioe' invisibile, e i test senza finestra non se ne accorgono.
- **Schiuma:** grumi `gen.foams`, sommati all'SDF **solo** sul thread principale: i blocchi non li vedono. Si scioglie da sola dopo `FOAM_LIFE` (nulla resta chiuso per sempre), i ragni la rosicchiano (`GNAW`). Non mura mai chi spara: il grumo si scosta.
- **Rampino:** vale picchetto piu' corda, si consuma, `HOOK_REACH` m: i soffitti delle sale grandi (24-25 m) restano fuori portata, apposta.

## Zombie e partenza (0.16)
- **Nube:** `Net.cloud` (0 facile, 1 medio, 2 difficile, 3 spenta per prove, tempi in `Bal.grace_seconds` e `level_seconds`, vedi 0.43), scelta dall'host, viaggia con `_level` e `_full`.
- `Zombies`: come `Raiders` (host, `gen.sdf()`, `Avatar` con `zed`), id da 30000, numeri `ZED_*`. Fermi in hall, sale e gallerie, piu' le orde del regista (fase `zombies`, contano nella scorta di zona). Sono gli stessi quattro corpi: `zombie.gdshader` li scurisce e li vira al verde (il corpo lo usa se il colore e' `Body.ZED`). Dalla 0.33 stanno soprattutto nelle case (`ZED_HOMES`), dove restano vicino al loro posto (`lair`).
- **Partenza:** mani nude (`fist`, 0.39), piu' cio' che c'e' in `ITEMS` entro `KIT_POINTS`. Armi, munizioni e schiuma stanno in `THINGS` e si trovano (`Enemies._arm`, `Bal.FIND`). I bot usano il machete finche' un giocatore non impugna un'arma da fuoco (`Mates.armed`).

## Cadaveri
- `Game._corpse`: steso lungo il pendio; `live` mostra la caduta. `Body.fall` funziona solo dentro la scena (altrimenti aspetta `ready`): prima restavano in piedi.

## Rianimare (0.14)
- Chi muore piazza un oggetto `body` (`Game.on_death`), senza scadenza. E tenuto `REVIVE_TIME` s -> `Net.revive` -> l'host controlla e `raise_up` -> `Player.rise`. Gli zaini con `worn` (0 zaino, 1 borsa) ancora a terra tornano indosso; se li ha presi un altro si riparte a mani vuote.
- Bot: `Mates._hope` ne manda uno per corpo, una volta a livello ciascuno (`used`). `Net.hope` tiene aperta la spedizione se sono morti tutti ma un bot sta arrivando.
- Chi e' morto a fine livello resta morto anche nel successivo. Chi si e' teletrasportato non torna.

## Compagni bot e difficolta'
- **Bot** (`mates.gd`, numeri `MATE_*`): ripercorrono la scia dei punti dove e' passato il giocatore che seguono, quindi passano ovunque passi lui, pareti e buchi compresi. Distanza variabile (`gap`), si dividono tra i giocatori, sparano a ragni ed esploratori gia' ostili. A terra si rialzano dopo `MATE_DOWN` s; se restano indietro di `MATE_LOST` ricompaiono non visti.
- Viaggiano nel pacchetto dei nemici con id da `Mates.BASE` e si disegnano con `Avatar.ext` + `mate`. Non sono in `Net.players`: non contano per la botola ne' per la fine. I colpi dei giocatori li attraversano.
- **Difficolta'** (`Net.mob`, `Bal.MOBS`: facile 0,35, medio 0,525, difficile 0,7, brutale 1, incubo 1,3; dalla 0.56): moltiplica ragni per tana, gruppi di esploratori e arrivi del regista, non vita ne' danni. Sceglie l'host nella lobby, viaggia con `_level` e `_full`.

## Roccia a facce (`cave_world.gd`, `rock.gdshader`)
- Dopo le surface nets, `_facets()` porta i vertici su facce piane di circa `FACET` m (celle di Voronoi, piano preso dall'SDF) e quelli di confine sullo spigolo. Dipende solo dalla posizione nel mondo: nessuna fessura tra blocchi. La collisione e' la stessa mesh; scarto dall'SDF al massimo 0,35 m.
- Ogni triangolo ha vertici propri. CUSTOM0 = centro, dove si calcola la luce (`LIGHT_VERTEX`): un tono per triangolo.
- Gli spigoli vivi facevano incastrare chi scala: vedi `_snag` in `player.gd`. Dopo ogni modifica rilanciare `scalata` su piu' seed.

## Case, rientranze, facciate (0.33)
- `homes.gd` (`Homes`): forma, disegno e urti di una casa; `cave_gen.gd` (`_homes`, `_home_fits`, `_stair_fits`, `_down`) decide dove: in rientranze scavate nelle pareti, ai bordi delle sale, mai sulle vie (`_home_ctx`). Epoche per profondita' (`epoch`), con la tinta di roccia e funghi. Numeri: `Bal.RECESS`, `HOMES`, `FRONTS`.
- Le scale si percorrono su una **rampa invisibile** (`Homes.node`): deve finire sotto terra (scalini in piu'), altrimenti il bordo ferma chi arriva.
- Generare il livello costa piu' di prima per queste ricerche. Prove: `tests/case.gd` (`-- SEED SEED TAGLIA`), `tests/case_vive.gd`, `tests/foto_case.gd`.

## Villaggi nella roccia (`borghi.gd`)
- Studio di un'altra IA (Codex), unito alla mappa normale: `Borghi` gira in `CaveGen` dopo `_scatter()`, con un RNG suo. Percorso, grafo e botola non cambiano. Densita' in `Bal.BORGHI` (% hall, % gallerie, letti minimi e massimi) e `BORGHI_MAX` (-1 = nessun tetto, 0 = spenti); l'host le cambia da "Villaggi" al campo e viaggiano con `_full`/`_level`.
- `gen.borghi[]` descrive i siti; le stanze sono voci normali di `gen.homes` con `borgo`, `stanze` (cella -> ruolo) e `passaggi` (coppie di celle con una porta).
- Zombie: `spots` nelle stanze vissute, mai in vicoli, guardie e crolli. `Zombies._way_out` li fa uscire di porta in porta: senza, restavano contro il muro. Casse: `_cassa`, circa una ogni 40 letti.
- Prove: `borghi` (solo generazione, `-- SEED SEED TAGLIA`), `borghi_vivi` (zombie e casse), `cammino_borghi`, `scale_borghi`, `pendio_borghi`, `rete_borghi` (due processi), foto con `foto_borghi` e `foto_vie`.

## Segreti dei villaggi (0.36, dal concept: porte, trappole, sanguinamento)
- **Dove:** `Borghi._segreti` (RNG suo, la pianta non cambia) riempie `gen.vaults`, `gen.traps`, le scorte (`caches` di tipo "stash", tabella `SCORTE` per ruolo) e `borgo.guardiano`. Si sigilla **solo un vicolo cieco con una porta sola**; trappole mai in ingressi, vicoli, passaggi coperti. Il forziere ha `vault` = indice della porta: finche' e' chiusa non si puo' puntare.
- **Chiave** ("key"): in una cassa del villaggio o addosso al guardiano (`Zombies.GUARD` + indice del villaggio). Senza chiave si scassina: lento e rumoroso. Quindi mai un vicolo senza uscita.
- **Stato:** `Segreti` (`segreti.gd`, `game.segreti`) usa `Net.opened` con `Bal.VAULT`, `TRAP`, `CLEAR`: vale per tutti e per chi entra dopo. Ognuno controlla solo i propri piedi; paga solo chi agisce.
- **Villaggio ripulito:** `Zombies.folk` conta chi ci abita (solo villaggi con `posti` > 0); a zero si accende il focolare (`borgo.fuoco`), che sta in `game.fires` come un falo'.
- **Ferite:** `Player.wound` / `bleed`, come il veleno ma si chiudono con la benda; effetto `clot` (Costituzione).
- `Zombies._way_out`: chi arriva a meno di 0.8 m dalla meta si ferma, quindi il punto da raggiungere sta **oltre** la porta.
- Contratti nuovi: "village", "vault". Prove: `segreti_gen` (solo generazione, `-- SEED SEED TAGLIA`), `segreti`, `rete_segreti` (due processi).

## Picchetti e corda da terra (0.40)
- **Martellate:** si giudica il punto migliore mostrato negli ultimi `Bal.HAMMER_SEEN` secondi, non quello all'arrivo del clic: con schermo e computer lenti chi mirava bene otteneva "precario". Velocita' fissa; la friabile stringe solo la fascia. La razza non c'entra.
- **Corda da terra:** `Player._climb_from_floor` (`_lift` evita che il pavimento ridia corda). Chi si aggancia da terra sale con avanti; chi e' appena sceso cammina, e risale guardando in su. Prova `corda_terra`.
- **Mostri per gruppo e livelli (decisione del committente):** `Net.mob` e' la scelta dell'host, `Net.swarm` quanti ce ne sono davvero (`Net.foes_for`, numeri `Bal.FOES_*`): usare sempre `swarm`. Si ricalcola a ogni livello e quando qualcuno entra o esce; morti e bot non contano. Il livello arriva da `players[id].pack.lv`, aggiornato alla botola. Prova `branco`.
- `Enemies._packet` manda al massimo 38 corpi: i piu' vicini fra tutti, il boss sempre.
- **Moneta delle missioni (richiesta del committente):** `Camp.asked(k)` dice se un contratto o la storia chiede l'oggetto; `Hud.coin` lo segna (mirino, raccolto, merce, ricette), `Hud.quest` evidenzia la casella di chi ce l'ha (zaino, equipaggiamento, deposito, vendita). Ogni nuova schermata con oggetti deve usarli. `Hud.COIN` non va usato per altro. Prova `moneta`.
- Rete compatibile con la 0.39 (`Net.VERSION` resta 36).

## Classi, cure e zombie (0.41, richieste del committente)
- **Padronanza:** `Hero.SKILL` (effetto: maestria, valore a zero, valore da maestro) letto con `hero.skill("spread")`, si moltiplica per `hero.v`. Curva `grade()` con `LEARN`; senza esploratore vale 1. La scheda mostra i due insieme. Un effetto nuovo legato a una maestria passa da li'.
- **Professioni** piu' lontane (anche punti negativi), somma +8 e 11 livelli per tutte (`Bal.FOES_FROM`): cambiandone una vanno tenute uguali. `Hero._retune` porta li' gli esploratori di prima, una volta sola (`d.tune`).
- **Mira:** `Bal.AIM_GREEN` e' il tremore da inesperti anche da fermi.
- **Cure runiche:** `Player.soothed` e `barked`: dopo un Soffio o una Scorza, per `RUNE_REST` secondi un altro vale quasi niente su quella persona, da chiunque arrivi. Il committente non vuole vita a tutti, spesso e in abbondanza: vale anche per ogni cura di gruppo futura.
- **Machete** 27 danni, 90 colpi (si consuma anche scavando). A mani nude `_dig` conta mezzo colpo. Fibra anche dal muschio (`moss`).
- **Orde di zombie:** `Director._den` propone una casa non visitata o una galleria mai percorsa (`_trod`), `_horde` fa camminare uno zombie finto fino al giocatore pochi passi per volta; solo se arriva, e nessuno vede il punto, nascono. Niente strada (le gallerie sono spezzate da salti di venti metri): `Zombies.rouse` sveglia chi aspettava li' attorno, non visto; se non c'e' nessuno, qualche ragno. Le pattuglie non arrivano piu' alle spalle; i ragni si', dalle pieghe. Prova `classi`.
- `Net.VERSION` 37: la 0.40 non si collega (erba bassa scavabile, numeri nuovi).

## Nemici svegli (0.41)
- **`nav.gd` (`Nav`)**: strade a piedi per zombie ed esploratori nemici, solo host. Griglia di passi (`S` 0.8 m) scoperta quando serve con `Raiders.ground`, salti in basso fino a `LEAP`, gradoni fino a `HOIST`. Costa ~0,5 ms a casella: gira su **un filo suo**, dal gioco si usano solo `ask`/`check`/`take`. Mai nodi o `Net` la' dentro, mai `at`/`around` dal filo principale.
- **Muoversi:** `Raiders.go(chi, meta, ...)`: dritto finche' ci si avvicina, dopo 0,6 s senza progressi chiede la strada e la segue. `_walk` da solo resta per passi laterali e spinte. Salti in `falling`.
- **Nascite:** `Raiders.vet`, la prima volta che qualcuno e' vicino: da una sporgenza si scende, chi non puo' uscire viene tolto se non visto.
- **Esploratori nemici:** armi in `Bal.RAIDER_ARMS`, ordine nei pacchetti `Raiders.ARMS`. Colpi e ricarica (`_spend`), riparo (`_cover`), bende (`_mend_self`), frecce come `hex` di tipo 2 (decide chi le riceve). Sciamani: frana, scorza, cure anche a se'. Gli zombie restano senza armi. Prova `svegli` (parti `strade`, `lotta`).

## Corda elastica e pendolo (0.41, da Codex, voluto dal committente)
- `rope_motion.gd`: molla solo in trazione, slancio e freno, suono. **Dalla 0.42 (richiesta del committente)** si spinge dove si guarda anche da fermi: `kick` e' il colpo di reni (si esaurisce), `pumping` cresce solo a tempo. W sale solo guardando in su (`Player.looks_up`, `Bal.ROPE_LOOK`), altrimenti spinge in avanti; S scende sempre: regola del committente. Prova `dondolo`. `Player._rope_move`/`_apply_tie` la usano; a terra e in parete il vincolo resta rigido. `wall_axis`: destra e sinistra in parete sono relative alla roccia.
- Spazio contro la parete: `Player.shove`, all'indietro lungo lo sguardo, da appesi e dalla presa senza tasti di direzione (richiesta del committente). Prova `spinta`.
- `pendolo.gd/.tscn`: cinque scene dal pulsante "Corda" del menu, senza spedizione.
- Prove: `verifica_elasticita` (`-s`), `verifica_parete.tscn`, `corda_locale` (`--fixed-fps 60 --quit-after 6000`), `verifica_menu_corda` (in finestra).

## Riquadro sugli oggetti (0.41, richiesta del committente)
- `tip.gd` (`Tip`): scheda accanto al mouse con peso, numeri, effetti, "Serve per", cosa da' smontato e tasti. `Tip.on(controllo, chiedi)`; la usano `BagUi`, `CampUi`, `PackView`, `SheetUi`. Numeri e ricette si leggono da `Bal`: un oggetto nuovo compare da solo, basta che abbia `text`, `fx` o una ricetta. Prova `riquadro`.

## Cucina e liquidi (0.42, dal concept)
- `cook.gd`: ingredienti (`ING`, **ordine nei salvataggi: solo in fondo**) e piatti. Un piatto e' "potful", "panful" o "dish" con la composizione nel numero `d` della pila (41 bit). `modern()` converte i piatti fissi di prima.
- `cook_ui.gd`: menu del fuoco, disposto come nel disegno del committente. Niente lascia la borsa finche' non si cuoce. Va anche al campo, col deposito.
- `d` di un ingrediente = livello di foraging di chi l'ha trovato; unendo pile si fa la media (`Bag.blend`).
- `liquids.gd`: pozze da `CaveGen.liquids`; i quarti presi sono indici di `Net.opened` da `Bal.LIQ`. Pentola a terra: oggetto di rete "pot", porzioni date dall'host (`Net.serve`).
- Prove: `cucina` (`--foto=1` con finestra: cu_*), `rete_cucina` (due processi).

## Mischia a tre livelli (0.46, richiesta del committente)
- `Bal.BLADES` = club, blade (una mano), axe, maul, spear (due mani); `...2` e `...3` sono i gradini. **Confrontare sempre con `Bal.kin(k)`**, mai la chiave nuda. Nessun livello di maestria richiesto: il freno sono i materiali (terzo = esotico). Niente schemi.
- Arma nuova: `THINGS`, `MELEE` (l'ordine decide cosa prende V), `TIERS`, `TWO` se a due mani, `HAND_ITEMS` in fondo, `QUICK`, `RECIPES`, `SCRAP`, `Camp.PRICE`, `Bag.HANGS`, modello in `ViewModel.build_gun` e lista in `_extras`, `ItemModel._draw`. Nelle casse passano da `Bal.better`. Prova: `mischia` (`--foto=1`: ma_mi_*).

## Rune da caricare e mana (0.44, richieste del committente)
- `Player._charge()`: `charge` 0→1 in `Bal.RUNES[k].cast` secondi col click tenuto, parte lasciando, da `CAST_LEAST` in su (0.51, prima solo a 1); mana pagato al lancio, in proporzione alla carica. **La resa non e' lineare (richiesta del committente):** `Magic.worth(c)` = 1 solo al pieno, 0,69 al 99%, poi giu' (`CAST_CUT`, `CAST_BEND`): vale per danno, cura, scorza e durata, il raggio usa la radice. Braci e lumi: `Magic.speed/flat/along`, al pieno dritti `BOLT_FLAT` 40 m e poi giu', altrimenti in caduta da subito. Il riposo di cura e scorza si somma, cosi' tanti lanci piccoli non lo aggirano. Prova `carica`. `Player.rune()` = quella in mano, o col bastone l'ultima scelta (`_rune`). Sotto `STAFF_TAP` il bastone colpisce. Una runa nuova deve avere `cast`. Canti e acido restano immediati.
- **Mana:** `MANA_REGEN` = un ventesimo di `STAMINA_REGEN`, piu' 15% per punto di Spirito. La maestria Rune non lo tocca piu' (solo l'attesa). Seduti al fuoco e altari come prima.

## Armi a gradini, mira, durezza (0.43, richieste del committente)
- Chiavi `pistol`, `pistol2`, `pistol3`, `shotgun`, `shotgun2`, `shotgun3`: `Bal.kin()` da' il tipo. **Non confrontare mai con "pistol" o "shotgun" senza `kin`.** `WEAPONS[k].lv` = livello di `fuoco` richiesto (`Player.can_shoot`), senza esploratore vale `Bal.NOBODY`. Arco e balestra restano forti: non toccarli.
- Nemici e bot usano `Bal.FOE_GUNS` (numeri di prima della 0.43) e solo le due chiavi base; cio' che lasciano passa da `Bal.better()`, migliore piu' si scende. Le pistole dei salvataggi vecchi sono diventate le logore.
- **Mira:** destro tenuto con un'arma che ha `hip` = `aiming`; `focus` 0→1 in `aim_time()`, azzerato da ogni colpo; `spread()` va da `hip` alla rosa vera. Con lo scudo si mira e si para insieme.
- `Enemies.trace`: il colpo va al nemico piu' vicino. Una lambda in GDScript copia le variabili semplici quando nasce: non affidarle un minimo da aggiornare.
- **Cadere resta difficile:** tetto 20% (`CAPS.fall`), tutto l'equipaggiamento insieme sotto; la piuma riduce solo il peso (`FEATHER_FALL`). Bonus di rune, canti, pozioni e carte circa dimezzati: non rialzarli.
- **Nube:** difficile = la facile della 0.42, facile = 40 minuti fissi, medio a meta'. Fame e sete quadruplicate, poi -20% nella 0.46 (`HUNGER`, `THIRST`); la sola fame a tre quinti nella 0.63. Morsi dei ragni circa -40%, Matriarca compresa.
- **Vestirsi al campo:** pagina `CampUi.wear()`; `Camp.wardrobe(posto)` e `Camp.dress(i, da_dove, posto)`.
- **Smontare al campo:** `Camp.junk()` e `Camp.scrap()`, scheda "Smonta" del Banco; ora il Banco ha anche "Armi" (prima quelle ricette al campo non comparivano).
- **Riordina:** `BagUi.TIDY`, `Bag.sort` prova tre ordini e se non entra tutto lascia com'era.
- Prove: `pistole` (`--foto=1`: ri_*), `forza` (tabella dei danni veri), `cadute`, `foto_armi43` (con finestra: ar_*).

## Boss garantito e pompa (0.42, richieste del committente)
- `Net.boss` (profilo "boss", tasto al campo): `Bosses.deep_lair`, solo oltre `BOSS_DEEP` della discesa; nei livelli corti nessuna altra hall ci arriva e usa quella della botola. Prove: `boss --certo=1`, `tane --certo=1`.
- Pompa: danno pieno entro 4 m, quasi niente oltre 15. Quella dei razziatori ha `RAIDER_PUMP`, per non raddoppiare il danno a noi.

## Aspetto rifatto con Codex (0.41, voluto dal committente)
- Arriva da una copia di Codex: corpi e mani (`assets/corpi`, `strumenti/crea_*.py`), materiali in `assets/strati` (`patina.gd`, `patina.gdshaderinc`), roccia con sfumature e rilievo, passo e colpi dei ragni (`spider_*.gd`), reazioni degli zombie (`zed_reaction.gd`), alone della torcia.
- La **collisione** della roccia resta quella di prima: solo la mesh visiva e' suddivisa (`_refine`), ed e' indicizzata (chi legge `r.arr` passi da `ARRAY_INDEX`).
- Triplo dei triangoli, fluidita' pari sul PC di sviluppo (12 zombie in vista). Non provato su PC deboli.

## Oggetti a terra, fibra, magia a segno (0.39)
- **Mai piu' scatole:** `scripts/item_model.gd` disegna ogni oggetto (`ItemModel.make`, `pile`). Un oggetto nuovo in `Bal` va aggiunto a `_draw`: la prova `modelli` ferma chi lo dimentica, e con `--foto=1` li mostra tutti.
- `Game._lay_down` appoggia la roba caduta con un raggio sulla roccia vera: `gen.drop` e' approssimato e la lasciava a 35 cm da terra.
- **Icone:** `scripts/item_icon.gd` fotografa i modelli all'avvio in un foglio unico; `Hud.draw_icon` lo usa e ripiega sul disegno vettoriale quando manca (headless, canti, simboli che non sono oggetti). Prova `icone`, in finestra.
- **Mani nude (decisione del committente):** `fist` c'e' sempre (`Player.count`), non sta nello zaino, e' l'ultima di `Bal.MELEE`. Il machete si trova o si compra. Nelle prove che lo usano va aggiunto a mano.
- **Vene (decisione del committente):** il mining si fa solo su `Bal.VEIN_KINDS` e solo col piccone (`pickaxe`, da non confondere con `pick`, la piccozza). `Player.vein()`, `Junk.loot`; nascono in `CaveWorld._plants`, senza urto. Mining sale solo con le vene. Prova `miniera`.
- **Fibra:** `Bal.FIBER`, decisa da chi taglia; due fanno una stoffa.
- **Magia a segno:** tutto passa da `Magic._wound` (segno `spell_t`, suono `spell_hit` una volta per lancio, scintille `sear` per tutti col sesto valore di "blow"). Una magia nuova che fa danno deve passare di li'.
- I suoni si rigenerano tutti insieme: dopo `genera_suoni.py` rimettere con git quelli che non si volevano toccare.

## Armi del concept e sciamani (0.38)
- **Il committente non vuole altre maestrie ne' perk nuovi** ("Non aggiungere altre skill"): le novita' passano da oggetti, attributi e maestrie che ci sono. "Canto" (0.37) e' stata tolta; `Hero._no_song` porta alle Rune chi l'aveva. Il Bardo si regge su Intelletto, Spirito, Rune e Medicina, e quelle rendono piu' forti i canti (`song`).
- **Archi e balestre:** stanno in `Bal.WEAPONS` con `speed`; la freccia vola davvero (`Game._update_arrows`), decide chi l'ha tirata. L'arco si tende con `Player._bow` (`pull` 0..1), la balestra segue la strada di `_gun`. Le frecce che si salvano diventano un "drop". Niente `noise`: non svegliano nessuno.
- **Due mani:** elenco `Bal.TWO`, controllo `Player.two()` / `_one_free()`. In parete si passa da soli a un'arma da una mano e poi si riprende quella di prima (`_draw_from`). In `Bal.MELEE` i campi `land`, `cost`, `reach`, `arc`, `stun`.
- **Pezzi:** quattro posti in `Gear.SLOTS` (gun1, gun2, blade1, blade2). Valgono per tutte le armi di quel tipo, non per la singola arma: cosi' non si perdono con lei.
- **Sciamano:** un razziatore con `wpn` "staff" (`Raiders._shaman`): bagliore, poi incantesimo che si schiva (`Shots.hex`); un colpo lo interrompe; cura i suoi. `struck(…, guard 3)` = magia: la riduce `mres`, non `tough`, e si para solo con lo scudo.
- Le armi in mano agli altri le costruisce `Avatar._arm` quando servono; `Avatar.LIKE` dice con quale posa.
- **Una corda e' una sola:** `Game.rope_line` fa passare un filo unico per le mani di tutti; chi e' sul cordino di un picchetto dove si lega una corda passa a quella (`Player.to_rope`). Prova `rete_corda`.
- Prove: `armi`, `rete_armi` (due processi), `foto_armi`. Nelle prove `if foto: a; b` tiene dentro all'if **tutta** la riga.
- Il concept e' coperto per intero, salvo cio' che il committente aggiungera'.

## Pozioni, canti, reperti, partenza e mercante (0.37)
- **Partenza (deciso dal committente):** nessun punto da distribuire alla creazione, ogni preset razza + professione e' uguale; gli attributi crescono solo con le carte. Niente scelta delle provviste: `Main._kit_list()` = `ITEMS.kit` + `JOBS.kit` + Officina (`STOCKS`, `SUPPLIES`). Al campo si vede lo zaino di ogni giocatore: `Net.show_pack`, disegnato da `PackView`.
- **Pozioni** (`Bal.POTIONS`): `Player.drink`, effetti a tempo in `brews`. **Canti** (`Bal.SONGS`): non sono oggetti, li ha chi porta "lute" (`Player.count`); `Magic.auras` dice chi canta e `Magic.heard` cosa arriva. Pozioni e canti insieme passano da `Player._mix` a `Hero.drug` (`_p`, accanto a `_b` del pasto).
- **Fiala d'acido:** `Magic.hurl`, vola fra i `bolts` con la gravita'.
- **Da identificare** (`lore.gd`): decide solo il PC di chi studia. Quanto ne trovi: `Bal.ODD`.
- **Bestiario (0.51, fatto da Codex e unito qui):** `fauna.gd` (specie, mazzo da 100 in `WEIGHTS`, comportamento sull'host), `fauna_view.gd` + `fauna.gdshader` (aspetto e versi), `atlante.gd` (menu Bestiario). Le specie stanno in `enemies.sims` come i ragni e ne condividono il numero: pacchetto = stato + taglia*100 + specie*1000 + corazza 10000 + presa 20000. 0, 1, 2 e 5 strisciano (`_think`), le altre passano da `Fauna.step`. `_spawn(n, true)` = sempre il ragno normale (boss e prove). 0.53: `ROOM` = mezzo ingombro, `apart`/`squeeze` tengono i corpi separati; il Roach non usa il ciclo del modello (e' una camminata), battono solo le ali; le zampe del Lizard vanno alla velocita' vera (`STRIDE`); prova `ammucchiati`.
- **Insenature (0.52, richiesta del committente):** `insenature.gd`. Troppo strette per i cubi da 1 m: `gen.coves` con mesh e urti propri ad anelli, `CaveGen.sdf` le conosce, `rock()`/`sdf_with` no. `dig` ne cerca il doppio dei tunnel (`_mouth` accetta pareti a ogni angolo, `_link` scarta curve strette e pendenze), 6 su 10 percorribili (`crack` = solo crepa), 3 su 4 da strisciare; meta' verso tunnel e hall, un terzo verso altre insenature (`into`), 15% cieche; asciutte 8-20 m, bagnate 25-60 m in discesa. `c.rooms` = stanzette in cui ci si alza.
  - Imbocco: `open` taglia la parete suddividendo i triangoli, `_lip` mette una falda di roccia lungo ogni taglio, `_collar` il bordo, `_signs` funghetto ed erba. `_facets` non spiana la roccia vicino agli imbocchi, se no si aprono buchi. Agli incroci la falda si accorcia, se no sporge nel cunicolo.
  - Abitanti: `Enemies._inhabit` (ragni piccoli, vermi), `Critters._coves`, pozze. `gen.in_cove(p)` = dentro e non davanti: ragni grandi, bestiario, zombie ed esploratori non ci entrano, neanche con un balzo.
  - Prove `insenature` (`--parte=N --quante=4`, `--parte=buchi` = raggi che escono dalle pareti), `insenature_vita`, `insenature_gen`, `foto_insenature`. Gli imbocchi si cercano su piu' processori (e cosi' i corsi d'acqua): ogni compito legge solo la roccia, l'ordine finale e' quello di sempre. `sill` spiana la soglia davanti agli imbocchi; `Player._unwedge` riporta sull'ultimo appoggio chi resta incuneato senza terreno; i boss non colpiscono chi e' dentro; niente colossi nelle tane dei boss (`CaveGen.lair`).
- **Sdraiati (0.52):** `Player.prone`, `_lie` = lo si vuole. Il corpo e' lungo: `lie_yaw` gira solo se `_legs_fit`, lo sguardo sta entro `Bal.NECK`. Nello stato di rete l'orientamento e' quello del corpo.
- **Ronda (0.51, richiesta del committente: mostri sparsi e sempre in movimento):** `ronda.gd`, numeri `Bal.ROAM_*`. Chi non ha preda sceglie una meta alla volta (`Ronda.next`), ragni, bestiario, zombie ed esploratori calmi; `Enemies._scatter` li sparge alla partenza. La tana (`nest.pos`) non e' piu' dove stanno: per la distanza massima di caccia vale `s.base`. Gli abitanti delle case girano fra le stanze (`Zombies._indoors`), il guardiano resta al suo posto.
- **Chi e' colpito reagisce sempre:** `Enemies._provoke` (`angry`, `by`: sa da dove, fino a `ANGRY_SENSE`), avvisa entro `ANGRY_MATES` se sopravvive; gli esploratori vedono chi li ha colpiti per 6 s (`g.spot`). `_spiders` non congela piu' nessuno: `_enlist` ordina per distanza, chi e' oltre il tetto o gira tranquillo pensa solo piu' di rado. Prova `ronda` (`--parte=giro|colpi|esplo`).
- **Specie, segni, bottino (0.63, committente):** lizard rari (`Population.MIX` e le ondate in `hunter`), al loro posto ragni; chupacabra ("i cani") un poco meno. Il lizard usa `Fauna.step` come chi cammina: **mai in parete**. Chi non trova terra diventa ragno, non piu' lizard. Teschio e bandiera entro `Bal.ICON_FAR`. Ogni nemico lascia al piu' una risorsa (`REMAINS`), munizioni ridotte (`Director.spoils`).
- **Rive e arredi (0.63, prototipo "Bordi V2" di Codex, unito qui):** `Game.world` e' `bordi_mondo.gd`, che estende `CaveWorld` e si appoggia a `_work`, `_attach`, `_housed`, `_coved`, `_scan`: se cambiano, guardarlo. `bordi.gd` sceglie i punti (rive, mucchi, cespugli), `bordi_forme`/`bordi_scarti` le forme, `bordi_pozzi` radici e cavi, `bordi_insenature` i cunicoli, `bordi_interni` le stanze. **Solo aspetto**: niente corpi, appigli, bottino, e ogni PC se li rifa' dal seed. Quantita' nelle `@export` (`densita` 0 = spento); rottami e discariche circa a meta' di quanto proposto, e mai su `Bordi.cose` (casse, pozze, trappole, mucchi da frugare) ne' sulle vie. `damp()` aggiunge la patina al codice di `rock.gdshader`: cerca la riga `ALBEDO=base*dark*grain;`. Prove: `tests/rive.gd` (`--foto=1`, `--vicino=1`, `--corsa=1`, `--senza=1`), `tests/bordi_stream.tscn`.
- **Discarica (0.63, "Discarica V4" di Codex, unita qui):** `colata.gd` estende `bordi.gd` (cumuli fino a 2,25 m, ferri, cose appese), `colata_forme.gd` le forme; `colata*.gdshader*` stendono la crosta di rifiuti sulla roccia, innestata a mano in `rock.gdshader` da `damp`: se cambiano quelle righe, sparisce. Con `accumulo` > .35 i vecchi mucchi 16-20 non si usano. Scelte nostre: `accumulo` .65 e `ferraglia` .7 (Codex 1 e 1), materiale piu' chiaro, perche' con la sola torcia la grotta diventava nera. Solo da vedere: niente urti ne' riparo dai colpi. Prove: `colata_verifica.tscn`, `rive`.
- **Mappa su M (0.63, committente: tutta scoperta "per adesso", altre indicazioni meno visibili):** `mappa_ui.gd` (`MappaUi`, in `Hud.map`). Forme da `CaveGen._pa/_ab/_ra/_rb` su worker, una volta per caverna, poi due `ArrayMesh` per vista. Spiccano chi gioca, compagni e rifugi; niente nemici ne' casse. Mostra solo il tratto in cui si e'. Prova `mappa_m` (`--foto=1`). Immagine di piu' chilometri cuciti, per noi: `mappa_abisso` (`--tratti=3`, con finestra).
- **Interni V3 (0.63, Codex, unito qui):** `bordi_interni_v3.gd` (+ `bordi_mensole`, `bordi_detriti`, `shaders/bordi_muffa.gdshaderinc`) prende il posto di `bordi_interni.gd`, tolto. Geometria su worker (`prepara`), montaggio sul principale (`mount`). `_aged` ricuce a mano il codice di `prop.gdshader` e di quello delle case cercando `void fragment()` e una riga precisa: se quelle righe cambiano, avvisa e la muffa sparisce. Tolti i funghi a mensola (lame nere sui muri). Foto e tempi: `rive --foto=1 --stanze=1`; prova: `rovine_stream.tscn`.
- **Murales (0.63, disegni di Codex; committente: rari, "ben definiti anche se ci avviciniamo", "non cambiare le dimensioni", alcuni fino a 10 m a coprire intere hall):** `murales.gd` fa il piano dal seme su worker (`piano`), uno ogni 130 m in linea d'aria, firme ogni 60, 5% delle hall dipinte tutt'attorno (6-10 m). `shaders/murales.gdshaderinc` proietta in coordinate di mondo, fino a 4 per blocco, e tutti i blocchi toccati hanno gli stessi dati: nessun taglio. Innestato a mano nello shader della roccia prima di `crosta`, che li' si scansa; i segni dei giocatori (Decal) restano sopra. `bordi_mondo._pitture` carica le immagini da un altro filo, un blocco per volta. **Immagini in `assets/murali/`, dentro il repository** (il committente ha il permesso e le vuole nella repo pubblica, 2/1/2027; se mancano, il gioco parte senza murales) e ridisegnate in grande da `strumenti/murali_grandi.py`: gli originali `0` in BC7 fino a 3072, varianti e firme in WebP. Dai 5 m in su solo `0`: le varianti nascono a 460 punti. Il gioco esportato non sa comprimere immagini. Prova: `tests/murales.gd` (`--foto=1`).
- **Niente stalattiti ne' stalagmiti (0.63, committente):** tolte del tutto, non rimetterle. La forma `spike` resta solo per erbe secche e cristalli delle vene.
- **Zaino pieno (0.63, committente):** `Bag._place` prova per ultima la cintura anche per cio' che non e' attrezzo (pesa); poi `Player._slot_in` infila una pila in uno slot rapido libero (`x = Bag.SLOT`, fuori griglia come `HELD`). `_unslot` la rimette nello zaino, o a terra se lo slot non c'e' piu'.
- **Bastone runico (0.63, committente):** non colpisce (`Bal.MELEE.staff.dmg` 0, `Bal.hits`), para come un'arma da mischia e lancia le rune; V usa un'altra arma o i pugni e poi lo riprende. **Gli attacchi a distanza si parano solo con lo scudo** (`guard` 2 e 3).
- **Lizard Monster (0.62, committente):** vita a un ottavo (44); tolto il tetto di un quinto di vita per colpo, che ne chiedeva sempre cinque.
- **BGE e Recluse scappano sempre (richiesta del committente):** `Enemies._shy`, distanze in `Bal.SHY`. Mai un passo verso chi temono (`_edge`), niente morsi, balzi solo per allontanarsi, fuori dalle ondate (`Fauna.draw(true)`). Prova `ragni_schivi`.
- **Modelli del bestiario:** `assets/bestiario/` e `assets/varianti/` sono nel repository: il committente dichiara di avere le autorizzazioni (31/12/2026), anche per i file (2/1/2027). Senza la cartella (`Fauna.ready()`) nascono solo i ragni di sempre. `Cook.ING`: le voci nuove SOLO in fondo, l'ordine e' nei salvataggi.
- **Pesi e pile (0.52, richiesta del committente):** in `Bal.THINGS` materiali a un decimo, armi e attrezzi a meta', pile per dieci (picchetti e munizioni per quattro). `Bag.same(k, a, b)`: ingredienti, piatti e pozioni si ammucchiano solo con lo stesso identico `d`, mai medie. Chi ha usura non si ammucchia.
- **Suoni (0.52, da Codex):** `assets/sfx/abissi/`, tre varianti per evento; `Sfx._ab_pick` non ripete l'ultima e non tocca il caso della partita. `Sfx.ab_shot` sceglie lo sparo chiuso o da hall dalla geometria, `ab_step` il passo da acqua, erba e postura. I 69 elaborati da registrazioni TABS sono in `.gitignore`: nel gioco si', nel repository no; senza, `AB_ELSE` usa i vecchi. **Per esportare servono.** Prova `acustica`.
- **Abissi (0.55, da Codex, adattato):** forma della caverna scelta dall'host (`Net.cave_form` = variabilita', imbocchi verticali, vicoli ciechi; `Net.depth_scale`, taglia mai oltre `Bal.CAVE_MAX`; menu `Main._cave_ui`). `CaveGen.ends` = vicoli ciechi, fuori da `links`; `shelters`/`sheltered()` = rifugi: li' nessun mostro entra o mira; `near_opening()` = dove si apre un pozzo, niente case, statue o insenature. Da taglia .45 si genera in un `Thread` (`Main._prepare_map`), non in WorkerThreadPool, che la generazione usa gia' dentro di se'. Prove `abissi`, `abissi_misto`, `abissi_menu`, `rifugio`, `rete_abissi`.
- **Equilibrio (0.56, deciso dal committente; la quota degli esploratori e' cambiata nella 0.59, sotto):** il loro bottino e' ridotto perche' sono tanti. Tregua dopo un'ondata 60-120 s in alto, 50-100 in fondo (`MEET_LULL`, `MEET_CALM`; 0.57), contati da quando e' finita. Legno a tre per volta (`Bal.WOOD`), fibra 30%, morso del Roach 3,5. Prove `quota`, `tregua`, `risorse`, `peso_nemici`.
- **Voci delle pattuglie (0.58, da Codex):** `scripts/chiacchiere.gd`, una per gruppo di `Raiders`, solo host: decide chi parla, cosa e quale variante; agli altri arrivano `npc_say` e `npc_hush`. Una voce alla volta per gruppo. File `assets/sfx/abissi/npc_*`, fuori dal repository; senza, tacciono. Prova `chiacchiere`.
- **Imbocchi delle insenature (0.58):** sagoma storta diversa per ognuno (`_warp`, `gape`), larghi fino a 3 m dove parete e pavimento lo permettono (`wide`), poi si stringono in 3-4 m; il foro segue la sagoma (`_inside`, `_clip`). Mai tornare al rettangolo. Foto con `foto_imbocchi`.
- **Massi di copertura (0.59, richiesta del committente):** `massi.gd` + `CaveGen._boulders()` (ultimo passo, RNG suo), solo hall e sale da `Bal.BOULDER_HALL` m, mai al bivacco ne' entro `BOULDER_WAY` dalle vie, con un giro libero attorno. Solidi convessi fatti di piani: stessa forma per vista, urto e `sdf()`; non stanno in `bare()`, come le statue. Si cercano su piu' processori, una sala per compito con il suo RNG. Li disegna il blocco della base (`CaveWorld.build`). Bassi: in piedi spunta la testa, gli esploratori mirano a quella (`m.half`, `HALF_COVER`) e accovacciati non vedono nessuno; `Raiders._cover` li usa. Il bersaglio di chi sta accovacciato e' a 0,65 m (`Enemies._targets`). Mai squadrati come lapidi. Prove `massi` (`-s`, `-- 1000 1003 0.2`), `massi_vivi` (`--foto=1`).
- **Pattuglie (0.59, da Codex, unito qui):** esploratori = 60% dei posti del livello (`RAIDER_SHARE`), ragni al massimo 20%, Roach 10%; tutto deciso una volta per livello in `Enemies._populate` con `population.gd`, e le tane non nascono piu' da sole. Niente esploratori a ondate. `patrol_spawn.gd` li piazza, `squad_rules.gd` mestieri, vita, danni, bottino e numero nel pacchetto (`pack`/`unpack`), `patrol_brain.gd` ordini di squadra, `boulder_cover.gd` riparo e punto di tiro, `pitons_ai.gd` corde di fuga (non si raccolgono), `patrol_icon.gd` teschio, bandiera e corona, `patrouille_dialog.gd` dialogo con E (l'host decide, crediti di chi compra).
  - Gruppi costruiti a mano nelle prove: servono anche `social`, `rival`, `gid`, `original`.
  - Cambiato rispetto a Codex: le frecce partono da `RAIDER_ARROW` x1,5 e non dalle nostre (in fondo toglievano 82 a colpo); i gruppi pensano in fotogrammi diversi (`g.due`), insieme davano scatti; le armi lasciate passano da `Bal.better`; icone nei toni del gioco, la corona non usa `Hud.COIN`.
  - I pacchetti oltre 38 corpi vanno a pagine. `Net.VERSION` 49.
  - Prove `quota`, `pattuglie`, `manovre`, `fuga_pattuglie`, `pozzi_pattuglie`, `boulder_cover`, `pitons_ai`; con `-s`: `population`, `patrol_icon`, `test_patrouille_dialog`, `parley_peer` (due processi, `-- host 51379` e `-- client 51379`).
- **Segni sulle pareti (0.60, richiesta del committente):** tasto Y, `segni.gd` + `assets/segni.png` (24 sagome ricavate dal suo disegno: razza = figura e colore, professione = simbolo). `Decal` senza urti, oggetto di rete "tag" che non si raccoglie; l'host controlla distanza e `TAG_REST` (`Net._tag_ok`), il mestiere lo dice chi lo lascia. **Riflettono e non brillano:** niente emissione, tinte oltre 1 per rimandare piu' luce della roccia. `palette()` lascia passare un viola spento solo per quelli degli orchi: non usarlo per altro. Mano in `ViewModel._mark_hand`. `Net.VERSION` 50. Prove `segni` (`--foto=1` con finestra: sg_*), `rete_segni` (due processi).
- **Borsa porta melma (0.60, PDF e risposte del committente):** `sling.gd` (`Sling`), oggetto `slimebag`, posti `sling1..3`. Il contenuto sta nel numero `d` (tipo*100 + unita', 0 = vuota): `KINDS` solo in fondo. `Player.sling` = quella scelta, `_next_sling` (G, niente ventaglio), `_sling/_hurl` lancio e forza (`heave`), `toss_path` traiettoria, `empty_sling` (X), `fill_sling`. `Player.slime` e' solo un riassunto per HUD e prove. In G vanno solo le cose da lancio: una nuova va in `Sling.KINDS` e `UNITS`, `ItemModel`, e un effetto in `Game._on_effect`. Sasso esplosivo: decide chi lancia, `Game._blast`, mai danno ai giocatori (committente). In parete non si usa. Prove `borsa` (`--foto=1`: bo_*), `rete_borsa` (due processi).
- **Geografia per settori (0.60, da Codex, unito qui):** `settori.gd` decide prima dello scavo, per fasce, i tratti speciali: `verticale` (navata fino a 150 m con calate laterali), `lungo` (galleria di 150-300 m), `piano` (3-7 sale alla stessa quota), `risalita` (conca da cui si esce solo salendo: `tagli`, nessuna via la scavalca). `sale_guidate.gd` = tre hall scolpite (`schema`: borgo, cisterna, gola). Numeri `Bal.SETTORI*`, `SETTORI` 0 = generatore di prima (settimo parametro di `CaveGen`, utile per i confronti). `links[i].settore` segna gli archi speciali: li' niente insenature, rientranze o pieghe. `_route` e' un Dijkstra: l'ordine delle hall non dice piu' chi viene prima. Costo: meno vie alternative (seme 1031: 84 -> 28).
  - La corda non si riprende dal basso: nelle prove `salti` "recuperata false" e' giusto.
  - Prove: `settori` (`-s`, `-- 1000 1014 0.2`), `rete_settori` (due processi), `salti`/`cammino` con `--settore=verticale|lungo|piano|risalita --carico=1`, `foto_settori` (con finestra), `gemelli` (`-s`: lo stesso seme da' sempre la stessa mappa; **rilanciarla a ogni modifica della generazione**).
- **Abisso (0.60, prototipo di Codex):** tasto nel menu, `scripts/abisso/`. Discesa continua a tratti con un rifugio per chilometro da cui ripartire. Da soli, senza mostri, con esploratore e crediti suoi (`user://prova_abisso_*`): non tocca `Player`, `Net` ne' il profilo. In `CaveGen` restano spenti `passo_continuo` e `_campo_esterno`. Farne una modalita' vera (rete, nemici, salvataggi) e' ancora da decidere col committente. Prove `abisso`, `rifugi`, `registro_abisso` (`-s`), `menu_abisso` (con finestra).
- **Massi e vie dall'alto (0.60):** `_boulder_fits` guarda in pianta anche le vie che entrano fino a 13 m sopra: un camino finiva su un masso.
- **Impatto (0.60, da Codex, unito qui):** solo aspetto, danni e tempi restano di `Player` e `Raiders`. `impatto/gesto.gd` = fendenti e pugni visti da fuori (caricamento, contatto, seguito), `impatto/contraccolpo.gd` = come si piega chi e' colpito secondo il punto (spalla, testa, gamba, petto, addome, schiena, parata; sugli zombie al 27%). In prima persona `ViewModel.posa_impatto` (machete, ascia) ed `estensione_pugno`; gli altri usano `cut_pose`. L'esito (`carne`, `roccia`, `parata`, `vuoto`) arriva con `Player._esito_mischia` e l'effetto di rete `esito_mischia`; "swing" porta anche arma e tempo del contatto. `impatto_attivo = false` torna alle pose di prima. Il braccio sinistro e' allungato come il destro (`_stretch_arm`): nel pugno se ne vedeva la fine.
  - Banco di prova: `scripts/impatto/arena.tscn` (F6). Prove: `contraccolpo` (`-s`), `impatto.tscn`, `arena.tscn -- --collaudo`, `rete_impatto` (due processi, porta 31784), `foto_impatto` (con finestra).
- **Voci dei mostri (0.54, da Codex):** 47 gruppi `<chi>_idle|_attack|_death` piu' `AB_EXTRA`. Si suonano con `Sfx.voice(chi, gruppo, ...)`: una voce per volta a testa, falso se il file manca (allora si usa il suono di prima). `Sfx.idle` = attesa, entro 16 m e mai piu' di due insieme. Montaggi da video scaricati, licenze da accertare: nel gioco, mai nel repository. Prova `voci`.
- **Acqua (0.52, da Codex):** `hydrology.gd` (`gen.flow`) si calcola dopo le insenature: letti appoggiati sulla roccia, cadute a gravita' vera, rive dei laghi a 128 raggi; `water_at` durante il layout usa ancora le regole vecchie, per non spostare il mondo. `water_view.gd` fa una superficie unica per corso, spenta da lontano (`_far`). Prove `acqua`, `idraulica` (`-s`, `-- 1000 1014 0.2`).
- **Mercante nella grotta** (`bottega.gd`): dalla 0.51 uno alla partenza (`at_camp`) e gli altri solo nelle hall grandi (`SHOPS`, `SHOP_HALL`, `SHOP_LEAST`); `Bottega.rough` scarta ogni vuoto entro 6 m (richiesta del committente); posti dal seme, senza urti cosi' non chiude mai un passaggio; niente rete, ognuno coi suoi crediti. Schermata `CampUi.cave`. Tesori al `CAVE_CUT`, altrimenti non converrebbe piu' riportarli fuori.
- Il ventaglio di B mostra solo cio' che si possiede (`Player.fan`).
- Prove: `pozioni`, `mercante`, `mercanti_gen`, `rete_canti` (due processi).

## Scale e gradini (0.36)
**Si percorrono tenendo solo "avanti", mai saltando.** Gli scalini si vedono, ma si cammina su una rampa invisibile (`Homes.node`). A fermare era la roccia che ci spuntava attraverso:
- `CaveGen._clear_stair` scava lo spazio sopra ogni scalinata; nella SDF vale anche sulle cenge aggiunte dopo (`cut.scala`). `scavi` quindi non e' vuoto nemmeno senza villaggi.
- la scala deve arrivare al terreno anche ai lati e quattro scalini piu' in la' (`firm` in `_home_fits`).
- `Player._step_up`: ogni bordo fino a `Bal.STEP_UP` si sale camminando, anche di sbieco; l'occhio raggiunge il corpo piano (`_lag`).
- Prova: `tests/gradini.gd` (`--solo=case`, `--solo=roccia`, `--senza=1` per il confronto). Nelle prove `tap("grab")` vale due pressioni: in aria afferra e molla.

## Avvisi a schermo
- Raccolte: `hud.got({cosa: quanti})` a destra (freccia, icona, nome, ×n; lo stesso oggetto si somma). Cio' che non entra: `hud.left(cosa, quanti)`, in rosso.
- Il resto: `hud.say(testo, simbolo, barrato)`. Poche parole, l'icona dice il soggetto; barrato = manca o non si puo'. Dalla rete il simbolo sta nel testo, "skull|Tizio e' morto", solo fra quelli di `Hud.SIGNS`.
- Simboli in `Hud.draw_icon`. Prova: `tests/avvisi.gd`.

## Sporgenze e buchi in parete (0.33)
- `Player._try_lip`: se la salita e' ferma (`_snag`) cerca il distacco e l'alzata piu' piccoli che fanno passare la capsula, poi `_do_lip` anima il giro; `lean()` stacca la vista. Vale anche in discesa sui gradini col vuoto fuori. Costo `Bal.LIP_COST`.
- `_across`: davanti a un buco stretto (`Bal.HOLE`) conta la parete ai lati, quindi il percorso non cambia; `_slot` vieta di issarsi sul davanzale. Dopo ogni modifica: `tests/sporgenze.gd` e `scalata` su piu' seed.

## Mani (`viewmodel.gd`, `assets/corpi/mani.glb`)
- Da `strumenti/crea_mani.py`: mesh `m<corpo>_<presa|larga|sotto|aperta>`, quattro mani (umano, goblin, troll, talpa). `HOLD` dice come si tiene ogni oggetto. **Sinistra (0.60):** pugno specchiato allineato al manico con `_clench`; su asce e magli il braccio e' staccato (`_cut_hand`) e va al gomito (`ELBOW`). La presa "sotto" a sinistra sembrava una seconda destra (committente): solo sotto pompa, balestra e lancia. Foto `foto_sinistra`. Sulle sporgenze le mani vanno ai punti di `Player._edge()`.

## Corpi (`body.gd`, `assets/corpi/`)
- Quattro corpi, uno per razza, dal disegno del committente (0.33; i cinque Reietti sono stati cancellati su sua richiesta). Scheletro e animazioni di Quaternius (CC0), presi da `strumenti/scheletro.glb`. Superficie "Corpo" con colori nei vertici, "Tinta" = colore del giocatore. Indici in `Body.NAMES`. Gli esploratori nemici sono gli stessi corpi con tinta `Body.FOE`.
- **Goblin, troll e talpa rifatti (0.60, da Codex):** `strumenti/goblin_abisso.py`, `troll_abisso.py`, `talpa_abisso.py`, chiamati da `crea_corpi.py`. Stesso scheletro e stessi numeri in rete; stature piu' vicine (`Hero.RACES.size` 0,94 / 1,06 / 0,96), occhi e capsula invariati. Circa 30 mila triangoli l'uno (prima 15-18 mila). Scala nello zaino e serbatoio sono solo figura. La talpa non ha piu' il pelo. Foto: `tests/esploratori.tscn` (F6), `foto_corpi`, `foto_compagni`.
- Geometria scritta da codice: `strumenti/forme.py` = attrezzi comuni, `strumenti/crea_corpi.py [nome]` = umano, goblin, troll, talpa. Lanciarli dalla radice, senza `-I`.
- Superfici in piu': "Luce" (lampade, seguono la torcia), "Fiala"; mesh "Attrezzo" (piccone, lanterna, bastone), nascosta quando servono le mani. Gobba (`STOOP`) e sporgenza del petto (`BULGE`, sposta torcia e armi) stanno in `body.gd`. Il bastone del troll e' legato all'osso Root e la mano lo raggiunge.
- Le armi non fanno parte dei corpi ne' dello scheletro: le costruisce `ViewModel.build_gun`, `pose()` dice dove metterle e piega le braccia fino all'impugnatura.
- Parete, corda, armi e accovacciamento non hanno animazioni: `pose()` piega gli arti verso un punto (`_reach`, `_limb`). Prima di ogni posa serve `reset_bone_poses()`: le ossa senza traccia accumulano le rotazioni.
- Il corpo scelto viaggia in `_hello` (`Net.my_body`) e nell'effetto "corpse".

## Salto e passo (`player.gd`)
- In aria non si accelera oltre la velocita' dello stacco (`AIR_PUSH`): prima cresceva senza limite e in discesa si volava 17-30 m. `JUMP_DOWNHILL` toglie dalla spinta la discesa del terreno: il salto e' lungo circa 4 m a ogni pendenza (`tests/salto.gd`).
- Salto tenuto o breve (`JUMP_CUT`), tasto anticipato (`JUMP_BUFFER`). `JUMP_FALL` vale solo nel primo tratto, cosi' i danni da caduta non cambiano.
- Contro lo slittare: `WALL_DRAG`, `SCREE_DRAG`, presa mano dopo mano (`CLIMB_PULSE`), testa che si muove (`HEAD_BOB`, 0 la ferma).

## Regole da non rompere
- **Niente deve mai bloccare il passaggio** (committente, dic 2026). `_open_ways()` toglie ogni colonna, lastra o masso da un corridoio di 3,6 m lungo tutte le vie a piedi: va chiamata dopo ogni passo che aggiunge solidi. Spazzatura, casse e stalattiti non hanno collisione e non devono averla. F3 mostra seed e posizione.
- La caverna **non viaggia in rete**: ogni PC la rigenera dal seed. In `cave_gen.gd` solo `_rng` con seed, mai `randf()` globale. Per aggiungere contenuti usa un RNG separato, così le forme dei seed esistenti non cambiano.
- L'host è autorità su mondo, tempo e spedizione; ogni client sul proprio movimento. Se cambi gli RPC, alza `Net.VERSION`.
- I PackedArray passano per riferimento: non riusare un array vuoto condiviso.
- La mesh ha risoluzione 1 m: rumore con frequenza oltre ~0.15 la fa divergere dall'SDF.
- Le strettoie sono garantite da `_link()` e dal budello minimo in `sdf_with`: senza, metà dei livelli era bloccata.
- In parete `motion_mode = FLOATING`, altrimenti ci si incastra sui lastroni.
- Nemici che camminano sui muri: usa `gen.sdf()` e `gen.normal()`, non la fisica, così l'host non deve caricare i blocchi lontani.

## Prestazioni
Il committente laggava, il suo amico no; hardware non noto. Causa probabile trovata: texture della roccia senza mipmap e 15 letture per pixel. Corretto con: texture unica con mipmap, solo i piani che pesano, dettagli fusi, culling dei blocchi dietro la roccia, oggetti lontani nascosti, meno ombre, qualità bassa/media/alta, risoluzione dinamica (`main.gd`), F3 per i dati.
Misure con rendering software a 960x540, vecchia versione contro "media": disegni nell'abisso 450 → 79, nel pozzo 309 → 53; fotogramma circa 2,5 s → 1,4 s ("bassa" 0,5 s). Su RTX 5080 a 1280x720 la rete costa come la vecchia caverna (0,7-0,9 ms per fotogramma, blocchi 13-17 ms contro 12,7). **Manca una scheda video modesta:** chiedi una lettura di F3.

## Decisioni prese dal committente
- Da 2 a 10 rifugi in fondo (0.63; prima una sola botola); rete larga oltre 1 km; sulla via sicura solo brevi risalite (10-15 m); in ogni hall una discesa visibile, le scorciatoie nascoste.
- Laghi, fiumi percorribili solo (o quasi) nel verso dell'acqua, aspetto umido.
- Godot 4; teletrasporto individuale; livello intero invaso dalla nube in 40 minuti (in proporzione gli altri); atmosfera horror.
- **Livelli incrementali** (dic 2026): in spedizione il primo e' corto, 1/5 di quello di prima, e poi crescono. La scelta della lunghezza, da 1/5 al doppio, sta solo nel **sandbox**.
- **Il combattimento e' centrale e costante** (dic 2026; prima veniva dopo il movimento). Bisogna sparare spesso.
- **Ciclo:** survival in cui si accumulano oggetti, se ne creano altri e si riparte per una missione sempre piu' forti. Nella spazzatura ogni tanto si trovano oggetti.
- **Classi:** chi e' bravo con forza e fisico, chi individua buchi o risorse, chi nella mischia, chi con le armi da fuoco, ecc.
- **Ragni in 3 taglie** con vita esponenziale: il primo muore con 2-3 colpi al busto o uno in testa, il secondo col doppio, il terzo col quadruplo.
- **Esploratori nemici** trovati mentre sparano ad altri mutanti. Senza mostri attorno si accaniscono, attaccano o scappano. Colpiscono 1 volta su 2 da vicino, 1 su 4 da lontano, con meta' del nostro danno.
- **Buio** (dic 2026): si sta quasi sempre al buio e ci si orienta coi funghetti blu. Torcia elettrica **al petto**, mai in mano: cono lungo e stretto, non troppo potente, tremolio leggero; una batteria (oggetto che si trova) sempre accesa dura il 5% del percorso.
- Gli spari fanno molta luce. I nemici si vedono per gli occhi colorati; gli esploratori hanno una torcia direzionale. **Dalla 0.60 (committente):** gli esploratori non hanno occhi colorati, quelli restano solo agli zombie (e ai mostri); ha la torcia una parte di loro (`RAIDER_TORCH`, `Raiders.has_torch` dal numero), calda e puntata sul sentiero quando sono tranquilli (`beam`). Chi non ce l'ha vede solo da vicino. Prova `torce`.
- **Ritmo:** nemici anche nei tunnel, a ondate irregolari (un minuto vuoto, poi 10 insieme, poi calma), di piu' scendendo ma senza assalto continuo. Meno nei tratti verticali. Possono arrivare da dietro, da pieghe di pavimento e soffitto, e raramente nascere dove si e' appena passati, mai in vista.
- Si deve sempre poter impugnare un'arma, anche in parete, in corda o su una scala.
- **Labirinto** (dic 2026): stanze di molte misure, tunnel brevi e buchi a strapiombo, anche nelle stanze, che portano ad altre stanze. Picchetti e corda devono servire davvero e far andare piu' veloci. Punti da risalire con risorse buone, che non portano per forza piu' in basso. Tutto procedurale.
- La via a piedi e' l'alternativa piu' lenta e con piu' nemici; pochi ragni nelle scalate verticali.
- I ragni non inseguono per sempre. Alcuni tirano con la ragnatela (suono suo), altri sputano qualcosa di luminoso del colore degli occhi.
- **Personaggi** (dic 2026): low-poly, uomo o donna. Stile voluto: quello del disegno, sottili e deformati almeno nell'abbigliamento (stracci, spigoli, schiena curva). Approvato TEST, fatti anche gli altri quattro.
- **Bot** (dic 2026): stanno a distanza variabile e danno una mano. **Difficolta'** sul numero dei mostri: normale come prima, difficile +30%, facile in meno (-30%, scelta nostra).
- **Roccia** (dic 2026; dalla 0.41 superficie rifatta con Codex, vedi sopra): low-poly, facce nette, scura, texture poco densa. Luce minimale: poca sfumatura sulle facce. Provate linee chiare sugli spigoli (0.10): scartate dal committente, non servono.
- **Presa in caduta** (dic 2026): riesce sempre, si striscia rallentando in modo costante (`GRAB_BRAKE`) e costa fino a meta' della stamina. Niente danno.
- Tasti: 1 e 2 le armi, **Q i picchetti**; lo sgancio e' passato a Z.
- Presa in parete tollerante (`GRAB_REACH`, `GRIP_REACH`, `GRIP_GRACE`).
- (dic 2026) Non si parte armati: solo un'arma da mischia, 1-2 colpi ai nemici piu' deboli. Le armi si trovano strada facendo.
- Armi da fuoco: tre pistole e tre pompe a livelli (0.43, sotto).
- Rumore dell'acqua bassissimo e senza loop riconoscibile. Piu' rocce sporgenti, crateri e buchi, anche per nascondere i ragni.
- Tanta spazzatura; ristori piccoli e molto rari (sedie di fortuna in cerchio o panca).

- **Scalare piu' che camminare** (dic 2026): non si deve poter scendere di continuo senza picchetti. Zone quasi obbligate da passare in orizzontale sulla parete; la mappa puo' essere piu' larga e profonda se serve.
- **Inventario a tetris** (dic 2026, la cosa piu' importante per lui): come nel concept. Seconda borsa nella mano libera; zaini e vestiti trovati si usano o si smontano.
- **Materiali** dalla spazzatura: legno, gomma, parti elettriche, scarti metallici, stoffa, polvere da sparo, esotico. Con la **piccozza** in mano si scala senza stamina, per circa 50 m di parete, e costa molti materiali. La mischia si rompe, il rampino vale un uso e arriva a 20 m.
- **Schiuma** (dic 2026): mirando lontano si accumula a circa 7 m, mirando a terra ai piedi; si gonfia quasi all'istante; i ragni la rosicchiano un po' per passare.
- **Balzi dei ragni** (dic 2026): scia appena visibile (`LEAP_GLOW`) del colore degli occhi, che compare solo **dopo** l'atterraggio e mostra la direzione. Fino a 28 m da una parete all'altra se sono lontani; mai per aggredire, addosso si arriva camminando (`_may_leap`, `LEAP_*`). Da lontano attacca solo chi spara raggi dalla bocca, al massimo da 20 m (e chi tira la ragnatela, 15 m).
- **Armi** (dic 2026): mirino che si allarga muovendosi, un po' di rinculo, leggera reazione dei ragni colpiti.
- Un po' piu' ragni, ma **finiti**: una zona ripulita resta ripulita. Bottino interessante raro, cercando nelle hall.

## Da fare, in ordine
### 1. Caverne a rete: FATTO (0.3), da provare giocando
Vedi "Come e' fatta la rete". Da chiedere al committente dopo una partita vera: 40 minuti bastano? Ci si orienta con una sola botola? I fiumi sono troppo forti?

### 2. Nemici: FATTO (0.4), da provare giocando
Ragni, vermi, esploratori nemici. Da chiedere: le munizioni bastano? I vermi sono giusti?

### 2b. Buio, torcia, incontri a ondate: FATTO (0.5), da provare giocando
Da chiedere: il ritmo e' giusto? Le batterie sono troppo rare? Si vede abbastanza coi soli funghi?

### 2c. Labirinto di sale e buchi, ragnatele, sputi, resa: FATTO (0.7), da provare giocando
Da chiedere: i tunnel sono ancora lunghi? Picchetti e corde bastano per i buchi? La ragnatela e' fastidiosa o divertente? Salto e movimento della testa vanno bene? (Mandati due audio, su salto e gravita', non trascritti.)

### 2d. Corpi animati e i cinque Reietti: FATTO (0.9), da provare giocando
Mani in prima persona fatte (0.10). Da chiedere: Legare i cinque alle classi?

### 2e. Mani, bot, difficolta', roccia a facce: FATTO (0.10), da provare giocando
Da chiedere: i bot aiutano troppo o poco? La presa va bene?

### 2f. Scalata, voragini, zaino, creazione, schiuma: FATTO (0.12), da provare giocando
Da chiedere: le voragini sono troppe o troppo dure? 30 caselle bastano? I materiali escono al ritmo giusto?

### 3. Oggetti e armi
- FATTO: pistola, fucile a pompa, martellata (V), munizioni in casse, cadaveri e zaini degli esploratori uccisi.
- FATTO (0.12): frugare nei mucchi, creazione di oggetti, mazza e lama che si rompono.
- Mischia a **una mano o due mani** da trovare. (La torcia sta al petto, quindi non occupa mani.)
- Potenziamenti che restano tra una missione e l'altra, poi le classi.

### 4. Più avanti
Punti luce.

## Domande ancora senza risposta
1. Chi è morto deve poter tornare al livello successivo?
2. L'arrampicata è un'abilità a sé o dipende da Forza e Destrezza?
3. Restare senza picchetti deve essere un rischio reale?
4. Nube a velocità costante o che accelera?
