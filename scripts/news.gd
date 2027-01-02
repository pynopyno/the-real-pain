class_name News
extends RefCounted
## Novita' per versione, dalla piu' recente. "+" (verde) = aggiunto o migliorato, "-" (rosso) = tolto o reso piu' duro.
## A ogni uscita si aggiunge una voce in cima, con lo stesso numero di config/version: compare le prime SHOWS volte che si apre il gioco.

const SHOWS := 3
const MANY := 3                ## versioni saltate mostrate al massimo
const LIST := [
	{"v": "0.63", "notes": [
		["+", "Una grotta sola e larga: ogni 1000 metri circa ci sono da 2 a 10 rifugi, lontani fra loro e a quote diverse."],
		["+", "Dal rifugio scelto si riparte da lì: campo, fuoco e mercante a ogni entrata."],
		["+", "Più bivi: la stessa discesa si fa per strade diverse, anche di lato."],
		["+", "La prima caverna si scava mentre siete al campo."],
		["+", "La fame cala il 40% più piano."],
		["+", "Zaino pieno? Le cose vanno da sole nella cintura o in uno slot rapido libero."],
		["+", "Lizard Monster rari e sempre a terra, meno chupacabra, più ragni."],
		["+", "Ogni nemico può lasciare una risorsa, una sola. Meno munizioni."],
		["+", "Grotta più viva: cespugli, muschio, radici nei pozzi, cumuli di spazzatura e ferraglia. Case abbandonate: muffa, mensole storte, cocci a terra. È solo aspetto."],
		["+", "Murales sulle pareti: pochi, ma cercateli. Qualche hall è dipinta fino a 10 metri."],
		["+", "Premi M: la mappa della grotta, di lato e dall'alto, con i rifugi."],
		["-", "Via le stalattiti: soffitti e pavimenti liberi."],
		["-", "Teschio e bandiera si vedono solo entro 11 metri."],
		["-", "Il bastone runico non colpisce più: para e lancia le rune. I tiri si parano solo con lo scudo."],
		["-", "Per scendere il gruppo deve trovarsi nello stesso rifugio."],
	]},
	{"v": "0.62", "notes": [
		["+", "Tre combattenti salvati: scegli chi scende dal menu o dal campo."],
		["+", "Lizard Monster: un ottavo della vita."],
		["-", "Deposito, Officina, crediti, schemi e contratti sono di ciascuno: chi muore li perde."],
	]},
	{"v": "0.61", "notes": [
		["+", "Discesa senza fine: in fondo c'è una stanza di pietra, entrate tutti e si apre la via di sotto."],
		["+", "Popoli, infetti e boss rifatti, e una seconda forma per ogni mostro."],
		["-", "Via botola, livelli e sandbox: conta la profondità. Menu ripulito."],
	]},
	{"v": "0.60", "notes": [
		["+", "Caverne nuove: navate a picco, gallerie lunghe, sale a terrazze, cisterne e gole."],
		["+", "Abisso, dal menu: prova da soli di una discesa senza fine."],
		["+", "Colpi in mischia rifatti: si vede dove arrivano e chi è colpito si piega."],
		["+", "Con Y, vicino a una parete, lasci il tuo segno: lo vede chi ci punta la luce."],
		["+", "Fino a tre borse porta melma (G): melma, pietre o sassi esplosivi. X svuota."],
		["+", "Goblin, troll e uomo talpa rifatti da capo. Agli esploratori non brillano gli occhi: qualcuno ha la torcia."],
	]},
	{"v": "0.59", "notes": [
		["+", "Massi di copertura nelle sale grandi: accovacciati dietro non ti vedono."],
		["-", "Sei nemici su dieci ora sono esploratori, in squadre da 2 a 7. Dal sesto livello anche bande fino a 20."],
		["+", "Teschio sopra la testa = ostile, bandiera bianca = in pace. Con E parli, compri una scorta o risparmi chi si arrende."],
		["-", "Ogni squadra ha un capo e sei mestieri. Uccise, non ne arrivano altre, e lasciano molto meno."],
	]},
	{"v": "0.58", "notes": [
		["+", "Gli esploratori nemici parlano: bisbigliano, ridono, si zittiscono. Se ti vedono, uno dà l'allarme."],
		["-", "Le insenature hanno imbocchi irregolari, e molte partono larghe e poi si stringono."],
	]},
	{"v": "0.57", "notes": [
		["-", "Ancora più respiro dopo un'ondata: da 60 a 120 secondi, da 50 a 100 in profondità."],
	]},
	{"v": "0.56", "notes": [
		["+", "Molti più esploratori nemici: quasi un nemico su tre, in pattuglia o in arrivo. Al loro posto, meno mostri."],
		["-", "Difficoltà rifatta: facile ha metà dei mostri di prima, medio tre quarti. Il vecchio facile ora è difficile."],
		["-", "Più respiro fra un'ondata e l'altra. Il Roach fa metà danno."],
		["+", "Il triplo del legno, e la fibra esce dall'erba il doppio delle volte."],
	]},
	{"v": "0.55", "notes": [
		["+", "Caverne più varie: sale enormi o strette, pozzi nel pavimento, discese dalla volta, imbocchi in alto."],
		["+", "Vicoli ciechi: una pozza, una scorta, il vuoto o un rifugio dove i mostri non entrano."],
		["+", "Al campo l'host sceglie profondità e forma con il pulsante Caverna."],
	]},
	{"v": "0.54", "notes": [
		["+", "Ogni mostro ha la sua voce: quando aspetta, quando attacca e quando muore. Anche i boss."],
		["-", "I tuoi passi si sentono la metà."],
	]},
	{"v": "0.53", "notes": [
		["+", "Il Roach vola senza agitarsi e i mostri non si compenetrano più."],
		["+", "Occhi accesi al Monster. Lizard grande la metà, veloce come prima."],
	]},
	{"v": "0.52", "notes": [
		["+", "Insenature in tutta la caverna: Ctrl per sdraiarti e strisciare, di nuovo Ctrl per rialzarti."],
		["-", "Le segna un funghetto. Nelle strettoie non ci si gira: si esce a ritroso."],
		["+", "Più bottino: materiali a un decimo del peso, armi e attrezzi a metà, pile dieci volte più grandi."],
		["+", "Suoni nuovi per passi, colpi, mostri e spari, che nelle sale grandi rimbombano."],
		["+", "Acqua rifatta: fiumi, cascate e laghi seguono la roccia. Più statue colossali."],
	]},
	{"v": "0.51", "notes": [
		["+", "Otto mostri nuovi, ognuno col suo modo di attaccare: guardali da Bestiario, nel menu."],
		["+", "I mostri non stanno più fermi in gruppo: sono sparsi e girano sempre per la caverna."],
		["+", "Chi colpisci da lontano o al buio se ne accorge: ti cerca, risponde o scappa."],
		["+", "Mercanti più frequenti: tre o quattro al primo livello, fino a undici in fondo."],
		["+", "Le rune partono anche a carica incompleta, ma molto più deboli: solo al 100% danno tutto."],
		["+", "Le magie volano ad arco: a carica piena dritte per 40 metri, altrimenti mira più in alto."],
	]},
	{"v": "0.50", "notes": [
		["+", "Tieni premuto E su un oggetto a terra: lo impugni o lo indossi subito, anche a zaino pieno."],
		["+", "Vale anche per gli zaini: lo metti in spalla e lasci lì il tuo."],
	]},
	{"v": "0.49", "notes": [
		["+", "Il peso conta solo ciò che porti: via i 4 kg fissi."],
		["+", "Fino a metà del limite cammini a passo pieno. Rosso solo oltre l'85%."],
		["+", "Il mouse sui kg dice da dove vengono e quanto rallentano."],
	]},
	{"v": "0.48", "notes": [
		["+", "Al banco del campo, \"Smonta\" è acceso: si distingue da dove si costruisce."],
	]},
	{"v": "0.47", "notes": [
		["+", "Armi e attrezzi appesi alla cintura non pesano più."],
	]},
	{"v": "0.46", "notes": [
		["+", "Mazza, lama, ascia, maglio e lancia: tre livelli ciascuna."],
		["+", "Si costruiscono senza schema, ognuna partendo dalla precedente."],
		["-", "Le prime ora sono più deboli e durano poco."],
		["+", "Fame e sete calano il 20% più piano."],
	]},
	{"v": "0.45", "notes": [
		["+", "I picchetti piantati hanno un contorno ambra, fino a 8 metri."],
	]},
	{"v": "0.44", "notes": [
		["+", "Le rune si caricano tenendo premuto: quando la barra è piena, lascia."],
		["+", "Col bastone in mano: un clic colpisce, tenuto premuto lancia la runa."],
		["-", "Il mana torna molto più piano. Lo Spirito lo accelera."],
	]},
	{"v": "0.43", "notes": [
		["+", "Tre pistole e tre pompe a livelli. Tieni il destro per mirare."],
		["-", "Armi, rune e bonus più deboli: cadere fa male anche con la piuma."],
		["-", "Fame e sete quattro volte più veloci. Zaino: tasto Riordina."],
		["+", "Al campo ti vesti e smonti. Ragni meno letali, nube più lenta."],
	]},
	{"v": "0.42", "notes": [
		["+", "Al fuoco cucini ciò che vuoi, in pentola o padella."],
		["-", "Le pozioni vogliono un liquido: riempi le ampolle alle pozze."],
		["+", "In corda ti spingi dove guardi, anche da fermo."],
		["+", "Boss certo, se lo scegli al campo. Pompa micidiale da vicino."],
	]},
	{"v": "0.41", "notes": [
		["-", "Classi più diverse: chi non è pratico ha mira larga e poco mana."],
		["-", "Rune di cura e scorza una volta al minuto; il machete si consuma."],
		["+", "Più zombie, ma escono dalle case o da gallerie mai percorse."],
		["+", "Nemici più svegli: archi, rune, bende, e non si incastrano più."],
		["+", "Passa il mouse su un oggetto: vedi a cosa serve."],
		["+", "Corpi, rocce e case rifatti. Corda elastica: provala dal menu."],
	]},
	{"v": "0.40", "notes": [
		["+", "Picchetti: conta il centro che vedi, anche col PC lento."],
		["+", "La corda si scala da terra, senza muro vicino."],
		["+", "Una moneta segna gli oggetti chiesti dalle missioni."],
		["-", "Più siete e più siete cresciuti, più mostri ci sono."],
	]},
	{"v": "0.39", "notes": [
		["-", "Si parte a mani nude: il machete va trovato."],
		["+", "Vene di minerale: si aprono solo col piccone."],
		["+", "Modelli e icone veri per ogni oggetto, fibra dall'erba."],
		["+", "Le magie a segno si vedono e si sentono."],
	]},
	{"v": "0.38", "notes": [
		["+", "Archi, balestre e armi a due mani, con pezzi da montare."],
		["+", "Una corda è una sola, uguale per tutti."],
		["-", "Via la maestria Canto: il Bardo usa rune e medicina."],
		["-", "Sciamani fra i razziatori: colpiscili mentre lanciano."],
	]},
	{"v": "0.37", "notes": [
		["+", "Pozioni al fuoco, fiale d'acido, ampolle e reperti da studiare."],
		["+", "Il Bardo ha un liuto: tre canti che aiutano chi gli sta vicino."],
		["+", "Il mercante si incontra anche nella grotta. Là i tesori li paga meno."],
		["+", "Al campo vedi lo zaino di partenza di ogni giocatore."],
		["-", "Niente punti alla creazione e niente provviste da scegliere: si parte tutti uguali."],
	]},
	{"v": "0.36", "notes": [
		["+", "Villaggi da frugare: scorte in ogni stanza, porte sigillate con chiave e forziere."],
		["+", "Uccisi tutti gli zombie, il villaggio diventa un rifugio. Due contratti nuovi."],
		["-", "Lastre che scattano, ferite che sanguinano (serve una benda), un guardiano con la chiave."],
		["+", "Scale e gradini si salgono camminando, senza saltare."],
		["-", "Gli zombie non si fermano più sulla porta."],
	]},
	{"v": "0.35", "notes": [
		["+", "Villaggi scavati nella roccia: piazze, dormitori, mercati, logge. Chi ospita sceglie quanti."],
		["+", "Raccolte e avvisi con le icone: cosa hai preso e quanti."],
		["-", "I villaggi sono abitati: gli zombie escono dalle porte e ti cercano."],
	]},
	{"v": "0.34", "notes": [
		["-", "Niente più televisori fra i rifiuti: i componenti cercali in radio, attrezzi e bobine."],
	]},
	{"v": "0.33", "notes": [
		["+", "Corpi e mani nuovi per le quattro razze, e zombie fatti come loro."],
		["+", "In parete superi le sporgenze. Clic destro: afferri o lasci; tenuto: pari, o in parete estrai l'arma."],
		["+", "Case, scale e facciate antiche nella roccia: più scendi, più cambiano epoca e colori."],
		["+", "Picchetti a 12 per slot e zaino con spazio libero. Rifiuti in mucchi compatti."],
		["-", "Nelle case ci stanno spesso gli zombie. Si parte senza razioni."],
	]},
	{"v": "0.32", "notes": [
		["+", "Si para: tieni premuto il tasto destro. Con l'arma ferma metà del colpo."],
		["+", "Scudi di assi e di lamiera: fermano quasi tutto, anche proiettili e sputi."],
		["+", "Parata perfetta, alzata all'ultimo: zero danni e nemico scoperto."],
		["-", "Parare costa stamina: senza fiato la guardia cede."],
	]},
	{"v": "0.31", "notes": [
		["+", "Quattro razze: umano, goblino, troll e uomo talpa. Si scelgono creando l'esploratore."],
		["+", "Goblino furtivo con gli zombie; al troll le ferite si chiudono da sole."],
		["+", "Uomo talpa: da fermo sente i mostri oltre la roccia."],
		["-", "Ogni razza ha i suoi pesi: leggili prima di partire."],
	]},
	{"v": "0.30", "notes": [
		["+", "Magia: sei rune che si lanciano col mana. Tasto B, tenuto premuto per scegliere."],
		["+", "Sciamano: professione nuova, con bastone e runa della brace."],
		["+", "Altari runici nelle grotte: ridanno il mana e lasciano una runa."],
		["+", "Intelletto dà mana e forza alle rune, Spirito lo fa tornare prima."],
	]},
	{"v": "0.29", "notes": [
		["+", "Deposito al campo: ciò che ci metti resta, anche se muori."],
		["+", "Al campo costruisci e cucini con i materiali del deposito."],
		["+", "Mercante: compra tesori e roba, ha arrivi nuovi a ogni spedizione."],
		["+", "Contratti dalla bacheca, e la storia del debito in nove compiti."],
		["-", "I tesori non diventano più crediti da soli: vanno venduti."],
	]},
	{"v": "0.28", "notes": [
		["+", "Si cucina al fuoco, razioni comprese: sette piatti, ognuno col suo vantaggio."],
		["+", "Falò da campo: 3 legno e 1 stoffa. Scalda e fa luce."],
		["+", "Funghi e radici da raccogliere, borraccia da riempire con E."],
		["-", "Fame, sete, freddo e caldo indeboliscono, senza uccidere."],
	]},
	{"v": "0.27", "notes": [
		["+", "Inventario nuovo: tasche, cintura, zaino in cinque grandezze e caselle dei ninnoli."],
		["+", "Quattordici posti per vestiti e accessori, da trovare o costruire."],
		["+", "Slot rapidi da 1 a 8: li riempi tu con Tab."],
		["+", "Tutto il gioco in una palette sola, cupa: terra, sangue, verdi e petrolio."],
	]},
	{"v": "0.26", "notes": [
		["+", "Crei un esploratore: cinque professioni e otto attributi."],
		["+", "Otto maestrie: ogni 5 livelli scegli un perk su tre, tasto K."],
		["+", "Machete più grande, tre fendenti. Molti più sassi in giro."],
		["-", "Chi muore senza essere rianimato perde l'esploratore."],
	]},
	{"v": "0.25", "notes": [
		["+", "Statue nelle sale grandi, fino a colossi da scalare."],
		["+", "Rocce nuove: massi squadrati, frane ai piedi delle pareti."],
	]},
	{"v": "0.24", "notes": [
		["+", "Si parte col machete. I colpi si sentono, e ogni mostro reagisce a lama e pallottole."],
		["+", "Oltre trenta oggetti diversi in terra: tutto si rompe, in uno o due colpi."],
		["+", "Al campo l'host sceglie quanti oggetti danno materiali."],
		["+", "Cespugli, erba, fiori luminosi e pozze dove riempire la borsa di melma."],
		["+", "Pietre da raccogliere e lanciare: tasto G."],
		["-", "Meno funghi, ai lati della via. Tolte lamiere e assi lunghe."],
	]},
	{"v": "0.23", "notes": [
		["+", "Questo riquadro: le novità di ogni versione, le prime 3 volte che apri il gioco."],
	]},
	{"v": "0.22", "notes": [
		["+", "Un asino accanto al fuoco del bivacco."],
		["+", "Armadilli e salamandre nella caverna: scappano, e lasciano carne."],
		["+", "Nuova ricetta: 3 pezzi di carne fanno una razione."],
		["+", "Benda e siero fermano il veleno."],
		["-", "Scorpioni e serpenti avvelenano chi resta vicino: la vita cala piano."],
	]},
	{"v": "0.21", "notes": [
		["+", "Officina: spendi i crediti in migliorie permanenti."],
		["+", "Tre boss, con trofei e bottino."],
		["+", "Tieni premuto Q o G per scegliere da un ventaglio."],
		["-", "Piccozza, rampino, protezioni, siero, mazza, lama, batteria e bombola: prima va trovato lo schema."],
		["-", "G non lancia più la melma: la prende in mano, si lancia col clic."],
	]},
]

static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

## Segna un'apertura del gioco. Restituisce le voci da mostrare: la versione nuova e quelle saltate, o niente se viste abbastanza.
static func due(profile: Dictionary, newcomer: bool) -> Array:
	var now := version()
	var n: Dictionary = profile.get("news", {})
	if n.get("v", "") != now: n = {"v": now, "n": 0, "from": n.get("v", LIST[1].v if newcomer else "")}
	n.n = int(n.n) + 1
	profile["news"] = n
	return since(n.from) if n.n <= SHOWS else []

static func since(from: String) -> Array:
	var out := []
	for e in LIST:
		if e.v == from or out.size() >= MANY: break
		out.append(e)
	return out
