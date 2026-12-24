# Poca corrente, troppe morti infantili

Confronto tra Paesi su elettricità, mortalità infantile, istruzione e aspettativa di vita, con PostgreSQL.

**Autore:** Alessio Ghelli · [github.com/alessioghelli-lab](https://github.com/alessioghelli-lab)

## Domanda di partenza

Dove le disuguaglianze sono più profonde, e da dove dovrebbe cominciare un'organizzazione no-profit?

## Risultati principali

| Relazione | Correlazione (r) |
|---|---|
| Accesso all'elettricità e mortalità infantile (167 Paesi) | -0,82 |
| Accesso all'elettricità e aspettativa di vita | +0,82 |
| Accesso all'elettricità e iscrizione universitaria | +0,60 |
| Iscrizione universitaria e aspettativa di vita | +0,72 |
| Mortalità infantile e aspettativa di vita | -0,93 |

- Repubblica Centrafricana: mortalità infantile di 84,5 per 1.000 nati vivi (circa 1 bambino su 12).
- Ciad: solo l'8,4% della popolazione ha accesso all'elettricità.
- Nei due Paesi vivono insieme circa 18,7 milioni di persone senza elettricità.

**Proposta:** partire da questi due Paesi, portando corrente affidabile prima di tutto a cliniche e ospedali.

Correlazione non significa causalità: reddito, acqua, igiene e sanità possono incidere su entrambi i fenomeni.

## Contenuto del repository

| File | Descrizione |
|---|---|
| `progetto_sviluppo_sostenibile_v2.sql` | Script completo, con obiettivo, risultato atteso e commento per le analisi |
| `Poca corrente, troppe morti infantili.pdf` | Report in 10 slide |
| `presentazione_corso.pdf` | Presentazione del progetto per il corso |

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
