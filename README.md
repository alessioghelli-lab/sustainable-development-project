# Poca corrente, troppe morti infantili

Confronto tra Paesi su elettricità, mortalità infantile, istruzione e aspettativa di vita, con PostgreSQL.

**Autore:** Alessio Ghelli · [github.com/alessioghelli-lab](https://github.com/alessioghelli-lab)

## Domande di ricerca

Le quattro domande vengono dalla traccia del corso.

### 1. Quali Paesi si distinguono per energia rinnovabile ed emissioni di CO₂?

- **Rinnovabili (2019):** prime Somalia (95%), Repubblica Centrafricana (91%) e Uganda (90%). La quota include la biomassa tradizionale (legna, carbone di legna): un valore alto non significa per forza sostenibilità.
- **CO₂ totale:** primi Cina e Stati Uniti.
- **CO₂ pro capite:** primi Qatar (36,5 t per abitante), Trinidad e Tobago (31,5 t) e Kuwait (23,5 t).

*Query 1A, 1B, 1C*

### 2. Quali Paesi sono meglio o peggio piazzati in sanità ed educazione?

- **Aspettativa di vita più alta:** San Marino (85,4 anni), Giappone (84,2), Svizzera (83,6).
- **Aspettativa di vita più bassa:** Repubblica Centrafricana (52,8 anni), Lesotho (53,7), Ciad (54,0).
- **Iscrizione universitaria:** 3,0% in Repubblica Centrafricana contro 63,2% in Giappone.

*Query 2A, 2B*

### 3. Esistono correlazioni tra sanità, educazione ed economia?

| Relazione | Correlazione (r) |
|---|---|
| PIL pro capite e aspettativa di vita | +0,62 |
| Iscrizione universitaria e aspettativa di vita | +0,72 |
| Mortalità infantile e aspettativa di vita | -0,93 |
| Accesso all'elettricità e mortalità infantile (167 Paesi) | -0,82 |
| Accesso all'elettricità e aspettativa di vita | +0,82 |
| Accesso all'elettricità e iscrizione universitaria | +0,60 |

Correlazione non significa causalità.

*Query 3, 5 (premessa), 7*

### 4. Come si sono evoluti questi indicatori nel tempo?

Il confronto nel tempo riguarda i dati sull'energia, gli unici con una serie storica.

- **Accesso all'elettricità:** la media tra Paesi sale dal 73,1% (2000) all'84,8% (2019).
- **Rinnovabili:** la media scende dal 34,5% al 31,3%. La quota cala in 96 Paesi, sale in 72 e resta invariata in 3.

*Query 4A, 4B*

## Dove intervenire

- Repubblica Centrafricana: mortalità infantile di 84,5 per 1.000 nati vivi (circa 1 bambino su 12).
- Ciad: solo l'8,4% della popolazione ha accesso all'elettricità.
- Nei due Paesi vivono insieme circa 18,7 milioni di persone senza elettricità.

**Proposta:** partire da questi due Paesi, portando corrente affidabile prima di tutto a cliniche e ospedali.

Correlazione non significa causalità: reddito, acqua, igiene e sanità possono incidere su entrambi i fenomeni.

## Contenuto del repository

| File | Descrizione |
|---|---|
| `progetto_sviluppo_sostenibile_v2.sql` | Script completo, con obiettivo, risultato atteso e commento per le analisi |
| `Poca corrente, troppe morti infantili.pdf` | Report in 12 slide |

## Dati

- [Global Country Information Dataset 2023](https://www.kaggle.com/datasets/nelgiriyewithana/countries-of-the-world-2023)
- [Global Data on Sustainable Energy](https://www.kaggle.com/datasets/anshtanwar/global-data-on-sustainable-energy)

I file originali non sono inclusi nel repository: si scaricano dai link sopra.

## Come riprodurre l'analisi

1. Creare un database PostgreSQL.
2. Importare i due CSV nelle tabelle `staging_countries_2023` e `staging_sustainable_energy`, con colonne di tipo testo e i nomi usati nello script.
3. Eseguire `progetto_sviluppo_sostenibile_v2.sql`.

## Metodo

1. **Ispezione** delle tabelle di partenza.
2. **Pulizia** dei campi numerici e correzione di un nome illeggibile.
3. **JOIN** per nome del Paese, con una tabella di corrispondenza per le grafie diverse: 170 Paesi abbinati su 195.
4. **Analisi**: classifiche, serie storica 2000-2020, correlazioni.

Tecniche SQL: CTE, `JOIN`, funzioni finestra (`RANK`, `LAG`), `CORR`, `REGEXP_REPLACE`, viste.

## Limiti

- I dati sull'energia usati nel confronto tra Paesi sono del 2019. Nel 2020 la quota di rinnovabili è disponibile per un solo Paese.
- Il dataset è etichettato 2023, ma alcuni indicatori possono riferirsi ad anni precedenti.
- 25 Paesi non sono abbinati, tra cui Russia, Tanzania e Vietnam.
- Le medie tra Paesi sono semplici, non pesate per popolazione.
- La quota di rinnovabili include la biomassa tradizionale.
