-- ============================================================================
-- PROJECT: CROSS-COUNTRY COMPARISON ON SUSTAINABLE DEVELOPMENT (version 2)
-- Sources: Global Country Information Dataset 2023 (staging_countries_2023)
--        Global Data on Sustainable Energy 2000-2020 (staging_sustainable_energy)
-- Database: PostgreSQL
-- ============================================================================


-- ============================================================================
-- PHASE 1: INSPECTING THE STAGING TABLES
-- ============================================================================

-- Goal: confirm that the two staging tables have been loaded.
-- Expected result: 2 rows with totale_righe greater than 0.
SELECT 'staging_countries_2023' AS tabella, COUNT(*) AS totale_righe
FROM staging_countries_2023
UNION ALL
SELECT 'staging_sustainable_energy', COUNT(*)
FROM staging_sustainable_energy;

-- Goal: look at the raw formats before defining the cleaning.
-- Expected result: the first 5 rows of each table.
SELECT * FROM staging_countries_2023 LIMIT 5;
SELECT * FROM staging_sustainable_energy LIMIT 5;

-- Goal: check the exact column names.
-- Expected result: list of columns, ordered by table and position.
SELECT table_name, column_name, ordinal_position
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('staging_countries_2023', 'staging_sustainable_energy')
ORDER BY table_name, ordinal_position;

-- Goal: check how numeric text is cleaned (e.g. CO2).
-- Expected result: 15 rows with the raw value next to the cleaned one.
SELECT
    country,
    co2_emissions AS co2_raw,
    NULLIF(TRIM(REGEXP_REPLACE(co2_emissions, '[^0-9.-]', '', 'g')), '') AS co2_cleaned_text
FROM staging_countries_2023
WHERE co2_emissions IS NOT NULL AND TRIM(co2_emissions) <> ''
LIMIT 15;


-- ============================================================================
-- PHASE 2: CLEANING AND DATA TYPES
-- ============================================================================

-- The view (created further down) depends on the clean tables: it has to be
-- dropped first, otherwise DROP TABLE would fail when the script is run again.
DROP VIEW IF EXISTS paesi_energia_2019;

-- Goal: create the clean country table (economy, health, education, CO2).
-- Expected result: a new table with numeric columns.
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

-- Goal: fix the name that arrived unreadable from the CSV (� characters).
--       chr(65533) is the code of the � symbol.
-- Expected result: UPDATE 1.
UPDATE clean_countries_2023
SET country = 'Sao Tome and Principe'
WHERE country LIKE 'S' || chr(65533) || '%';

-- Goal: create the clean table of the energy time series.
-- Expected result: a new table with one row per country and year.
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
-- COVERAGE CHECK (run BEFORE computing averages or rankings)
-- Goal: count how many countries have a value in each year.
-- Expected result: a similar number of countries from one year to the next. A
--                  sharp drop means that year is not comparable.
-- Findings: in 2020 the renewable share exists for one country only (Zimbabwe).
-- For this variable the analysis therefore stops at 2019.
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
-- QUESTION 1A: TOP 10 COUNTRIES BY RENEWABLE SHARE (2019)
-- Goal: identify the countries with the highest share of renewables in final
--       energy consumption (%), in the latest complete year.
-- Expected result: 10 rows with renewable share, access to electricity and
--                  access to clean cooking fuels (all in %).
-- Warning: the share also includes traditional biomass (firewood, charcoal).
--          A high value does NOT necessarily mean sustainability.
-- Findings: 9 of the 10 countries have access to electricity below 50% and clean
--   fuels below 12%; the exception is Gabon (90.73% and 87.80%). In the others
--   the high share does not indicate an advanced energy transition.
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
-- QUESTION 1B: TOP 10 COUNTRIES BY TOTAL CO2 EMISSIONS
-- Goal: identify who weighs most on total emissions.
-- Expected result: 10 rows in descending order.
-- Unit: thousand tonnes (kt). Note: the dataset is labelled 2023, but some
--       indicators may refer to earlier years.
-- Findings: China (9,893,038 kt) emits almost twice as much as the United States
--   (5,006,302 kt); India, Russia and Japan follow. It is a ranking "of scale":
--   country size matters a lot.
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
-- QUESTION 1C: TOP 10 COUNTRIES BY CO2 EMISSIONS PER CAPITA
-- Goal: compare countries regardless of population size.
-- Expected result: 10 rows with tonnes of CO2 per inhabitant, and the position
--                  each country had in the ranking by total emissions.
-- Calculation: kt * 1000 = tonnes; then divide by population.
-- Findings: Qatar comes first (36.46 t per inhabitant), then Trinidad and Tobago
--   (31.45) and Kuwait (23.47). The United States is eighth (15.25), China is not
--   in the top 10. Several countries in the ranking are small (Brunei: 0.43
--   million inhabitants).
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
-- QUESTION 2A: TOP 10 COUNTRIES BY LIFE EXPECTANCY
-- Goal: look at the longest-living countries, with infant mortality and education.
-- Expected result: 10 rows. Units: years; deaths per 1,000 live births; gross
--                  enrolment % (can exceed 100).
-- Findings: life expectancy ranges from 82.7 to 85.4 years, infant mortality from
--   1.5 to 3.7 per 1,000 live births (Liechtenstein has no value), gross
--   university enrolment from 35.6% to 88.9%.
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
-- QUESTION 2B: 10 COUNTRIES WITH THE LOWEST LIFE EXPECTANCY
-- Goal: identify the most critical health situations.
-- Expected result: 10 rows in ascending order of life expectancy.
-- Findings: in these ten countries life expectancy ranges from 52.8 to 58.4 years
--   and infant mortality from 54.0 to 84.5 per 1,000 live births.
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
-- QUESTION 3: CORRELATIONS BETWEEN ECONOMY, HEALTH AND EDUCATION
-- Goal: compare total GDP and GDP per capita as variables linked to life
--       expectancy, along with the other relationships.
-- Expected result: one row with coefficients between -1 and +1. GDP per capita
--                  should explain more than total GDP.
-- LN = natural logarithm: useful because one extra dollar matters far more in a
--      poor country than in a rich one.
-- Findings: with life expectancy, total GDP scores +0.176, GDP per capita +0.615
--   and its logarithm +0.834. Infant mortality -0.925, tertiary education +0.723.
--   GDP and CO2 per capita: +0.474. Correlation is not causation.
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
-- QUESTION 4A: TRENDS 2000-2020 (simple average across countries)
-- Goal: follow access to electricity and renewable share, showing an average
--       only if the year has data for at least 80% of the countries of the best
--       covered year.
-- Expected result: one row per year, with number of countries, average and change
--                  in percentage points. 2020 is empty for renewables.
-- Limitation: every country weighs the same; it is not the weighted world share.
-- Findings: from 2000 to 2019 average access to electricity rises from 73.12% to
--   84.76% (+11.64 points; 85.46% in 2020). The average renewable share falls
--   from 34.49% to 31.29% (-3.20 points).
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
-- QUESTION 4B: IN HOW MANY COUNTRIES DID RENEWABLES RISE OR FALL (2000-2019)
-- Goal: check the trend country by country, using only those with a value in both
--       2000 and 2019.
-- Expected result: up to 3 rows (up, down, unchanged).
-- Findings: of 171 comparable countries, 96 are down (-10.56 points on average),
--   72 are up (+6.45) and 3 unchanged. The share includes traditional biomass: on
--   its own it does not say whether a fall is a change for the worse.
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
-- JOINING THE TWO DATASETS (JOIN)
-- ============================================================================

-- Mapping table for countries that may be spelled differently. On the left the
-- name in the energy dataset, on the right the name in the 2023 dataset.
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

-- Goal: join the country snapshot with the 2019 energy data.
-- Expected result: a view with one row for each matched country.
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

-- Goal: check how many countries are lost in the JOIN, and which ones.
-- Expected result: the unmatched names, with their source dataset.
--                  If the same country appears under two spellings, add the pair
--                  to mappa_nomi and run again.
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

-- Goal: summarise the coverage of the join.
-- Expected result: one row with total countries and matched countries.
-- Findings: 170 countries matched out of 195; 25 are left out.
SELECT
    (SELECT COUNT(*) FROM clean_countries_2023) AS paesi_dataset_2023,
    (SELECT COUNT(*) FROM paesi_energia_2019) AS paesi_abbinati;


-- ============================================================================
-- QUESTION 5A: WHERE DO MOST PEOPLE WITHOUT ELECTRICITY LIVE?
-- Goal: identify the countries where an intervention would reach a large number
--       of people. No threshold on the percentage: a populous country can have
--       access above 50% and still leave many people out.
-- Expected result: up to 10 countries, with millions of people without
--                  electricity and health and education indicators.
-- Note: estimate = population (2023 dataset) x share without access (2019).
-- Findings: Nigeria has the most people without electricity (89.6 million, access
--   55.4%), then Ethiopia (58.2; 48.1%) and Pakistan (56.0; 74.1%). These are
--   estimates, computed only on the countries matched by the JOIN.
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
-- QUESTION 5B: CLEAN COOKING AND CHILD HEALTH
-- Goal: find the countries with little access to clean cooking fuels (below 20%)
--       and read infant mortality alongside.
-- Expected result: up to 10 countries, ordered by people without clean cooking.
-- Note: the 20% threshold is an analytical choice and must be stated.
-- Findings: among countries with access below 20%, Nigeria has the most people
--   without clean cooking (175.0 million; access 12.9%), then Ethiopia (104.2;
--   7.0%). Nigeria, Ethiopia, Uganda, Mozambique, Madagascar and Niger appear in
--   both 5A and 5B.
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
-- QUESTION 5 (premise): ARE ELECTRICITY AND INFANT MORTALITY LINKED?
-- Goal: check the link between the two indicators used to decide.
-- Expected result: a coefficient between -1 and +1 and the number of countries.
-- Findings: -0.822 across 167 countries, a strong inverse relationship: where
--   access is higher, infant mortality tends to be lower. This does not prove a
--   cause-and-effect relationship.
-- ============================================================================
SELECT
    ROUND(CORR(access_to_electricity_pct, infant_mortality)::NUMERIC, 3) AS corr_elettricita_mortalita,
    COUNT(*) AS paesi_usati
FROM paesi_energia_2019
WHERE access_to_electricity_pct IS NOT NULL
  AND infant_mortality IS NOT NULL;


-- ============================================================================
-- QUESTION 5C: THE MOST SEVERE SITUATIONS
-- Goal: among countries with access to electricity below 30%, find those with the
--       highest infant mortality.
-- Expected result: up to 10 countries in descending order of mortality.
-- Note: the 30% threshold is an analytical choice and must be stated.
-- Findings: with access below 30%, infant mortality is highest in the Central
--   African Republic (84.5; access 14.3%), then Sierra Leone (78.5; 22.7%) and
--   Chad (71.4; 8.4%). Recommendation: Central African Republic (mortality) and
--   Chad (much lower access than Sierra Leone and more people left out: 14.6
--   million against 6.0).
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
-- QUESTION 6: CHECKING THE DERIVED NUMBERS USED IN THE PRESENTATION
-- Goal: compute in SQL the values obtained by combining several results.
-- Expected result: one row with 6 values. Compare them with the slides before
--                  publishing.
-- Findings: 18.7 million people without electricity in the Central African
--   Republic and Chad combined; 1 child in 12 (Central African Republic) against
--   1 in 556 (Japan); a 32.6-year gap in life expectancy; average access to
--   electricity +11.64 points (2000-2019); 25 countries left out by the JOIN.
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
-- QUESTION 7: ELECTRICITY, LIFE EXPECTANCY AND EDUCATION
-- Goal: measure the link between access to electricity and both life expectancy
--       and university enrolment.
-- Expected result: one row with two coefficients between -1 and +1.
-- Findings: +0.819 with life expectancy (strong positive relationship) and +0.599
--   with university enrolment (positive, weaker). This does not prove a
--   cause-and-effect relationship.
-- ============================================================================
SELECT
    ROUND(CORR(access_to_electricity_pct, life_expectancy)::NUMERIC, 3) AS corr_elettricita_vita,
    ROUND(CORR(access_to_electricity_pct, tertiary_enrollment_pct)::NUMERIC, 3) AS corr_elettricita_universita
FROM paesi_energia_2019;


-- ============================================================================
-- QUESTION 8: HOW FAST IS ACCESS GROWING IN THE COUNTRIES OF THE PROPOSAL?
-- Goal: base the ending on the countries concerned, not on the world average.
--       Nigeria is included as the alternative set aside.
-- Expected result: 3 rows. anni_mancanti is a linear projection: it shows the
--                  order of magnitude, it is not a forecast.
-- Findings: from 2000 to 2019 the Central African Republic goes from 6.0% to
--   14.3% (+8.3 points; 196 years to 100%), Chad from 3.2% to 8.4% (+5.2; 333
--   years), Nigeria from 43.1% to 55.4% (+12.3; 69 years).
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
-- QUESTION 9: ELECTRICITY AND MORTALITY, CONTROLLING FOR INCOME
-- Goal: estimate how much of the link remains once income is taken into account
--       (logarithm of GDP per capita), using partial correlation.
-- Expected result: one row. If the partial value moves towards zero, income
--                  explains much of the link.
-- Limitation: it controls for income only, and only for its linear relationship.
-- Findings: across 167 countries the link goes from -0.822 to -0.579 once income
--   is controlled for. Income explains part of it, but the inverse relationship
--   remains. This does not prove a cause-and-effect relationship.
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
