-- ============================================================================
-- PROGETTO: CONFRONTO TRA PAESI SU SVILUPPO SOSTENIBILE (versione 2)
-- Fonti: Global Country Information Dataset 2023 (staging_countries_2023)
--        Global Data on Sustainable Energy 2000-2020 (staging_sustainable_energy)
-- Database: PostgreSQL
-- ============================================================================


-- ============================================================================
-- FASE 1: ISPEZIONE DELLO STAGING
-- ============================================================================

-- Obiettivo: confermare che le due tabelle di staging siano state caricate.
-- Risultato atteso: 2 righe con totale_righe maggiore di 0.
SELECT 'staging_countries_2023' AS tabella, COUNT(*) AS totale_righe
FROM staging_countries_2023
UNION ALL
SELECT 'staging_sustainable_energy', COUNT(*)
FROM staging_sustainable_energy;

-- Obiettivo: osservare i formati grezzi prima di definire la pulizia.
-- Risultato atteso: le prime 5 righe di ciascuna tabella.
SELECT * FROM staging_countries_2023 LIMIT 5;
SELECT * FROM staging_sustainable_energy LIMIT 5;

-- Obiettivo: verificare i nomi esatti delle colonne.
-- Risultato atteso: elenco delle colonne, ordinate per tabella e posizione.
SELECT table_name, column_name, ordinal_position
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('staging_countries_2023', 'staging_sustainable_energy')
ORDER BY table_name, ordinal_position;

-- Obiettivo: controllare come vengono ripuliti i testi numerici (es. CO2).
-- Risultato atteso: 15 righe con il valore grezzo accanto a quello ripulito.
SELECT
    country,
    co2_emissions AS co2_raw,
    NULLIF(TRIM(REGEXP_REPLACE(co2_emissions, '[^0-9.-]', '', 'g')), '') AS co2_cleaned_text
FROM staging_countries_2023
WHERE co2_emissions IS NOT NULL AND TRIM(co2_emissions) <> ''
LIMIT 15;


-- ============================================================================
-- FASE 2: PULIZIA E TIPIZZAZIONE
-- ============================================================================

-- La vista (creata piu' avanti) dipende dalle tabelle pulite: va eliminata per
-- prima, altrimenti rilanciando lo script i DROP TABLE darebbero errore.
DROP VIEW IF EXISTS paesi_energia_2019;

-- Obiettivo: creare la tabella pulita dei Paesi (economia, sanita',
--            istruzione, CO2).
-- Risultato atteso: nuova tabella con colonne numeriche.
DROP TABLE IF EXISTS clean_countries_2023;
CREATE TABLE clean_countries_2023 AS
SELECT
    TRIM(country) AS country,
    NULLIF(TRIM(REGEXP_REPLACE(gdp, '[^0-9.-]', '', 'g')), '')::NUMERIC AS gdp,
    NULLIF(TRIM(REGEXP_REPLACE(population, '[^0-9.-]', '', 'g')), '')::NUMERIC AS population,
    NULLIF(TRIM(REGEXP_REPLACE(co2_emissions, '[^0-9.-]', '', 'g')), '')::NUMERIC AS co2_emissions,
    NULLIF(TRIM(REGEXP_REPLACE(forested_area_pct, '[^0-9.-]', '', 'g')), '')::NUMERIC AS forested_area_pct,
    NULLIF(TRIM(REGEXP_REPLACE(life_expectancy, '[^0-9.-]', '', 'g')), '')::NUMERIC AS life_expectancy,
    NULLIF(TRIM(REGEXP_REPLACE(infant_mortality, '[^0-9.-]', '', 'g')), '')::NUMERIC AS infant_mortality,
    NULLIF(TRIM(REGEXP_REPLACE(maternal_mortality_ratio, '[^0-9.-]', '', 'g')), '')::NUMERIC AS maternal_mortality_ratio,
    NULLIF(TRIM(REGEXP_REPLACE(physicians_per_thousand, '[^0-9.-]', '', 'g')), '')::NUMERIC AS physicians_per_thousand,
    NULLIF(TRIM(REGEXP_REPLACE(out_of_pocket_health_expenditure, '[^0-9.-]', '', 'g')), '')::NUMERIC AS out_of_pocket_health_expenditure,
    NULLIF(TRIM(REGEXP_REPLACE(gross_primary_education_enrollment_pct, '[^0-9.-]', '', 'g')), '')::NUMERIC AS primary_enrollment_pct,
    NULLIF(TRIM(REGEXP_REPLACE(gross_tertiary_education_enrollment_pct, '[^0-9.-]', '', 'g')), '')::NUMERIC AS tertiary_enrollment_pct
FROM staging_countries_2023
WHERE country IS NOT NULL AND TRIM(country) <> '';

-- Obiettivo: correggere il nome arrivato illeggibile dal CSV (caratteri �).
--            chr(65533) e' il codice del simbolo �.
-- Risultato atteso: UPDATE 1.
UPDATE clean_countries_2023
SET country = 'Sao Tome and Principe'
WHERE country LIKE 'S' || chr(65533) || '%';

-- Obiettivo: creare la tabella pulita della serie storica sull'energia.
-- Risultato atteso: nuova tabella con una riga per Paese e anno.
DROP TABLE IF EXISTS clean_sustainable_energy;
CREATE TABLE clean_sustainable_energy AS
SELECT
    TRIM(entity) AS country,
    NULLIF(TRIM(REGEXP_REPLACE(year, '[^0-9]', '', 'g')), '')::INTEGER AS year,
    NULLIF(TRIM(REGEXP_REPLACE(access_to_electricity_pct, '[^0-9.-]', '', 'g')), '')::NUMERIC AS access_to_electricity_pct,
    NULLIF(TRIM(REGEXP_REPLACE(access_to_clean_fuels_for_cooking, '[^0-9.-]', '', 'g')), '')::NUMERIC AS access_to_clean_fuels_pct,
    NULLIF(TRIM(REGEXP_REPLACE(renewable_energy_share_pct, '[^0-9.-]', '', 'g')), '')::NUMERIC AS renewable_energy_share_pct,
    NULLIF(TRIM(REGEXP_REPLACE(renewable_electricity_generating_capacity_per_capita, '[^0-9.-]', '', 'g')), '')::NUMERIC AS renewable_capacity_per_capita,
    NULLIF(TRIM(REGEXP_REPLACE(financial_flows_to_developing_countries_usd, '[^0-9.-]', '', 'g')), '')::NUMERIC AS financial_flows_usd
FROM staging_sustainable_energy
WHERE entity IS NOT NULL AND TRIM(entity) <> '';


-- ============================================================================
-- CONTROLLO DI COPERTURA (da eseguire PRIMA di calcolare medie o classifiche)
-- Obiettivo: contare quanti Paesi hanno un valore in ogni anno.
-- Risultato atteso: un numero simile di Paesi da un anno all'altro. Un crollo
--                   indica che quell'anno non e' confrontabile.
-- Commento ai risultati: nel 2020 la quota di rinnovabili esiste per un solo
-- Paese (Zimbabwe). Per questa variabile l'analisi si ferma quindi al 2019.
-- ============================================================================
SELECT
    year,
    COUNT(*) AS righe_totali,
    COUNT(access_to_electricity_pct) AS paesi_con_elettricita,
    COUNT(access_to_clean_fuels_pct) AS paesi_con_combustibili_puliti,
    COUNT(renewable_energy_share_pct) AS paesi_con_rinnovabili
FROM clean_sustainable_energy
GROUP BY year
ORDER BY year;


-- ============================================================================
-- DOMANDA 1A: TOP 10 PAESI PER QUOTA DI RINNOVABILI (2019)
-- Obiettivo: individuare i Paesi con la quota piu' alta di rinnovabili sul
--            consumo finale di energia (%), nell'ultimo anno completo.
-- Risultato atteso: 10 righe con quota rinnovabili, accesso all'elettricita' e
--                   accesso a combustibili puliti per cucinare (tutto in %).
-- Attenzione: la quota include anche la biomassa tradizionale (legna, carbone
--             di legna). Un valore alto NON significa per forza sostenibilita'.
-- Commento ai risultati: 9 dei 10 Paesi hanno accesso all'elettricita' sotto
--   il 50% e combustibili puliti sotto il 12%; l'eccezione e' il Gabon (90,73%
--   e 87,80%). Negli altri la quota alta non indica una transizione avanzata.
-- ============================================================================
SELECT
    country,
    ROUND(renewable_energy_share_pct, 2) AS rinnovabili_pct,
    ROUND(access_to_electricity_pct, 2)  AS accesso_elettricita_pct,
    ROUND(access_to_clean_fuels_pct, 2)  AS accesso_combustibili_puliti_pct
FROM clean_sustainable_energy
WHERE year = 2019
  AND renewable_energy_share_pct IS NOT NULL
ORDER BY renewable_energy_share_pct DESC
LIMIT 10;


-- ============================================================================
-- DOMANDA 1B: TOP 10 PAESI PER EMISSIONI TOTALI DI CO2
-- Obiettivo: identificare chi pesa di piu' sul totale delle emissioni.
-- Risultato atteso: 10 righe in ordine decrescente.
-- Unita': migliaia di tonnellate (kt). Nota: il dataset e' etichettato 2023,
--         ma i singoli indicatori possono riferirsi ad anni precedenti.
-- Commento ai risultati: la Cina (9.893.038 kt) emette quasi il doppio degli
--   Stati Uniti (5.006.302 kt); seguono India, Russia e Giappone. E' una
--   classifica "di scala": conta molto la dimensione del Paese.
-- ============================================================================
SELECT
    country,
    co2_emissions AS co2_totale_kt,
    ROUND(population / 1000000, 1) AS popolazione_milioni
FROM clean_countries_2023
WHERE co2_emissions IS NOT NULL
ORDER BY co2_emissions DESC
LIMIT 10;


-- ============================================================================
-- DOMANDA 1C: TOP 10 PAESI PER EMISSIONI DI CO2 PRO CAPITE
-- Obiettivo: confrontare i Paesi a parita' di popolazione.
-- Risultato atteso: 10 righe con tonnellate di CO2 per abitante, e la posizione
--                   che ogni Paese aveva nella classifica sul totale.
-- Calcolo: kt * 1000 = tonnellate; poi si divide per la popolazione.
-- Commento ai risultati: il Qatar e' primo (36,46 t per abitante), poi
--   Trinidad e Tobago (31,45) e Kuwait (23,47). Gli Stati Uniti sono ottavi
--   (15,25), la Cina non entra nella top 10. Diversi Paesi in classifica sono
--   piccoli (Brunei: 0,43 milioni di abitanti).
-- ============================================================================
WITH emissioni AS (
    SELECT
        country,
        population,
        co2_emissions,
        co2_emissions * 1000 / NULLIF(population, 0) AS co2_pro_capite_t,
        RANK() OVER (ORDER BY co2_emissions DESC) AS posizione_sul_totale
    FROM clean_countries_2023
    WHERE co2_emissions IS NOT NULL
      AND population IS NOT NULL
)
SELECT
    country,
    ROUND(co2_pro_capite_t, 2) AS co2_tonnellate_per_abitante,
    co2_emissions AS co2_totale_kt,
    ROUND(population / 1000000, 2) AS popolazione_milioni,
    posizione_sul_totale
FROM emissioni
ORDER BY co2_pro_capite_t DESC
LIMIT 10;


-- ============================================================================
-- DOMANDA 2A: TOP 10 PAESI PER ASPETTATIVA DI VITA
-- Obiettivo: vedere i Paesi piu' longevi, con mortalita' infantile e istruzione.
-- Risultato atteso: 10 righe. Unita': anni; decessi per 1.000 nati vivi; % lorda
--                   di iscrizione (puo' superare 100).
-- Commento ai risultati: l'aspettativa di vita va da 82,7 a 85,4 anni, la
--   mortalita' infantile da 1,5 a 3,7 per 1.000 nati vivi (manca il dato del
--   Liechtenstein), l'iscrizione universitaria lorda da 35,6% a 88,9%.
-- ============================================================================
SELECT
    country,
    ROUND(life_expectancy, 1) AS aspettativa_vita_anni,
    ROUND(infant_mortality, 1) AS mortalita_infantile_per_1000,
    ROUND(tertiary_enrollment_pct, 1) AS iscrizione_universitaria_pct
FROM clean_countries_2023
WHERE life_expectancy IS NOT NULL
ORDER BY life_expectancy DESC
LIMIT 10;


-- ============================================================================
-- DOMANDA 2B: 10 PAESI CON L'ASPETTATIVA DI VITA PIU' BASSA
-- Obiettivo: identificare le maggiori criticita' sanitarie.
-- Risultato atteso: 10 righe in ordine crescente di aspettativa di vita.
-- Commento ai risultati: nei dieci Paesi l'aspettativa di vita va da 52,8 a
--   58,4 anni e la mortalita' infantile da 54,0 a 84,5 per 1.000 nati vivi.
-- ============================================================================
SELECT
    country,
    ROUND(life_expectancy, 1) AS aspettativa_vita_anni,
    ROUND(infant_mortality, 1) AS mortalita_infantile_per_1000,
    ROUND(primary_enrollment_pct, 1) AS iscrizione_primaria_pct,
    ROUND(tertiary_enrollment_pct, 1) AS iscrizione_universitaria_pct
FROM clean_countries_2023
WHERE life_expectancy IS NOT NULL
ORDER BY life_expectancy ASC
LIMIT 10;


-- ============================================================================
-- DOMANDA 3: CORRELAZIONI TRA ECONOMIA, SANITA' ED ISTRUZIONE
-- Obiettivo: confrontare PIL totale e PIL pro capite come variabili legate
--            alla speranza di vita, oltre alle altre relazioni.
-- Risultato atteso: una riga con coefficienti tra -1 e +1. Il PIL pro capite
--                   dovrebbe spiegare meglio del PIL totale.
-- LN = logaritmo naturale: utile perche' un dollaro in piu' conta molto di piu'
--      in un Paese povero che in uno ricco.
-- Commento ai risultati: con la speranza di vita il PIL totale ha +0,176, il
--   PIL pro capite +0,615 e il suo logaritmo +0,834. Mortalita' infantile -0,925,
--   istruzione terziaria +0,723. PIL e CO2 pro capite: +0,474.
--   Correlazione non significa causa-effetto.
-- ============================================================================
WITH dati AS (
    SELECT
        gdp,
        gdp / NULLIF(population, 0) AS pil_pro_capite_usd,
        co2_emissions * 1000 / NULLIF(population, 0) AS co2_pro_capite_t,
        life_expectancy,
        infant_mortality,
        tertiary_enrollment_pct
    FROM clean_countries_2023
)
SELECT
    ROUND(CORR(gdp, life_expectancy)::NUMERIC, 3) AS corr_pil_totale_vita,
    ROUND(CORR(pil_pro_capite_usd, life_expectancy)::NUMERIC, 3) AS corr_pil_pro_capite_vita,
    ROUND(CORR(LN(NULLIF(pil_pro_capite_usd, 0)), life_expectancy)::NUMERIC, 3) AS corr_log_pil_pro_capite_vita,
    ROUND(CORR(life_expectancy, infant_mortality)::NUMERIC, 3) AS corr_vita_mortalita_infantile,
    ROUND(CORR(life_expectancy, tertiary_enrollment_pct)::NUMERIC, 3) AS corr_vita_universita,
    ROUND(CORR(pil_pro_capite_usd, co2_pro_capite_t)::NUMERIC, 3) AS corr_pil_pro_capite_co2_pro_capite
FROM dati;


-- ============================================================================
-- DOMANDA 4A: EVOLUZIONE 2000-2020 (media semplice tra Paesi)
-- Obiettivo: seguire accesso all'elettricita' e quota di rinnovabili, mostrando
--            una media solo se l'anno ha dati per almeno l'80% dei Paesi
--            rispetto all'anno meglio coperto.
-- Risultato atteso: una riga per anno, con numero di Paesi, media e variazione
--                   in punti percentuali. Il 2020 delle rinnovabili e' vuoto.
-- Limite: ogni Paese pesa allo stesso modo; non e' la quota mondiale pesata.
-- Commento ai risultati: dal 2000 al 2019 l'accesso medio all'elettricita'
--   sale da 73,12% a 84,76% (+11,64 punti; 85,46% nel 2020). La quota media di
--   rinnovabili scende da 34,49% a 31,29% (-3,20 punti).
-- ============================================================================
WITH serie AS (
    SELECT
        year,
        COUNT(access_to_electricity_pct) AS n_elettricita,
        COUNT(renewable_energy_share_pct) AS n_rinnovabili,
        AVG(access_to_electricity_pct) AS media_elettricita,
        AVG(renewable_energy_share_pct) AS media_rinnovabili
    FROM clean_sustainable_energy
    WHERE year IS NOT NULL
    GROUP BY year
),
copertura AS (
    SELECT
        *,
        MAX(n_elettricita) OVER () AS max_elettricita,
        MAX(n_rinnovabili) OVER () AS max_rinnovabili
    FROM serie
),
filtrata AS (
    SELECT
        year,
        n_elettricita,
        n_rinnovabili,
        CASE WHEN n_elettricita >= 0.8 * max_elettricita
             THEN ROUND(media_elettricita, 2) END AS media_elettricita_pct,
        CASE WHEN n_rinnovabili >= 0.8 * max_rinnovabili
             THEN ROUND(media_rinnovabili, 2) END AS media_rinnovabili_pct
    FROM copertura
)
SELECT
    year,
    n_elettricita,
    media_elettricita_pct,
    media_elettricita_pct - LAG(media_elettricita_pct) OVER (ORDER BY year) AS delta_elettricita_punti,
    n_rinnovabili,
    media_rinnovabili_pct,
    media_rinnovabili_pct - LAG(media_rinnovabili_pct) OVER (ORDER BY year) AS delta_rinnovabili_punti
FROM filtrata
ORDER BY year;


-- ============================================================================
-- DOMANDA 4B: IN QUANTI PAESI LE RINNOVABILI SONO SALITE O SCESE (2000-2019)
-- Obiettivo: verificare la tendenza Paese per Paese, usando solo chi ha il dato
--            sia nel 2000 sia nel 2019.
-- Risultato atteso: fino a 3 righe (in aumento, in calo, invariata).
-- Commento ai risultati: su 171 Paesi confrontabili, 96 sono in calo (in media
--   -10,56 punti), 72 in aumento (+6,45) e 3 invariati. La quota comprende la
--   biomassa tradizionale: da sola non dice se il calo sia un peggioramento.
-- ============================================================================
WITH confronto AS (
    SELECT
        a.country,
        b.renewable_energy_share_pct - a.renewable_energy_share_pct AS variazione
    FROM clean_sustainable_energy AS a
    INNER JOIN clean_sustainable_energy AS b
        ON a.country = b.country
    WHERE a.year = 2000
      AND b.year = 2019
      AND a.renewable_energy_share_pct IS NOT NULL
      AND b.renewable_energy_share_pct IS NOT NULL
)
SELECT
    CASE
        WHEN variazione > 0 THEN 'in aumento'
        WHEN variazione < 0 THEN 'in calo'
        ELSE 'invariata'
    END AS tendenza,
    COUNT(*) AS numero_paesi,
    ROUND(AVG(variazione), 2) AS variazione_media_punti
FROM confronto
GROUP BY 1
ORDER BY numero_paesi DESC;


-- ============================================================================
-- UNIONE DEI DUE DATASET (JOIN)
-- ============================================================================

-- Tabella di corrispondenza per i Paesi che possono essere scritti in modo
-- diverso. A sinistra il nome nel dataset energia, a destra nel dataset 2023.
DROP TABLE IF EXISTS mappa_nomi;
CREATE TABLE mappa_nomi (nome_energia TEXT, nome_2023 TEXT);
INSERT INTO mappa_nomi VALUES
    ('Bahamas', 'The Bahamas'),
    ('Gambia', 'The Gambia'),
    ('Czechia', 'Czech Republic'),
    ('Cote d''Ivoire', 'Ivory Coast'),
    ('Ireland', 'Republic of Ireland'),
    ('Democratic Republic of Congo', 'Democratic Republic of the Congo'),
    ('Congo', 'Republic of the Congo'),
    ('Cabo Verde', 'Cape Verde'),
    ('Timor-Leste', 'East Timor'),
    ('Micronesia (country)', 'Federated States of Micronesia');

-- Obiettivo: unire la fotografia dei Paesi con i dati energetici 2019.
-- Risultato atteso: una vista con una riga per ogni Paese abbinato.
CREATE VIEW paesi_energia_2019 AS
SELECT
    c.country,
    c.population,
    c.life_expectancy,
    c.infant_mortality,
    c.tertiary_enrollment_pct,
    e.access_to_electricity_pct,
    e.access_to_clean_fuels_pct,
    e.renewable_energy_share_pct
FROM clean_sustainable_energy AS e
LEFT JOIN mappa_nomi AS m
    ON LOWER(e.country) = LOWER(m.nome_energia)
INNER JOIN clean_countries_2023 AS c
    ON LOWER(c.country) = LOWER(e.country)
    OR LOWER(c.country) = LOWER(m.nome_2023)
WHERE e.year = 2019;

-- Obiettivo: controllare quanti Paesi si perdono con la JOIN, e quali.
-- Risultato atteso: i nomi rimasti senza abbinamento, con il dataset di origine.
--                   Se si riconosce lo stesso Paese scritto in due modi,
--                   aggiungere la coppia a mappa_nomi e rieseguire.
SELECT 'solo nel dataset 2023' AS origine, c.country
FROM clean_countries_2023 AS c
WHERE NOT EXISTS (
    SELECT 1 FROM paesi_energia_2019 AS p WHERE p.country = c.country
)
UNION ALL
SELECT 'solo nel dataset energia', e.country
FROM clean_sustainable_energy AS e
LEFT JOIN mappa_nomi AS m
    ON LOWER(e.country) = LOWER(m.nome_energia)
WHERE e.year = 2019
  AND NOT EXISTS (
      SELECT 1 FROM clean_countries_2023 AS c
      WHERE LOWER(c.country) = LOWER(e.country)
         OR LOWER(c.country) = LOWER(m.nome_2023)
  )
ORDER BY origine, country;

-- Obiettivo: riassumere la copertura dell'unione.
-- Risultato atteso: una riga con Paesi totali e Paesi abbinati.
-- Commento ai risultati: 170 Paesi abbinati su 195; ne restano esclusi 25.
SELECT
    (SELECT COUNT(*) FROM clean_countries_2023) AS paesi_dataset_2023,
    (SELECT COUNT(*) FROM paesi_energia_2019) AS paesi_abbinati;


-- ============================================================================
-- DOMANDA 5A: DOVE VIVONO PIU' PERSONE SENZA ELETTRICITA'?
-- Obiettivo: individuare i Paesi in cui un intervento raggiungerebbe un grande
--            bacino di persone. Nessuna soglia sulla percentuale: un Paese
--            popoloso puo' avere accesso sopra il 50% e molti esclusi.
-- Risultato atteso: fino a 10 Paesi, con milioni di persone senza elettricita'
--                   e indicatori di salute e istruzione.
-- Nota: stima = popolazione (dataset 2023) x quota senza accesso (2019).
-- Commento ai risultati: la Nigeria ha piu' persone senza elettricita' (89,6
--   milioni, accesso 55,4%), poi Etiopia (58,2; 48,1%) e Pakistan (56,0;
--   74,1%). Sono stime, calcolate sui soli Paesi abbinati dalla JOIN.
-- ============================================================================
SELECT
    country,
    ROUND(population * (100 - access_to_electricity_pct) / 100 / 1000000, 1) AS milioni_senza_elettricita,
    ROUND(access_to_electricity_pct, 1) AS accesso_elettricita_pct,
    ROUND(infant_mortality, 1) AS mortalita_infantile_per_1000,
    ROUND(tertiary_enrollment_pct, 1) AS iscrizione_universitaria_pct
FROM paesi_energia_2019
WHERE access_to_electricity_pct IS NOT NULL
  AND population IS NOT NULL
ORDER BY milioni_senza_elettricita DESC
LIMIT 10;


-- ============================================================================
-- DOMANDA 5B: CUCINA PULITA E SALUTE DEI BAMBINI
-- Obiettivo: trovare i Paesi con pochi combustibili puliti per cucinare
--            (meno del 20%) e leggere accanto la mortalita' infantile.
-- Risultato atteso: fino a 10 Paesi, ordinati per persone senza cucina pulita.
-- Nota: la soglia del 20% e' una scelta di analisi e va dichiarata.
-- Commento ai risultati: tra i Paesi con accesso sotto il 20%, la Nigeria ha
--   piu' persone senza cucina pulita (175,0 milioni; accesso 12,9%), poi
--   l'Etiopia (104,2; 7,0%). Nigeria, Etiopia, Uganda, Mozambico, Madagascar e
--   Niger compaiono sia in 5A sia in 5B.
-- ============================================================================
SELECT
    country,
    ROUND(population * (100 - access_to_clean_fuels_pct) / 100 / 1000000, 1) AS milioni_senza_cucina_pulita,
    ROUND(access_to_clean_fuels_pct, 1) AS accesso_combustibili_puliti_pct,
    ROUND(infant_mortality, 1) AS mortalita_infantile_per_1000,
    ROUND(life_expectancy, 1) AS aspettativa_vita_anni
FROM paesi_energia_2019
WHERE access_to_clean_fuels_pct < 20
  AND population IS NOT NULL
ORDER BY milioni_senza_cucina_pulita DESC
LIMIT 10;


-- ============================================================================
-- DOMANDA 5 (premessa): ELETTRICITA' E MORTALITA' INFANTILE SONO LEGATE?
-- Obiettivo: verificare il legame tra i due indicatori usati per decidere.
-- Risultato atteso: un coefficiente tra -1 e +1 e il numero di Paesi usati.
-- Commento ai risultati: -0,822 su 167 Paesi, una relazione inversa forte: dove
--   l'accesso e' piu' alto la mortalita' infantile tende a essere piu' bassa.
--   Non dimostra un rapporto di causa-effetto.
-- ============================================================================
SELECT
    ROUND(CORR(access_to_electricity_pct, infant_mortality)::NUMERIC, 3) AS corr_elettricita_mortalita,
    COUNT(*) AS paesi_usati
FROM paesi_energia_2019
WHERE access_to_electricity_pct IS NOT NULL
  AND infant_mortality IS NOT NULL;


-- ============================================================================
-- DOMANDA 5C: LE SITUAZIONI PIU' GRAVI
-- Obiettivo: tra i Paesi con accesso all'elettricita' sotto il 30%, trovare
--            quelli con la mortalita' infantile piu' alta.
-- Risultato atteso: fino a 10 Paesi in ordine di mortalita' decrescente.
-- Nota: la soglia del 30% e' una scelta di analisi e va dichiarata.
-- Commento ai risultati: con accesso sotto il 30%, la mortalita' infantile piu'
--   alta e' in Repubblica Centrafricana (84,5; accesso 14,3%), poi Sierra Leone
--   (78,5; 22,7%) e Ciad (71,4; 8,4%). Raccomandazione: Repubblica
--   Centrafricana (mortalita') e Ciad (accesso molto piu' basso della Sierra
--   Leone e piu' persone escluse: 14,6 milioni contro 6,0).
-- ============================================================================
SELECT
    country,
    ROUND(access_to_electricity_pct, 1) AS accesso_elettricita_pct,
    ROUND(infant_mortality, 1) AS mortalita_infantile_per_1000,
    ROUND(population * (100 - access_to_electricity_pct) / 100 / 1000000, 1) AS milioni_senza_elettricita
FROM paesi_energia_2019
WHERE access_to_electricity_pct < 30
  AND infant_mortality IS NOT NULL
ORDER BY infant_mortality DESC
LIMIT 10;


-- ============================================================================
-- DOMANDA 6: VERIFICA DEI NUMERI DERIVATI USATI NELLA PRESENTAZIONE
-- Obiettivo: calcolare in SQL i valori ottenuti combinando piu' risultati.
-- Risultato atteso: una riga con 6 valori. Confrontarli con le slide prima di
--                   pubblicare.
-- Commento ai risultati: 18,7 milioni di persone senza elettricita' tra Rep.
--   Centrafricana e Ciad; 1 bambino su 12 (Rep. Centrafricana) contro 1 su 556
--   (Giappone); 32,6 anni di divario nell'aspettativa di vita; accesso medio
--   all'elettricita' +11,64 punti (2000-2019); 25 Paesi esclusi dalla JOIN.
-- ============================================================================
SELECT
    (SELECT ROUND(SUM(population * (100 - access_to_electricity_pct) / 100) / 1000000, 1)
       FROM paesi_energia_2019
      WHERE country IN ('Central African Republic', 'Chad')) AS milioni_senza_elettricita_rca_ciad,
    (SELECT ROUND(1000 / infant_mortality)
       FROM clean_countries_2023
      WHERE country = 'Central African Republic') AS rca_un_bambino_su,
    (SELECT ROUND(1000 / infant_mortality)
       FROM clean_countries_2023
      WHERE country = 'Japan') AS giappone_un_bambino_su,
    (SELECT ROUND(MAX(life_expectancy) - MIN(life_expectancy), 1)
       FROM clean_countries_2023) AS divario_aspettativa_vita_anni,
    (SELECT ROUND(AVG(access_to_electricity_pct), 2)
       FROM clean_sustainable_energy WHERE year = 2019)
  - (SELECT ROUND(AVG(access_to_electricity_pct), 2)
       FROM clean_sustainable_energy WHERE year = 2000) AS aumento_accesso_2000_2019_punti,
    (SELECT COUNT(*) FROM clean_countries_2023)
  - (SELECT COUNT(*) FROM paesi_energia_2019) AS paesi_esclusi_dalla_join;


-- ============================================================================
-- DOMANDA 7: ELETTRICITA', ASPETTATIVA DI VITA E ISTRUZIONE
-- Obiettivo: misurare il legame dell'accesso all'elettricita' con la speranza
--            di vita e con l'iscrizione universitaria.
-- Risultato atteso: una riga con due coefficienti tra -1 e +1.
-- Commento ai risultati: +0,819 con la speranza di vita (relazione positiva
--   forte) e +0,599 con l'iscrizione universitaria (positiva, piu' debole).
--   Non dimostra un rapporto di causa-effetto.
-- ============================================================================
SELECT
    ROUND(CORR(access_to_electricity_pct, life_expectancy)::NUMERIC, 3) AS corr_elettricita_vita,
    ROUND(CORR(access_to_electricity_pct, tertiary_enrollment_pct)::NUMERIC, 3) AS corr_elettricita_universita
FROM paesi_energia_2019;


-- ============================================================================
-- DOMANDA 8: A CHE RITMO CRESCE L'ACCESSO NEI PAESI DELLA PROPOSTA?
-- Obiettivo: verificare il finale sui Paesi interessati, non sulla media
--            mondiale. La Nigeria e' inclusa come alternativa scartata.
-- Risultato atteso: 3 righe. anni_mancanti e' una proiezione lineare: indica
--                   l'ordine di grandezza, non e' una previsione.
-- Commento ai risultati: dal 2000 al 2019 la Rep. Centrafricana passa dal 6,0%
--   al 14,3% (+8,3 punti; 196 anni al 100%), il Ciad dal 3,2% all'8,4% (+5,2;
--   333 anni), la Nigeria dal 43,1% al 55,4% (+12,3; 69 anni).
-- ============================================================================
SELECT
    a.country,
    ROUND(a.access_to_electricity_pct, 1) AS accesso_2000_pct,
    ROUND(b.access_to_electricity_pct, 1) AS accesso_2019_pct,
    ROUND(b.access_to_electricity_pct - a.access_to_electricity_pct, 1) AS aumento_punti,
    ROUND((100 - b.access_to_electricity_pct)
          / NULLIF((b.access_to_electricity_pct - a.access_to_electricity_pct) / 19, 0))
        AS anni_mancanti_al_100
FROM clean_sustainable_energy AS a
INNER JOIN clean_sustainable_energy AS b
    ON a.country = b.country
WHERE a.year = 2000
  AND b.year = 2019
  AND a.country IN ('Central African Republic', 'Chad', 'Nigeria')
ORDER BY a.country;


-- ============================================================================
-- DOMANDA 9: ELETTRICITA' E MORTALITA', A PARITA' DI REDDITO
-- Obiettivo: stimare quanto resta del legame quando si tiene conto del reddito
--            (logaritmo del PIL pro capite), con la correlazione parziale.
-- Risultato atteso: una riga. Se il valore parziale si avvicina a zero, il
--                   reddito spiega gran parte del legame.
-- Limite: controlla solo il reddito e solo la sua relazione lineare.
-- Commento ai risultati: su 167 Paesi il legame scende da -0,822 a -0,579 a
--   parita' di reddito. Il reddito ne spiega una parte, ma la relazione inversa
--   resta. Non dimostra un rapporto di causa-effetto.
-- ============================================================================
WITH dati AS (
    SELECT
        p.access_to_electricity_pct AS elettricita,
        p.infant_mortality AS mortalita,
        LN(c.gdp / c.population) AS reddito
    FROM paesi_energia_2019 AS p
    INNER JOIN clean_countries_2023 AS c
        ON c.country = p.country
    WHERE p.access_to_electricity_pct IS NOT NULL
      AND p.infant_mortality IS NOT NULL
      AND c.gdp > 0
      AND c.population > 0
),
coppie AS (
    SELECT
        COUNT(*) AS paesi,
        CORR(elettricita, mortalita) AS em,
        CORR(elettricita, reddito) AS er,
        CORR(mortalita, reddito) AS mr
    FROM dati
)
SELECT
    paesi,
    ROUND(em::NUMERIC, 3) AS corr_elettricita_mortalita,
    ROUND(er::NUMERIC, 3) AS corr_elettricita_reddito,
    ROUND(mr::NUMERIC, 3) AS corr_mortalita_reddito,
    ROUND(((em - er * mr) / SQRT((1 - er * er) * (1 - mr * mr)))::NUMERIC, 3)
        AS corr_parziale_a_parita_di_reddito
FROM coppie;
